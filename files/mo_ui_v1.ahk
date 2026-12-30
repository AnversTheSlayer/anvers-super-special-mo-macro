#Requires AutoHotkey v1.1.33+
; Everything you can see of the macro: the options, the parts on the screen and the settings window.

; The parts on the screen. x, y = place next to the hotbar's top left corner (for Mouse: next to the pointer),
; in pixels of a 1080 pixel high game window, like all sizes. sample = the longest text, it sets the width.
global Parts := [{id: "Hp", name: "HP bar", x: 0, y: -88, w: 339, h: 24, size: 11, color: "45C463", color2: "E5484D", label: "HP"}
    , {id: "St", name: "Stamina bar", x: 346, y: -88, w: 339, h: 24, size: 11, color: "3D9BE9", color2: "E0A030", label: "ST"}
    , {id: "Fm1", name: "FM1 cooldown", x: 0, y: -58, w: 339, h: 22, size: 11, color: "7FD993", color2: "FFBE55", label: "FM1"}
    , {id: "Fm2", name: "FM2 cooldown", x: 346, y: -58, w: 339, h: 22, size: 11, color: "7FD993", color2: "FFBE55", label: "FM2"}
    , {id: "Cd", name: "Skill cooldowns", x: 0, y: -30, size: 12, color: "7FD993", color2: "FFBE55", label: "ready"}
    , {id: "State", name: "Paused sign", x: 0, y: -120, size: 12, color: "FFBE55", label: "PAUSED"}
    , {id: "Mouse", name: "Text at the mouse", x: 20, y: 24, size: 10, color: "F2F3F4", label: "M1"}]
for i, p in Parts {
    Def(p.id "Show", "Look", 1, "bool"), Def(p.id "Size", "Look", p.size, "int", 6, 60)
    Def(p.id "X", "Look", p.x, "int", -5000, 5000), Def(p.id "Y", "Look", p.y, "int", -5000, 5000)
    Def(p.id "Color", "Look", p.color, "color"), Def(p.id "Label", "Look", p.label, "text")
    if (p.color2 != "")
        Def(p.id "Color2", "Look", p.color2, "color")
    if p.w
        Def(p.id "W", "Look", p.w, "int", 40, 2000), Def(p.id "H", "Look", p.h, "int", 8, 200)
}
Def("HudOn", "Look", 1, "bool"), Def("Font", "Look", "Bahnschrift", "text"), Def("Bold", "Look", 1, "bool")
Def("TextColor", "Look", "F2F3F4", "color"), Def("BackColor", "Look", "14161A", "color"), Def("BackOff", "Look", 0, "bool")
Def("Opacity", "Look", 85, "int", 0, 100), Def("Corner", "Look", 5, "int", 0, 30), Def("LowAt", "Look", 30, "int", 0, 100)
Def("Trail", "Look", 1, "bool"), Def("Decimals", "Look", 1, "int", 0, 2), Def("OffMs", "Look", 1000, "int", 0, 10000)
OnMessage(0x201, "PartGrabbed"), OnMessage(0x232, "PartDropped"), OnMessage(0x100, "MenuKey")

; ---------- options ----------

; kind: int, bool, color, text. Values outside the limits or unreadable ones fall back to the default.
Def(id, sec, val, kind, low := 0, high := 0) {
    Defs[id] := {sec: sec, val: val, kind: kind, low: low, high: high}
    IniRead saved, % OptFile(sec), %sec%, %id%, %val%
    Opt[id] := Clean(id, saved)
}
OptFile(sec) {      ; updates are for all profiles together
    return sec = "Update" ? BASE : INI
}
Clean(id, val) {
    d := Defs[id]
    if (d.kind = "int") {
        if val is not number
            return d.val
        return Min(Max(Round(val), d.low), d.high)
    }
    if (d.kind = "bool")
        return val = 1 ? 1 : val = 0 ? 0 : d.val
    if (d.kind = "color")
        return RegExMatch(val, "^[0-9A-Fa-f]{6}$") ? Format("{:U}", val) : d.val
    return SubStr(RegExReplace(val, "[\r\n]"), 1, 40)
}
SetOpt(id, val) {
    val := Clean(id, val)
    if (val == Opt[id])
        return
    Opt[id] := val
    IniWrite %val%, % OptFile(Defs[id].sec), % Defs[id].sec, %id%
    OptChanged(id)
}

