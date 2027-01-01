#Requires AutoHotkey v1.1.33+
; Gym training: the trainings of Cream's Macro. The engine in mo_cream_code_v1.ahk looks at the game and plays the machines by itself.
; This file starts and stops it, keeps its settings, sends its Discord messages and counts what was trained. It needs 64-bit AutoHotkey.

Def("CreamMode", "Training", 2, "int", 0, 6), Def("CreamGoal", "Training", 65, "int", 0, 100)
Def("CreamEat", "Training", 1, "bool"), Def("CreamLow", "Training", 30, "int", 5, 90), Def("CreamHigh", "Training", 80, "int", 10, 100)
Def("CreamLevel2", "Training", 0, "int", 0, 6), Def("CreamLevel3", "Training", 0, "int", 0, 6), Def("CreamLevel5", "Training", 0, "int", 0, 5), Def("CreamLevel6", "Training", 0, "int", 0, 5)
Def("CreamProtein", "Training", 0, "bool"), Def("CreamPace", "Training", 0, "int", 0, 2), Def("CreamLearn5", "Training", "0 0 0 0 0|0", "text"), Def("CreamLearn6", "Training", "0 0 0 0 0|0", "text")
Def("CreamRhythm", "Training", 1, "bool"), Def("CreamScalar", "Training", 0, "bool"), Def("CreamDelay", "Training", 1000, "int", 600, 1500), Def("CreamGap1", "Training", 350, "int", 50, 1500), Def("CreamGap2", "Training", 975, "int", 50, 1500)
Def("CreamHit1", "Training", 1050, "int", 50, 3000), Def("CreamHit2", "Training", 1050, "int", 50, 3000), Def("CreamHit3", "Training", 1050, "int", 50, 3000), Def("CreamHit4", "Training", 1050, "int", 50, 3000), Def("CreamHit5", "Training", 250, "int", 50, 3000)
Def("CreamSpot1", "Training", "", "text"), Def("CreamSpot4", "Training", "", "text")
Def("CreamEscape", "Training", 1, "bool"), Def("CreamRunHp", "Training", 80, "int", 10, 100), Def("CreamPower", "Training", 1500, "int", 100, 10000), Def("CreamCritical", "Training", 0, "int", 0, 2), Def("CreamStopHp", "Training", 10, "int", 1, 90)
Def("CreamInvite", "Training", 1, "bool"), Def("CreamRecord", "Training", 0, "bool"), Def("CreamPlayers", "Training", 0, "bool"), Def("CreamReplay", "Training", 0, "int", 0, 3), Def("CreamReplayMod", "Training", 0, "int", 0, 2)
; These belong to the Discord link, so they are for all profiles together like the link itself.
Def("CreamSayRun", "Guard", 0, "bool"), Def("CreamSayFood", "Guard", 0, "bool"), Def("CreamSayHit", "Guard", 0, "bool"), Def("CreamSayGone", "Guard", 0, "bool"), Def("CreamReport", "Guard", 0, "bool"), Def("CreamReportMin", "Guard", 30, "int", 1, 1440)

global CreamModes := ["Striking Power", "Striking Speed", "Bench Press", "Barbell Squat", "Solo Durability", "Treadmill Stamina", "Running Speed", "Escape test"]
; on = the keys of the macro are off and the training or the choice of a buy spot has the game. post = the Discord message that is kept up to date.
global Cream := {on: false, pick: 0, text: "", mode: 2, counts: false, queue: [], post: {id: ""}, was: ""}

; ---------- start and stop ----------

