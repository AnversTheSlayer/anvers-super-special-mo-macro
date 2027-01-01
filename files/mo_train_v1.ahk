#Requires AutoHotkey v1.1.33+
; Auto train: joins another server and starts the training of the game's own Macro menu by itself.
; It looks at pictures of the game window and clicks what it finds. The picture search at the end needs 64-bit AutoHotkey.

Def("TrainOn", "Guard", 0, "bool"), Def("TrainKind", "Guard", 3, "int", 1, 7), Def("LoadWait", "Guard", 20, "int", 0, 600)
Def("SwapHit", "Guard", 0, "bool"), Def("SwapKick", "Guard", 0, "bool"), Def("SwapWait", "Guard", 15, "int", 3, 3600)
Def("SwapRegion", "Guard", 1, "int", 1, 6), Def("SwapPlace", "Guard", "", "text"), Def("SwapMax", "Guard", 29, "int", 1, 100)
global Regions := ["Any region", "Europe", "North America", "South America", "Asia", "Oceania"]
; The page shows the names in this order. shape = its row in the menu.
global Trainings := [{name: "Strike Speed", shape: "strike_speed"}, {name: "Solo Durability", shape: "solo_durability"}, {name: "Striking Power", shape: "striking_power"}
    , {name: "Stamina", shape: "stamina"}, {name: "Lower Body Muscle", shape: "lower_body"}, {name: "Upper Body Muscle", shape: "upper_body"}, {name: "Push up - Fast", shape: "push_up_fast"}]
; step: "" = nothing to do, "list" = choosing a server, "go" = it was clicked, "back" = disconnected, "play" = the new server loads, "train" = in the menu
global Swap := {step: "", text: "", asked: -1000000000.0, busy: false, last: "", looked: -1000000000.0}

; ---------- another server ----------