; ---------- drawing ----------

; A picture with transparency that is shown as a window. All drawing is smooth (GDI+).
class Canvas {
    __New(w, h) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "str", "gdiplus")
            VarSetCapacity(si, 24, 0), NumPut(1, si, 0, "uint")
            DllCall("gdiplus\GdiplusStartup", "ptr*", token, "ptr", &si, "ptr", 0)
        }
        this.shot := new Shot(w, h), this.w := w, this.h := h
        DllCall("gdiplus\GdipCreateFromHDC", "ptr", this.shot.dc, "ptr*", g), this.g := g
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", 4)
    }
    __Delete() {
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g)
    }
    Clear() {
        DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", 0)
    }
    ; Rounded box, from color to color2 downwards.
    Box(x, y, w, h, r, color, color2 := "") {
        if (w <= 0 || h <= 0)
            return
        d := Min(r * 2, w, h), DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", path)
        if (d < 1)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", path, "float", x, "float", y, "float", w, "float", h)
        else
            for i, c in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", c[1], "float", c[2], "float", d, "float", d, "float", c[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
        if (color2 = "")
            DllCall("gdiplus\GdipCreateSolidFill", "uint", color, "ptr*", brush)
        else {
            VarSetCapacity(rc, 16, 0), NumPut(x, rc, 0, "float"), NumPut(y - 1, rc, 4, "float"), NumPut(w, rc, 8, "float"), NumPut(h + 2, rc, 12, "float")
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", &rc, "uint", color, "uint", color2, "int", 1, "int", 0, "ptr*", brush)
        }
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", brush, "ptr", path)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", brush), DllCall("gdiplus\GdipDeletePath", "ptr", path)
    }
    ; Keeps the next boxes inside this strip, until called without values.
    Clip(x := "", y := 0, w := 0, h := 0) {
        if (x = "")
            DllCall("gdiplus\GdipResetClip", "ptr", this.g)
        else
            DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0)
    }
    ; align: 0 left, 1 centre, 2 right. A thin shadow keeps it readable on any background.
    Text(text, x, y, w, h, size, color, align := 0) {
        font := this.Font(size)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", font.format, "int", align)
        for i, c in [[1, 0xB0000000], [0, color]] {
            VarSetCapacity(rc, 16, 0), NumPut(x + c[1], rc, 0, "float"), NumPut(y + c[1] + size * 0.06, rc, 4, "float"), NumPut(w, rc, 8, "float"), NumPut(h, rc, 12, "float")
            DllCall("gdiplus\GdipCreateSolidFill", "uint", c[2], "ptr*", brush)
            DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", text, "int", -1, "ptr", font.font, "ptr", &rc, "ptr", font.format, "ptr", brush)
            DllCall("gdiplus\GdipDeleteBrush", "ptr", brush)
        }
    }
    Width(text, size) {
        font := this.Font(size), VarSetCapacity(rc, 16, 0), NumPut(4000, rc, 8, "float"), NumPut(400, rc, 12, "float"), VarSetCapacity(out, 16, 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", font.format, "int", 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", text, "int", -1, "ptr", font.font, "ptr", &rc, "ptr", font.format, "ptr", &out, "ptr", 0, "ptr", 0)
        return Ceil(NumGet(out, 8, "float"))
    }
    Font(size) {
        static made := {}
        key := Opt.Font "|" Opt.Bold "|" Round(size, 1)
        if !made.HasKey(key) {
            family := 0
            for i, name in [Opt.Font, "Segoe UI", "Arial"]
                if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", name, "ptr", 0, "ptr*", family)
                    break
            style := Opt.Bold ? 1 : 0
            if DllCall("gdiplus\GdipCreateFont", "ptr", family, "float", size, "int", style, "int", 2, "ptr*", font)     ; some fonts have no bold or no normal
                DllCall("gdiplus\GdipCreateFont", "ptr", family, "float", size, "int", !style, "int", 2, "ptr*", font)
            DllCall("gdiplus\GdipCreateStringFormat", "int", 0x5000, "int", 0, "ptr*", format)      ; one line, never cut off
            DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", format, "int", 1)
            made[key] := {font: font, format: format}
        }
        return made[key]
    }
}
Rgb(id, alpha := 255) {
    hex := "0x" . Opt[id]
    return alpha << 24 | hex
}
; Mixes a colour with white (amount > 0) or black (amount < 0), in percent.
Shade(color, amount) {
    out := color & 0xFF000000, to := amount > 0 ? 255 : 0
    for i, shift in [16, 8, 0]
        c := color >> shift & 255, out |= Round(c + (to - c) * Abs(amount) / 100) << shift
    return out
}