CreamKey() {
    if Cream.on
        CreamStop()
    else
        CreamStart(Opt.CreamMode)
}
; more = extra settings for the engine, for the previews and checks.
CreamStart(mode, more := "") {
    if !CreamTake(CreamModes[mode + 1])
        return
    try {
        engine := CreamEngine()
        if !Cream.on      ; stopped meanwhile
            return
        bad := engine.Start(mode, Cream.hwnd "", CreamOptions(mode) more)
    } catch e
        bad := "The training could not be prepared: " SubStr(e.Message, 1, 300)
    if (bad != "")
        return CreamEnd(bad)
    Cream.engine := engine, Cream.mode := mode, Cream.counts := mode < 7 && more = "", Cream.at := Cream.saved := Cream.told := NowMs(), Cream.stat := {rounds: 0, meals: 0}, Cream.post := {id: ""}, Cream.food := Cream.bad := "", Cream.asked := false
    SetTimer CreamTick, 150
}
; Takes over the game window: the keys of the macro go off, the window gets the size that the engine can read.
CreamTake(name) {
    bad := held := ""
    if Cream.on
        return false
    if (A_PtrSize = 4)
        bad := "This needs 64-bit AutoHotkey"
    else if !(hwnd := GameNow())
        bad := "The game is not open"
    else if (Swap.step != "")
        bad := "The macro is swapping servers"
    else if Rec.on
        bad := "Stop recording first"
    if (bad != "") {
        CreamSay(bad)
        return false
    }
    if Paused
        TogglePause()
    Settings.Close(), ReleaseHeld(), ResetRules(), Hud.Hide()
    Cream.on := true, Cream.hwnd := hwnd, Cream.was := "", Hp := St := Food := -1
    BindKeys(), CreamStrip(name ": getting ready")
    WinActivate ahk_id %hwnd%
    WinWaitActive ahk_id %hwnd%,, 2
    for i, key in [Acts.CreamStart.key, "LButton", "Ctrl", "Alt", "Shift"]
        if (key != "") {
            KeyWait %key%, T3
            held := held || ErrorLevel
        }
    if held
        bad := "Let go of all keys first"
    else if !WinActive("ahk_id " hwnd)
        bad := "The game did not come to the front"
    else if !CreamSize(hwnd)
        bad := "The game window could not be set to 800 x 599"
    if !Cream.on      ; stopped meanwhile
        return false
    if (bad != "") {
        CreamEnd(bad)
        return false
    }
    CreamStrip(name ": getting ready")
    return true
}
; click = the stop key, which also switches a running durability tool off.
CreamStop(click := true) {
    if !Cream.on
        return
    if Cream.engine
        Cream.engine.Stop("Stopped", ComObject(0xB, click ? -1 : 0))
    else
        CreamEnd("Stopped")
}
CreamEnd(text) {
    SetTimer CreamTick, Off
    CreamCount(), Cream.engine := "", Cream.on := false, Cream.pick := 0
    CreamUnsize(), BindKeys(), CreamStrip(text)
    SetTimer CreamHide, -8000
    CreamSay(text)
}
CreamSay(text) {
    Cream.text := text, Note(text), Settings.Push()
}
CreamQuit() {      ; the macro closes
    if Cream.engine
        Cream.engine.Stop("Macro closed", ComObject(0xB, 0)), Cream.engine.Wait(1500)
    if Cream.on
        CreamCount(), CreamUnsize()
}
; The only keys while a training runs. The engine's own key presses carry a mark that AutoHotkey ignores.
CreamBind() {
    if Cream.pick
        Bind("*LButton", Func("CreamPicked"))
    Bind("~*Escape", Func("CreamStop").Bind(false))
    for i, id in ["CreamStop", "CreamStart", "Pause"]
        if (Acts[id].key != "" && Acts[id].key != "Escape")
            try Bind("~*" Acts[id].key, Func("CreamStop").Bind(true))
    if (Acts.Settings.key != "")
        try Bind(Acts.Settings.key, Func("OpenSettings"))
    if (Opt.CreamRecord && Acts.CreamClip.key != "")
        try Bind("~*" Acts.CreamClip.key, Func("CreamSaveClip"))
}
CreamSaveClip() {
    if Cream.engine
        Cream.engine.SaveClip()
}
CreamOptions(mode) {
    learn := StrSplit(Opt[mode = 6 ? "CreamLearn6" : "CreamLearn5"], "|"), inv := Acts.CreamInv.key, clip := Acts.CreamClip.key, whens := ["", "attack", "log", "stop"], when := whens[Opt.CreamReplay + 1]
    level := Defs.HasKey("CreamLevel" mode) ? Opt["CreamLevel" mode] : 0, spot := Defs.HasKey("CreamSpot" mode) ? Opt["CreamSpot" mode] : ""
    return "goal=" Opt.CreamGoal "`neat=" Opt.CreamEat "`nlow=" Opt.CreamLow "`nhigh=" Opt.CreamHigh "`ninv=" GetKeyVK(inv = "" ? "sc029" : inv)
        . "`nlevel=" level "`nprotein=" Opt.CreamProtein "`npacing=" Opt.CreamPace "`nwaits=" learn[1] "`ndrains=" learn[2] "`nspot=" spot
        . "`nrhythm=" Opt.CreamRhythm "`nscalar=" Opt.CreamScalar "`ndelay=" Opt.CreamDelay "`ngaps=" Opt.CreamGap1 " " Opt.CreamGap2
        . "`ndelays=" Opt.CreamHit1 " " Opt.CreamHit2 " " Opt.CreamHit3 " " Opt.CreamHit4 " " Opt.CreamHit5
        . "`nescape=" Opt.CreamEscape "`nrunhp=" Opt.CreamRunHp "`npower=" Opt.CreamPower "`ncritical=" Opt.CreamCritical "`nstophp=" Opt.CreamStopHp "`ninvite=" Opt.CreamInvite "`nrecord=" Opt.CreamRecord "`nplayers=" Opt.CreamPlayers
        . "`nreplay=" when "`nreplaykey=" (clip = "" ? 0 : GetKeyVK(clip)) " " Opt.CreamReplayMod "`n"
}