; Leaving in a fight costs you, so the key has to be pressed twice. Once stops a swap that is running.
SwapKey() {
    if (Swap.step != "")
        return SwapEnd("Stopped")
    if (NowMs() - Swap.asked > 3000) {
        Swap.asked := NowMs(), Note("press again to swap servers")
        return
    }
    SwapStart()
}
; Joins another server with the game's own server list. The game stays open the whole time. False when it cannot.
SwapStart(hwnd := 0) {
    if !SwapBegin("list", hwnd, 0)
        return false
    Settings.Close(), hwnd := Swap.hwnd
    WinActivate ahk_id %hwnd%
    SwapSay("Looking for another server")
    return true
}
; After a disconnect the game is still open and shows Roblox's own Reconnect button.
SwapBack(hwnd) {
    if SwapBegin("back", hwnd, Opt.SwapWait)
        SwapSay("Disconnected, joining again")
}
SwapBegin(step, hwnd, wait) {
    if (Swap.step != "")
        return false
    if (A_PtrSize = 4)
        bad := "This needs 64-bit AutoHotkey"
    else if Cream.on
        bad := "The gym training runs"
    else if !(hwnd := hwnd ? hwnd : GameNow())
        bad := "The game is not open"
    else if !Reader()
        bad := "Windows cannot read text here: add a language with text recognition in the Windows settings"
    if (bad != "") {
        SwapSay(bad)
        return false
    }
    ReleaseHeld()
    Swap.step := step, Swap.hwnd := hwnd, Swap.at := NowMs() + wait * 1000, Swap.tries := 0, Swap.tried := {}
    SetTimer SwapTick, 500
    return true
}
; With several game windows: the one you are in, else the one on top.
GameNow() {
    return (hwnd := WinActive(GAME)) ? hwnd : WinExist(GAME)
}
SwapWin() {
    hwnd := Swap.hwnd
    return WinExist("ahk_id " hwnd)
}
SwapSay(text) {
    Swap.text := text, Note(text), Settings.Push()
}
SwapEnd(text, tell := false) {
    SetTimer SwapTick, Off
    Swap.step := "", SwapSay(text)
    if (tell && Opt.GuardOn && GuardLink != "" && !Guard.req)
        LinkSend(text ".", (hwnd := SwapWin()) ? GameShot(hwnd) : "")
}
SwapTick() {
    now := NowMs()
    if Paused
        return SwapEnd("Stopped")
    if (Swap.step = "" || now < Swap.at || Swap.busy)
        return
    if !(hwnd := SwapWin())
        return SwapEnd("The game was closed", true)
    if !WinActive("ahk_id " hwnd) {
        if (A_TimeIdlePhysical > 2000)      ; not while you type somewhere else
            WinActivate ahk_id %hwnd%
        return
    }
    Swap.busy := true
    try
        SwapStep(hwnd, now)
    finally
        Swap.busy := false
}
SwapStep(hwnd, now) {
    if (Swap.step = "list") {
        bad := ServerPick()
        if (Swap.step = "")      ; stopped meanwhile
            return
        if (bad != "")
            return SwapEnd(bad, true)
        Swap.step := "go", Swap.at := Swap.went := NowMs(), Swap.gone := 0, SwapSay("Joining " Swap.last)
    } else if (Swap.step = "go")
        SwapGo(hwnd, now)
    else if (Swap.step = "back")
        SwapReconnect(hwnd, now)
    else if (Swap.step = "play")
        SwapEnter(hwnd, now)
}
; A server was clicked. It let you in when the list and the bars are both gone.
SwapGo(hwnd, now) {
    if !(pic := GameShot(hwnd))
        return
    if SeeKicked(pic)
        return SwapRetry(now)
    Swap.gone := IsInGame(pic) || ListSeen(ReadText(pic)) ? 0 : Swap.gone + 1
    if (Swap.gone >= 2)
        return SwapPlay(now)
    if (now - Swap.went < 40000)
        return
    Swap.tries += 1      ; it filled up meanwhile, or it is the server you are in
    if (Swap.tries >= 5)
        return SwapEnd("Clicked 5 servers, but none let you in", true)
    Swap.step := "list"
}
SwapPlay(now) {
    Swap.step := "play", Swap.at := Swap.went := now, Swap.played := Swap.trained := 0
}
SwapRetry(now) {
    Swap.tries += 1
    if (Swap.tries > 3)
        return SwapEnd("Roblox could not join again", true)
    Swap.step := "back", Swap.at := now + 3000
}
SwapReconnect(hwnd, now) {
    if !(pic := GameShot(hwnd))
        return
    if !SeeKicked(pic)      ; you pressed it yourself
        return SwapPlay(now)
    if !ClickText(pic, "i)^\W*(reconnect|reconectar)", pic.w // 2 - 320, pic.h // 2 - 100, pic.w // 2 + 320, pic.h // 2 + 320)
        return SwapEnd("Disconnected, and Roblox shows no Reconnect button", true)
    SwapPlay(NowMs()), Swap.at := NowMs() + 5000
}
; Press Play, wait until the game is loaded, then the training.
SwapEnter(hwnd, now) {
    if !(pic := GameShot(hwnd))
        return
    if SeeGame(pic, "play_button") {
        if ClickShape("play_button", 0)
            Swap.played := NowMs(), SwapSay("Loading")
        return
    }
    if SeeKicked(pic)
        return SwapRetry(now)
    if (now - (Swap.played ? Swap.played : Swap.went) > 180000)
        return SwapEnd("Joined, but the game did not finish loading", true)
    if ((Swap.played && now - Swap.played < Opt.LoadWait * 1000) || !IsInGame(pic))
        return
    if !Opt.TrainOn
        return SwapEnd("Joined another server", true)
    Swap.step := "train", bad := TrainStart()
    if (Swap.step = "")      ; stopped meanwhile
        return
    Swap.step := "play", Swap.trained += 1
    if (bad = "" || Swap.trained >= 5)
        SwapEnd(bad = "" ? "Joined another server and started " Trainings[Opt.TrainKind].name : bad, true)
}
; The Macro button or the bars are there. A small window may show the button only after scrolling.
IsInGame(pic) {
    if SeeGame(pic, "macro_icon")
        return true
    corner := new Shot(Min(pic.w // 2, 1400), Round(pic.h * 0.35)), corner.Copy(pic.dc, 0, 0)
    return FindBars(corner) != ""
}
; Every 2 seconds while you are away: did Roblox disconnect you?
SwapWatch(hwnd, now) {
    if (!Opt.SwapKick || Swap.step != "" || !hwnd || A_PtrSize = 4 || now - Swap.looked < 5000)
        return
    Swap.looked := now
    if ((pic := GameShot(hwnd)) && SeeKicked(pic))
        GuardSend("kick", "You were disconnected.", hwnd, now), SwapBack(hwnd)
}

; ---------- the game's server list ----------

; Opens the list and clicks a server that fits. Returns what went wrong, "" when one was clicked.
ServerPick() {
    if !ServersOpen()
        return "The game's server list did not open"
    seen := 0
    Loop 3 {      ; most servers are full, but places get free all the time
        TurnList("WheelUp", 60), ListRefresh(), old := [], times := 2
        Loop 100 {
            if !(pic := SwapShot())
                return "Stopped: another window came in front"
            lines := ReadText(pic), servers := ServersIn(lines), seen += servers.Length()
            if !ListSeen(lines)
                return "The game's server list was closed"
            if (one := BestServer(servers)) {
                Swap.tried[one.name] := true, Swap.last := one.region
                return ClickAt(one.x, one.y) ? "" : "Stopped: another window came in front"
            }
            moved := ListMoved(old, servers)
            if (moved = "no")
                break
            if (moved = "far" && times = 2) {      ; a turn goes past servers that were never on the screen
                times := 1, TurnList("WheelUp", 1)
                continue
            }
            old := servers, TurnList("WheelDown", times)
        }
    }
    return seen ? "No server in the list fits: " RegionName() ", up to " Opt.SwapMax " players" : "The server list is empty or cannot be read"
}
; "no" = the same servers at the same place, so this is the end. "far" = none of the servers before is still there.
ListMoved(old, new) {
    same := shared := 0
    for i, one in new
        for j, was in old
            if (Differ(one.name, was.name) <= 2)
                shared += 1, same += Abs(one.y - was.y) <= 2
    return old.Length() && same = new.Length() ? "no" : old.Length() && !shared ? "far" : "yes"
}
; The list only shows what it loaded last. The round arrow next to its upper right corner loads it again.
ListRefresh() {
    if (!(pic := SwapShot()) || !(one := ServersIn(ReadText(pic))[1]))
        return
    x := one.left + Round(one.step * 6.23), y := one.top - Round(one.step * 0.38), size := Round(one.step * 0.3)
    if !IsArrow(pic, x, y, size)
        return
    ClickAt(x, y)
    Sleep 1500
    WaitList(6)
}
; Thin white lines on the picture behind: some of the points are white, but not most of them.
IsArrow(pic, x, y, size) {
    white := 0
    Loop % size * 2 + 1 {
        py := y - size + A_Index - 1
        Loop % size * 2 + 1
            Pixel(pic, x - size + A_Index - 1, py, r, g, b), white += Min(r, g, b) > 200
    }
    share := white / (size * 2 + 1) ** 2
    return share > 0.03 && share < 0.5
}
ServersOpen() {
    if ((pic := SwapShot()) && ListSeen(ReadText(pic)))
        return true
    TurnWheel(0.016, 0.5, "WheelUp", 15)
    Loop 14 {
        if !(pic := SwapShot())
            return false
        for i, zoom in [3, 4, 2]
            for j, line in ReadText(pic, 0, pic.h // 4, Max(110, pic.w * 7 // 100), pic.h * 3 // 4, zoom)
                if SaysServer(line.text)
                    return ClickAt(line.x + line.w // 2, line.y + line.h // 2) && WaitList(8)
        TurnWheel(0.016, 0.5, "WheelDown", 1)
    }
    SwapSay("Please open the server list, the macro does the rest")
    return WaitList(30)
}
; The labels on the left are small and lie on icons, so up to 2 letters may be read wrong.
SaysServer(text) {
    text := RegExReplace(Format("{:L}", text), "[\s""'*.,_\[\]-]")
    for i, word in ["servers", "server", "serverlist"]
        if (StrLen(text) > 4 && Differ(text, word) <= 2)
            return true
    return false
}
; How many letters have to be changed, added or removed to get from one word to the other.
Differ(a, b) {
    row := []
    Loop % StrLen(b) + 1
        row[A_Index] := A_Index - 1
    Loop parse, a
    {
        i := A_Index, was := row[1], row[1] := i, c := A_LoopField
        Loop parse, b
            up := row[A_Index + 1], row[A_Index + 1] := Min(up + 1, row[A_Index] + 1, was + (c != A_LoopField)), was := up
    }
    return row[StrLen(b) + 1]
}
WaitList(seconds) {
    until := NowMs() + seconds * 1000
    while (Swap.step != "" && NowMs() < until) {
        Sleep 400
        if ((pic := SwapShot()) && ListSeen(ReadText(pic)))
            return true
    }
    return false
}
SwapShot() {
    return (hwnd := SwapHwnd()) ? GameShot(hwnd) : ""
}
; Is the list open? The title lies on the game picture and often cannot be read, the servers always can.
ListSeen(lines) {
    if (one := ServersIn(lines)[1]) {
        Swap.listX := one.left + Round(one.step * 2.68), Swap.listY := one.y
        return true
    }
    for i, line in lines
        if RegExMatch(line.text, "i)^\W*server\s*l[il1]st\W*$") {
            Swap.listX := line.x + line.w // 2, Swap.listY := line.y + line.h * 6
            return true
        }
    return false
}
; Every server that is completely visible. A line "Region:" and the next "Players:" below it belong together, the name is above.
ServersIn(lines) {
    list := [], name := region := ""
    for i, line in lines {
        if RegExMatch(line.text, "i)^\W*reg.{1,2}on\s*[:;.]\s*(.+)$", m)
            region := {text: Trim(m1), x: line.x, y: line.y, h: line.h, name: name}
        else if RegExMatch(line.text, "i)^\W*p.{1,2}ayers\s*[:;.]\s*([\doilsb|]+)\s*/\s*([\doilsb|]+)", m) {
            if (region && line.y - region.y < region.h * 9)
                list.Push({name: region.name, region: region.text, players: ReadNum(m1), max: ReadNum(m2), x: region.x + region.h * 4, y: (region.y + line.y + line.h) // 2, left: region.x, top: region.y, step: line.y - region.y})
            region := ""
        } else if (!region && StrLen(line.text) > 5)
            name := line.text
    }
    return list
}
; Letters that the text reader mixes up with digits.
ReadNum(text) {
    for from, to in {"o": 0, "i": 1, "l": 1, "|": 1, "s": 5, "b": 8}
        text := StrReplace(text, from, to)
    return text + 0
}
BestServer(servers) {
    best := ""
    for i, one in servers
        if (!Swap.tried.HasKey(one.name) && one.players < one.max && one.players <= Opt.SwapMax && RegionFits(one.region) && (!best || one.players < best.players))
            best := one
    return best
}
; The game names the country and the city. What you typed yourself goes first.
RegionFits(text) {
    static lands := ["", "germany|france|kingdom|england|netherlands|poland|spain|italy|sweden|finland|norway|ireland|belgium|austria|switzerland|czech|romania|portugal"
        , "united states|usa|canada|mexico", "brazil|argentina|chile|colombia|peru", "japan|singapore|india|hong kong|korea|taiwan|indonesia|malaysia|thailand|philippines|emirates|turkey|israel", "australia|new zealand"]
    if (Trim(Opt.SwapPlace) != "")
        return InStr(text, Trim(Opt.SwapPlace)) > 0
    return Opt.SwapRegion = 1 || RegExMatch(text, "i)" lands[Opt.SwapRegion]) > 0
}
RegionName() {
    return Trim(Opt.SwapPlace) != "" ? Trim(Opt.SwapPlace) : Regions[Opt.SwapRegion]
}
TurnList(wheel, times) {
    if (!(hwnd := SwapHwnd()) || !ClientPos(hwnd, x, y, w, h))
        return
    MouseMove x + Swap.listX, y + Swap.listY, 2
    MouseMove 2, 0, 2, R
    Loop % times {
        if !SwapHwnd()
            return
        Emit("{" wheel "}")
        Sleep 15
    }
    Sleep 350
}
; Clicks the first text in this part of the picture that matches.
ClickText(pic, match, x0, y0, x1, y1, zoom := 2) {
    for i, line in ReadText(pic, x0, y0, x1, y1, zoom)
        if RegExMatch(line.text, match)
            return ClickAt(line.x + line.w // 2, line.y + line.h // 2)
    return false
}
ClickAt(x, y) {
    if (!(hwnd := SwapHwnd()) || !ClientPos(hwnd, left, top, w, h))
        return false
    return ClickSpot(left + x, top + y)
}

; ---------- reading text with Windows ----------

; The text in a part of a picture as lines {text, x, y, w, h}, from top to bottom.
ReadText(pic, x0 := 0, y0 := 0, x1 := "", y1 := "", zoom := 0) {
    lines := [], x0 := Max(0, x0), y0 := Max(0, y0), w := (x1 = "" ? pic.w : Min(pic.w, x1)) - x0, h := (y1 = "" ? pic.h : Min(pic.h, y1)) - y0
    if (w < 1 || h < 1 || !(engine := Reader()))
        return lines
    zoom := zoom ? zoom : pic.h < 1000 ? 2 : 1, big := new Shot(w * zoom, h * zoom), big.Shrink(pic, x0, y0, w, h, 0, w * zoom), size := big.w * big.h * 4
    buf := bytes := bmp := op := info := res := rows := 0
    ; IBufferFactory.Create, IBuffer.Length, IBufferByteAccess.Buffer
    DllCall(Slot(Factory("Windows.Storage.Streams.Buffer", "{71AF914D-C10F-484B-BC50-14BC623B3A27}"), 6), "ptr", Factory("Windows.Storage.Streams.Buffer", "{71AF914D-C10F-484B-BC50-14BC623B3A27}"), "uint", size, "ptr*", buf)
    if buf {
        DllCall(Slot(buf, 8), "ptr", buf, "uint", size), bytes := ComObjQuery(buf, "{905A0FEF-BC53-11DF-8C49-001E4FC686DA}"), DllCall(Slot(bytes, 3), "ptr", bytes, "ptr*", to)
        DllCall("RtlMoveMemory", "ptr", to, "ptr", big.ptr, "uptr", size), ObjRelease(bytes)
        ; ISoftwareBitmapStatics.CreateCopyWithAlphaFromBuffer: 87 = BGRA, 2 = ignore alpha
        maker := Factory("Windows.Graphics.Imaging.SoftwareBitmap", "{DF0385DB-672F-4A9D-806E-C2442F343E86}")
        DllCall(Slot(maker, 10), "ptr", maker, "ptr", buf, "int", 87, "int", big.w, "int", big.h, "int", 2, "ptr*", bmp), ObjRelease(buf)
    }
    if bmp
        DllCall(Slot(engine, 6), "ptr", engine, "ptr", bmp, "ptr*", op)
    if op {
        info := ComObjQuery(op, "{00000036-0000-0000-C000-000000000046}"), until := A_TickCount + 5000
        Loop {
            DllCall(Slot(info, 7), "ptr", info, "int*", state)
            if (state || A_TickCount > until)
                break
            Sleep 10
        }
        if (state = 1)
            DllCall(Slot(op, 8), "ptr", op, "ptr*", res)
        ObjRelease(info), ObjRelease(op)
    }
    if res {
        DllCall(Slot(res, 6), "ptr", res, "ptr*", rows), DllCall(Slot(rows, 7), "ptr", rows, "uint*", n)
        Loop % n {
            DllCall(Slot(rows, 6), "ptr", rows, "uint", A_Index - 1, "ptr*", row), DllCall(Slot(row, 7), "ptr", row, "ptr*", str), text := TakeText(str)
            DllCall(Slot(row, 6), "ptr", row, "ptr*", words), DllCall(Slot(words, 7), "ptr", words, "uint*", m), left := top := 1000000, right := bottom := 0
            Loop % m {
                VarSetCapacity(rc, 16, 0), DllCall(Slot(words, 6), "ptr", words, "uint", A_Index - 1, "ptr*", word), DllCall(Slot(word, 6), "ptr", word, "ptr", &rc), ObjRelease(word)
                x := NumGet(rc, 0, "float"), y := NumGet(rc, 4, "float"), left := Min(left, x), top := Min(top, y), right := Max(right, x + NumGet(rc, 8, "float")), bottom := Max(bottom, y + NumGet(rc, 12, "float"))
            }
            ObjRelease(words), ObjRelease(row), at := lines.Length() + 1, y := y0 + Round(top / zoom)
            while (at > 1 && lines[at - 1].y > y)
                at -= 1
            lines.InsertAt(at, {text: text, x: x0 + Round(left / zoom), y: y, w: Round((right - left) / zoom), h: Round((bottom - top) / zoom)})
        }
        ObjRelease(rows), ObjRelease(res)
    }
    if bmp
        ObjRelease(bmp)
    return lines
}
; The text reader of Windows 10 and 11 in one of your languages. 0 when there is none.
Reader() {
    static engine := 0
    if !engine {
        maker := Factory("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}")
        if maker
            DllCall(Slot(maker, 10), "ptr", maker, "ptr*", engine)
    }
    return engine
}
Factory(name, iid) {
    static made := {}
    if !made.HasKey(name) {
        out := str := 0, VarSetCapacity(id, 16, 0), DllCall("ole32\CLSIDFromString", "wstr", iid, "ptr", &id)
        DllCall("combase\WindowsCreateString", "wstr", name, "uint", StrLen(name), "ptr*", str), DllCall("combase\RoGetActivationFactory", "ptr", str, "ptr", &id, "ptr*", out), DllCall("combase\WindowsDeleteString", "ptr", str)
        if !out
            return 0
        made[name] := out
    }
    return made[name]
}
Slot(obj, n) {
    return NumGet(NumGet(obj + 0) + n * A_PtrSize)
}
TakeText(str) {
    text := StrGet(DllCall("combase\WindowsGetStringRawBuffer", "ptr", str, "uint*", n, "ptr"), "UTF-16"), DllCall("combase\WindowsDeleteString", "ptr", str)
    return text
}

; ---------- training ----------

TrainKey() {
    if (Swap.step != "")
        return SwapEnd("Stopped")
    if !(hwnd := GameNow())
        return SwapSay("The game is not open")
    if Cream.on
        return SwapSay("The gym training runs")
    if (A_PtrSize = 4)
        return SwapSay("This needs 64-bit AutoHotkey")
    Settings.Close(), ReleaseHeld(), Swap.hwnd := hwnd
    WinActivate ahk_id %hwnd%
    WinWaitActive ahk_id %hwnd%,, 2
    Swap.step := "train", bad := TrainStart()
    if (Swap.step != "")
        SwapEnd(bad = "" ? "Started " Trainings[Opt.TrainKind].name : bad)
}
; Clicks Macro, the training and START. Returns what went wrong, "" when it runs.
TrainStart() {
    MouseAway(), state := TrainMenu(), opened := false, kind := Trainings[Opt.TrainKind]
    if (state = "closed") {
        if (!ClickShape("macro_icon", 1) && !FindMacroIcon())
            return "The game's Macro button is not on the screen"
        opened := true, MouseAway(), state := WaitMenu("START,STOP", 4)
    }
    if (state = "STOP") {      ; it runs already
        if opened
            ClickShape("macro_icon", 1)
        return ""
    }
    if !ClickShape(kind.shape, 3) {
        TurnWheel(0.5, 0.5, "WheelUp", 15)      ; the list may be scrolled down
        if !ClickShape(kind.shape, 2)
            return kind.name " is not in the game's Macro menu"
    }
    Loop 2 {
        if !ClickShape("start_button", 5)
            return "The START button is not on the screen"
        MouseAway()
        if (WaitMenu("STOP,closed", 3) != "START")
            return ""
    }
    return "START was pressed, but the training did not begin"
}
WaitMenu(wanted, seconds) {
    until := NowMs() + seconds * 1000
    Loop {
        Sleep 200
        state := TrainMenu()
        if state in %wanted%
            return state
        if (NowMs() > until)
            return state
    }
}
; "START" or "STOP" = what the button says, "closed" = no menu, "open" = the button cannot be read.
TrainMenu() {
    hwnd := SwapWin(), pic := hwnd ? GameShot(hwnd) : ""
    return pic ? ReadMenu(pic) : "closed"
}
ReadMenu(pic) {
    if !(title := SeeBig(pic, "menu_title", 920))
        return "closed"
    ; The button is always at the same place next to the title.
    k := title.size, left := title.x + Round(199 * k), y0 := title.y + Round(348 * k), w := Round(110 * k), h := Round(44 * k)
    if IsSmall(pic)
        pic := Enlarge(pic, left, y0, left + w - 1, y0 + h - 1), left := y0 := 0, w := pic.w, h := pic.h, k *= 2
    first := w, last := -1, gray := 0
    Loop % h {
        y := y0 + A_Index - 1
        Loop % w {
            Pixel(pic, left + A_Index - 1, y, r, g, b), low := Min(r, g, b), high := Max(r, g, b)
            if (low > 185)
                first := Min(first, A_Index), last := Max(last, A_Index)
            else if (low > 36 && high < 120 && high - low < 22)
                gray += 1
        }
    }
    wide := (last - first + 1) / k      ; START is wider than STOP
    if (gray < w * h * 0.4 || wide < 38 || wide > 62)
        return "open"
    return wide >= 50 ? "START" : "STOP"
}
; The game window while clicking in it is fine: it is in front and nobody stopped this.
SwapHwnd() {
    hwnd := Swap.hwnd
    return Swap.step = "" || Paused ? 0 : WinActive("ahk_id " hwnd)
}
; A button under the pointer looks different, so the pointer goes to an empty place first.
MouseAway() {
    if (!(hwnd := SwapHwnd()) || !ClientPos(hwnd, x, y, w, h))
        return
    MouseMove x + w // 2, y + Round(h * 0.12), 2
    Sleep 100
}
TurnWheel(across, down, wheel, times) {
    if (!(hwnd := SwapHwnd()) || !ClientPos(hwnd, x, y, w, h))
        return
    MouseMove x + Max(28, Round(w * across)), y + Round(h * down), 2
    MouseMove 2, 0, 2, R
    Loop % times
        Emit("{" wheel "}")
    Sleep 250
    MouseAway()
}
; In a small window the button can be further down in the bar on the left.
FindMacroIcon() {
    TurnWheel(0.016, 0.5, "WheelUp", 15)
    Loop 12 {
        if ClickShape("macro_icon", 0)
            return true
        TurnWheel(0.016, 0.5, "WheelDown", 1)
    }
    return false
}
; Waits for a shape and clicks it. Never clicks when another program is in front or after a stop.
ClickShape(name, seconds) {
    until := NowMs() + seconds * 1000
    while !(spot := SeeNow(name)) {
        if (NowMs() >= until || !SwapHwnd())
            return false
        Sleep 100
    }
    Sleep 300       ; the menu may still move
    if !(spot := SeeNow(name))
        return false
    return ClickSpot(spot.x, spot.y)
}
ClickSpot(x, y) {
    MouseMove x, y, 10
    Sleep 100
    MouseMove 3, 0, 5, R      ; so that the game notices the pointer
    MouseMove -3, 0, 5, R
    Sleep 100
    if !SwapHwnd()
        return false
    Emit("{LButton down}")
    Sleep 80
    Emit("{LButton up}")
    return true
}
SeeNow(name) {
    hwnd := SwapHwnd()
    if (!hwnd || !(pic := GameShot(hwnd)) || !(spot := SeeGame(pic, name)))
        return ""
    ClientPos(hwnd, x, y, w, h)
    return {x: x + spot.x, y: y + spot.y}
}

; ---------- finding things in a picture of the game ----------

; Looks only where the thing can be.
SeeGame(pic, name) {
    if (name = "macro_icon")      ; in the bar at the left edge; Roblox has its own buttons above
        return SeeBig(pic, name, IsSmall(pic) ? 880 : 870, 0, pic.h // 4, Max(110, pic.w * 6 // 100), pic.h * 3 // 4)
    if (name = "play_button")
        return SeePlay(pic)
    if (name = "start_button")
        return (spot := SeeBig(pic, name, 920, pic.w // 2, pic.h // 2)) ? spot : SeeBig(pic, name, 920)
    return (spot := SeeRow(pic, name, Round(pic.w * 0.33), Round(pic.w * 0.67))) ? spot : SeeRow(pic, name)
}
; Play on the title screen. Its shape is less clear in some window sizes, so the word counts too.
SeePlay(pic) {
    if (spot := SeeBig(pic, "play_button", 900, 0, 70))
        return spot
    if IsInGame(pic)
        return ""
    for i, zoom in [1, 3]
        for j, line in ReadText(pic, pic.w * 3 // 10, pic.h // 4, pic.w * 7 // 10, pic.h * 9 // 10, zoom)
            if RegExMatch(line.text, "i)^\W*p[l1i|]ay\W*$")
                return {x: line.x + line.w // 2, y: line.y + line.h // 2}
    spot := SeeBig(pic, "play_button", 800, 0, 70)
    return spot && Abs(spot.x - pic.w // 2) < pic.w * 0.04 ? spot : ""
}
IsSmall(pic) {
    return !pic.big && (pic.w < 1600 || pic.h < 900)
}
; Small text is too blurred to compare, so a small window is enlarged first.
SeeBig(pic, name, need, x0 := 0, y0 := 0, x1 := "", y1 := "") {
    if (IsSmall(pic) && spot := FromBig(big := Enlarge(pic, x0, y0, x1, y1), FindShape(big, name, need)))
        return spot
    return FindShape(pic, name, need, x0, y0, x1, y1)
}
FromBig(big, spot) {
    return spot ? {x: big.fromX + spot.x // 2, y: big.fromY + spot.y // 2, size: spot.size / 2, score: spot.score} : ""
}
; Some rows look alike (Lower Body, Upper Body): a row only counts when no other training fits it better.
SeeRow(pic, name, x0 := 0, x1 := "") {
    if (IsSmall(pic) && spot := FromBig(big := Enlarge(pic, x0, 0, x1, ""), SeeRow(big, name)))
        return spot
    Loop 5 {
        if !(spot := FindShape(pic, name, 910, x0, 0, x1))
            return ""
        halfW := Round(200 * spot.size) + 12, halfH := Round(13 * spot.size) + 10, sizes := [], better := false
        Loop 9
            sizes.Push(Round(spot.size * (1000 + (A_Index - 5) * 10)))
        for i, kind in Trainings
            if (kind.shape != name && (other := FindShape(pic, kind.shape, 700, spot.x - halfW, spot.y - halfH, spot.x + halfW, spot.y + halfH, sizes)))
                better := better || (Abs(other.y - spot.y) < 12 * spot.size && other.score > spot.score)
        if !better
            return spot
        from := Max(0, spot.y - Round(12 * spot.size)), to := Min(pic.h - 1, spot.y + Round(12 * spot.size))
        DllCall("ntdll\RtlZeroMemory", "ptr", pic.GetAddress("map") + from * pic.w, "uptr", (to - from + 1) * pic.w)
    }
    return ""
}
; Roblox's "Disconnected" box in the middle: the title, the gray around it and the line below it.
SeeKicked(pic) {
    midX := pic.w // 2, midY := pic.h // 2
    if !(title := FindShape(pic, "disconnected", 940, midX - 300, midY - 400, midX + 300, midY + 50))
        return false
    k := title.size, gray := line := 0
    for i, side in [-190, 190]
        Loop 7
            Pixel(pic, title.x + Round(side * k), title.y + Round((A_Index - 1) * 30 * k), r, g, b), gray += Abs(r - 57) <= 12 && Abs(g - 59) <= 12 && Abs(b - 61) <= 12
    Loop 9 {
        x := title.x + Round((A_Index - 5) * 35 * k)
        Loop 5 {
            Pixel(pic, x, title.y + Round(26 * k) + A_Index - 3, r, g, b)
            if (Max(r, g, b) > 110) {
                line += 1
                break
            }
        }
    }
    return gray >= 12 && line >= 7
}
Pixel(pic, x, y, ByRef r, ByRef g, ByRef b) {
    r := g := b := 0
    if (x >= 0 && y >= 0 && x < pic.w && y < pic.h)
        pic.At(x, y, r, g, b)
}
; Looks for a shape in any size from 60% to 230%. Returns {x, y, size, score} or "".
FindShape(pic, name, need, x0 := 0, y0 := 0, x1 := "", y1 := "", sizes := "") {
    static code := 0, shapes, all := [], known := {}
    if !code {
        code := LoadCode(FinderCode()), shapes := ShapeList()
        Loop 111 {      ; from 100% outwards
            size := Round(1000 * 1.012 ** ((A_Index // 2) * (Mod(A_Index, 2) ? 1 : -1)))
            if (size >= 600)
                all.Push(size)
        }
        Loop 15
            all.Push(Round(1000 * 1.012 ** (55 + A_Index)))
    }
    x1 := x1 = "" ? pic.w - 1 : x1, y1 := y1 = "" ? pic.h - 1 : y1, id := name pic.w "x" pic.h, tries := []
    if (fresh := !pic.mapped)
        pic.SetCapacity("map", pic.w * pic.h), pic.mapped := true
    if sizes
        tries.Push(sizes)
    else {
        if known.HasKey(id) {      ; the size of the last time is found much faster
            close := []
            Loop 7
                close.Push(Round(known[id] * (1000 + (A_Index - 4) * 10) / 1000))
            tries.Push(close)
        }
        tries.Push(all)
    }
    VarSetCapacity(out, 16, 0), n := NumberList(points, shapes[name])
    for i, list in tries {
        m := NumberList(sizesBuf, list)
        ok := DllCall(code, "ptr", pic.ptr, "int", pic.w, "int", pic.h, "ptr", pic.GetAddress("map"), "ptr", &points, "int", n // 3, "ptr", &sizesBuf, "int", m
            , "int", Min(850, need), "int", fresh, "int", 120, "int", 100, "int", x0, "int", y0, "int", x1, "int", y1, "ptr", &out, "int"), fresh := 0
        if (ok && NumGet(out, 12, "int") >= need) {
            size := NumGet(out, 8, "int")
            if !sizes
                known[id] := size
            return {x: NumGet(out, 0, "int"), y: NumGet(out, 4, "int"), size: size / 1000, score: NumGet(out, 12, "int")}
        }
    }
    return ""
}
NumberList(ByRef buf, list) {
    VarSetCapacity(buf, list.Length() * 4)
    for i, val in list
        NumPut(val, buf, (i - 1) * 4, "int")
    return list.Length()
}
; A part of a picture in double size.
Enlarge(pic, x0, y0, x1, y1) {
    static code := 0
    if !code
        code := LoadCode(EnlargeCode())
    x0 := Max(0, x0), y0 := Max(0, y0), x1 := x1 = "" ? pic.w - 1 : Min(pic.w - 1, x1), y1 := y1 = "" ? pic.h - 1 : Min(pic.h - 1, y1)
    w := Max(1, x1 - x0 + 1), h := Max(1, y1 - y0 + 1), big := new Shot(w * 2, h * 2), VarSetCapacity(scratch, (h + 4) * w * 12)
    DllCall("GdiFlush"), DllCall(code, "ptr", pic.ptr, "int", pic.w, "int", pic.h, "int", x0, "int", y0, "int", w, "int", h, "ptr", big.ptr, "ptr", &scratch)
    big.big := true, big.fromX := x0, big.fromY := y0
    return big
}

; ---------- changes from the settings page ----------

EditSwap(what) {
    if (what = "swapNow")
        SwapStart()
    else if (what = "swapTrain")
        TrainKey()
    else if (what = "swapStop" && Swap.step != "")
        SwapEnd("Stopped")
}
TrainingsJson() {
    t := ""
    for i, kind in Trainings
        t .= (i > 1 ? "," : "") Quote(kind.name)
    return "[" t "]"
}
RegionsJson() {
    t := ""
    for i, name in Regions
        t .= (i > 1 ? "," : "") Quote(name)
    return "[" t "]"
}

; ---------- search data ----------

; Every shape is a list of points "x,y,kind", counted from its middle in tenths of a pixel. kind: 0 = white, 1 = dark, 2 = orange.
ShapeList() {
    list := {}
    list.macro_icon := StrSplit("-140,140,0,120,-130,0,80,80,0,-50,130,0,130,-110,0,10,-40,0,-20,70,1,-220,70,1,130,-50,0,-140,30,1,50,-150,0,-50,10,1,60,120,0,-60,40,1,50,-50,0,10,70,1,0,90,0,60,20,1,-70,160,0,180,30,1,-40,140,0,-80,70,1,-90,150,0,-120,0,1,80,-160,0,-200,30,1,60,-30,0,-110,20,1,-210,-20,0,70,60,1,60,-160,0,180,-20,1,70,-150,0,220,60,1,60,-150,0,40,40,1,70,-160,0,-210,50,1,40,-150,0,50,70,1,-60,150,0,-110,40,1,140,-90,0,-180,-10,1,-150,90,0,10,-10,1,120,-60,0,110,40,1,-20,80,0,200,10,1,-140,100,0,-90,10,1,10,110,0,-40,-20,1,-10,-50,0,-80,-20,1,20,120,0,-110,70,1,-140,160,0,-180,10,1,150,-100,0,180,10,1,90,-170,0,80,20,1,0,-20,0,-190,-30,1,120,-160,0,-220,-40,1,70,100,0,150,40,1,70,-50,0,-50,70,1,80,-150,0,-120,-30,1,70,-170,0,70,40,1,30,-130,0,-10,30,1,30,-100,0,60,-10,1,-140,120,0,190,70,1,40,-30,0,140,20,1,130,-80,0,230,0,1,20,-30,0,200,30,1,-10,-30,0,40,-20,1,40,-110,0,160,70,1,-140,-10,0,140,-20,1,-120,140,0,-10,50,1,80,-170,0,-230,-10,1,-160,110,0,-90,50,1,90,-150,0,230,30,1,-130,130,0,120,-20,1,-80,170,0,-60,-20,1,50,-130,0,150,0,1,-10,110,0,210,-20,1,20,-110,0,30,20,1,50,100,0,120,10,1,90,90,0,-160,-30,1,40,120,0,-170,70,1,-110,150,0,-230,10,1,80,120,0,-20,-10,1,-120,160,0,80,0,1,20,100,0,110,-160,0,140,-120,0,130,-140,0,100,-160,0,30,-40,0,20,-90,0,60,-140,0,110,-140,0,90,-160,0,-130,150,0,30,110,0,140,-60,0,0,130,0,60,90,0,-100,170,0", ",")
    list.play_button := StrSplit("60,25,0,270,5,0,-360,-45,0,70,-25,0,-360,125,0,260,75,0,-260,35,1,240,-115,1,-380,65,0,-320,55,1,-190,-85,0,240,145,1,-260,-5,0,320,95,1,-130,125,0,10,115,1,370,-35,0,-400,-65,1,-160,105,0,290,-105,1,-310,-65,0,180,135,1,40,115,0,-410,85,1,340,5,0,-190,85,1,100,5,0,350,25,1,160,-15,0,250,45,1,-230,-85,0,420,-105,1,-170,75,0,90,-65,1,-200,-55,0,-50,125,1,190,95,0,-170,-145,1,-100,115,0,230,5,1,-120,25,0,370,-15,1,-130,-75,0,-200,25,1,-290,-25,0,220,75,1,-350,-75,0,-270,-145,1,160,75,0,-130,155,1,-280,25,0,-410,-15,1,-240,-35,0,420,-25,1,-330,-35,0,-330,-155,1,-60,75,0,-80,5,1,-340,-5,0,-310,125,1,-190,-15,0,190,-15,1,300,-5,0,-370,-115,1,260,-25,0,-60,-45,1,140,-85,0,-270,-65,1,-160,15,0,-100,55,1,30,65,0,30,155,1,-260,-105,0,300,-25,1,-220,5,0,120,25,1,-90,-65,0,100,-115,1,-50,115,0,80,95,1,-270,-135,0,370,-115,1,320,35,0,40,5,1,-290,-105,0,-120,-125,1,90,35,0,10,45,1,-10,105,0,-310,-35,1,-310,5,0,-420,145,1,270,-55,0,230,-55,1,300,65,0,-190,145,1,190,55,0,160,-115,1,-140,-15,0,40,-45,1,240,115,0,-140,-75,1,-390,105,0,-60,-105,1,110,-45,0,-360,155,1,90,65,0,-210,-165,1,-340,85,0,140,85,1,140,35,0,-40,65,1,-320,35,0,-170,-25,1,-390,-5,0,300,165,1,-210,-115,0,-180,-95,1,-130,75,0,180,-65,1,-330,-105,0,-420,35,1,-260,-75,0,330,-75,1,160,-55,0,60,75,0,-90,85,0,130,65,0,280,105,0,250,-75,0,180,15,0,280,35,0,330,-45,0,160,115,0,350,-65,0,-110,-35,0,-360,35,0,-240,-125,0,380,-75,0,-170,45,0", ",")
    list.start_button := StrSplit("-130,80,0,70,-50,0,70,80,0,-120,-60,0,10,-10,0,-120,20,0,300,120,1,170,-50,1,130,10,0,170,-100,1,220,50,0,100,100,1,130,50,0,-300,10,1,230,-80,0,0,100,1,230,-20,0,10,-80,1,140,-60,0,-280,-120,1,120,20,0,200,30,1,220,-30,0,210,120,1,230,0,0,-80,80,1,-100,-80,0,50,-100,1,-250,-20,0,-90,-50,1,140,-40,0,-160,-10,1,220,-70,0,-170,70,1,-260,-30,0,100,30,1,100,-90,0,-240,40,1,-120,-90,0,280,-100,1,-130,60,0,170,100,1,-120,40,0,250,0,1,-220,10,0,30,-20,1,220,-10,0,-100,-120,1,-210,0,0,-300,-30,1,230,-50,0,-260,100,1,70,20,0,-40,-110,1,-230,-90,0,50,40,1,-140,-90,0,-70,-100,1,-250,-80,0,200,-20,1,220,-90,0,300,-10,1,230,80,0,-260,0,1,250,-90,0,130,-100,1,80,-30,0,160,50,1,150,-50,0,-150,-60,1,0,30,0,250,-50,1,-20,30,0,-150,100,1,70,-10,0,250,50,1,200,-80,0,-300,50,1,-50,30,0,-180,-120,1,-130,-40,0,-140,-110,1,220,10,0,-70,40,1,-130,30,0,-60,-10,1,70,-70,0,-300,120,1,-130,-70,0,-50,-70,1,230,30,0,200,70,1,-150,-80,0,250,100,1,-10,-50,0,-150,40,1,-130,-10,0,-230,-110,1,130,-20,0,50,90,1,-120,0,0,-100,10,1,-270,-50,0,300,60,1,80,-90,0,280,30,1,90,-80,0,160,0,1,-210,80,0,-30,70,1,80,0,0,-210,110,1,-40,20,0,-230,-60,1,20,40,0,50,-60,1,-190,40,0,-20,10,1,-10,-80,0,100,-30,1,-190,-60,0,-210,-30,1,100,-10,0,-300,-80,1,80,50,0,-20,-60,0,130,-70,0,-200,-70,0,120,0,0,20,80,0,-60,80,0,-230,-10,0,-260,-60,0,-200,20,0,150,80,0,80,-60,0,-260,60,0,-30,40,0,-130,10,0,-120,-20,0", ",")
    list.menu_title := StrSplit("580,-20,0,-150,-90,0,-390,-40,0,-610,-20,0,80,20,0,-650,60,0,350,90,1,-320,20,1,460,-70,0,-670,120,1,630,60,0,-380,120,1,540,0,0,600,-30,1,-170,-60,0,-740,40,1,-500,60,0,80,110,1,790,-20,0,660,-110,1,-560,-100,0,-120,-30,1,-120,50,0,-580,-130,1,-790,-70,0,630,130,1,680,-40,0,-820,10,1,270,20,0,-690,-120,1,-450,-10,0,-470,110,1,280,-50,0,720,120,1,-680,10,0,400,-130,1,-620,50,0,-400,-70,1,0,-40,0,-430,20,1,-280,60,0,270,-70,1,-300,30,0,-110,-120,1,-760,-100,0,-240,-130,1,-280,-50,0,300,10,1,-360,-50,0,-490,-20,1,-730,-20,0,-140,80,1,40,-40,0,-780,120,1,-300,-90,0,-270,120,1,620,-20,0,360,-50,1,190,10,0,220,20,1,-480,-50,0,580,70,1,-300,-10,0,-70,100,1,-720,10,0,-650,20,1,320,50,0,-220,50,1,190,60,0,-230,-30,1,260,-10,0,170,-40,1,-770,50,0,130,-110,1,320,-40,0,650,40,1,-460,50,0,-580,-40,1,460,10,0,750,20,1,-510,0,0,170,120,1,-60,-100,0,820,100,1,470,-110,0,-30,-10,1,-550,60,0,270,110,1,760,-60,0,820,-70,1,720,-10,0,410,30,1,730,20,0,530,-80,1,520,-50,0,530,130,1,290,60,0,20,-110,1,-10,60,0,740,-90,1,330,20,0,210,-110,1,-660,-50,0,120,40,1,620,20,0,430,120,1,-550,-50,0,510,20,1,430,-100,0,-350,-130,1,620,100,0,-720,-40,1,100,-50,0,-800,-100,1,630,-50,0,-530,50,1,-370,70,0,-560,120,1,-730,60,0,70,-40,1,-720,-90,0,0,120,1,550,80,0,-470,-90,1,450,-30,0,100,50,0,90,-10,0,50,0,0,-400,-10,0,560,40,0,450,60,0,-410,20,0,-70,-50,0,760,70,0,40,50,0,200,-40,0,-170,-20,0,680,50,0,-770,-40,0,-560,10,0", ",")
    list.disconnected := StrSplit("535,-30,0,-345,50,0,-565,-40,0,15,60,0,395,30,0,135,20,0,-405,40,1,615,-10,1,-295,50,0,-405,-100,1,-355,30,0,65,100,1,75,-20,0,465,-60,1,515,-10,0,-55,20,1,-565,70,0,-85,90,1,-575,-50,0,-305,-40,1,-295,0,0,-245,80,1,-55,-20,0,105,50,1,335,50,0,165,0,1,335,0,0,-615,-100,1,345,-50,0,-515,-80,1,-35,30,0,-445,100,1,435,70,0,-615,10,1,-35,0,0,425,0,1,575,-10,0,215,-100,1,25,20,0,615,90,1,-575,10,0,335,90,1,-505,40,0,45,20,1,355,-20,0,225,-40,1,-565,-60,0,385,-50,1,-575,-30,0,-365,-60,1,-545,-60,0,425,100,1,-435,-20,0,5,-100,1,-565,-20,0,415,-100,1,185,10,0,-345,100,1,575,-30,0,135,-90,1,-575,40,0,-75,-100,1,525,60,0,-125,20,1,-155,50,0,-75,-40,1,-445,0,0,275,-100,1,135,50,0,-415,-30,1,-385,10,0,515,-100,1,85,10,0,-185,-100,1,-215,40,0,-315,-100,1,405,10,0,-145,90,1,-375,70,0,265,10,1,245,-10,0,365,30,1,85,50,0,-5,-30,1,555,-20,0,-145,-40,1,265,-20,0,65,-50,1,-315,20,0,-495,70,1,-495,-10,0,-465,10,1,345,20,0,245,80,1,15,-10,0,-555,100,1,-445,20,0,155,90,1,565,40,0,-545,-10,1,165,-30,0,615,-100,1,-435,40,0,475,40,1,345,-30,0,-245,-50,1,75,30,0,535,0,1,-555,-50,0,-355,0,1,235,10,0,-615,80,1,575,-60,0,-25,100,1,575,20,0,-195,20,1,405,50,0,515,90,1,-445,60,0,-285,20,1,-505,-30,0,355,-100,1,-205,-10,0,315,-50,1,-145,0,0,435,-30,0,165,70,0,-25,60,0,335,-40,0,15,40,0,-275,-20,0,455,10,0,355,60,0,-545,60,0,235,30,0,565,-40,0,-215,10,0,325,-30,0,245,50,0,565,60,0", ",")
    list.strike_speed := StrSplit("-680,45,0,-430,35,0,690,-5,0,120,-65,0,250,-85,0,-270,-25,0,670,5,1,290,-15,1,460,-15,0,580,45,1,-680,-5,0,810,35,1,600,25,0,530,-85,1,-680,-45,0,-210,5,1,510,-35,0,-10,95,1,-520,55,0,340,5,1,-680,-55,0,10,-15,1,-800,-65,0,210,-35,1,740,85,0,340,55,1,-680,35,0,-110,-45,1,-620,-25,0,440,-35,1,-760,55,0,760,-5,1,-680,-65,0,-360,-35,1,700,-25,0,540,65,1,370,35,0,-210,55,1,-760,-5,0,670,-85,1,-750,5,0,670,65,1,510,5,0,720,35,1,-100,35,0,-400,-115,1,-740,25,0,-360,55,1,-690,-65,0,-490,65,1,120,-75,0,-180,-95,1,690,45,0,40,-95,1,690,25,0,300,-85,1,600,-5,0,-830,-5,1,600,-35,0,-760,-45,1,-100,-5,0,490,55,1,-750,-5,0,440,25,1,120,-85,0,830,-45,1,130,45,0,580,-35,1,-740,15,0,490,25,1,510,55,0,440,55,1,-680,5,0,-110,65,1,130,-65,0,-830,65,1,130,-85,0,-170,-15,1,700,45,0,580,-115,1,-520,-85,0,-640,-85,1,-520,-15,0,-590,55,1,690,-35,0,830,95,1,700,15,0,-590,-15,1,-280,-45,0,-450,15,1,-790,-55,0,-710,25,1,740,75,0,380,-5,1,130,-75,0,-770,15,1,240,-85,0,100,35,1,-730,25,0,-320,55,1,-730,35,0,-490,-45,1,-680,-15,0,-230,-35,1,-680,25,0,630,65,1,790,65,0,170,15,1,-520,-55,0,490,-35,1,-790,-45,0,-320,-35,1,230,-85,0,720,-45,1,700,-15,0,-320,5,1,-790,-65,0,220,65,1,-740,35,0,-590,15,1,-740,45,0,-830,-85,1,700,55,0,-40,-85,1,700,25,0,-680,-25,0,690,15,0,-760,-15,0,-790,-75,0,-680,15,0,-740,5,0,120,-15,0,-800,-55,0,790,75,0,240,-95,0,460,35,0,-760,65,0,-750,55,0,-430,-15,0,600,55,0", ",")
    list.solo_durability := StrSplit("455,35,0,155,-35,0,-775,5,0,-35,55,0,-675,35,0,545,55,0,565,35,1,-585,-85,1,775,-15,0,25,55,1,775,15,0,565,-35,1,545,15,0,-525,-45,1,-725,25,0,75,-35,1,765,-5,0,435,-5,1,-675,-65,0,515,65,1,-815,25,0,-805,-45,1,865,75,0,515,-45,1,-295,-5,0,515,5,1,-825,5,0,-365,35,1,-835,-15,0,335,-45,1,105,-45,0,235,5,1,-435,-75,0,-635,-75,1,-345,5,0,-175,-95,1,765,55,0,-525,45,1,-865,-55,0,-255,65,1,-675,-55,0,-405,5,1,-485,45,0,905,-115,1,-675,-35,0,-905,115,1,625,-35,0,-405,-45,1,-685,-85,0,-15,5,1,625,35,0,25,-35,1,185,55,0,705,35,1,-765,25,0,765,-115,1,675,-15,0,-255,-95,1,-775,-5,0,605,55,1,-425,-65,0,215,-95,1,-865,-65,0,-455,-35,1,-35,-25,0,235,-45,1,-675,-15,0,605,5,1,-175,25,0,-405,65,1,-345,55,0,-705,-45,1,-285,-5,0,-15,55,1,545,-25,0,-65,55,1,-815,45,0,-905,-115,1,765,35,0,365,55,1,-865,-45,0,-65,-35,1,-775,35,0,125,15,1,-775,25,0,-315,-35,1,545,-5,0,-155,55,1,-765,-25,0,125,-15,1,-675,-5,0,425,65,1,-175,5,0,905,115,1,-835,-5,0,-365,-25,1,325,-85,0,-205,35,1,-675,45,0,95,85,1,765,-35,0,-705,65,1,-285,5,0,785,85,1,815,75,0,-455,15,1,-285,25,0,-565,55,1,865,65,0,-205,-15,1,685,45,0,-155,-45,1,-725,-5,0,35,-95,1,-435,-65,0,215,65,1,-875,-55,0,605,-85,1,-345,-35,0,655,-25,1,-765,45,0,35,-5,1,-485,-75,0,35,35,1,-835,55,0,-175,45,0,-675,-85,0,-675,25,0,-835,65,0,-865,-75,0,-825,55,0,-675,5,0,-675,15,0,-875,-65,0,-675,-75,0,-825,-5,0,-775,15,0,-285,55,0,-175,15,0,-345,25,0", ",")
    list.striking_power := StrSplit("-835,65,0,-755,15,0,-455,35,0,765,25,0,-765,-55,0,-755,45,0,-255,-95,1,-95,25,1,575,5,0,-255,65,1,-835,-5,0,555,-35,1,-865,-55,0,-385,65,1,175,5,0,-55,45,1,-825,55,0,515,65,1,775,-5,0,605,5,1,-865,-45,0,605,55,1,185,-35,0,-685,-5,1,765,-35,0,-135,-65,1,725,35,0,155,-35,1,-765,35,0,425,-85,1,185,-5,0,25,-35,1,585,-35,0,235,-45,1,715,-35,0,-785,55,1,-595,-65,0,-145,35,1,325,-85,0,905,-125,1,-585,-65,0,85,95,1,-565,-5,0,-195,5,1,715,-15,0,-805,-45,1,185,5,0,-145,-5,1,-445,-35,0,-385,5,1,5,-15,0,-475,65,1,-755,-5,0,335,-45,1,775,35,0,115,25,1,-225,-5,0,695,-35,1,-595,-85,0,-385,-45,1,185,15,0,-905,-125,1,-865,-65,0,355,55,1,175,-15,0,-705,-95,1,-25,55,0,-55,-15,1,-835,-15,0,-685,65,1,175,-35,0,605,-85,1,175,55,0,905,125,1,-765,-65,0,-905,125,1,-755,-55,0,695,55,1,485,-5,0,-525,-75,1,-585,-85,0,-525,35,1,-835,55,0,-615,-35,1,-595,35,0,-285,-35,1,-755,-25,0,-615,55,1,185,-25,0,505,-45,1,635,35,0,785,85,1,185,-15,0,35,-95,1,-815,15,0,515,15,1,185,35,0,835,-5,1,-765,5,0,-525,-25,1,715,55,0,235,5,1,-875,-55,0,215,-95,1,-875,-65,0,775,-125,1,375,-5,0,215,55,1,-755,25,0,-195,65,1,-765,-45,0,-295,25,1,-815,35,0,-425,5,1,765,-15,0,5,65,1,-165,-75,0,-195,-45,1,-825,5,0,425,5,1,-595,-75,0,-105,-125,1,-825,-5,0,-425,-125,1,-585,-75,0,585,55,0,715,15,0,175,25,0,765,5,0,-695,-35,0,-755,35,0,175,-25,0,625,-35,0,-225,-85,0,-865,-75,0,175,-5,0,-585,-45,0,-505,-15,0,765,55,0,-755,-65,0", ",")
    list.stamina := StrSplit("-40,-25,0,-510,55,0,430,-5,0,-130,-5,0,-40,35,0,430,25,0,-200,-15,1,650,5,1,-580,-5,0,-520,-95,1,250,-25,0,-490,5,1,290,35,0,-390,55,1,-620,-65,0,-440,-15,1,140,-35,0,210,-95,1,140,25,0,90,-45,1,-560,35,0,-640,55,1,-560,25,0,580,115,1,240,45,0,-200,65,1,-130,-25,0,270,-15,1,240,-15,0,360,55,1,-620,-75,0,320,-25,1,140,-5,0,550,45,1,-230,55,0,550,-35,1,570,75,0,-340,-15,1,430,55,0,-640,-95,1,-580,55,0,-390,-35,1,-520,25,0,600,-85,1,520,45,0,-290,35,1,-630,-65,0,650,55,1,250,-5,0,-540,55,1,530,5,0,-250,65,1,430,5,0,460,-45,1,-230,-35,0,-440,35,1,-230,25,0,-290,-75,1,290,25,0,-550,-35,1,-410,35,0,270,-95,1,520,-25,0,460,65,1,-130,15,0,460,5,1,290,5,0,110,65,1,-130,55,0,330,-95,1,70,-95,0,270,65,1,70,-85,0,0,55,1,250,15,0,-390,5,1,-40,5,0,-590,95,1,290,-35,0,410,45,1,430,15,0,-250,-95,1,290,15,0,-10,15,1,210,55,0,-190,-95,1,250,5,0,360,5,1,290,45,0,-640,-25,1,140,35,0,-20,-35,1,80,-85,0,-90,-5,1,-620,-55,0,-490,95,1,140,5,0,180,45,1,290,55,0,100,5,1,-410,-15,0,-460,-85,1,290,-25,0,-110,-45,1,-520,-65,0,410,-35,1,250,35,0,50,-45,1,380,-5,0,-340,45,1,140,-15,0,-250,-5,1,140,45,0,50,25,1,440,-5,0,220,-15,1,-570,25,0,130,-95,1,430,-35,0,-590,25,1,520,25,0,530,-75,1,-520,-5,0,-110,65,1,-570,45,0,430,-15,0,430,35,0,140,55,0,-570,15,0,570,85,0,-520,-35,0,290,-5,0,60,-85,0,-230,-5,0,390,35,0,250,25,0,-590,65,0,-570,5,0,-570,35,0,620,75,0", ",")
    list.lower_body := StrSplit("-205,-65,0,295,-75,0,285,-65,0,655,-5,0,-215,5,0,-375,45,0,-485,-95,1,-255,-95,1,-585,-25,0,-35,-35,1,215,35,0,625,-15,1,-205,35,0,585,15,1,-205,-75,0,-315,105,1,95,55,0,335,-95,1,645,15,0,-635,-75,1,-205,-55,0,-295,25,1,-165,-15,0,325,-35,1,-585,45,0,-555,25,1,-575,-5,0,5,-95,1,255,35,0,735,-35,1,95,45,0,675,25,1,-365,-15,0,535,35,1,655,5,0,-435,-35,1,-475,35,0,-595,95,1,-695,55,0,465,-85,1,-415,15,0,-685,35,1,655,-15,0,195,-35,1,225,-65,0,-125,55,1,225,-75,0,105,-45,1,205,35,0,-685,-35,1,-195,-85,0,-735,115,1,-215,-85,0,-345,45,1,-215,-65,0,415,65,1,-525,35,0,-235,45,1,-5,-35,0,-585,-85,1,655,-25,0,-75,5,1,-585,25,0,-125,-35,1,-575,15,0,625,65,1,-5,55,0,125,65,1,-205,-95,0,65,15,1,205,25,0,375,-25,1,-215,-75,0,-135,-95,1,295,-55,0,245,-85,1,95,65,0,-525,-45,1,655,35,0,415,-45,1,-315,-25,0,375,35,1,215,-65,0,585,-45,1,205,45,0,535,-85,1,215,-75,0,15,5,1,655,15,0,495,65,1,645,35,0,725,65,1,215,45,0,535,-15,1,205,55,0,-25,95,1,305,-65,0,-735,-45,1,-205,-85,0,235,45,1,-5,45,0,-275,-35,1,-215,55,0,-435,35,1,-505,-25,0,485,5,1,655,25,0,725,15,1,-465,45,0,55,-85,1,-575,25,0,-345,-45,1,215,55,0,175,25,1,-155,-15,0,675,-85,1,-215,-15,0,-495,65,1,215,15,0,315,115,1,-575,35,0,425,15,1,-205,-35,0,-185,5,1,-475,45,0,295,-65,0,645,-15,0,215,25,0,645,25,0,-155,-25,0,-575,-15,0,-215,-55,0,645,5,0,-585,5,0,695,-5,0,305,-75,0,205,15,0,95,75,0,645,-5,0,655,45,0", ",")
    list.upper_body := StrSplit("-490,-25,0,-200,-85,0,270,45,0,50,-5,0,50,55,0,230,-85,0,340,-45,1,-220,-45,1,140,-35,0,600,95,1,-450,25,0,-740,-45,1,410,5,0,280,-95,1,-630,-65,0,170,55,1,230,-65,0,490,-5,1,-400,35,0,-560,15,1,-40,-15,0,580,15,1,320,-5,0,-620,65,1,50,-85,0,-520,15,1,-190,-65,0,-20,35,1,110,45,0,-510,-85,1,220,-35,0,600,-85,1,40,-85,0,70,-85,1,220,-65,0,730,-35,1,-200,25,0,-610,-35,1,320,55,0,-160,-45,1,300,-65,0,380,-35,1,-670,55,0,240,25,1,-130,-55,0,340,5,1,270,35,0,-340,-45,1,50,-65,0,-70,5,1,-360,-5,0,-20,-35,1,-190,-85,0,670,-75,1,660,35,0,-680,25,1,-190,-75,0,-110,65,1,-640,-65,0,80,35,1,-40,35,0,-520,-25,1,-490,85,0,-220,15,1,50,-55,0,-460,-85,1,-310,55,0,-680,-35,1,-200,55,0,-740,55,1,-190,-55,0,-110,-45,1,-310,-15,0,340,55,1,50,-75,0,-220,-85,1,220,-85,0,740,75,1,-320,15,0,430,-25,1,-400,15,0,-380,-15,1,410,25,0,600,-45,1,-450,5,0,600,45,1,-200,-5,0,-220,65,1,40,-55,0,-340,95,1,-640,-75,0,-600,-95,1,220,-75,0,110,-35,1,-200,-65,0,-440,115,1,-140,45,0,-430,-45,1,410,55,0,380,15,1,-440,-15,0,510,-45,1,-450,45,0,440,-85,1,410,35,0,-250,-25,1,-640,-55,0,-470,25,1,-630,-75,0,-290,45,1,-500,85,0,-380,35,1,410,15,0,440,25,1,40,-65,0,200,-35,1,230,-75,0,-520,45,1,670,25,0,510,65,1,-490,45,0,690,35,1,660,-15,0,330,-95,1,320,25,0,660,15,0,-200,-75,0,50,-35,0,-640,-5,0,-490,15,0,-490,75,0,50,25,0,410,-5,0,-310,35,0,-630,-85,0,-640,-85,0,240,-55,0,570,-25,0,40,-75,0,-400,-15,0", ",")
    list.push_up_fast := StrSplit("500,55,0,-10,85,0,-20,25,0,-370,55,0,-10,75,0,-10,65,0,-140,-35,1,160,95,1,-70,-5,0,-340,15,1,360,35,0,380,-45,1,410,-25,0,-90,-25,1,-20,5,0,530,-85,1,-10,-35,0,-50,-115,1,-20,-35,0,-500,-45,1,490,-45,0,400,115,1,-20,-5,0,300,65,1,-210,-5,0,220,-95,1,490,-65,0,470,5,1,500,-65,0,310,5,1,-470,-25,0,50,-45,1,-70,15,0,-550,-35,1,-20,85,0,-90,35,1,-70,-25,0,-90,5,1,-20,75,0,130,35,1,-70,-35,0,-140,55,1,500,-15,0,530,15,1,250,-85,0,-140,15,1,-430,35,0,260,25,1,40,25,0,-340,95,1,-20,45,0,390,15,1,-10,35,0,-490,5,1,500,-35,0,130,-25,1,250,-25,0,-400,5,1,-20,-25,0,-540,25,1,-60,45,0,130,-95,1,30,15,0,530,45,1,-20,15,0,210,-35,1,-200,15,0,470,35,1,490,-55,0,-350,-45,1,-200,45,0,-230,55,1,30,-5,0,-230,-75,1,-70,35,0,170,25,1,360,25,0,-500,65,1,-200,25,0,-180,-15,1,-470,-75,0,-460,55,1,-470,-85,0,-40,25,1,500,-5,0,220,65,1,-70,5,0,10,115,1,500,-55,0,-40,-25,1,360,45,0,40,-95,1,500,15,0,-450,15,1,-210,-35,0,540,-45,1,-330,-25,0,10,5,1,-420,55,0,80,5,1,-380,-35,0,310,-85,1,500,-45,0,-200,-95,1,-70,-15,0,-140,-85,1,360,5,0,460,-45,1,360,-15,0,-270,-35,1,-70,55,0,-230,5,1,-210,25,0,530,-15,1,-370,15,0,290,-35,1,-70,25,0,90,-35,1,500,5,0,90,55,1,360,-25,0,-430,-75,1,-200,55,0,-180,65,1,-20,65,0,-20,-15,0,500,25,0,410,-15,0,-380,-5,0,-200,35,0,370,-5,0,-430,-15,0,250,-15,0,500,45,0,360,15,0,30,25,0,360,-5,0,-380,25,0,-510,-85,0,500,35,0", ",")
    return list
}
; Searching and enlarging as machine code, because the script itself is too slow for it. They only read and write the memory
; they are given. C source: finder.c and enlarge.c of the Macro Clicker.
FinderCode() {
    return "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"
}
EnlargeCode() {
    return "QVdFicJBVkFVQVRVV1ZTSIPsSESLhCS4AAAARIucJMAAAACLnCSwAAAAQ40EQAHAQYP7/Q+MVwMAAEhj8kGJ1I1T/kmJz0KNXBsCSIl0JCBIY/BFjWwk/4lcJBxJY9lIi4wk0AAAAEjB4wJIiXQkKEgB9kiJXCQwQY1a/0iJdCQQRImUJKAAAACJRCQ8iVwkOInTSInKTIm8JJAAAACJ2UWJxw8fRAAAMcCFyUiLdCQgSYnTD0nBO4QkoAAAAA9NRCQ4SJhID6/GSIu0JJAAAABIjTyGRYX/D44aAQAASItEJDCJTCQYQY1xAUGNaQJIiVQkCEaNND5EiYwkqAAAAEiNHAcPH0AARI1O/THAjU7+QYnwRYXJQYnqSIk8JEQPSMiFyQ9IyEE59EUPTsVBOexFD07VQcHhAjHAweECTWPJQcHgAkHB4gJIY8lJAflNY8BNY9JIAflJAfhJAfpBD7YUAY080g+2FAFr0kMp+g+2PANp/+EAAAAB+kEPtjwAa//ljVQ6BMH6A2ZBiRRDD7Y8AQ+2FANr/+Vp0uEAAAAB10EPthQAa9JDAfpBD7Y8Ao08/yn6g8IEwfoDZkGJVEMGSIPAAUiD+AN1koPGAUiLPCRJg8MMSIPDBIPFAUE59g+FIf///0iLVCQIi0wkGESLjCSoAAAASItEJBCDwQFIAcI5TCQcD4Wb/v//RIucJMAAAACLRCQ8TWPHRYXbD45sAQAASo0cxQAAAACJRCQIMclIi0QkEEiJXCQgSIucJMgAAABMjXsDQ40cG4lcJBwPH4AAAAAAicpBichIi3QkKIPiAUHR+EEB0E1jwEwPr8aD+gFIi7Qk0AAAABnbg+Pug+sJg/oBSo00RkUZ20iNPAZBgeOeAAAASI0sB0GDw0OD+gFFGdJBgOJiQYHC4QAAAIP6AYtUJAhFGclBg+ESQYPpG4XSD46tAAAAiUwkGEyNdAUATYn4RTHtTIl8JBBFMeQPH0AARIkkJEmNSP1MiepED78kFkQPvzwXRQ+v4UUPr/pFAfxED798FQBFD6/7RQH8RQ+/PBZED6/7R42kPAAQAABBv/8AAABBwfwNRTn8RQ9P50Ux/0WF5EUPSOdIg8EBSIPCAkSIYf9MOcF1oUSLJCRBxgAASYPFBkmDwARBg8QDRDlkJAgPj3f///+LTCQYTIt8JBBIi1wkIIt0JByDwQFJAd858Q+Fx/7//0iDxEi4AQAAAFteX11BXEFdQV5BX8M="
}
LoadCode(text) {
    DllCall("crypt32\CryptStringToBinaryW", "wstr", text, "uint", 0, "uint", 1, "ptr", 0, "uint*", size, "ptr", 0, "ptr", 0)
    code := DllCall("VirtualAlloc", "ptr", 0, "uptr", size, "uint", 0x3000, "uint", 0x04, "ptr")
    DllCall("crypt32\CryptStringToBinaryW", "wstr", text, "uint", 0, "uint", 1, "ptr", code, "uint*", size, "ptr", 0, "ptr", 0)
    DllCall("VirtualProtect", "ptr", code, "uptr", size, "uint", 0x20, "uint*", was)      ; from now on it can run but not change
    return code
}