; ---------- parts on the screen ----------

class PartWindow {      ; not "Part": names ignore case, a variable called part would replace the class
    at := "", key := "", shown := false, dragging := false, hidden := false, trail := -1, tHit := 0, tTrail := 0

    __New(def) {
        this.id := def.id, name := "mo" def.id
        Gui %name%:New, +AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x8000000 +E0x20 -DPIScale +Hwndhwnd, % "MO " def.id
        this.hwnd := hwnd
    }
    Get(name) {
        return Opt[this.id name]
    }
    Hide() {
        if this.shown
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 0), this.shown := false, this.at := ""
    }
    ; x, y = the place it has with an offset of 0, on the screen; area = the game window. key = what it shows;
    ; it is only drawn again when that changes.
    Paint(x, y, w, h, k, area, key, data) {
        if this.dragging
            return
        this.ax := x, this.ay := y, this.k := k
        x := Round(x + this.Get("X") * k), y := Round(y + this.Get("Y") * k), w := Max(8, Round(w)), h := Max(8, Round(h))
        key .= "|" w "x" h
        if (key == this.key && x "," y = this.at)
            return
        if (key != this.key) {
            this.key := key
            if (!this.canvas || this.canvas.w != w || this.canvas.h != h)
                this.canvas := new Canvas(w, h)
            this.canvas.Clear(), Hud["Draw" (this.id = "St" ? "Hp" : this.id = "Fm2" ? "Fm1" : this.id = "State" ? "Mouse" : this.id)](this, this.canvas, data)
            DllCall("gdiplus\GdipFlush", "ptr", this.canvas.g, "int", 1)
        }
        ; The macro reads the bars and the hotbar from the screen. A part on top of them is left out of screen
        ; pictures, so it cannot be mistaken for them (recordings do not show it there either).
        over := y + h > area.hotbar || (x < area.x + area.w * 0.35 && y < area.y + area.h * 0.35)
        if (over != this.hidden)
            this.hidden := over, DllCall("SetWindowDisplayAffinity", "ptr", this.hwnd, "uint", over ? 0x11 : 0)
        VarSetCapacity(pt, 8, 0), NumPut(x, pt, 0, "int"), NumPut(y, pt, 4, "int")
        VarSetCapacity(sz, 8, 0), NumPut(w, sz, 0, "int"), NumPut(h, sz, 4, "int"), VarSetCapacity(from, 8, 0)
        DllCall("UpdateLayeredWindow", "ptr", this.hwnd, "ptr", 0, "ptr", &pt, "ptr", &sz, "ptr", this.canvas.shot.dc, "ptr", &from, "uint", 0, "uint*", 0x1FF0000, "uint", 2)
        this.at := x "," y
        if !this.shown
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 8), this.shown := true
    }
}