CreamTick() {
    if !Cream.engine
        return
    now := NowMs(), Afk.at := now, lines := StrSplit(Cream.engine.Poll(), "`n"), head := StrSplit(lines.RemoveAt(1), "`t")
    if (head[4] >= 0)
        Cream.food := head[4]
    for i, line in lines
        if (line != "")
            part := StrSplit(line, "`t",, 2), CreamNews(part[1], part[2])
    if (head[1] != 1)
        return CreamEnd(head[2] (Cream.bad = "" ? "" : ". " Cream.bad))
    CreamStrip(CreamModes[Cream.mode + 1] ": " head[2] "`n" head[3] (Cream.food = "" ? "" : ", hunger " Cream.food "%") ". " NiceKey(Acts.CreamStop.key = "" ? "Escape" : Acts.CreamStop.key) " stops.")
    if (now - Cream.saved > 60000)
        CreamCount()
    if (Opt.CreamReport && GuardLink != "" && Cream.counts && !Cream.asked && now - Cream.told > Opt.CreamReportMin * 60000)
        Cream.told := now, Cream.asked := true, Cream.engine.AskFatigue()
}
; What the engine reports.
CreamNews(kind, text) {
    name := CreamModes[Cream.mode + 1]
    if (kind = "round")
        Cream.stat.rounds += text
    else if (kind = "meal")
        Cream.stat.meals += text, CreamTell("Food", "Ate food." (Cream.food = "" ? "" : " Hunger is at " Cream.food "%."))
    else if (kind = "learn")
        part := StrSplit(text, "|",, 2), SetOpt("CreamLearn" part[1], part[2])
    else if (kind = "timing")
        part := StrSplit(text, " "), SetOpt("CreamDelay", part[1]), SetOpt("CreamGap1", part[2]), SetOpt("CreamGap2", part[3])
    else if (kind = "start" && Cream.counts)
        CreamTell("Run", name " started.")
    else if (kind = "stop" && Cream.counts) {
        food := Opt.CreamSayFood && !Opt.CreamSayRun && (InStr(text, "food") || InStr(text, "inventory"))
        CreamTell(food ? "Food" : "Run", name " stopped: " text ".")
    } else if (kind = "attack")
        CreamTell("Hit", "Someone attacks you, HP " text "%.", true)
    else if (kind = "log")
        CreamTell("Hit", text ".", true)
    else if (kind = "clip" || kind = "players") {
        part := StrSplit(text, " ",, 2), Note(kind = "clip" && part[1] ? "Clip saved in Videos \ MO Macro" : (kind = "players" && part[1] ? "Player list saved: " : "") part[2])
        if !part[1]
            Cream.bad := part[2]
    } else if (kind = "gone")
        CreamTell("Gone", "Roblox was closed.", true)
    else if (kind = "lost")
        CreamTell("Gone", "Roblox disconnected.", true)
    else if (kind = "fatigue" && Cream.asked)
        Cream.asked := false, CreamQueue({text: name ", fatigue " (text = "?" ? "not readable" : text) ", " CreamTime((NowMs() - Cream.at) / 1000) " so far, " Cream.food "% hunger. Updated at " A_Hour ":" A_Min ".", edit: Cream.post})
    else if (kind = "error") {
        FileDelete %A_ScriptDir%\files\training_error.txt
        FileAppend %text%, %A_ScriptDir%\files\training_error.txt, UTF-8
    }
}

