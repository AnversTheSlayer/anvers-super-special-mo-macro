#Requires AutoHotkey v1.1.33+
; Updates: looks at the start whether a newer version was published, checks every file and installs it.
; Both lines below are filled in by publish.py. Without an address nothing is looked up.
global VERSION := 1
global UPDATE_URL := "https://raw.githubusercontent.com/AnversTheSlayer/anvers-super-special-mo-macro/main/"
global Upd := {text: ""}

UpdateStart() {
    IniRead seen, %BASE%, Update, Seen, %VERSION%
    if (seen != VERSION)
        TrayTip Super Special Anvers MO Macro, Updated to version %VERSION%., 5
    IniWrite %VERSION%, %BASE%, Update, Seen
    if Opt.AutoUpdate
        UpdateCheck()
}
UpdateCheck() {
    if (UPDATE_URL = "" || Upd.req)
        return
    Upd := {text: "Looking for a new version", i: 0, files: [], new: 0}
    UpdateGet("latest.txt?" A_Now)
}
UpdateGet(path) {
    try {
        Upd.req := ComObjCreate("WinHttp.WinHttpRequest.5.1"), Upd.req.SetTimeouts(10000, 10000, 10000, 20000)
        Upd.req.Open("GET", UPDATE_URL StrReplace(path, " ", "%20"), true), Upd.req.Send(), Upd.until := A_TickCount + 40000
        SetTimer UpdateTick, 100
    } catch
        UpdateEnd("Could not reach the update page")
}
UpdateEnd(text) {
    SetTimer UpdateTick, Off
    UpdateClean()
    Upd := {text: text}, Settings.Push()
}
UpdateClean() {      ; asks first, because removing a missing folder is an error inside "try"
    if FileExist(A_ScriptDir "\files\update")
        FileRemoveDir %A_ScriptDir%\files\update, 1
}
UpdateTick() {
    try {
        if !Upd.req.WaitForResponse(0) {
            if (A_TickCount > Upd.until)
                UpdateEnd("Could not reach the update page")
            return
        }
        if (Upd.req.Status != 200)
            return UpdateEnd("Could not reach the update page")
        SetTimer UpdateTick, Off
        if !Upd.i {
            if !UpdateList(Upd.req.ResponseText)
                return UpdateEnd("The update page could not be read")
            if (Upd.new <= VERSION)
                return UpdateEnd("You have the newest version")
            IniRead tried, %BASE%, Update, Tried, 0
            if (tried = Upd.new)      ; installed before and still old: do not go round in circles
                return UpdateEnd("Version " Upd.new " could not be installed")
            UpdateClean()
            FileCreateDir %A_ScriptDir%\files\update\files
        } else {
            f := Upd.files[Upd.i], file := A_ScriptDir "\files\update\" f.path
            data := ComObjCreate("ADODB.Stream"), data.Type := 1, data.Open(), data.Write(Upd.req.ResponseBody), data.SaveToFile(file, 2), data.Close()
            if (FileHash(file) != f.hash)      ; damaged, or the page is just being changed: next time
                return UpdateEnd("The update did not arrive complete, it will be tried again")
        }
    } catch
        return UpdateEnd("Could not reach the update page")
    Upd.i += 1
    if (Upd.i <= Upd.files.Length())
        return UpdateGet(Upd.files[Upd.i].path "?" Upd.new)
    Upd.text := "Version " Upd.new " is ready, it is installed as soon as you press nothing", Settings.Push()
    SetTimer UpdateInstall, 500
}
; First line "version N", then "sha256 path" per file. Only the macro's own kinds of files are taken.
UpdateList(text) {
    Loop Parse, text, `n, `r
    {
        if RegExMatch(A_LoopField, "^version (\d{1,6})$", m)
            Upd.new := m1 + 0
        else if RegExMatch(A_LoopField, "^([0-9a-f]{64}) (super special anvers mo macro\.ahk|files/\w+\.(ahk|html))$", m)
            Upd.files.Push({hash: m1, path: m2})
        else if (A_LoopField != "")
            return false
    }
    return Upd.new && Upd.files.Length()
}
; Never in the middle of a fight or while the settings are open. All files or none.
UpdateInstall() {
    if (Settings.IsOpen() || Rec.on || Tip.m1 || Tip.q || MacroRunning() || Held.Count() || A_TimeIdlePhysical < 2000)
        return
    SetTimer UpdateInstall, Off
    dir := A_ScriptDir "\files\update\", bad := false
    FileCreateDir %dir%old\files
    IniWrite % Upd.new, %BASE%, Update, Tried
    for i, f in Upd.files
        if FileExist(A_ScriptDir "\" f.path) {
            FileCopy % A_ScriptDir "\" f.path, % dir "old\" f.path, 1
            bad := bad || ErrorLevel
        }
    if !bad
        for i, f in Upd.files {
            FileCopy % dir f.path, % A_ScriptDir "\" f.path, 1
            bad := bad || ErrorLevel
        }
    if bad {
        for i, f in Upd.files
            FileCopy % dir "old\" f.path, % A_ScriptDir "\" f.path, 1
        return UpdateEnd("The update could not be written, nothing was changed")
    }
    UpdateClean()
    Reload
}
FileHash(path) {
    file := FileOpen(path, "r"), size := file.Length, VarSetCapacity(data, size + 1, 0), file.Pos := 0, file.RawRead(data, size), file.Close()
    VarSetCapacity(hash, 32, 0), out := ""
    DllCall("bcrypt\BCryptOpenAlgorithmProvider", "ptr*", alg, "wstr", "SHA256", "ptr", 0, "uint", 0)
    DllCall("bcrypt\BCryptCreateHash", "ptr", alg, "ptr*", h, "ptr", 0, "uint", 0, "ptr", 0, "uint", 0, "uint", 0)
    DllCall("bcrypt\BCryptHashData", "ptr", h, "ptr", &data, "uint", size, "uint", 0), DllCall("bcrypt\BCryptFinishHash", "ptr", h, "ptr", &hash, "uint", 32, "uint", 0)
    DllCall("bcrypt\BCryptDestroyHash", "ptr", h), DllCall("bcrypt\BCryptCloseAlgorithmProvider", "ptr", alg, "uint", 0)
    Loop 32
        out .= Format("{:02x}", NumGet(hash, A_Index - 1, "uchar"))
    return out
}