class Hud {
    static parts := "", moving := false, stale := true, look := 0

    Hide() {
        for id, p in this.parts
            p.Hide()
    }
    ; view "" = sample texts. slots = hotbar position inside the game window, if known.
    Update(area, slots, view, now) {
        if !this.parts {
            this.parts := {}
            for i, def in Parts
                this.parts[def.id] := new PartWindow(def)
        }
        if this.stale
            this.stale := false, this.look += 1      ; part of every key, so everything is drawn again
        k := area.h / 1080
        g := slots ? slots : {x0: area.w / 2 - 346 * k, pitch: 69.2 * k, w: 62 * k, top: area.h - 101 * k, n: 10}
        area.hotbar := area.y + g.top - 2
        for i, def in Parts {
            id := def.id, p := this.parts[id]
            if (p.Get("Show") && (Opt.HudOn || !view))
                this[id](p, view, now, g, area, k)
            else
                p.Hide()
        }
    }
    Put(p, g, area, k, w, h, key, data) {
        p.Paint(area.x + Round(g.x0), area.y + g.top, w, h, k, area, this.look " " Round(k, 3) " " key, data)
    }

    Hp(p, view, now, g, area, k) {
        this.Bar(p, view ? Hp : 0.72, view, now, g, area, k)
    }
    St(p, view, now, g, area, k) {
        this.Bar(p, view ? St : 0.9, view, now, g, area, k)
    }
    Bar(p, val, view, now, g, area, k) {
        w := p.Get("W") * k
        ; What was just lost stays visible for a moment, then shrinks away.
        if (!Opt.Trail || val < 0 || p.trail < val || !view)
            p.trail := val < 0 || view ? val : val + 0.1
        else if (val < p.val - 0.004)
            p.tHit := now
        else if (now - p.tHit > 350)
            p.trail := Max(val, p.trail - (now - p.tTrail) * 0.0006)
        p.val := val, p.tTrail := now
        text := val < 0 ? "--" : Round(val * 100) "%"
        this.Put(p, g, area, k, w, p.Get("H") * k, text " " Round(val * w) " " Round(p.trail * w), {val: val, trail: p.trail, text: text, k: k})
    }
    DrawHp(p, c, d) {
        r := Opt.Corner * d.k, pad := Max(1, Round(2 * d.k)), w := c.w - pad * 2, h := c.h - pad * 2, ri := Max(0, r - pad)
        c.Box(0, 0, c.w, c.h, r, Rgb("BackColor", Round(Opt.Opacity * 2.55)))
        c.Box(pad, pad, w, h, ri, 0x16FFFFFF)
        if (d.trail > d.val)
            c.Clip(pad, 0, w * d.trail, c.h), c.Box(pad, pad, w, h, ri, 0xC8F2F3F4), c.Clip()
        if (d.val > 0) {
            color := Rgb(p.id (d.val * 100 <= Opt.LowAt ? "Color2" : "Color"))
            c.Clip(pad, 0, w * d.val, c.h), c.Box(pad, pad, w, h, ri, Shade(color, 14), Shade(color, -16))
            c.Box(pad, pad, w, Max(1, Round(h * 0.12)), 0, 0x38FFFFFF), c.Clip()
        }
        size := Min(p.Get("Size") * d.k * 4 / 3, c.h * 0.8), in := Round(6 * d.k)
        c.Text(p.Get("Label"), in, 0, c.w - in * 2, c.h, size, Rgb("TextColor"), 0)
        c.Text(d.text, in, 0, c.w - in * 2, c.h, size, Rgb("TextColor"), 2)
    }