; ---------- Discord ----------

CreamTell(group, text, ping := false) {
    if (Opt["CreamSay" group] && GuardLink != "")
        CreamQueue({text: text, ping: ping && Opt.GuardPing})
}
; One message at a time. The picture is taken now, because later the game may look different.
CreamQueue(msg) {
    if (Cream.queue.Length() >= 5)
        return
    hwnd := Cream.hwnd, msg.pic := WinExist("ahk_id " hwnd) ? GameShot(hwnd) : "", Cream.queue.Push(msg)
    SetTimer CreamPost, 300
}
CreamPost() {
    if Guard.req
        return
    if (GuardLink = "")
        Cream.queue := []
    if (msg := Cream.queue.RemoveAt(1))
        LinkSend(msg.text, msg.pic, msg.ping, msg.edit)
    if !Cream.queue.Length()
        SetTimer CreamPost, Off
}

; ---------- game window ----------

; The engine knows the game at 800 x 599 only. What the window was before comes back afterwards.
CreamSize(hwnd) {
    dpi := DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr"), was := {full: false}
    WinGet style, Style, ahk_id %hwnd%
    if !(style & 0xC00000) {      ; no title bar: full screen
        was.full := true
        Emit("{F11}")
        Sleep 900
    }
    VarSetCapacity(place, 44, 0), NumPut(44, place, 0, "uint"), DllCall("GetWindowPlacement", "ptr", hwnd, "ptr", &place)
    was.place := ""
    Loop 11
        was.place .= NumGet(place, (A_Index - 1) * 4, "int") " "
    Cream.was := was, ok := false
    if DllCall("IsZoomed", "ptr", hwnd)
        DllCall("ShowWindow", "ptr", hwnd, "int", 9), DllCall("Sleep", "uint", 300)
    Loop 4 {
        VarSetCapacity(out, 16, 0), VarSetCapacity(in, 16, 0), DllCall("GetWindowRect", "ptr", hwnd, "ptr", &out), DllCall("GetClientRect", "ptr", hwnd, "ptr", &in)
        x := NumGet(out, 0, "int"), y := NumGet(out, 4, "int"), w := NumGet(out, 8, "int") - x, h := NumGet(out, 12, "int") - y, cw := NumGet(in, 8, "int"), ch := NumGet(in, 12, "int")
        if (ok := cw = 800 && ch = 599 && A_Index > 1)
            break
        w += 800 - cw, h += 599 - ch, VarSetCapacity(mon, 40, 0), NumPut(40, mon, 0, "uint")
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr"), "ptr", &mon)
        x := Max(NumGet(mon, 20, "int") - 7, Min(x, NumGet(mon, 28, "int") - w + 7)), y := Max(NumGet(mon, 24, "int"), Min(y, NumGet(mon, 32, "int") - h + 7))
        DllCall("SetWindowPos", "ptr", hwnd, "ptr", 0, "int", x, "int", y, "int", w, "int", h, "uint", 0x14)
        Sleep 350
    }
    DllCall("SetThreadDpiAwarenessContext", "ptr", dpi, "ptr")
    return ok
}
CreamUnsize() {
    was := Cream.was, hwnd := Cream.hwnd, Cream.was := ""
    if (!was || !WinExist("ahk_id " hwnd))
        return
    dpi := DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr"), VarSetCapacity(place, 44, 0), front := WinActive("ahk_id " hwnd)
    for i, n in StrSplit(Trim(was.place), " ")
        NumPut(n, place, (i - 1) * 4, "int")
    if DllCall("IsIconic", "ptr", hwnd)
        NumPut(NumGet(place, 8, "int") = 3 ? 2 : 0, place, 4, "int"), NumPut(7, place, 8, "int")
    else if (!front || NumGet(place, 8, "int") != 3)      ; maximizing would bring it to the front
        NumPut(4, place, 8, "int")
    DllCall("SetWindowPlacement", "ptr", hwnd, "ptr", &place), DllCall("SetThreadDpiAwarenessContext", "ptr", dpi, "ptr")
    if (was.full && front)
        Emit("{F11}")
}
; Two lines of text next to the game, never over it: the engine reads the screen.
CreamStrip(text) {
    static made := false, shown := "", at := ""
    global CreamLine
    hwnd := Cream.hwnd
    if !made {
        Gui MoCream:New, -Caption +AlwaysOnTop +ToolWindow +E0x08000020 -DPIScale
        Gui MoCream:Color, 121418
        Gui MoCream:Margin, 10, 6
        Gui MoCream:Font, s10 cFFF9ED, Segoe UI
        Gui MoCream:Add, Text, w760 h38 vCreamLine
        made := true
    }
    SetTimer CreamHide, Off
    if (text != shown)
        GuiControl MoCream:, CreamLine, % StrReplace(shown := text, "&", "&&")
    WinGetPos x, y, w, h, ahk_id %hwnd%
    if (x = "")
        return CreamHide()
    y := y + h + 50 <= A_ScreenHeight ? y + h : y >= 50 ? y - 50 : -1
    if (y < 0)      ; no room above or below
        return CreamHide()
    Gui MoCream:Show, NA x%x% y%y% w780 h50
}
CreamHide() {
    Gui MoCream:Hide
}

