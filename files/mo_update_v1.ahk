#Requires AutoHotkey v1.1.33+
; Updates: looks at the start whether a newer version was published, checks every file and installs it.
; The lines below are filled in by publish.py. Without an address nothing is looked up.
global VERSION := 10
global UPDATE_URL := "https://raw.githubusercontent.com/AnversTheSlayer/anvers-super-special-mo-macro/main/"
global NEWS := {}
NEWS[1] := "First version"
NEWS[2] := "Block now comes before M1, Q and macros. New: combo finisher, macros that stop when you get hit, FM1 and FM2 on one key, share codes for macros and profiles, a Screen check page. Fixed: HP could read as 0 when the bar was hidden."
NEWS[3] := "Fixed: the bars, cooldowns and the PAUSED sign did not show for anyone with a saved macro or rule."
NEWS[4] := "New look for the menu and the bars. New: use a skill and go back to your style with one key, hunger and sweat warnings, stamina bar next to you, Discord alerts and anti-AFK while away, your own pictures and menu themes. Fixed: empty settings showed ERROR."
NEWS[5] := "Fixed: after switching from one game window to another, the skill timers could stay empty and skills on cooldown were not skipped."
NEWS[6] := "Fixed: with the settings window open, the display stayed on top of other programs after alt-tabbing. It now hides until the game or the settings are in front again."
NEWS[7] := "New: Auto train page. Starts the game's own Macro training for you, and swaps servers through the game's server list by region and player limit, then presses Play and trains again. Can swap when attacked or reconnect while away. Discord alerts can ping your user ID."
NEWS[8] := "New: Gym training page, based on Cream's Macro. Trains striking, bench, squat, durability, treadmill and running, eats by itself, runs from attackers, Discord reports, 15 second clips, player list film. New and little tested in the real game, so stay near at first."
NEWS[9] := "New: the switch for automatic updates is now at the top of the Features page. Fixed: switching it off now also stops an update that is already on its way. Check now still works when it is off."
NEWS[10] := "New look for the settings menu: a bigger window, tabs at the top instead of the sidebar, rounded cards in two columns and a calmer style. All settings are still there."
global Upd := {text: ""}

UpdateStart() {
    IniRead seen, %BASE%, Update, Seen, %VERSION%
    if (seen != VERSION) {
        IniWrite %seen%, %BASE%, Update, From
        text := "Updated to version " VERSION "."
        for i, n in NewsList()
            text .= "`n" NEWS[n]
        text := SubStr(text, 1, 250)
        TrayTip Super Special Anvers MO Macro, %text%, 10
    }
    IniWrite %VERSION%, %BASE%, Update, Seen
    if Opt.AutoUpdate
        UpdateCheck()
}
; The versions since the one before the last update, newest first.
NewsList() {
    IniRead from, %BASE%, Update, From, % VERSION - 1
    if from is not integer
        from := VERSION - 1
    list := []
    Loop % Max(0, Min(VERSION - from, 20))
        if NEWS.HasKey(n := VERSION - A_Index + 1)
            list.Push(n)
    return list
}
NewsJson() {
    t := ""
    for i, n in NewsList()
        t .= (i > 1 ? "," : "") "{""v"":" n ",""text"":" Quote(NEWS[n]) "}"
    return "[" t "]"
}
; asked = by the user, who then also gets a version again that was undone or did not install.
UpdateCheck(asked := false) {
    if (UPDATE_URL = "" || Upd.req || Upd.ready)
        return
    Upd := {text: "Looking for a new version", i: 0, files: [], new: 0, asked: asked}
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
    SetTimer UpdateInstall, Off
    UpdateClean()
    Upd := {text: text}, Settings.Push()
}
UpdateClean() {      ; asks first, because removing a missing folder is an error inside "try"
    if FileExist(A_ScriptDir "\files\update")
        FileRemoveDir %A_ScriptDir%\files\update, 1
}
; Switched off while an update that nobody asked for was on its way.
UpdateUnwanted() {
    return !Opt.AutoUpdate && !Upd.asked
}
UpdateTick() {
    if UpdateUnwanted()
        return UpdateEnd("")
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
            IniRead undone, %BASE%, Update, Undone, 0
            if (undone = Upd.new && !Upd.asked)
                return UpdateEnd("You went back from version " Upd.new ". Check now installs it again")
            if (tried = Upd.new && !Upd.asked)      ; installed before and still old: do not go round in circles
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
    Upd.text := "Version " Upd.new " is ready, it is installed as soon as you close this and press nothing", Upd.ready := true, Settings.Push()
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
    if UpdateUnwanted()
        return UpdateEnd("")
    if (Settings.IsOpen() || Cream.on || Rec.on || Tip.m1 || Tip.q || MacroRunning() || Held.Count() || A_TimeIdlePhysical < 2000)
        return
    SetTimer UpdateInstall, Off
    dir := A_ScriptDir "\files\update\", paths := []
    IniWrite % Upd.new, %BASE%, Update, Tried
    for i, f in Upd.files
        paths.Push(f.path)
    if !UpdateCopy(dir, paths)
        return UpdateEnd("The update could not be written, nothing was changed")
    ; What was replaced stays, so that the user can go back.
    FileRemoveDir %A_ScriptDir%\files\previous, 1
    FileMoveDir %dir%old, %A_ScriptDir%\files\previous
    IniWrite %VERSION%, %BASE%, Update, Previous
    IniDelete %BASE%, Update, Undone
    UpdateClean()
    Reload
}
; Copies files of the macro over the ones in use, all or none. The replaced ones end up in files\update\old.
UpdateCopy(from, paths) {
    old := A_ScriptDir "\files\update\old\", bad := false
    FileCreateDir %old%files
    for i, path in paths
        if FileExist(A_ScriptDir "\" path) {
            FileCopy % A_ScriptDir "\" path, % old path, 1
            bad := bad || ErrorLevel
        }
    if !bad
        for i, path in paths {
            FileCopy % from path, % A_ScriptDir "\" path, 1
            bad := bad || ErrorLevel
        }
    if bad
        for i, path in paths
            FileCopy % old path, % A_ScriptDir "\" path, 1
    return !bad
}
; The version that "Go back" brings, 0 when there is none.
UndoVersion() {
    IniRead n, %BASE%, Update, Previous, 0
    if n is not integer
        return 0
    return n < VERSION && FileExist(A_ScriptDir "\files\previous\files\mo_update_v1.ahk") ? n : 0
}
UpdateUndo() {
    if (!(n := UndoVersion()) || Rec.on)
        return
    SetTimer UpdateTick, Off
    SetTimer UpdateInstall, Off
    from := A_ScriptDir "\files\previous\", paths := []
    Loop Files, %from%*.ahk
        paths.Push(A_LoopFileName)
    Loop Files, %from%files\*.*
        paths.Push("files\" A_LoopFileName)
    UpdateClean()
    if !UpdateCopy(from, paths)
        return UpdateEnd("The older version could not be written, nothing was changed")
    IniWrite %VERSION%, %BASE%, Update, Undone
    IniWrite %n%, %BASE%, Update, Seen
    FileRemoveDir %A_ScriptDir%\files\previous, 1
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