    Fm1(p, view, now, g, area, k) {
        this.Fm(p, view ? view.fm1 : "", now, "hit 3.2 / miss 11.2", g, area, k)
    }
    Fm2(p, view, now, g, area, k) {
        this.Fm(p, view ? view.fm2 : "", now, "ready", g, area, k)
    }
    Fm(p, cd, now, sample, g, area, k) {
        text := cd ? cd.Text(now) : sample, busy := cd ? cd.shown : sample != "ready"
        this.Put(p, g, area, k, p.Get("W") * k, p.Get("H") * k, busy " " text, {text: text, busy: busy, k: k})
    }
    DrawFm1(p, c, d) {
        this.Back(c, 0, c.w, d.k), size := Min(p.Get("Size") * d.k * 4 / 3, c.h * 0.8), in := Round(6 * d.k)
        c.Text(p.Get("Label"), in, 0, c.w - in * 2, c.h, size, Rgb("TextColor"), 0)
        c.Text(d.text, in, 0, c.w - in * 2, c.h, size, Rgb(p.id (d.busy ? "Color2" : "Color")), 2)
    }
    Back(c, x, w, k) {
        if (!Opt.BackOff || this.moving)
            c.Box(x, 0, w, c.h, Opt.Corner * k, Rgb("BackColor", Round(Opt.Opacity * 2.55)))
    }

    Cd(p, view, now, g, area, k) {
        num := "{:." Opt.Decimals "f}", key := g.n " ", cells := []
        Loop % g.n {
            if view {
                left := view.cds[A_Index].Left(now)
                ; Slots that never had a cooldown (food, weights) stay blank.
                text := left < 0 ? "..." : left > 0 ? Format(num, left / 1000) : view.cds[A_Index].total ? p.Get("Label") : ""
            } else
                left := Mod(A_Index, 2) * A_Index * 1234, text := left ? Format(num, left / 1000) : p.Get("Label")
            cells.Push({text: text, busy: left != 0}), key .= text (left != 0) ","
        }
        size := p.Get("Size") * k * 4 / 3
        this.Put(p, g, area, k, g.pitch * (g.n - 1) + g.w, size * 1.5, key, {cells: cells, pitch: g.pitch, w: g.w, size: size, k: k})
    }
    DrawCd(p, c, d) {
        for i, cell in d.cells {
            if (cell.text = "")
                continue
            x := Round((i - 1) * d.pitch), this.Back(c, x, d.w, d.k)
            c.Text(cell.text, x - 10, 0, d.w + 20, c.h, d.size, Rgb(cell.busy ? "CdColor2" : "CdColor"), 1)
        }
    }

    State(p, view, now, g, area, k) {
        if (view && !Paused)
            return p.Hide()
        this.Label(p, p.Get("Label"), area.x + Round(g.x0), area.y + g.top, area, k)
    }
    Mouse(p, view, now, g, area, k) {
        text := view ? TipText(now) : p.Get("Label") " 700 ms"
        if (text = "")
            return p.Hide()
        if view
            MouseGetPos x, y
        else
            x := area.x + area.w // 2, y := area.y + area.h // 2
        this.Label(p, text, x, y, area, k)
    }
    ; A small box that fits its text.
    Label(p, text, x, y, area, k) {
        size := p.Get("Size") * k * 4 / 3, key := this.look " " Round(k, 3) " " text
        if (key != p.labelKey) {
            if !this.ruler
                this.ruler := new Canvas(8, 8)
            p.labelKey := key, p.lines := StrSplit(text, "`n"), p.wide := 0
            for i, line in p.lines
                p.wide := Max(p.wide, this.ruler.Width(line, size))
        }
        p.Paint(x, y, p.wide + 10 * k, size * 1.4 * p.lines.Length() + 4 * k, k, area, key, {lines: p.lines, size: size, k: k})
    }
    DrawMouse(p, c, d) {
        this.Back(c, 0, c.w, d.k), h := (c.h - 4 * d.k) / d.lines.Length()
        for i, line in d.lines
            c.Text(line, 5 * d.k, 2 * d.k + (i - 1) * h, c.w - 10 * d.k, h, d.size, Rgb(p.id "Color"), 0)
    }