; ---------- buy spot ----------

CreamPick(mode) {
    Cream.pick := mode
    if !CreamTake("Buy spot")
        Cream.pick := 0
    else
        CreamStrip("Click the place in the game that buys the training. Escape cancels.`nStand still afterwards: the spot only fits this position and camera.")
}
CreamPicked() {
    hwnd := Cream.hwnd, mode := Cream.pick, VarSetCapacity(pt, 8, 0), dpi := DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    DllCall("GetCursorPos", "ptr", &pt), DllCall("ScreenToClient", "ptr", hwnd, "ptr", &pt), DllCall("SetThreadDpiAwarenessContext", "ptr", dpi, "ptr")
    x := NumGet(pt, 0, "int"), y := NumGet(pt, 4, "int")
    if (!mode || x < 0 || y < 0 || x > 799 || y > 598)
        return
    SetOpt("CreamSpot" mode, x " " y), CreamEnd("Buy spot saved")
    OpenSettings()
}

; ---------- what was trained ----------

; Adds the time since the last call to the day and to the training. One line is "seconds rounds meals".
CreamCount() {
    if (!Cream.engine || !Cream.counts)
        return
    now := NowMs(), add := [Round((now - Cream.saved) / 1000), Cream.stat.rounds, Cream.stat.meals], Cream.saved := now, Cream.stat := {rounds: 0, meals: 0}
    for i, id in ["d" A_YYYY A_MM A_DD, "m" Cream.mode] {
        sum := CreamStat(id)
        IniWrite % sum[1] + add[1] " " sum[2] + add[2] " " sum[3] + add[3], %BASE%, Trained, %id%
    }
}
CreamStat(id) {
    IniRead line, %BASE%, Trained, %id%, %A_Space%
    return RegExMatch(line, "^(\d+) (\d+) (\d+)$", m) ? [m1, m2, m3] : [0, 0, 0]
}
CreamTime(seconds) {
    return seconds < 3600 ? Floor(seconds / 60) " min" : Floor(seconds / 3600) " h " Mod(Floor(seconds / 60), 60) " min"
}
CreamJson() {
    list := names := "", week := all := 0
    Loop 7 {
        i := A_Index - 1, sum := CreamStat("m" i), all += sum[1]
        names .= (i ? "," : "") Quote(CreamModes[A_Index])
        if sum[1]
            list .= (list = "" ? "" : ",") "{""name"":" Quote(CreamModes[A_Index]) ",""text"":" Quote(CreamTime(sum[1]) ", " sum[2] " rounds, " sum[3] " meals") "}"
        day := A_Now
        EnvAdd day, % -i, Days
        week += CreamStat("d" SubStr(day, 1, 8))[1]
    }
    today := CreamStat("d" A_YYYY A_MM A_DD)[1]
    return "{""text"":" Quote(Cream.text) ",""modes"":[" names "],""done"":[" list "],""today"":" Quote(CreamTime(today)) ",""week"":" Quote(CreamTime(week)) ",""all"":" Quote(CreamTime(all)) "}"
}

; ---------- changes from the settings page ----------