    Move(on) {
        this.moving := on, this.stale := true
        for id, p in this.parts {
            name := "mo" id
            Gui % name ":" (on ? "-" : "+") "E0x20"
        }
    }
    Find(hwnd) {
        for id, p in this.parts
            if (p.hwnd = hwnd)
                return p
    }
}
PartGrabbed(wp, lp, msg, hwnd) {
    if (Hud.moving && (p := Hud.Find(hwnd))) {
        p.dragging := true
        PostMessage 0xA1, 2,,, ahk_id %hwnd%      ; lets Windows drag it like a title bar
    }
}
PartDropped(wp, lp, msg, hwnd) {
    p := Hud.Find(hwnd)
    if (!p || !p.dragging)
        return
    VarSetCapacity(rc, 16, 0), DllCall("GetWindowRect", "ptr", hwnd, "ptr", &rc)
    p.dragging := false, p.at := ""
    SetOpt(p.id "X", (NumGet(rc, 0, "int") - p.ax) / p.k), SetOpt(p.id "Y", (NumGet(rc, 4, "int") - p.ay) / p.k)
    Settings.Push()
}

; ---------- settings window ----------

; The page itself is mo_menu.html. It calls MenuCall; Push() sends it everything it shows.
class Settings {
    static hwnd := 0, picking := ""

    IsOpen() {
        return this.hwnd && DllCall("IsWindowVisible", "ptr", this.hwnd)
    }
    Show() {
        if !this.hwnd
            this.Make()
        this.Push()
        Gui MoMenu:Show, w780 h580, Super Special Anvers MO Macro
        this.Push()      ; again, now that it is visible: the Screen check page starts then
    }
    Close() {
        Hud.Move(false), CheckOpen(false), Share := ""
        Gui MoMenu:Hide
    }
    Make() {
        global MenuPage
        if !FileExist(A_ScriptDir "\files\mo_menu.html") {
            MsgBox 48, Super Special Anvers MO Macro, mo_menu.html is missing. It has to be in the "files" folder next to the macro.
            Exit
        }
        Gui MoMenu:New, -DPIScale +Hwndhwnd +LabelMoMenu -MaximizeBox, Super Special Anvers MO Macro
        Gui MoMenu:Margin, 0, 0
        Gui MoMenu:Color, 121418
        Gui MoMenu:Add, ActiveX, x0 y0 w780 h580 vMenuPage, Shell.Explorer
        this.hwnd := hwnd
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 20, "int*", 1, "uint", 4)     ; dark title bar
        MenuPage.Silent := true
        MenuPage.Navigate(A_ScriptDir "\files\mo_menu.html")
        while (MenuPage.ReadyState != 4 || MenuPage.Busy)
            Sleep 10
        MenuPage.Document.parentWindow.ahk := Func("MenuCall")
    }
    Push() {
        global MenuPage
        if this.hwnd
            MenuPage.Document.parentWindow.load(this.Json())
    }
    Json() {
        t := "{""opt"":{"
        for id, val in Opt
            t .= Quote(id) ":" Quote(val) ","
        t := RTrim(t, ",") "},""moving"":" (Hud.moving ? 1 : 0) ",""picking"":" Quote(this.picking) ",""features"":["
        for i, f in Features
            t .= "{""id"":" Quote(f.id) ",""name"":" Quote(f.name) ",""gap"":" Quote(f.gap) ",""note"":" Quote(f.note) ",""key"":" Quote(this.KeyName(Acts[f.id])) "},"
        t := RTrim(t, ",") "],""parts"":["
        for i, p in Parts
            t .= "{""id"":" Quote(p.id) ",""name"":" Quote(p.name) ",""box"":" (p.w ? 1 : 0) ",""two"":" (p.color2 != "" ? 1 : 0) "},"
        t := RTrim(t, ",") "],""keys"":["
        for i, act in Actions
            t .= "{""id"":" Quote(act.id) ",""name"":" Quote(act.name) ",""group"":" Quote(act.group) ",""key"":" Quote(this.KeyName(act)) ",""game"":" Quote(NiceKey(act.send)) "},"
        return RTrim(t, ",") "],""macros"":" MacrosJson() ",""rules"":" RulesJson() ",""profiles"":" ProfilesJson() ",""profile"":" Quote(Profile) ",""version"":" VERSION ",""update"":" Quote(UPDATE_URL = "" ? "" : Upd.text = "" ? "Looks for a new version at every start" : Upd.text) ",""news"":" NewsJson() ",""undo"":" UndoVersion() ",""share"":" Quote(Share) ",""check"":" (Check.on ? 1 : 0) "}"
    }
    KeyName(act) {
        return act.key != "" ? NiceKey(act.key) : act.id = "AutoM1" && UsesRealM1() ? "Left click" : ""
    }
}
MoMenuClose() {
    Settings.Close()
    return true
}
MoMenuEscape() {
    Settings.Close()
}
Quote(text) {
    text := StrReplace(StrReplace(text, "\", "\\"), """", "\""")
    return """" text """"
}
NiceKey(key) {
    static names := {LButton: "Left click", RButton: "Right click", MButton: "Middle click", XButton1: "Mouse 4", XButton2: "Mouse 5"}
    return names.HasKey(key) ? names[key] : StrLen(key) = 1 ? Format("{:U}", key) : key
}

; Called by the page. Work that waits for the user runs in a timer, so the page is not blocked.
MenuCall(what, id := "", val := "") {
    if (what = "check") {
        CheckOpen(val = 1)
        return
    }
    if (what = "set" && Defs.HasKey(id))
        SetOpt(id, val), later := Func("PushMenu")
    else if (InStr(what, "macro") = 1 || InStr(what, "step") = 1)
        later := Func("EditMacro").Bind(what, id, val)
    else if (InStr(what, "rule") = 1)
        later := Func("EditRule").Bind(what, id, val)
    else if (InStr(what, "prof") = 1)
        later := Func("EditProfile").Bind(what, id, val)
    else if (what = "key" && (InStr(id, "r:") = 1 || Acts.HasKey(id) || InStr(id, "m:") = 1))
        later := Func("PickKey").Bind(id)
    else if (what = "color" && Defs[id].kind = "color")
        later := Func("PickColor").Bind(id)
    else if (what = "update")
        UpdateCheck(true), later := Func("PushMenu")
    else if (what = "undo")
        later := Func("UpdateUndo")
    else if (InStr(what, "code") = 1)
        later := Func("ShareEdit").Bind(what, id)
    else if (what = "move")
        Hud.Move(!Hud.moving), later := Func("PushMenu")
    else if (what = "reset")
        later := Func("ResetLook")
    else if (what = "close")
        later := Func("MoMenuEscape")
    if later
        SetTimer %later%, -10
}
PushMenu() {
    Settings.Push()
}
ResetLook() {
    for id, d in Defs
        if (d.sec = "Look")
            SetOpt(id, d.val)
    Settings.Push()
}
PickColor(id) {
    static custom, ready := 0
    if !ready
        VarSetCapacity(custom, 64, 255), ready := 1
    hex := "0x" . Opt[id], c := hex + 0, p := A_PtrSize, VarSetCapacity(cc, p * 9, 0)
    NumPut(p * 9, cc, 0, "uint"), NumPut(Settings.hwnd, cc, p, "ptr"), NumPut((c & 255) << 16 | c & 0xFF00 | c >> 16, cc, p * 3, "uint")
    NumPut(&custom, cc, p * 4, "ptr"), NumPut(3, cc, p * 5, "uint")     ; start with this colour, fully opened
    if DllCall("comdlg32\ChooseColorW", "ptr", &cc)
        c := NumGet(cc, p * 3, "uint"), SetOpt(id, Format("{:06X}", (c & 255) << 16 | c & 0xFF00 | c >> 16)), Settings.Push()
}
PickKey(id) {
    if (Settings.picking != "")
        return
    Settings.picking := id, Settings.Push()
    KeyWait LButton
    hook := InputHook("L0 T6"), hook.KeyOpt("{All}", "E"), hook.Start(), key := ""
    while (hook.InProgress && key = "") {
        for i, btn in ["LButton", "RButton", "MButton", "XButton1", "XButton2"]
            if IsDown(btn)
                key := btn
        Sleep 10
    }
    hook.Stop(), key2 := ""
    if (key = "" && hook.EndReason = "EndKey")
        key := hook.EndKey
    ; A macro can start with two keys: look for another one until the first is let go.
    if (key != "" && key != "Escape" && InStr(id, "m:") = 1 && StrSplit(id, ":").Length() = 2) {
        hook := InputHook("L0 T6"), hook.KeyOpt("{All}", "E"), hook.KeyOpt("{" key "}", "-E +S"), hook.Start()
        while (hook.InProgress && key2 = "" && IsDown(key)) {
            for i, btn in ["LButton", "RButton", "MButton", "XButton1", "XButton2"]
                if (btn != key && IsDown(btn))
                    key2 := btn
            Sleep 10
        }
        hook.Stop()
        if (key2 = "" && hook.EndReason = "EndKey")
            key2 := hook.EndKey
    }
    if (key != "")
        SetKey(id, key, key2)
    Settings.picking := "", Settings.Push()
}
; id = an action, "r:1" = the key of rule 1, "m:1" = the key of macro 1, "m:1:2" = the key of its step 2.
SetKey(id, key, key2 := "") {
    key := key = "Escape" ? "" : key, part := StrSplit(id, ":")
    if (part[1] = "r") {
        if Rules[part[2]]
            Rules[part[2]].key := key, SaveRules()
        return
    }
    m := part.Length() > 1 ? Macros[part[2]] : ""
    if part[3] {
        if (key != "" && m.steps[part[3]])
            m.steps[part[3]].arg := key, SaveMacros()
        return
    }
    for i, other in Macros
        if (key != "" && key2 = "" && other.key2 = "" && other.key = key)
            other.key := ""
    if m
        m.key := key, m.key2 := key2
    else if Acts.HasKey(id)
        Acts[id].key := key
    for i, act in Actions {     ; one key does one thing
        if (act.id != id && key != "" && key2 = "" && act.key = key)
            act.key := ""
        IniWrite % act.key, % KeyFile(act.id), Keys, % act.id
    }
    SaveMacros()
}
; The page only gets keys like Backspace, Tab and the arrows when they are handed over like this.
MenuKey(wp, lp, msg, hwnd) {
    global MenuPage
    static keep := ""
    if !Settings.hwnd
        return
    WinGetClass cls, ahk_id %hwnd%
    if (cls != "Internet Explorer_Server" || (GetKeyState("Ctrl") && !InStr("ACVXZ", Chr(wp))) || wp = 0x74)
        return
    p := A_PtrSize, VarSetCapacity(m, p * 4 + 16, 0)
    NumPut(hwnd, m, 0, "ptr"), NumPut(msg, m, p, "uint"), NumPut(wp, m, p * 2, "ptr"), NumPut(lp, m, p * 3, "ptr"), NumPut(A_EventInfo, m, p * 4, "uint")
    pipa := ComObjQuery(MenuPage, "{00000117-0000-0000-C000-000000000046}")
    done := DllCall(NumGet(NumGet(pipa + 0) + 5 * p), "ptr", pipa, "ptr", &m) = 0
    ObjRelease(pipa)
    if done
        return 0
}