EditCream(what, id) {
    mode := Opt.CreamMode
    if (what = "creamStart")
        CreamStart(mode)
    else if (what = "creamPick" && (mode = 1 || mode = 4))
        CreamPick(mode)
    else if (what = "creamPreview")
        CreamStart(mode, "preview=1`n")
    else if (what = "creamCheck")
        CreamStart(0, "kind=1`n")
    else if (what = "creamSeven")
        CreamStart(0, "kind=2`n")
    else if (what = "creamRun")
        CreamStart(7)
    else if (what = "creamFood")
        CreamStart(mode, "food=1`n")
    else if (what = "creamList")
        CreamStart(7, "list=1`n")
    else if (what = "creamFilms") {
        EnvGet home, USERPROFILE
        RegRead dir, HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders, My Video
        dir := (dir = "" ? home "\Videos" : StrReplace(dir, "%USERPROFILE%", home)) "\MO Macro"
        FileCreateDir %dir%
        Run explorer.exe "%dir%"
    }
    else if (what = "creamForget")
        SetOpt("CreamLearn" mode, "0 0 0 0 0|0"), Settings.Push()
    else if (what = "creamDefaults") {
        for i, name in ["CreamDelay", "CreamGap1", "CreamGap2", "CreamHit1", "CreamHit2", "CreamHit3", "CreamHit4", "CreamHit5"]
            SetOpt(name, Defs[name].val)
        Settings.Push()
    } else if (what = "creamZero") {
        IniDelete %BASE%, Trained
        Settings.Push()
    }
}

; ---------- the engine ----------

; Compiled once after the macro has started, which takes a second or two. Nothing is written into the folder of the macro.
CreamEngine() {
    static engine := ""
    if engine
        return engine
    FileRead code, *P65001 %A_ScriptDir%\files\mo_cream_code_v1.ahk
    from := InStr(code, "/*C#"), to := InStr(code, "*/",, 0)
    if (!from || to < from)
        throw Exception("mo_cream_code_v1.ahk is missing or damaged")
    code := SubStr(code, from + 4, to - from - 4)
    compiler := NetLoad("System").CreateInstance("Microsoft.CSharp.CSharpCodeProvider"), setup := NetLoad("System").CreateInstance("System.CodeDom.Compiler.CompilerParameters")
    setup.GenerateInMemory := ComObject(0xB, -1), setup.CompilerOptions := "/optimize"
    setup.ReferencedAssemblies.Add("System.dll"), setup.ReferencedAssemblies.Add("System.Core.dll"), setup.ReferencedAssemblies.Add("System.Drawing.dll")
    result := compiler.CreateCompiler().CompileAssemblyFromSource(setup, code)
    if result.Errors.HasErrors {
        Loop % result.Errors.Count
            if !(one := result.Errors.Item[A_Index - 1]).IsWarning
                throw Exception("line " one.Line ": " one.ErrorText)
    }
    return engine := result.CompiledAssembly.CreateInstance("Cream.Engine")
}
; .NET 4 is part of Windows 10 and 11. This runs it inside AutoHotkey and gives one of its libraries.
NetLoad(name) {
    static domain := "", libs := {}
    if !domain {
        VarSetCapacity(cls, 16, 0), VarSetCapacity(iid, 16, 0), host := raw := 0
        DllCall("ole32\CLSIDFromString", "wstr", "{CB2F6723-AB3A-11D2-9C40-00C04FA30A3E}", "ptr", &cls), DllCall("ole32\CLSIDFromString", "wstr", "{CB2F6722-AB3A-11D2-9C40-00C04FA30A3E}", "ptr", &iid)
        DllCall("LoadLibrary", "str", "mscoree")
        DllCall("mscoree\CorBindToRuntimeEx", "wstr", "v4.0.30319", "ptr", 0, "uint", 0, "ptr", &cls, "ptr", &iid, "ptr*", host)
        if !host
            throw Exception(".NET Framework 4 is missing in this Windows")
        DllCall(Slot(host, 10), "ptr", host), DllCall(Slot(host, 13), "ptr", host, "ptr*", raw)
        domain := ComObject(raw), ObjRelease(raw)
    }
    if !libs[name] {
        args := ComObjArray(0xC, 1), args[0] := name, null := ComObject(13, 0)
        libs[name] := domain.GetType().Assembly.GetType().InvokeMember_3("LoadWithPartialName", 0x158, null, null, args)
    }
    return libs[name]
}
