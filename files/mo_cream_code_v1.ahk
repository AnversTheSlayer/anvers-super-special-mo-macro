; The training engine, written in C#. mo_cream_v1.ahk compiles it with the compiler that is part of Windows; AutoHotkey itself only
; sees a comment. It is an .ahk file because the updater takes no other kinds.
; Ported from Cream's Macro (Mighty Rust 0.1.18), https://github.com/Cweamy/Mighty-Rust, under this licence:
;
; MIT License. Copyright (c) 2026 cream
; Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files
; (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge,
; publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do
; so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or
; substantial portions of the Software.
; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
; MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE
; FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
; CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
/*C#
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text; using System.Threading;
namespace Cream {
// Classes are written "sealed class", because publish.py takes "class" at the start of a line for an AutoHotkey class.

// ---------- windows ----------

public struct P {
    public int x, y;
    public P(int a, int b) { x = a; y = b; }
    public static bool operator ==(P a, P b) { return a.x == b.x && a.y == b.y; }
    public static bool operator !=(P a, P b) { return !(a == b); }
    public override bool Equals(object o) { return o is P && (P)o == this; }
    public override int GetHashCode() { return x * 4096 + y; }
}
[StructLayout(LayoutKind.Sequential)] struct Rc { public int l, t, r, b; }
[StructLayout(LayoutKind.Sequential)] struct MouseIn { public int dx, dy; public uint data, flags, time; public UIntPtr extra; }
[StructLayout(LayoutKind.Sequential)] struct KeyIn { public ushort vk, scan; public uint flags, time; public UIntPtr extra; }
[StructLayout(LayoutKind.Explicit)] struct InUnion { [FieldOffset(0)] public MouseIn mi; [FieldOffset(0)] public KeyIn ki; }
[StructLayout(LayoutKind.Sequential)] struct Input { public uint type; public InUnion u; }
[StructLayout(LayoutKind.Sequential)] struct BmpInfo { public int size, w, h; public short planes, bits; public int comp, image, xp, yp, used, important, color; }

static class W {
    [DllImport("user32")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32")] public static extern short GetAsyncKeyState(int vk);
    [DllImport("user32")] public static extern bool ClientToScreen(IntPtr h, ref P p);
    [DllImport("user32")] public static extern IntPtr WindowFromPoint(P p);
    [DllImport("user32")] public static extern bool GetCursorPos(out P p);
    [DllImport("user32")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32")] public static extern int GetSystemMetrics(int i);
    [DllImport("user32")] public static extern bool GetClientRect(IntPtr h, out Rc r);
    [DllImport("user32")] public static extern uint MapVirtualKeyW(uint code, uint kind);
    [DllImport("user32")] public static extern uint SendInput(uint n, Input[] list, int size);
    [DllImport("user32")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32")] public static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("user32")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
    [DllImport("user32")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    [DllImport("gdi32")] public static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32")] public static extern IntPtr CreateDIBSection(IntPtr dc, ref BmpInfo i, uint use, out IntPtr bits, IntPtr sec, uint off);
    [DllImport("gdi32")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32")] public static extern bool BitBlt(IntPtr d, int x, int y, int w, int h, IntPtr s, int sx, int sy, uint op);
    [DllImport("gdi32")] public static extern bool PatBlt(IntPtr d, int x, int y, int w, int h, uint op);
    [DllImport("gdi32")] public static extern bool GdiFlush();
    [DllImport("kernel32")] public static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32")] public static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] public static extern bool QueryFullProcessImageNameW(IntPtr h, uint f, StringBuilder s, ref int n);
    [DllImport("winmm")] public static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm")] public static extern uint timeEndPeriod(uint ms);

    public const int CTRL = 0x11, ALT = 0x12, SHIFT = 0x10, LWIN = 0x5B, RWIN = 0x5C, LB = 1, RB = 2, ESC = 0x1B, SPACE = 0x20;
    public const uint MOVE = 1, LDOWN = 2, LUP = 4, RDOWN = 8, RUP = 16, ABS = 0x8000, UP = 2, SCAN = 8, EXT = 1;
    public static string Exe = "RobloxPlayerBeta.exe";      // only the tests use another one

    public static bool Down(int vk) { return GetAsyncKeyState(vk) < 0; }
    public static bool Front(IntPtr g) { return GetForegroundWindow() == g; }
    public static bool Over(P p, IntPtr g) { return WindowFromPoint(p) == g; }
    static uint seenPid; static bool seenOk;
    public static bool IsPlayer(IntPtr h) {
        uint pid; GetWindowThreadProcessId(h, out pid);
        if (pid == 0) return false;
        if (pid == seenPid) return seenOk;
        IntPtr p = OpenProcess(0x1000, false, pid);
        if (p == IntPtr.Zero) return false;
        StringBuilder s = new StringBuilder(1024); int n = 1024;
        bool ok = QueryFullProcessImageNameW(p, 0, s, ref n); CloseHandle(p);
        seenOk = ok && string.Equals(System.IO.Path.GetFileName(s.ToString()), Exe, StringComparison.OrdinalIgnoreCase);
        seenPid = pid;
        return seenOk;
    }
    public static bool RightSize(IntPtr g) { Rc r; return GetClientRect(g, out r) && r.r == 800 && r.b == 599; }
    public static bool Ready(IntPtr g) {
        return Front(g) && !IsIconic(g) && IsPlayer(g) && !Down(CTRL) && !Down(ALT) && !Down(LWIN) && !Down(RWIN) && !Down(LB) && !Down(RB);
    }

    // The mark that AutoHotkey puts on its own input. The macro's hotkeys then ignore what the training presses.
    static readonly UIntPtr Mark = new UIntPtr(0xFFC3D44Fu);
    static readonly Dictionary<int, Input> held = new Dictionary<int, Input>();
    static readonly int Size = Marshal.SizeOf(typeof(Input));
    public static Input MouseEvent(uint flags, int dx, int dy) {
        Input i = new Input(); i.type = 0; i.u.mi.flags = flags; i.u.mi.dx = dx; i.u.mi.dy = dy; i.u.mi.extra = Mark; return i;
    }
    public static Input KeyEvent(int vk, bool down) {
        Input i = new Input(); i.type = 1; i.u.ki.scan = (ushort)MapVirtualKeyW((uint)vk, 0); i.u.ki.extra = Mark;
        i.u.ki.flags = SCAN | (vk == 0x26 || vk == 0x28 ? EXT : 0) | (down ? 0 : UP); return i;
    }
    // Remembers the keys it holds, so that a stop can let go of every one of them.
    public static int Batch(params Input[] list) {
        int n = (int)SendInput((uint)list.Length, list, Size);
        for (int i = 0; i < n; i++) {
            if (list[i].type != 1) continue;
            KeyIn k = list[i].u.ki; int id = k.scan | (int)(k.flags & EXT) << 16;
            if ((k.flags & UP) != 0) held.Remove(id); else held[id] = list[i];
        }
        return n;
    }
    public static bool Send(Input i) { return Batch(i) == 1; }
    public static bool Mouse(uint flags) { return Send(MouseEvent(flags, 0, 0)); }
    public static bool Move(int dx) { return Send(MouseEvent(MOVE, dx, 0)); }
    public static bool Key(int vk, bool down) { return Send(KeyEvent(vk, down)); }
    public static void ReleaseKeys() {
        List<Input> ups = new List<Input>(held.Values); ups.Reverse();
        foreach (Input k in ups) { Input u = k; u.u.ki.flags |= UP; Send(u); }
    }
    static int Norm(int p, int size) { return p < 0 || p >= size ? -1 : (int)(((long)p * 2 + 1) * 32768 / size); }
    public static bool MoveTo(P p) {
        int x = Norm(p.x, GetSystemMetrics(0)), y = Norm(p.y, GetSystemMetrics(1));
        return x >= 0 && y >= 0 && Send(MouseEvent(ABS | MOVE, x, y));
    }
    public static P Origin(IntPtr g) { P p = new P(0, 0); ClientToScreen(g, ref p); return p; }
}

static class Clock {
    static readonly System.Diagnostics.Stopwatch watch = System.Diagnostics.Stopwatch.StartNew();
    public static long Now { get { return watch.ElapsedMilliseconds; } }
}

static class U {
    public static int Bits(uint v) { int n = 0; while (v != 0) { v &= v - 1; n++; } return n; }
    public static int Bits(ulong v) { return Bits((uint)v) + Bits((uint)(v >> 32)); }
    public static int Max(int a, int b, int c) { return Math.Max(a, Math.Max(b, c)); }
    public static int Min(int a, int b, int c) { return Math.Min(a, Math.Min(b, c)); }
    public static bool In(int v, int lo, int hi) { return v >= lo && v <= hi; }
    public static int Clamp(int v, int lo, int hi) { return v < lo ? lo : v > hi ? hi : v; }
    public static int Round(double v) { return (int)Math.Round(v, MidpointRounding.AwayFromZero); }
}

// ---------- pictures of the game, always 800 x 599 ----------

struct C { public int r, g, b; public C(int x, int y, int z) { r = x; g = y; b = z; } public int Hi { get { return U.Max(r, g, b); } } public int Lo { get { return U.Min(r, g, b); } } }
struct Slot { public P at; public bool selected, empty, stack; public bool Hidden { get { return at.x < 0; } } }

sealed class View {
    public int percent; public List<Slot> slots = new List<Slot>(); public bool inventory; public List<P> stacks = new List<P>();
    public static Slot Gone { get { Slot s = new Slot(); s.at = new P(-1, -1); s.empty = true; return s; } }
    // Hides the first keys from the food logic. The style on key 1 can be put back after food, but never filled.
    public View Reserve(int count) {
        View v = new View(); v.percent = percent; v.inventory = inventory; v.stacks = stacks; v.slots = new List<Slot>(slots);
        for (int k = 0; k < Math.Min(count, slots.Count); k++)
            if (!(count == 2 && k == 0 && !slots[k].empty && !slots[k].stack)) v.slots[k] = Gone;
        return v;
    }
    public int Equipped { get { return slots.FindIndex(delegate(Slot s) { return s.selected; }); } }
    public int Food(int mode) { for (int i = Eat.First(mode); i < slots.Count; i++) if (slots[i].stack) return i; return -1; }
    public int Free(int mode) { for (int i = Eat.First(mode); i < slots.Count; i++) if (slots[i].empty && !slots[i].Hidden) return i; return -1; }
    public bool Stack(int i) { return i >= 0 && i < slots.Count && slots[i].stack; }
    public bool Occupied(int i) { return i < slots.Count && !slots[i].Hidden && !slots[i].empty; }
}

sealed class Frame {
    public int[] d; public bool crop;      // crop = only the middle was copied
    public Frame(int[] data) { d = data; }
    public Frame() { d = new int[800 * 599]; }
    public C At(int x, int y) { int p = d[y * 800 + x]; return new C(p >> 16 & 255, p >> 8 & 255, p & 255); }
    public int Count(int x, int y, int w, int h, Predicate<C> test) {
        int n = 0;
        for (int j = y; j < y + h; j++) for (int i = x; i < x + w; i++) if (test(At(i, j))) n++;
        return n;
    }

    // Hunger: the orange fill and the gray track between two black outlines. -1 = not readable.
    public int Meter() {
        Predicate<C> black = delegate(C c) { return c.Hi < 26; };
        if (Count(18, 130, 106, 1, black) < 91 || Count(18, 141, 106, 1, black) < 88) return -1;
        int[] s = new int[3];
        for (int i = 0; i < 3; i++) {
            int end = 10, bad = 0;
            for (int x = 10; x < 135; x++) {
                C c = At(x, 135 + i);
                if (c.r >= 175 && c.g >= 105 && c.r > c.b + 80 && c.g > c.b + 40) { if (x - end > 3) return -1; end = x + 1; }
                else if (!U.In(c.r, 45, 84) || Math.Abs(c.r - c.g) + Math.Abs(c.g - c.b) > 8) bad++;
            }
            if (bad > 6) return -1;
            s[i] = ((end - 10) * 100 + 62) / 125;
        }
        Array.Sort(s);
        return s[2] - s[0] > 3 ? -1 : s[1];
    }
    // HP bar width in pixels of 238. -1 = not readable.
    public int Health() {
        int[] bars = new int[3];
        for (int i = 0; i < 3; i++) {
            int end = 18, bad = 0;
            for (int x = 18; x < 256; x++) {
                C c = At(x, 108 + i * 2);
                if (c.g > 86 && c.g > c.b + 34 && Math.Max(c.r, c.g) > 145 && c.b < 96) { if (x - end > 4) return -1; end = x + 1; }
                else if (!(U.In(c.r, 30, 86) && Math.Abs(c.r - c.g) + Math.Abs(c.g - c.b) < 10 || U.In(c.r, 80, 180) && Math.Abs(c.g - c.b) < 8 && Math.Abs(c.g * 5 - c.r * 2) < 45)) bad++;
            }
            if (bad > 10) return -1;
            bars[i] = end - 18;
        }
        Array.Sort(bars);
        return HealthPct(bars[2]) - HealthPct(bars[0]) <= 2 ? bars[1] : -1;
    }
    public static int HealthPct(int w) { return (w * 100 + 119) / 238; }
    // Stamina bar width in pixels of 232, three of five rows have to agree. -1 = not readable.
    public int Stamina() {
        List<int> rows = new List<int>();
        for (int y = 121; y < 126; y++) {
            int end = 18, bad = 0; bool ok = true;
            for (int x = 18; x < 250 && ok; x++) {
                C c = At(x, y);
                if (c.b >= 145 && c.b > c.g + 25 && c.g > c.r + 30) { if (x - end > 4) ok = false; end = x + 1; }
                else if (!(U.In(c.r, 32, 88) && Math.Abs(c.r - c.g) + Math.Abs(c.g - c.b) <= 10) && ++bad > 8) ok = false;
            }
            if (ok) rows.Add(end - 18);
        }
        if (rows.Count == 0) return -1;
        rows.Sort(); int mid = rows[rows.Count / 2], same = 0;
        foreach (int v in rows) if (Math.Abs(v - mid) <= 3) same++;
        return same >= 3 ? mid : -1;
    }
    public int StaminaPct() { int w = Stamina(); return w < 0 ? -1 : w * 100 / 232; }
    // The red name plate means combat. Gives the HP, -1 = the bars are not readable.
    public int Combat(out bool red) {
        red = Stripe(90) > 94 && Stripe(98) > 80;
        int w = Health(); return w > 3 ? HealthPct(w) : -1;
    }
    int Stripe(int y) {
        return Count(20, y, 132, 1, delegate(C c) { return U.In(c.r, 85, 185) && Math.Abs(c.g - c.b) < 9 && Math.Abs(5 * c.g - 2 * c.r) < 40; });
    }

    static bool Gray(C c) { return U.In(c.r, 32, 46) && Math.Abs(c.r - c.g) + Math.Abs(c.g - c.b) <= 6; }
    static bool Yellow(C c) { return U.In(c.r, 57, 110) && c.g > c.b + 18 && c.r > c.g + 7 && c.b < 43; }
    static bool Digit(C c) { return c.Lo > 145; }
    static bool Gold(C c) { return c.r > 140 && c.g > 85 && c.r > c.b + 50 && c.r > c.g + 12; }
    // Eight rows of the number on a slot, in the order 1 to 9, 0.
    public static readonly byte[][] Numbers = {
        new byte[] {7, 6, 6, 6, 6, 6, 6, 6}, new byte[] {14, 31, 16, 24, 12, 12, 6, 63}, new byte[] {31, 24, 12, 28, 24, 16, 31, 14}, new byte[] {24, 8, 12, 22, 54, 127, 48, 48},
        new byte[] {30, 6, 2, 30, 24, 48, 31, 30}, new byte[] {60, 30, 2, 31, 55, 50, 54, 28}, new byte[] {63, 59, 19, 24, 24, 12, 12, 4}, new byte[] {30, 54, 50, 30, 50, 35, 54, 30},
        new byte[] {14, 27, 51, 51, 62, 48, 26, 14}, new byte[] {28, 62, 50, 35, 35, 50, 62, 28}};
    public int SlotKey(int c) {
        uint[] ink = new uint[12]; uint cols = 0;
        for (int y = 0; y < 12; y++) { for (int x = 0; x < 12; x++) if (Digit(At(c - 30 + x, 499 + y))) ink[y] |= 1u << x; cols |= ink[y]; }
        int top = Array.FindIndex(ink, delegate(uint r) { return r != 0; }), left = 0;
        if (top < 0) return -1;
        while ((cols >> left & 1) == 0) left++;
        if (top + 8 > 12 || cols >> left > 255) return -1;
        for (int k = 0; k < 10; k++) {
            int diff = 0;
            for (int j = 0; j < 8; j++) diff += U.Bits((ink[top + j] >> left & 255) ^ Numbers[k][j]);
            if (diff <= 4) return k;
        }
        return -1;
    }
    bool Ground(int c, Predicate<C> test) {
        int hits = Count(c - 21, 510, 43, 6, test);
        return hits >= 200 || (hits >= 125 && Count(c - 16, 501, 37, 7, test) >= 240);
    }
    bool ReadSlot(int c, out Slot s) {
        s = new Slot();
        if (Count(c - 30, 499, 12, 12, Digit) < 6) return false;
        s.selected = Ground(c, Yellow);
        if (!s.selected && !Ground(c, Gray)) return false;
        s.at = new P(c, 525); s.stack = Count(c - 15, 533, 31, 19, Gold) >= 8;
        s.empty = !s.selected && !s.stack && Count(c - 28, 515, 56, 21, Gray) > 1150 && Count(c - 28, 515, 56, 21, Digit) == 0;
        return true;
    }
    bool MaybeTile(int c) {
        return Count(c - 22, 544, 45, 7, delegate(C p) { return Gray(p) || Yellow(p); }) > 240 && (Count(c - 30, 499, 12, 12, Digit) >= 3 || Count(c - 23, 513, 46, 22, Digit) >= 5);
    }
    // A covered slot can defeat the exact reader. Never take that for an empty hotbar.
    public bool MaybeHotbar() { for (int i = 0; i < 19; i++) if (MaybeTile(U.Round(399.5 + (i - 9) * 34.6))) return true; return false; }
    public View Hotbar() {
        View v = new View();
        for (int n = 10; n > 0; n--) {
            List<Slot> list = new List<Slot>(); Slot s;
            for (int i = 0; i < n && ReadSlot(U.Round(399.5 + (2 * i + 1 - n) * 34.6), out s); i++) list.Add(s);
            if (list.Count == n) { v.slots = list; break; }
        }
        v.inventory = v.slots.Count == 10 && Count(87, 171, 40, 9, Gray) > 320;
        if (v.slots.Count > 0 && v.slots.Count < 10) {
            if (MaybeTile(v.slots[0].at.x - 69) || MaybeTile(v.slots[v.slots.Count - 1].at.x + 69)) return new View();
            List<Slot> keyed = new List<Slot>();
            foreach (Slot tile in v.slots) {
                int key = SlotKey(tile.at.x);
                if (key < keyed.Count) return new View();
                while (keyed.Count < key) keyed.Add(View.Gone);
                keyed.Add(tile);
            }
            v.slots = keyed;
        }
        return v;
    }
    static readonly uint[] X12 = {0xe60, 0x184a, 0x84e, 0xc44, 0x64e, 0x1e4b}, X8 = {0xf00, 0x980, 0x19b2, 0xf9e, 0x198c, 0x188c, 0x199e, 0xf33};
    // The gold number on an inventory tile: 12, 8 or 0 for anything else.
    public int StackAt(int c, int y) {
        uint[] map = new uint[15]; int start = 15, shift = 24;
        for (int j = 0; j < 15; j++) for (int k = 0; k < 24; k++)
            if (Gold(At(c - 12 + k, y + 11 + j))) { map[j] |= 1u << k; start = Math.Min(start, j); shift = Math.Min(shift, k); }
        if (start == 15) return 0;
        int n = 15 - start, diff = 0; bool eight = n >= 8;
        for (int j = 0; j < n; j++) {
            uint row = map[start + j] >> shift;
            if (row != (j < 8 ? X8[j] : 0)) eight = false;
            diff += U.Bits(row ^ (j < 6 ? X12[j] : 0));
        }
        return eight ? 8 : n < 6 || diff > 6 ? 0 : 12;
    }
    public bool RefillOk(int mode, bool guarded, int key, P from, P to) {
        View v = Hotbar();
        if (!v.inventory) return false;
        if (guarded) v = v.Reserve(Eat.Start(mode, true));
        int i = v.Free(mode);
        return i >= 0 && i == key && v.slots[i].at == to && SlotKey(to.x) == i && StackAt(from.x, from.y) != 0;
    }
    public View Read() {
        int pct = Meter();
        if (pct < 0) return null;
        View v = Hotbar(); v.percent = pct;
        List<P> small = new List<P>();
        if (v.inventory)
            for (int row = 0; row < 5; row++) for (int col = 0; col < 10; col++) {
                int x = U.Round(108.5 + 65.5 * col), y = 190 + 62 * row;
                if (Count(x - 19, y - 18, 38, 8, Gray) <= 268) continue;
                int n = StackAt(x, y);
                if (n == 12) v.stacks.Add(new P(x, y)); else if (n == 8) small.Add(new P(x, y));
            }
        v.stacks.AddRange(small);
        return v;
    }
}

// Copies the game window. Each kind of picture reuses its memory, so a frame is only valid until the next one of its kind.
static class Cam {
    public sealed class Pic { public IntPtr dc, bits; public Frame f = new Frame(); }
    static Pic window, screen;
    public static Pic Make() {
        Pic p = new Pic(); p.dc = W.CreateCompatibleDC(IntPtr.Zero);
        BmpInfo i = new BmpInfo(); i.size = 40; i.w = 800; i.h = -599; i.planes = 1; i.bits = 32;
        W.SelectObject(p.dc, W.CreateDIBSection(p.dc, ref i, 0, out p.bits, IntPtr.Zero, 0));
        return p;
    }
    public static Func<Frame> Fake;      // the tests give pictures here
    // Only the window itself, also when something covers it.
    public static Frame Window(IntPtr g) {
        if (Fake != null) return Fake();
        if (W.IsIconic(g) || !W.RightSize(g)) return null;
        if (window == null) window = Make();
        if (!W.PatBlt(window.dc, 0, 0, 800, 599, 0x42) || !W.PrintWindow(g, window.dc, 3) || !W.GdiFlush()) return null;
        Marshal.Copy(window.bits, window.f.d, 0, 800 * 599);
        return window.f;
    }
    static readonly P[] Spots = {new P(32, 76), new P(768, 76), new P(128, 123), new P(400, 300), new P(400, 438), new P(32, 555), new P(768, 555)};
    public static bool Visible(IntPtr g) {
        if (W.IsIconic(g) || !W.Front(g) || !W.RightSize(g)) return false;
        P o = W.Origin(g);
        foreach (P s in Spots) if (!W.Over(new P(o.x + s.x, o.y + s.y), g)) return false;
        return true;
    }
    public static Frame Screen(IntPtr g) { return Screen(g, 0, 0, 800, 599); }
    // Faster, straight from the screen. Only while the game is in front and nothing covers it.
    public static Frame Screen(IntPtr g, int x, int y, int w, int h) {
        if (Fake != null) return Fake();
        if (!Visible(g)) return null;
        if (screen == null) screen = Make();
        P o = W.Origin(g); IntPtr dc = W.GetDC(IntPtr.Zero);
        bool ok = W.BitBlt(screen.dc, x, y, w, h, dc, o.x + x, o.y + y, 0xCC0020); W.ReleaseDC(IntPtr.Zero, dc);
        if (!ok || !W.GdiFlush()) return null;
        for (int j = y; j < y + h; j++) Marshal.Copy(IntPtr.Add(screen.bits, (j * 800 + x) * 4), screen.f.d, j * 800 + x, w);
        screen.f.crop = w < 800 || h < 599;
        return screen.f;
    }
}

// ---------- one press, click or drag, spread over many short looks ----------

sealed class Press {
    enum Step { KeyUp, MouseUp, Nudge, Return, Aim, Down, Drag, Release, Restore, Done }
    enum Buy { Preview, Tool, Button }
    Step step; long due; P saved, from, to; bool drag, retry, fresh; int index, vk; uint up; Buy kind;
    static long NudgeMs(Buy k) { return k == Buy.Button ? 6 : 40; }
    static long SettleMs(Buy k) { return k == Buy.Button ? 14 : 80; }

    // Aims and presses in one go. False when the game is not in front or the pointer did not get there.
    public static bool FastDown(IntPtr g, P spot, out P at) {
        at = spot; P now;
        if (!W.Ready(g) || !W.RightSize(g) || !W.ClientToScreen(g, ref at) || !W.Over(at, g)) return false;
        if (!(W.MoveTo(at) && W.GetCursorPos(out now) && now == at) && !W.SetCursorPos(at.x, at.y)) return false;
        if (!W.GetCursorPos(out now) || now != at || !W.Over(now, g) || !W.Ready(g)) return false;
        return W.Batch(W.MouseEvent(W.MOVE, 0, 0), W.MouseEvent(W.LDOWN, 0, 0)) == 2;
    }
    static Press At(IntPtr g, P spot, int hold) {
        P at; if (!FastDown(g, spot, out at)) return null;
        Press p = new Press(); p.step = Step.MouseUp; p.up = W.LUP; p.due = Clock.Now + hold; p.saved = p.from = at; return p;
    }
    public static Press Station(IntPtr g, P spot) { return At(g, spot, 5); }
    public static Press Tool(IntPtr g) { return At(g, new P(400, 310), 30); }
    public static Press Bite(IntPtr g) { return At(g, new P(400, 310), 24); }
    public static Press Punch(IntPtr g, bool heavy) {
        P at = new P(400, 255), now;
        if (!W.Ready(g) || !W.ClientToScreen(g, ref at) || !W.Over(at, g) || !W.SetCursorPos(at.x, at.y) || !W.GetCursorPos(out now) || !W.Over(now, g) || !W.Ready(g) || !W.Mouse(heavy ? W.RDOWN : W.LDOWN)) return null;
        Press p = new Press(); p.step = Step.MouseUp; p.up = heavy ? W.RUP : W.LUP; p.due = Clock.Now + 30; p.saved = p.from = at; return p;
    }
    public static Press Key(IntPtr g, int vk) { return Tap(g, vk, 52); }
    public static Press MenuKey(IntPtr g, char key) { return W.Down(key) ? null : Tap(g, key, 26); }
    static Press Tap(IntPtr g, int vk, int hold) {
        if (W.MapVirtualKeyW((uint)vk, 0) == 0 || !W.Ready(g) || !W.Key(vk, true)) return null;
        Press p = new Press(); p.step = Step.KeyUp; p.vk = vk; p.due = Clock.Now + hold; return p;
    }
    static Press Aimed(IntPtr g, P start, P end, bool drag) {
        P saved; if (!W.Ready(g) || !W.GetCursorPos(out saved)) return null;
        P o = W.Origin(g); Press p = new Press(); p.saved = saved; p.drag = drag;
        p.from = new P(start.x + o.x, start.y + o.y); p.to = new P(end.x + o.x, end.y + o.y);
        if (!W.Over(p.from, g) || (drag && !W.Over(p.to, g)) || !MoveCursor(p.from) || (drag && !W.Move(0))) return null;
        p.step = Step.Down; p.due = Clock.Now + (drag ? 65 : 24); return p;
    }
    static bool MoveCursor(P p) { return W.MoveTo(p) || W.SetCursorPos(p.x, p.y); }
    public static Press Carry(IntPtr g, P a, P b) { return Aimed(g, a, b, true); }
    static Press Purchase(IntPtr g, P spot, Buy kind) {
        Press p = Aimed(g, spot, spot, false); if (p == null) return null;
        p.kind = kind; p.step = Step.Nudge; p.due = Clock.Now + NudgeMs(kind); return p;
    }
    public static Press Shop(IntPtr g, P spot, bool preview) { return Purchase(g, spot, preview ? Buy.Preview : Buy.Tool); }
    // Moves, nudges, comes back and settles before a short click.
    public static Press Button(IntPtr g, P spot) { return Purchase(g, spot, Buy.Button); }
    public bool AimingButton { get { return kind == Buy.Button && (step == Step.Nudge || step == Step.Return || step == Step.Aim); } }
    public bool AboutToBuy { get { return kind == Buy.Tool && step == Step.Aim && fresh; } }
    public bool AimedAt(P p) { return from == p; }
    public bool AimingDrag { get { return drag && step == Step.Down; } }
    public bool Release() {
        bool ok = step == Step.KeyUp ? W.Key(vk, false) : step == Step.MouseUp ? W.Mouse(up) : step == Step.Drag || step == Step.Release ? W.Mouse(W.LUP) : true;
        if (ok && (step == Step.KeyUp || step == Step.MouseUp || step == Step.Drag || step == Step.Release)) step = Step.Done;
        return ok;
    }
    // Lets go of what it holds. Has to run whenever a press is thrown away.
    public static void Drop(ref Press p) { if (p != null) p.Release(); p = null; }
    public int Poll(IntPtr g) { return Poll(g, null); }
    // 0 = still busy, 1 = done, -1 = it did not work.
    public int Poll(IntPtr g, Func<P, P, bool> check) {
        if (!W.Front(g)) return -1;
        long now = Clock.Now; P pos;
        if (now < due) return 0;
        switch (step) {
        case Step.KeyUp: case Step.MouseUp: return Release() ? 1 : -1;
        case Step.Nudge: case Step.Return:
            if (!W.Ready(g) || !W.Over(from, g)) return -1;
            W.Move(step == Step.Nudge ? 3 : -3);      // moving by nothing can be ignored, so away and back
            step = step == Step.Nudge ? Step.Return : Step.Aim; retry = fresh = false; due = now + NudgeMs(kind); return 0;
        case Step.Aim:
            if (!W.Ready(g) || !W.Over(from, g) || !W.GetCursorPos(out pos)) return -1;
            if (pos != from) {
                if (retry || !W.SetCursorPos(from.x, from.y)) return -1;
                retry = true; fresh = false; due = now + NudgeMs(kind); return 0;
            }
            if (!fresh) { W.Move(0); fresh = true; due = now + SettleMs(kind); return 0; }
            if (kind == Buy.Preview) { step = Step.Restore; due = now + 1050; return 0; }
            if (!W.Mouse(W.LDOWN)) return -1;
            if (kind == Buy.Button) { step = Step.MouseUp; up = W.LUP; due = now + 22; } else { step = Step.Release; due = now + SettleMs(kind); }
            return 0;
        case Step.Down:
            if (check != null) {
                P o = W.Origin(g);
                if (!check(new P(from.x - o.x, from.y - o.y), new P(to.x - o.x, to.y - o.y)) || W.Origin(g) != o || !W.Over(to, g)) return -1;
            }
            if (!W.Ready(g) || !W.GetCursorPos(out pos) || Math.Abs(pos.x - from.x) >= 4 || Math.Abs(pos.y - from.y) >= 4 || !W.Over(pos, g) || !W.Mouse(W.LDOWN)) return -1;
            step = drag ? Step.Drag : Step.Release; index = 1; due = now + (drag ? 65 : 32); return 0;
        case Step.Drag:
            pos = new P(from.x + (to.x - from.x) * index / 6, from.y + (to.y - from.y) * index / 6);
            if (!W.Over(pos, g) || !MoveCursor(pos) || !W.Move(0)) return -1;
            if (index < 6) { index++; due = now + 15; } else { step = Step.Release; due = now + 60; }
            return 0;
        case Step.Release:
            if (!Release()) return -1;
            step = Step.Restore; due = now + 32; return 0;
        case Step.Restore: W.SetCursorPos(saved.x, saved.y); return 1;
        }
        return 1;
    }
}

// Keeps the pointer on the game during several bites and puts it back once.
sealed class Bites {
    IntPtr g; P saved, aim;
    public static Press Click(IntPtr g, ref Bites b) {
        P was; if (!W.GetCursorPos(out was)) return null;
        Press p = Press.Bite(g); if (p == null) return null;
        if (b == null) { b = new Bites(); b.g = g; b.saved = was; }
        W.GetCursorPos(out b.aim); return p;
    }
    public static void Drop(ref Bites b) {
        P now; if (b != null && W.Front(b.g) && W.GetCursorPos(out now) && now == b.aim) W.SetCursorPos(b.saved.x, b.saved.y);
        b = null;
    }
}

// ---------- the weight stations ----------

sealed class LiftView { public int menu = -1, timer; public uint[] cash; public P? hand, target; public int stamina = -1; public bool leave; }      // menu 0 = all weights locked; timer 1 or 2 = digits

static class LiftSee {
    public static readonly int[] Levels = {229, 260, 291, 321, 352, 383};
    static bool Yellow(C c) { return c.r >= 126 && c.g >= 120 && Math.Abs(c.r - c.g) <= 23 && c.r - c.b > 66 && c.g - c.b > 60; }
    static bool Green(C c) { return c.g >= 165 && c.g - c.r >= 74 && c.g - c.b >= 55 && c.b - c.r > 12 && c.b - c.r < 50; }
    static bool Safe(P p) { return p.x >= 4 && p.x < 796 && p.y >= 5 && p.y < 594 && !(U.In(p.x, 344, 456) && U.In(p.y, 425, 448)); }

    // Food is clicked in the middle of the screen. Nothing of a station may be there.
    public static bool ClearForFood(Frame f) {
        if (Leave(f) || Menu(f) >= 0 || Hand(f) != null || Timer(f) != 0 || Target(f, null, null, true) != null) return false;
        foreach (int y in Levels) {
            int ends = 0, ink = 0;
            for (int j = y - 5; j <= y + 5; j++) for (int x = 324; x < 476; x++) {
                C c = f.At(x, j);
                if (x < 345 || x >= 455) { if (U.In(c.r, 55, 140) && c.Hi - c.Lo < 12) ends++; }
                else if (c.Lo > 158 || (c.r > 150 && c.r - c.g > 74 && c.r - c.b > 74)) ink++;
            }
            if (ends >= 310 && ink >= 50) return false;
        }
        return true;
    }
    public static bool Leave(Frame f) {
        return f.Count(352, 431, 96, 12, delegate(C c) { return Math.Abs(c.r - 149) < 14 && Math.Abs(c.g - 73) < 14 && Math.Abs(c.b - 73) < 14; }) >= 240;
    }
    // Number of unlocked weights: white rows first, then only red ones. -1 = no menu or not readable.
    public static int Menu(Frame f) {
        int best = 0;
        for (int i = 0; i < 6; i++) {
            int y = Levels[i], gray = 0, white = 0, red = 0;
            for (int j = y - 5; j <= y + 5; j++) for (int x = 324; x < 476; x++) {
                C c = f.At(x, j); int hi = c.Hi, lo = c.Lo;
                if (x < 345 || x >= 455) { if (U.In(c.r, 55, 140) && hi - lo < 12) gray++; }
                else { if (lo > 158 && hi - lo < 32) white++; if (c.r > 150 && c.r - c.g > 74 && c.r - c.b > 74) red++; }
            }
            if (gray < 310) return -1;
            if (white >= 70 && red < 20 && best == i) best++;
            else if (red < 70 || white >= 20) return -1;
        }
        return best;
    }
    // The green money text, one number per column. null = unknown.
    public static uint[] Cash(Frame f) {
        Func<int, int, bool> ink = delegate(int x, int y) { C c = f.At(x, y); return c.g >= 112 && c.g - c.r > 66 && c.g - c.b > 66; };
        for (int y = 133; y <= 144; y++) if (!ink(151, y)) return null;
        if (!ink(149, 137) || !ink(154, 141)) return null;
        uint[] cols = new uint[80]; uint rows = 0;
        for (int i = 0; i < 80; i++) for (int y = 135; y <= 143; y++) if (ink(156 + i, y)) cols[i] |= 1u << (y - 135);
        int run = 0;
        for (int i = 0; i < 80; i++) {
            run = cols[i] == 0 ? run + 1 : 0;
            if (run == 6) { Array.Clear(cols, i, 80 - i); break; }      // green scenery behind the money does not count
        }
        for (int i = 0; i < 8; i++) rows |= cols[i];
        return U.Bits(rows) >= 8 ? cols : null;
    }
    public static bool CashShort(uint[] c) {      // one or two digits: less than $100
        int whole = 80;
        for (int i = 3; i <= 17; i++)
            if (c[i - 1] == 0 && (c[i] & 0x100) != 0 && (c[i] & 0x7f) == 0 && (c[i + 1] == 0 || ((c[i + 1] & 0x7f) == 0 && c[i + 2] == 0))) { whole = i; break; }
        int digits = 0, len = 0, width = 0, ink = 0; uint all = 0;
        for (int i = 0; i <= whole; i++) {
            uint v = i < whole ? c[i] : 0;
            if (v != 0) { len++; all |= v; width = i + 1; ink += U.Bits(v); }
            else { if (len >= 2 && U.Bits(all) >= 8) digits++; len = 0; all = 0; }
        }
        return U.In(digits, 1, 2) && U.In(width, 3, 15) && ink >= 8;
    }
    public static bool CashChanged(uint[] a, uint[] b) { int n = 0; for (int i = 0; i < 80; i++) n += U.Bits(a[i] ^ b[i]); return n >= 16; }
    public static int Timer(Frame f) {
        int left = 440, right = 360, top = 490, bottom = 450, n = 0;
        for (int y = 452; y < 487; y++) for (int x = 367; x < 434; x++) {
            C c = f.At(x, y);
            if ((c.g >= 155 && c.g - c.r > 85 && c.g - c.b > 60 && c.b - c.r >= 25) || (c.r >= 182 && c.r - c.b > 95 && c.r - c.g > 25)) {
                n++; left = Math.Min(left, x); right = Math.Max(right, x); top = Math.Min(top, y); bottom = Math.Max(bottom, y);
            }
        }
        return !U.In(n, 30, 640) || !U.In(bottom - top, 19, 31) || Math.Abs(left + right - 800) > 10 ? 0 : right - left <= 23 ? 1 : 2;
    }
    static readonly int[][] HandAreas = {new int[] {335, 467, 190, 350}, new int[] {255, 335, 190, 350}, new int[] {467, 546, 190, 350}, new int[] {255, 546, 90, 190}, new int[] {255, 546, 350, 392}};
    // The green hand: a narrow finger above a wide palm.
    public static P? Hand(Frame f) {
        foreach (int[] a in HandAreas)
            for (int y = a[2]; y < a[3]; y += 2) for (int x = a[0]; x < a[1]; x += 2)
                if (Green(f.At(x, y)) && Green(f.At(x, y + 7)) && Green(f.At(x, y + 15)) && !Green(f.At(x - 7, y)) && !Green(f.At(x + 7, y)) && f.Count(x - 8, y + 18, 23, 12, Green) >= 150) return new P(x + 3, y + 22);
        return null;
    }
    static readonly P[] Spokes = {new P(10, 0), new P(9, 5), new P(5, 9), new P(0, 10), new P(-5, 9), new P(-9, 5), new P(-10, 0), new P(-9, -5), new P(-5, -9), new P(0, -10), new P(5, -9), new P(9, -5)};
    static int Limit(Frame f, int x, int y, int dx, int dy) { for (int d = 1; d <= 46; d++) if (!Yellow(f.At(x + dx * d, y + dy * d))) return d; return 47; }
    // The exact middle of a yellow target around this seed.
    static P? Disc(Frame f, int x, int y, bool timed) {
        int a = Limit(f, x, y, -1, 0), b, h, core = 0;
        if (a > 43) return null;
        b = Limit(f, x, y, 1, 0);
        if (!U.In(a + b, 11, 44)) return null;
        x += (b - a) / 2;
        if (x < 47 || x >= 753) return null;
        a = Limit(f, x, y, 0, -1); b = Limit(f, x, y, 0, 1); h = a + b;
        if (!U.In(h, 14, 44)) return null;
        y += (b - a) / 2;
        a = Limit(f, x, y, -1, 0); b = Limit(f, x, y, 1, 0);
        if (Math.Abs(a + b - h) > 7) return null;
        x += (b - a) / 2;
        P p = new P(x, y);
        if (!Safe(p) || x < 44 || x >= 756 || y < 44 || y >= 555) return null;
        foreach (P s in Spokes) if (Yellow(f.At(x + s.x * (h / 4) / 10, y + s.y * (h / 4) / 10))) core++;
        if (core < 10) return null;
        if (timed) {      // the button works from its first yellow frame; only a square is something else
            int k = Math.Min(a + b, h) * 4 / 10;
            bool square = Yellow(f.At(x - k, y - k)) && Yellow(f.At(x - k, y + k)) && Yellow(f.At(x + k, y - k)) && Yellow(f.At(x + k, y + k));
            return square ? (P?)null : p;
        }
        int blue = f.At(x, y).b, rim = 0;      // without a timer it needs its white outline too
        foreach (P s in Spokes) for (int r = h / 2 + 2; r <= h / 2 + 9; r++) {
            C c = f.At(x + s.x * r / 10, y + s.y * r / 10);
            if (c.b > blue + 39 && c.b >= 105 && Math.Abs(c.r - c.g) < 38 && Math.Abs(c.r - c.b) < 78) { rim++; break; }
        }
        return rim >= (h < 21 ? 10 : 8) ? p : (P?)null;
    }
    static readonly int[][] Zones = {new int[] {232, 572, 157, 417}, new int[] {47, 232, 157, 417}, new int[] {572, 754, 157, 417}, new int[] {47, 754, 47, 157}, new int[] {47, 754, 417, 553}};
    static bool Near(P a, P? b) { return b != null && Math.Max(Math.Abs(a.x - b.Value.x), Math.Abs(a.y - b.Value.y)) < 9; }
    // A new target goes before the last one again.
    static P? Target(Frame f, P? last, P? fading, bool timed) {
        P? again = null;
        for (int z = 0; z < (f.crop ? 1 : 5); z++) {
            int[] a = Zones[z];
            for (int y = a[2]; y < a[3]; y += 5) for (int x = a[0]; x < a[1]; x += 5) {
                if (again != null && Math.Max(Math.Abs(x - again.Value.x), Math.Abs(y - again.Value.y)) < 20) continue;
                C c = f.At(x, y);
                if (Math.Abs(c.r - c.g) > 14 || !Yellow(c) || !Yellow(f.At(x + 5, y)) || !Yellow(f.At(x, y + 5))) continue;
                P? p = Disc(f, x, y, timed);
                if (p == null || Near(p.Value, fading)) continue;
                if (Near(p.Value, last)) { again = p; continue; }
                return p;
            }
        }
        return again;
    }
    public static LiftView Read(Frame f, bool active, P? last, P? fading) {
        LiftView v = new LiftView(); v.leave = Leave(f);
        if (v.leave) v.menu = Menu(f);
        bool playing = v.leave && v.menu < 0;
        if (playing) v.timer = Timer(f);
        if (v.menu < 0 && !active) v.hand = Hand(f);
        if (playing && v.hand == null) v.target = Target(f, last, fading, active || v.timer != 0);
        if (v.menu >= 0) v.cash = Cash(f);
        if (!(active && v.timer == 2)) v.stamina = f.Stamina();
        return v;
    }
}

// ---------- eating ----------

// Looks at the hunger bar during a training. When it is low it takes food from the hotbar, or fills the hotbar from the inventory first.
sealed class Eat {
    public static int First(int mode) { return mode == 0 || mode == 4 ? 1 : mode == 1 ? 2 : 0; }      // the keys before that belong to the training
    public static int Start(int mode, bool guarded) { return First(mode) + (guarded && (mode == 0 || mode == 2 || mode == 3) ? 1 : 0); }
    public static int Digit(int slot) { return "1234567890"[slot]; }
    enum S { Idle, Confirm, Clear, Open, Verify, Refill, Close, Equip, Meal, Next, Settle, Finish, Restore, Stopped }
    enum Do { Wait, Key, Drag, Eat, Count, CountEat }

    public int Low = 30, High = 80, InvKey = 0xC0, Meals; public bool[] On = {true, true, true, true, true, true, true};
    public string Status = ""; public int Percent = -1;
    S stage; int arg, before, tries, original = -1, meals, scans, gridSlot = -1; long mealAt; List<P> grid; bool guarded, dropped, rescanned; string note = "";
    int key; P from, to;                    // what the next command needs
    Press input; Bites bites; long next; int mode = -1;

    int PollMs() {
        switch (stage) {
        case S.Idle: return 600; case S.Confirm: return 85; case S.Meal: case S.Settle: return 75; case S.Open: case S.Refill: return 100; case S.Verify: case S.Close: return 60;
        } return 40;
    }
    Do Go(S s, int a, string text, Do what) {
        if (s != S.Verify) { grid = null; gridSlot = -1; }
        scans = 0; dropped = false;
        if (s == S.Open) rescanned = false;
        stage = s; arg = a; note = text; tries = 0; return what;
    }
    Do Go(S s, string text) { return Go(s, 0, text, Do.Wait); }
    Do Tap(S s, int a, string text, int vk) { key = vk; return Go(s, a, text, Do.Key); }
    Do Stop(string why) { return Go(S.Stopped, why); }
    Do Wait(int limit, string why) { tries++; return (long)tries * PollMs() >= limit * 400 ? Stop(why) : Do.Wait; }
    Do Begin(int slot, int pct) { mealAt = Clock.Now; before = pct; return Go(S.Meal, slot, "Eating", Do.Eat); }
    static bool Same(List<P> a, List<P> b) {
        if (a == null || a.Count != b.Count) return false;
        for (int i = 0; i < a.Count; i++) if (a[i] != b[i]) return false;
        return true;
    }
    void SeeGrid(int slot, List<P> stacks) {
        if (gridSlot == slot && Same(grid, stacks)) scans++; else { gridSlot = slot; grid = new List<P>(stacks); scans = 1; }
    }
    Do Finish(View v) {
        int e = v.Equipped;
        if (e >= 0 && original != e) return stage == S.Finish ? Wait(5, "Could not unequip food") : Tap(S.Finish, 0, "Unequipping food", Digit(e));
        if (original >= 0 && e != original) {
            if (!v.Occupied(original) || v.slots[original].stack) return Wait(5, "Original slot not visible");
            return Tap(S.Restore, original, "Equipping original slot", Digit(original));
        }
        original = -1; meals = 0; return Go(S.Idle, "Target reached");
    }
    Do Decide(View v) {
        if (guarded) v = v.Reserve(Start(mode, true));
        if (stage == S.Stopped) return Do.Wait;
        int e = v.Equipped, first = First(mode); bool needsBar = !guarded && v.slots.Count == 0 && (mode == 0 || mode == 1);
        if (stage == S.Idle || stage == S.Confirm) {
            if (v.percent > Low) return Go(S.Idle, "Monitoring");
            if (stage == S.Idle) return Go(S.Confirm, "Checking hunger");
            if (v.inventory) return Stop("Low food. Check open inventory");
            if (needsBar) return Wait(5, "Hotbar not detected");
            original = e >= 0 && !v.slots[e].stack && (!guarded || mode != 0 || e == 0) ? e : -1;
            if (e >= 0 && !(e >= first && v.slots[e].stack)) return Tap(S.Clear, 0, "Unequipping", Digit(e));
            stage = S.Next;
        }
        if (v.inventory && stage != S.Open && stage != S.Refill && stage != S.Verify && stage != S.Close) return Stop("Inventory changed");
        int free, food;
        switch (stage) {
        case S.Restore: return e != arg ? Wait(5, "Original equip not confirmed") : Finish(v);
        case S.Settle:      // one bite can move the meter through several values
            if (v.percent < High && v.percent != arg) { arg = v.percent; return Wait(6, "Food meter unstable"); }
            stage = S.Next; tries = 0; break;
        case S.Meal:
            bool same = arg >= first && e == arg && v.slots[arg].stack;
            if (v.percent > before) { meals++; return Go(S.Settle, v.percent, "Food confirmed", same && v.percent < High && meals < 15 ? Do.CountEat : Do.Count); }
            if (Clock.Now - mealAt >= 9600 || tries >= 96) return Stop("Food meter did not rise");
            tries++; return same && v.percent < High ? Do.Eat : Do.Wait;
        case S.Finish: return Finish(v);
        case S.Open: case S.Refill:
            if (!v.inventory) { scans = 0; return Wait(6, "Inventory not detected"); }
            free = v.Free(mode); food = v.Food(mode);
            if (free >= 0) { SeeGrid(free, v.stacks); if (scans < (stage == S.Open ? 3 : 2)) return Wait(6, "Inventory unstable"); }
            if (free >= 0 && v.stacks.Count > 0) { from = v.stacks[0]; to = v.slots[free].at; return Go(S.Verify, free, "Moving stack", Do.Drag); }
            if (food >= 0) return Tap(S.Close, food, "Closing inventory", InvKey);
            return free < 0 ? Stop("No empty food slot") : Wait(3, "No food detected. Restock first");
        case S.Verify:
            free = v.Free(mode); food = v.Food(mode);
            if (!v.inventory || !v.Stack(arg)) {      // drop again only when nothing at all has changed
                if (!(v.inventory && free == arg && gridSlot == arg && Same(grid, v.stacks))) { grid = null; gridSlot = -1; }
                else if (!dropped && tries >= 10 && v.stacks.Count > 0) { dropped = true; tries = 0; note = "Retrying drop"; from = v.stacks[0]; to = v.slots[arg].at; return Do.Drag; }
                return Wait(6, "Move not confirmed");
            }
            if (free < 0) return Tap(S.Close, food >= 0 ? food : arg, "Closing inventory", InvKey);
            Go(S.Refill, "Scanning remaining food"); SeeGrid(free, v.stacks); return Do.Wait;
        case S.Close:
            if (v.inventory) return Wait(6, "Close inventory manually");
            if (!v.Stack(arg)) return Wait(6, "Food slot not detected");
            stage = S.Next; break;
        case S.Clear: if (e >= 0) return Wait(5, "Unequip not confirmed"); break;
        }
        if (needsBar) return Wait(5, "Hotbar not detected");
        if (v.percent >= High) return Finish(v);
        if (meals >= 15) return Stop("Meal limit reached");
        if (stage == S.Equip) return (guarded && arg < Start(mode, true)) || e != arg || !v.slots[arg].stack ? Wait(5, "Equip not confirmed") : Begin(arg, v.percent);
        if (e >= 0) return e >= first && v.slots[e].stack ? Begin(e, v.percent) : Tap(S.Clear, 0, "Clearing selection", Digit(e));
        food = v.Food(mode);
        return food >= 0 ? Tap(S.Equip, food, "Selecting food", Digit(food)) : Tap(S.Open, 0, "Opening inventory", InvKey);
    }

    public bool Busy { get { return input != null || (mode >= 0 && On[mode] && stage != S.Idle); } }
    public string StopReason { get { return Busy && stage == S.Stopped ? note : null; } }
    public void Reset() { Press.Drop(ref input); Bites.Drop(ref bites); mode = -1; Clear(); }
    void Clear() { stage = S.Idle; arg = before = tries = meals = scans = 0; original = gridSlot = -1; grid = null; dropped = rescanned = false; note = Status = ""; }
    public void Interrupt() {
        if (input != null) { Press.Drop(ref input); Stop("Interrupted. Restart training"); Status = note; }
        Bites.Drop(ref bites);
    }
    // Lets go and looks again, because the bars were not readable for a moment.
    public void PauseForHud() {
        Status = "Rechecking HP"; grid = null; gridSlot = -1;
        if (input == null) return;
        Press.Drop(ref input);
        if (stage == S.Verify) Go(S.Refill, "Checking inventory");
        next = Clock.Now + PollMs();
    }
    public void Tick(IntPtr g, int training, bool guard) {
        int want = training >= 0 && On[training] ? training : -1;
        if (want != mode || guard != guarded) { Press.Drop(ref input); Bites.Drop(ref bites); Clear(); guarded = guard; mode = want; next = Clock.Now; }
        if (mode < 0) return;
        if (input != null) {
            bool aiming = input.AimingDrag, stale = false;      // the inventory can change while the pointer is on its way
            int r = input.Poll(g, !aiming ? (Func<P, P, bool>)null : delegate(P a, P b) {
                if (grid == null || grid.Count == 0 || grid[0] != a || !W.Ready(g)) return false;
                long t = Clock.Now; Frame f = Cam.Window(g);
                if (f == null) return false;
                bool ok = f.RefillOk(mode, guarded, gridSlot, a, b);
                if ((guarded && !Boost.Safe(f)) || Clock.Now - t > 100) return false;
                stale = !ok; return ok;
            });
            if (r > 0) { input = null; next = Clock.Now + (stage == S.Open ? 500 : PollMs()); }
            else if (r < 0 && aiming) {
                input = null;
                if (!stale) Stop("Drag input blocked. Restart training");
                else if (rescanned) Stop("Inventory keeps changing. Restart training");
                else { rescanned = true; Go(S.Refill, "Inventory changed. Rescanning"); }
                Status = note; next = Clock.Now + PollMs();
            } else if (r < 0) Interrupt();
            return;
        }
        if (Clock.Now < next || stage == S.Stopped) return;
        next = Clock.Now + PollMs();
        if (!W.Ready(g)) {
            Bites.Drop(ref bites);
            if (stage != S.Idle && stage != S.Confirm) { Stop("Interrupted. Restart training"); Status = note; } else Status = "Waiting for Roblox focus";
            return;
        }
        long at = Clock.Now; Frame p = Cam.Window(g); View v = p == null ? null : p.Read();
        if (v != null && guarded && stage != S.Idle) {
            bool bad = !Boost.Safe(p) || (v.slots.Count == 0 && p.MaybeHotbar()) || !Boost.KeysOk(p, v, true) || Clock.Now - at > 100;
            if (bad) v = null;
        }
        if (v != null && mode == 4 && v.slots.Count == 0 && p.MaybeHotbar()) v = null;
        if (v == null) {
            Status = guarded ? "Checking hotbar and HUD" : "Waiting for the game's bars"; grid = null; gridSlot = -1;
            if (stage != S.Idle) Wait(8, "HUD lost. Restart training");
            return;
        }
        Percent = v.percent;
        Do what = Decide(v);
        if (stage != S.Meal && stage != S.Settle) Bites.Drop(ref bites);
        if (what == Do.Count || what == Do.CountEat) Meals++;
        if (what != Do.Wait && what != Do.Count) {
            input = what == Do.Key ? Press.Key(g, key) : what == Do.Drag ? Press.Carry(g, from, to) : Bites.Click(g, ref bites);
            if (input == null) { Bites.Drop(ref bites); Stop("Input blocked. Restart training"); }
        }
        Status = v.percent + "%   " + note; next = Clock.Now + PollMs();
    }
}

// ---------- supplements: protein on key 1 before lifting, scalar on key 2 before striking power ----------

sealed class Boost {
    public static bool Safe(Frame f) { bool red; return f.Combat(out red) >= 0 && !red && f.Stamina() >= 0 && f.Meter() >= 0 && LiftSee.ClearForFood(f); }
    // Every tile has to carry the number of its place, and at most one may be selected.
    public static bool KeysOk(Frame f, View v, bool skipEmpty) {
        int selected = 0;
        for (int i = 0; i < v.slots.Count; i++) {
            Slot s = v.slots[i]; if (s.selected) selected++;
            if (!s.Hidden && !(skipEmpty && s.empty) && f.SlotKey(s.at.x) != i) return false;
        }
        return selected <= 1;
    }
    // Is the badge of the drink below the bars? null = not readable.
    public static bool? Active(Frame f, bool scalar) {
        Predicate<C> dark = delegate(C c) { return c.Hi < 53; };
        if (f.Count(12, 141, 105, 1, dark) < 98 || f.Count(12, 149, 105, 1, dark) < 98) return null;
        for (int y = 144; y < 147; y++)
            if (f.Count(12, y, 105, 1, delegate(C c) { return (c.b > 120 && c.b > c.r + 25 && c.r > c.g + 35) || (U.In(c.r, 45, 84) && Math.Abs(c.r - c.g) + Math.Abs(c.g - c.b) < 10); }) < 100) return null;
        Predicate<C> gold = delegate(C c) { return c.r > 115 && c.g > c.b + 25 && c.r > c.b + 45; };
        Predicate<C> red = delegate(C c) { return c.r >= 43 && c.r < 170 && 2 * c.r > 3 * Math.Max(c.g, c.b) && Math.Abs(c.g - c.b) < 25; };
        bool clear = true;
        for (int x = 15; x <= 105; x += 18) {
            Func<int, int, int, int, Predicate<C>, int> n = delegate(int a, int b, int w, int h, Predicate<C> t) { return f.Count(x + a, 152 + b, w, h, t); };
            int amber = n(-8, 0, 16, 14, gold), crimson = n(-8, 0, 16, 14, red), shade = n(-8, 0, 16, 14, dark);
            bool isScalar;
            if (U.In(amber, 48, 115) && n(-5, 1, 10, 3, gold) >= 10 && n(-5, 10, 10, 3, gold) >= 9 && n(-8, 4, 5, 6, gold) >= 12 && n(3, 4, 5, 6, gold) >= 12 && n(-3, 4, 6, 6, dark) >= 10) isScalar = false;
            else if (amber < 5 && U.In(crimson, 30, 100) && n(-5, 1, 10, 3, red) >= 10 && n(-5, 10, 10, 3, red) >= 9 && n(-5, 0, 10, 1, dark) >= 6 && n(-5, 13, 10, 1, dark) >= 6 && n(-8, 4, 5, 6, dark) >= 10 && n(3, 4, 5, 6, red) >= 6 && U.In(n(-3, 4, 6, 6, red), 5, 24) && n(-3, 4, 6, 6, dark) >= 10) isScalar = true;
            else {      // an empty place has a quiet background
                clear &= amber < 4 && crimson < 4 && shade < 8;
                for (int y = 152; y < 166 && clear; y++) {
                    C m = f.At(x, y);
                    for (int i = x - 8; i < x + 8; i++) { C c = f.At(i, y); if (U.Max(Math.Abs(c.r - m.r), Math.Abs(c.g - m.g), Math.Abs(c.b - m.b)) >= 65) clear = false; }
                }
                continue;
            }
            if (isScalar == scalar) return true;
        }
        return clear ? false : (bool?)null;
    }

    enum S { Check, Equip, Confirm, Restore, Done }
    enum Do { Wait, Key, Drink, Ready, Fail }
    struct Look { public bool? active; public bool occupied; public int selected; public bool Is(Look o) { return active == o.active && occupied == o.occupied && selected == o.selected; } }
    Press input; Bites cursor; S step; Look last; bool hasLast, skipped; long next = -1, since = -1; int attempts, key;
    public string Note = "", Error;

    public void Boundary() { if (skipped) Note = ""; else if (Done) { step = S.Check; attempts = 0; next = -1; } }      // a new set may drink again
    public bool Busy { get { return !Done && (next >= 0 || input != null); } }
    public bool Done { get { return step == S.Done; } }
    public void Drop() { Press.Drop(ref input); Bites.Drop(ref cursor); }
    Do Fail(string why) { Error = why; return Do.Fail; }
    Do To(S s, Do what) { step = s; hasLast = false; since = -1; return what; }
    Do Tap(S s, int slot) { key = slot; return To(s, Do.Key); }
    Do Finish(bool scalar, Look s, string note) { Note = note; return (s.selected == 0) != scalar ? Tap(S.Restore, 0) : To(S.Done, Do.Ready); }
    Do Decide(bool scalar, Look s, bool timeout) {
        int slot = scalar ? 1 : 0;
        if (Done) return Do.Ready;
        if (step == S.Restore) { s.active = null; s.occupied = false; }
        if (timeout && step == S.Equip && s.selected != slot) {
            skipped = true;
            if (scalar && s.selected == 0 && (!hasLast || last.selected != s.selected)) { Note = "No equip highlight"; return To(S.Restore, Do.Wait); }
            return Finish(scalar, s, "No equip highlight");
        }
        bool had = hasLast; Look old = last; last = s; hasLast = true;
        if (!had || !old.Is(s)) {
            if (!timeout) return Do.Wait;
            if (!had || old.selected != s.selected || step == S.Restore) return Fail("Cannot verify equipped key");
        }
        if (step == S.Restore) {
            if ((scalar && s.selected == 0) || (!scalar && s.selected < 0)) return To(S.Done, Do.Ready);
            return timeout ? Fail("Check equipped key before training") : Do.Wait;
        }
        if (attempts == 0 && s.active == true) return Finish(scalar, s, "Buff active");
        if (!s.occupied || timeout) { skipped = true; return Finish(scalar, s, !s.occupied ? "Slot empty" : step == S.Equip ? "No equip highlight" : "Not confirmed"); }
        if (step == S.Check && s.active == null) return Finish(scalar, s, "Status unclear. Skipped");
        if (s.active != (attempts > 0)) return Do.Wait;
        if (attempts >= 3) return Finish(scalar, s, "Buff active");
        if (s.selected != slot) return step == S.Equip ? Do.Wait : Tap(S.Equip, slot);
        attempts++; return To(S.Confirm, Do.Drink);
    }
    // 1 = the training can go on, 0 = busy, -1 = stop, see Error.
    public int Tick(IntPtr g, bool scalar) {
        if (Done) return 1;
        if (input != null) {
            int r = input.Poll(g);
            if (r < 0) { Error = "Supplement input interrupted"; Drop(); return -1; }
            if (r > 0) { input = null; Bites.Drop(ref cursor); next = Clock.Now + (step == S.Confirm ? 1000 : 90); }
            return 0;
        }
        long now = Clock.Now;
        if (next >= 0 && now < next) return 0;
        if (next >= 0 && now - next > 270) hasLast = false;
        next = now + 90; if (since < 0) since = now;
        bool timeout = now - since >= 900;
        Frame f = Cam.Window(g);
        if (f == null) { Error = "Cannot see the game's bars"; return -1; }
        if (!Safe(f)) { Error = "Unsafe HUD. Check combat or station"; return -1; }
        View v = f.Hotbar();
        if (v.inventory || (v.slots.Count == 0 && f.MaybeHotbar()) || !KeysOk(f, v, false)) { Error = "Check hotbar and close inventory"; return -1; }
        if (scalar && !v.Occupied(0)) { Error = "Put your style in slot 1"; return -1; }
        Look s = new Look(); s.active = Active(f, scalar); s.occupied = v.Occupied(scalar ? 1 : 0); s.selected = v.Equipped;
        if (Clock.Now - now > 90 || !W.Ready(g)) { Error = "Check Roblox focus or slow HUD"; return -1; }
        Do what = Decide(scalar, s, timeout);
        if (what == Do.Fail) return -1;
        if (what == Do.Ready) return 1;
        if (what == Do.Wait) return 0;
        input = what == Do.Key ? Press.Key(g, Eat.Digit(key)) : Bites.Click(g, ref cursor);
        if (input == null) { Error = "Supplement input blocked"; return -1; }
        return 0;
    }
}

// ---------- what every training has ----------

abstract class Job {
    public Fight fight; public Eat eat; public IntPtr g; public int mode, Rounds; public long began; public string Ended; public bool Eating;
    public Action<string, string> Tell;      // sends news to the AutoHotkey side
    protected long Now { get { return Clock.Now - began; } }
    public abstract void Tick();
    public virtual void Release() { }
    public virtual int Wait { get { return 8; } }
    public abstract string Label { get; }
    public virtual string Line { get { return Rounds + " rounds"; } }
    public virtual bool Starting { get { return Clock.Now - began < 350; } }
    public void Stop(string why) { if (Ended != null) return; Release(); Eating = false; Ended = why; }
    protected bool Low(int hunger) { return eat.On[mode] && hunger >= 0 && hunger <= eat.Low; }
    // Food and fights come first. True = nothing else may happen in this look.
    protected bool Fought() { if (!fight.Tick(g, true, true)) return false; Stop("Combat interrupted training"); return true; }
    protected bool Fought(Frame f) { if (!fight.TickOn(g, f)) return false; Stop("Combat interrupted training"); return true; }
}

// ---------- bench press and barbell squat ----------

sealed class Lift : Job {
    enum S { Approach, Selecting, WaitHand, Starting, Playing }
    struct Click { public char kind; public P at; public int level; public Click(char k, P p, int n) { kind = k; at = p; level = n; } }
    static readonly P Station = new P(400, 415);
    public int Level; public bool Protein;      // level 0 = the highest one that is unlocked

    S phase; long since, due, single = -1, missing = -1, nextStation, previousAt, fadingAt; int tries, candidate = -1, level = -1, targets, refill = -1;
    uint[] cash; bool paid, late, waiting; P? previous, fading; string error;
    long downAt = -1, clearAt, retryVisible, nextWide; P? clear; Press select; int selectLevel; Boost boost = new Boost();

    void Enter(S p, long now) { phase = p; since = due = now; tries = 0; candidate = -1; missing = -1; }
    void Fresh(long now) {
        phase = S.Approach; since = now; due = nextStation; single = missing = -1; nextStation = 0; tries = targets = 0; candidate = level = -1;
        cash = null; paid = late = waiting = false; previous = fading = null;
    }
    Click? Fail(string why) { error = why; return null; }
    void SeePayment(LiftView v) { if (phase == S.Selecting && cash != null && v.cash != null) paid |= LiftSee.CashChanged(cash, v.cash); }
    int Choose(int best) {
        if (best == 0) { error = "All six weights are locked"; return -1; }
        if (Level > best) { error = "Selected level is locked"; return -1; }
        return Level == 0 ? best : Level;
    }
    Click? Select(int n, long now) {
        if (tries >= 3) return Fail("Weight unchanged after 3 tries. Check $100 and station");
        tries++; candidate = -1; due = now + 1050; return new Click('L', new P(400, LiftSee.Levels[n - 1]), n);
    }
    static bool Full(LiftView v) { return v.stamina == 232; }
    // Checked in every look until the click that pays. A round that runs is never held up.
    bool WaitRefill(LiftView v, long now) {
        bool restart = Rounds > 0 && (phase == S.Approach ? v.hand != null || (v.timer == 0 && v.target == null) : phase == S.Selecting && v.menu >= 0 && !paid);
        if (restart && !Full(v)) { waiting = true; refill = v.stamina; since = now; candidate = -1; missing = -1; return true; }
        if (waiting) since = now;
        waiting = false; return false;
    }
    Click? Step(LiftView v, long now) {
        error = null;
        if (phase == S.Playing) {
            if (now - since > 75000) return Fail("Timer stuck. Check the station");
            if (v.menu >= 0 || !v.leave) {      // one lost picture is not the end of a round
                previous = null; if (missing < 0) missing = now;
                if (now - missing < 96) {
                    if (!Protein && late && Full(v) && v.menu < 0 && now >= nextStation) { nextStation = now + 56; return new Click('S', Station, 0); }
                    return null;
                }
                if (!late && now - since < 50000 && single < 0) return Fail("Round ended early. Check the station");
                Rounds++; Fresh(now);
                if (Protein) return null;
            } else missing = -1;
        }
        if (phase != S.Playing) {
            SeePayment(v);
            if (WaitRefill(v, now)) return null;
            if (phase == S.Approach && now - since > 6000) return Fail("Could not read the station");
            if (v.hand == null && (v.timer != 0 || (v.leave && v.target != null))) Enter(S.Playing, now);
            else if (v.hand != null) {
                if (phase != S.Starting) Enter(S.Starting, now);
                if (now < due) return null;
                if (tries >= 8) return Fail("Start hand did not respond");
                tries++; due = now + 144; return new Click('H', v.hand.Value, 0);
            } else if (phase == S.Selecting) {
                if (now - since > 7000) return Fail(paid ? "Cash changed. Check the station" : "Weight menu unclear. Check the station");
                if (v.menu >= 0) {
                    int n = Choose(v.menu); if (n < 0) return null;
                    missing = -1;
                    if (level != n) return Fail("Weight changed. Check the station");
                    if (paid) return null;
                    bool stable = candidate == n; candidate = n;
                    if (stable && now >= due) return Select(n, now);
                } else { candidate = -1; if (missing < 0) missing = now; if (now - missing >= 120) Enter(S.WaitHand, now); }
                return null;
            } else if (phase != S.Approach) return now - since > 6000 ? Fail("No lifting prompt. Check the station") : null;      // never pays twice for one round
            else if (v.menu >= 0) {
                if (candidate != v.menu) { candidate = v.menu; return null; }
                int n = Choose(v.menu); if (n < 0) return null;
                if (v.cash != null && LiftSee.CashShort(v.cash)) return Fail("Need $100 for this station");
                Enter(S.Selecting, now); level = n; cash = v.cash; return Select(n, now);
            } else {
                candidate = -1;
                if (v.leave || now < due) return null;
                if (tries >= 7) return Fail("Move closer to the station");
                tries++; due = now + 280; return new Click('S', Station, 0);
            }
        }
        if (v.timer == 1) { if (single < 0) single = now; } else if (v.timer == 2) single = -1;
        late = v.timer != 2 && (now - since >= 56000 || (single >= 0 && now - single >= 6000));
        if (v.target != null) {
            P p = v.target.Value; bool same = previous != null && Math.Max(Math.Abs(p.x - previous.Value.x), Math.Abs(p.y - previous.Value.y)) < 9;
            if (!same || now - previousAt >= 40) {
                if (!same) { if (previous != null) { fading = previous; fadingAt = now; } targets++; }
                previous = p; previousAt = now; return new Click('T', p, 0);
            }
        } else previous = null;
        if (!Protein && late && Full(v) && now >= nextStation) { nextStation = now + 56; return new Click('S', Station, 0); }
        return null;
    }

    public override bool Starting { get { return Now < 350 && phase == S.Approach && tries == 0 && downAt < 0 && !boost.Busy && !Eating; } }
    public override int Wait { get { return Eating ? 20 : waiting && downAt < 0 ? 60 : 8; } }
    public override string Line { get { return boost.Note != "" && phase != S.Playing ? "Protein: " + boost.Note : Rounds + " rounds, " + targets + " targets"; } }
    public override string Label { get {
        if (boost.Busy) return "Checking protein in slot 1";
        if (waiting) return refill < 0 ? "Waiting for the stamina bar" : "Refilling stamina " + refill * 100 / 232 + "%";
        string s = phase == S.Approach ? "Finding station" : phase == S.Selecting ? (paid ? "Cash changed" : "Selecting " + tries + "/3") : phase == S.WaitHand ? "Waiting for hand" : phase == S.Starting ? "Starting lift" : late ? "Finishing" : "Lifting";
        return level > 0 ? "Level " + level + ": " + s : s;
    } }
    void Up() { if (downAt >= 0) { downAt = -1; W.Mouse(W.LUP); } }
    public override void Release() { Up(); Press.Drop(ref select); boost.Drop(); clear = null; }
    bool Do(Click c) {
        P at; if (downAt >= 0 || !Press.FastDown(g, c.at, out at)) return false;
        downAt = Clock.Now; clear = c.kind == 'T' || c.kind == 'H' ? at : (P?)null; clearAt = downAt; return true;
    }
    // The pointer has a blue glow that can hide the next target. It moves aside when the clicked one is gone.
    void ClearGlow(LiftView v) {
        if (clear == null || Clock.Now - clearAt < 90 || v.target != null || v.hand != null) return;
        P was = clear.Value, now, idle = new P(213, 370); clear = null;
        if (phase != S.Playing || !v.leave || v.timer == 0 || late || downAt >= 0 || !W.Ready(g)) return;
        if (!W.GetCursorPos(out now) || now != was || !W.ClientToScreen(g, ref idle) || !W.Over(idle, g) || !W.Front(g)) return;
        if (!W.MoveTo(idle)) W.SetCursorPos(idle.x, idle.y);
    }
    static bool InCenter(P p) { return U.In(p.x, 232, 571) && U.In(p.y, 157, 416); }

    public override void Tick() {
        if (downAt >= 0 && Clock.Now - downAt < 5) return;      // a click is never shorter than this
        Up();
        if (Now < 48) return;
        if (!W.RightSize(g)) { Stop("Roblox changed its size"); return; }
        if (boost.Busy) { if (Fought()) return; if (boost.Tick(g, false) < 0) Stop(boost.Error); else since = Now; return; }
        if (Eating) {
            if (Fought()) return;
            eat.Tick(g, mode, Protein);
            if (eat.StopReason != null) Stop(eat.StopReason); else if (!eat.Busy) { Eating = false; since = Now; }
            return;
        }
        // The fast picture is only for the timed game. Paying and the start hand always use the picture of the window.
        bool visible = phase == S.Playing && Now >= retryVisible; LiftView v; Frame f; long now; int hunger; bool low, inventory = false;
        while (true) {
            long t = Now; bool crop = visible && !fight.ScanDue && t < nextWide && missing < 0 && (previous == null || InCenter(previous.Value));
            f = !visible ? Cam.Window(g) : crop ? Cam.Screen(g, 8, 96, 640, 392) : Cam.Screen(g);
            now = Now;
            if (f != null) {
                v = LiftSee.Read(f, phase == S.Playing, previous, fading != null && now - fadingAt < 112 ? fading : null);
                hunger = f.Meter();
                if (!visible || (v.leave && v.timer != 0 && hunger >= 0 && v.menu < 0)) {
                    if (!crop) { nextWide = visible ? now + 24 : 0; if (Fought(f)) return; }
                    else { if (v.target == null && previous != null) nextWide = 0; if (Fought()) return; }
                    low = Low(hunger);
                    if (!crop && !v.leave && v.hand == null && now >= due && (Rounds == 0 || Full(v) || low)) inventory = f.Hotbar().inventory;
                    break;
                }
            }
            if (!visible) { Stop("Could not see Roblox"); return; }
            retryVisible = now + 1000; visible = false;
        }
        if (select != null) {
            SeePayment(v); int n = v.menu < 0 ? -1 : Choose(v.menu);
            if (n != selectLevel || paid) Press.Drop(ref select);
            else if (select.AimingButton && WaitRefill(v, now)) return;
            else {
                P p = new P(400, LiftSee.Levels[selectLevel - 1]);
                if (!W.ClientToScreen(g, ref p) || !select.AimedAt(p)) { Stop("Roblox moved. Start again"); return; }
                int r = select.Poll(g);
                if (r > 0) { select = null; due = now + 1050; } else if (r < 0) Stop("Weight click blocked. Unlock the mouse");
                return;
            }
        }
        if (Protein && !boost.Done && phase == S.Approach && tries == 0 && !v.leave && v.menu < 0 && v.hand == null && v.target == null && v.timer == 0 && now >= due && (Rounds == 0 || Full(v))) {
            if (boost.Tick(g, false) < 0) Stop(boost.Error);
            return;
        }
        int rounds = Rounds; Click? act = Step(v, now);
        if (Protein && Rounds != rounds) { boost.Boundary(); return; }
        bool approach = phase == S.Approach && act != null && act.Value.kind == 'S';
        // Hunger can stop the refill, so eating is allowed while it waits away from the station.
        if (approach || (low && act == null && error == null && phase == S.Approach && waiting && !v.leave && v.menu < 0 && v.hand == null && now >= due)) {
            if (hunger < 0) { Stop("Cannot read the game's bars"); return; }
            if (inventory) { Stop("Close inventory first"); return; }
            eat.Tick(g, mode, Protein);
            if (eat.StopReason != null) { Stop(eat.StopReason); return; }
            if (eat.Busy || low) { Eating = eat.Busy; if (approach) { tries--; due = now; } return; }
        }
        if (error != null) { Stop(error); return; }
        if (act == null) { ClearGlow(v); return; }
        Click c = act.Value;
        if (c.kind == 'L' || c.kind == 'S') {
            if (phase == S.Playing && (low || (!v.leave && hunger < 0))) return;      // leaves the gap for food
            if (low && c.kind == 'L') { Stop("Low food. Leave the station to eat"); return; }
        }
        if (c.kind == 'L') { select = Press.Button(g, c.at); selectLevel = c.level; if (select == null) Stop("Weight click blocked. Check Roblox focus"); }
        else if (!Do(c)) Stop("Click blocked. Check Roblox focus");
    }
}

// ---------- treadmill: stamina and running speed ----------

struct Tile { public char key; public P at; public bool Same(Tile o) { return key == o.key && Math.Abs(at.x - o.at.x) <= 9 && Math.Abs(at.y - o.at.y) <= 9; } }
sealed class RunView {
    public int page, best, y; public bool leave; public uint[] cash; public P? hand; public Tile? key; public int timer, stamina = -1, hunger = -1;      // page 1 = stat choice, 2 = levels
    public bool Full { get { return stamina == 232; } }
    public bool OnFloor { get { return !leave && page == 0 && hand == null && key == null && timer == 0 && hunger >= 0; } }
}

static class RunSee {
    public static readonly int[] Rows = {208, 177, 147, 116, 85};
    public static bool InLane(P p) { return p.x - 26 >= 144 && p.x + 16 < 656 && p.y - 16 >= 140 && p.y + 16 < 316; }
    static bool White(C c) { return c.Lo >= 144 && c.Hi - c.Lo < 34; }
    static int LeaveY(Frame f) {
        Func<int, int, bool> red = delegate(int x, int y) { C c = f.At(x, y); return Math.Abs(c.r - 149) <= 13 && Math.Abs(c.g - 73) <= 13 && Math.Abs(c.b - 73) <= 13; };
        int first = 0, height = 0;
        for (int y = 214; y < 491; y++) {
            if (red(378, y) && red(422, y) && red(374, y) && red(426, y)) { if (height == 0) first = y; height++; continue; }
            if (U.In(height, 8, 14)) { int mid = first + height / 2; if (f.Count(386, mid - 4, 29, 9, White) >= 10) return mid; }
            height = 0;
        }
        return -1;
    }
    static void MenuAt(Frame f, int anchor, RunView v) {
        int y = anchor - 33;
        Func<int[], int, int, int, int, int> count = delegate(int[] xs, int mid, int lo, int hi, int gap) {
            int n = 0;
            for (int j = mid - 4; j <= mid + 4; j++) foreach (int x in xs) { C c = f.At(x, j); if (U.In(c.r, lo, hi) && c.Hi - c.Lo < gap) n++; }
            return n;
        };
        // Both sides of a button are tested, because the pointer can cover one of them.
        int left = count(new int[] {281, 287, 293, 299, 370, 376, 382, 388}, y, 46, 184, 15), right = count(new int[] {409, 412, 414, 416, 514, 517, 519, 522}, y, 46, 184, 15);
        if (Math.Min(left, right) >= 29 && Math.Max(left, right) >= 52) {
            int stamina = f.Count(304, y - 5, 61, 11, White), speed = f.Count(418, y - 5, 97, 11, White);
            if ((stamina >= 58 && speed >= 70) || (stamina >= 42 && speed >= 102)) { v.page = 1; v.y = anchor; return; }
        }
        if (anchor < 355) return;
        int best = 0;
        for (int i = 0; i < 5; i++) {
            y = anchor - Rows[i];
            if (count(new int[] {329, 348, 380, 388, 412, 420, 460, 471}, y, 64, 145, 12) < 56) return;
            int lit = f.Count(392, y - 6, 17, 13, White), locked = f.Count(392, y - 6, 17, 13, delegate(C c) { return c.r >= 134 && c.r - c.g >= 60 && c.r - c.b >= 60; });
            if (U.In(lit, 7, 42) && locked <= 2 && best == i) best++; else if (!U.In(locked, 7, 42) || lit > 2) return;
        }
        v.page = 2; v.best = best; v.y = anchor;
    }
    // The letters W A S D as 21 x 13 pictures.
    static readonly uint[][] Letters = {
        new uint[] {0x80402, 0xc0e06, 0x40e04, 0x40a04, 0x61b0c, 0x21108, 0x21108, 0x33198, 0x12090, 0x16090, 0x1e0f0, 0x0c060, 0x0c060},
        new uint[] {0x00600, 0x00700, 0x00d00, 0x00980, 0x01880, 0x010c0, 0x03040, 0x03040, 0x03fe0, 0x06020, 0x04030, 0x0c010, 0x08018},
        new uint[] {0x01f80, 0x030c0, 0x00060, 0x00060, 0x00060, 0x001c0, 0x00f00, 0x03800, 0x06000, 0x06000, 0x06000, 0x030e0, 0x01f80},
        new uint[] {0x01ff0, 0x03830, 0x06030, 0x0c030, 0x08030, 0x18030, 0x18030, 0x18030, 0x08030, 0x0c030, 0x06030, 0x03830, 0x01ff0}};
    static readonly int[] Shift = {1, 9, 7, 4};      // first lit column of the top row
    static bool Bright(int p) {
        int b = p & 255; if (b < 120) return false;
        int g = p >> 8 & 255, r = p >> 16 & 255, lo = U.Min(r, g, b);
        return lo >= 120 && U.Max(r, g, b) - lo < 42;
    }
    static bool Dark(int[] d, int at) {
        int n = 0;
        for (int y = -16; y <= 16; y += 16) for (int x = -16; x <= 16; x += 16) {
            if (x == 0 && y == 0) continue;
            int p = d[at + y * 800 + x], b = p & 255, g = p >> 8 & 255, r = p >> 16 & 255, hi = U.Max(r, g, b);
            if (U.In(hi, 22, 86) && hi - U.Min(r, g, b) <= 43) n++;
        }
        return n >= 7;
    }
    static Tile? Scan(int[] d, int right, int rx, int ry, int rw, int rh, Tile? last) {
        Tile? again = null;
        for (int y = ry + 16; y < ry + rh - 16; y++) {
            int row = (y - 6) * 800;
            for (int x = rx + 16; x < rx + rw - 16; x++) {
                if (!Bright(d[row + x]) || Bright(d[row + x - 1]) || Bright(d[row + x - 800])) continue;
                for (int k = 0; k < 4; k++) {
                    int cx = x + 10 - Shift[k];
                    if (cx + 16 >= right || !Dark(d, y * 800 + cx)) continue;
                    int bad = 0, limit = k == 0 ? 21 : 14;
                    for (int j = 0; j < 13 && bad <= limit; j++) {
                        uint line = 0; int start = row + j * 800 + cx - 10;
                        for (int i = 0; i < 21; i++) if (Bright(d[start + i])) line |= 1u << i;
                        bad += U.Bits(line ^ Letters[k][j]);
                    }
                    if (bad > limit) continue;
                    Tile t = new Tile(); t.key = "WASD"[k]; t.at = new P(cx, y);
                    if (last != null && last.Value.Same(t)) again = t; else return t;
                }
            }
        }
        return again;
    }
    public static Tile? Prompt(Frame f, Tile? last) {
        Tile? t = Scan(f.d, f.crop ? 656 : 800, 144, 140, 512, 176, last);
        return t != null || f.crop ? t : Scan(f.d, 800, 56, 90, 688, 376, last);
    }
    public static RunView Read(Frame f, Tile? last, bool stamina) {
        RunView v = new RunView(); int y = LeaveY(f);
        v.leave = y >= 0; if (y >= 0) MenuAt(f, y, v);
        if (v.page == 0) v.hand = LiftSee.Hand(f);
        if (v.page == 0 && v.hand == null) v.key = Prompt(f, last);
        v.cash = LiftSee.Cash(f);
        if (v.leave && v.page == 0 && v.hand == null) v.timer = LiftSee.Timer(f);
        if (stamina) v.stamina = f.Stamina();
        v.hunger = f.Meter();
        return v;
    }
}

// How fast stamina goes down and comes back, in hundredths of a percent per second.
sealed class Rates {
    sealed class Trend {
        public long from, end; double n, x, y, xx, yy, xy;
        public void Add(long ms, int px) {
            if (n == 0) from = ms;
            end = ms; double a = (ms - from) / 1000.0, b = px;
            n++; x += a; y += b; xy += a * b; xx += a * a; yy += b * b;
        }
        public double? Slope(long min, double sure) {
            if (n < 5 || end - from < min) return null;
            double cov = n * xy - x * y, time = n * xx - x * x, level = n * yy - y * y;
            if (time <= 0 || level <= 0 || cov * cov < sure * time * level) return null;
            double s = cov / time;
            return Math.Abs(s) * (end - from) < 3500 ? (double?)null : s * 100 / 232;
        }
    }
    public int percent = -1, drain, regen;
    int activity; readonly List<KeyValuePair<long, int>> recent = new List<KeyValuePair<long, int>>(); Trend run = new Trend(); bool exhausted;
    public void StartRound() { recent.Clear(); run = new Trend(); exhausted = false; drain = 0; }
    public long Capacity { get { double? s = run.Slope(8000, 0.94); return s != null && s < 0 ? (long)Math.Round(-100000 / s.Value) : -1; } }
    public void Freeze() { exhausted = true; }
    public int Refill(int px) { return regen == 0 ? -1 : ((232 - px) * 10000 + 232 * regen - 1) / (232 * regen); }
    // activity 0 = refilling, 1 = waiting on the machine, 2 = running. 0 = no reliable slope yet.
    public int Observe(int what, long now, int px) {
        percent = px < 0 ? -1 : px * 100 / 232;
        if (px < 0) return 0;
        if (activity != what || (recent.Count > 0 && now - recent[recent.Count - 1].Key > 1200)) { recent.Clear(); activity = what; if (!exhausted) run = new Trend(); }
        if (recent.Count > 0 && now - recent[recent.Count - 1].Key < 55) return 0;
        while (recent.Count > 0 && now - recent[0].Key > 4000) recent.RemoveAt(0);
        recent.Add(new KeyValuePair<long, int>(now, px));
        if (what == 2 && !exhausted && px > 5) run.Add(now, px);
        Trend t = new Trend(); foreach (KeyValuePair<long, int> r in recent) t.Add(r.Key, r.Value);
        double? s = t.Slope(1200, 0.8); if (s == null) return 0;
        int rate = (int)Math.Round(s.Value * 100);
        if (rate == 0 || Math.Abs(rate) > 10000) return 0;
        if (rate > 0) regen = rate; else if (what == 2) drain = -rate;
        return rate;
    }
}

// The wait before the first key, so that stamina lasts for the whole minute.
sealed class Grind {
    public int wait, remaining; public long deadline; long firstPress = -1, lowSince = -1; bool charged; public bool measured;
    public Grind(int seconds) { wait = remaining = seconds; deadline = seconds * 1000L; }
    public bool Waiting(long elapsed) { remaining = (int)((Math.Max(0, deadline - elapsed) + 999) / 1000); return remaining > 0; }
    public void Adjust(long elapsed, int px, int regen) {
        if (elapsed >= deadline || firstPress >= 0) return;
        long min = wait * 1000L; double drain = 100000.0 / (60000 - min), lack = drain * (60000 - elapsed) / 1000 - 100.0 * px / 232;
        long more = (long)Math.Ceiling(Math.Max(0, 1000 * lack / (drain + regen / 100.0)));
        deadline = Math.Min(30000, Math.Max(min, elapsed + more));
    }
    public void Pressed(long now) { if (firstPress < 0) firstPress = now; }
    // Two looks with an empty bar after a charged one. Gives the seconds to wait next time, 0 = nothing learned.
    public int Observe(long now, int px) {
        if (measured) return 0;
        if (px < 0) { lowSince = -1; return 0; }
        if (px >= 116) charged = true;
        if (firstPress < 0) return 0;
        if (!charged || px > 5) { lowSince = -1; return 0; }
        if (lowSince < 0) lowSince = now;
        if (now - lowSince < 45) return 0;
        if (now - lowSince > 400) { lowSince = now; return 0; }
        measured = true; long active = Math.Max(0, lowSince - firstPress);
        return active <= 30000 || active >= 60000 ? 0 : (int)((60000 - active + 500) / 1000);
    }
}

sealed class Treadmill : Job {
    enum S { Approach, Focus, Levels, Hand, Playing, Leaving }
    struct Cmd { public char kind; public int page, best, y, level; public P at; public char key; }      // A approach, F stat, L level, H hand, X leave, K key, E eat
    public int Level, Pacing; public int[] Waits = new int[5]; public int DrainsIdle;      // pacing 0 = learn the best wait, 1 = full stamina first, 2 = no check
    static readonly Random dice = new Random();

    S phase; Grind grind = new Grind(0); Rates rates = new Rates(); long since, due, nextStation, single = -1, absent = -1, lastSeen, ended = -1, nextFull; int tries, level = -1, presses, refill = -1, face = 60;
    Cmd? candidate; uint[] cash; bool charged, waiting, late, sawLeave, right; Tile? last; string error; Press input; Cmd inputCmd; P aim;

    bool Checks { get { return Pacing != 2; } }
    bool Ready(RunView v) { return !Checks || v.Full; }
    string Stat { get { return mode == 5 ? "Stamina" : "Running speed"; } }
    int WaitFor(int n) { return Pacing == 0 && n > 0 && (DrainsIdle & 1 << (n - 1)) == 0 ? Waits[n - 1] : 0; }
    void Learned() { Tell("learn", mode + "|" + string.Join(" ", Array.ConvertAll<int, string>(Waits, Convert.ToString)) + "|" + DrainsIdle); }
    void Learn(int n, int seconds) { if (Waits[n - 1] != seconds) { Waits[n - 1] = seconds; Learned(); } }
    int Choose(int best) {
        if (best == 0) { error = "All treadmill levels are locked"; return -1; }
        if (Level > best) { error = "Selected treadmill level is locked"; return -1; }
        return Level == 0 ? best : Level;
    }
    void Enter(S p, long now) { phase = p; since = due = now; candidate = null; tries = 0; }
    Cmd? Fail(string why) { error = why; return null; }
    static Cmd Of(char kind, RunView v) { Cmd c = new Cmd(); c.kind = kind; if (v != null) { c.page = v.page; c.best = v.best; c.y = v.y; } return c; }
    P PointOf(Cmd c) { return c.kind == 'F' ? new P(mode == 5 ? 334 : 466, c.y - 33) : c.kind == 'L' ? new P(450, c.y - RunSee.Rows[c.level - 1]) : c.kind == 'X' ? new P(400, c.y) : c.at; }
    bool StillThere(Cmd c, RunView v, bool low) {
        bool menu = v.page == c.page && v.best == c.best && v.y == c.y;
        switch (c.kind) {
        case 'A': return v.OnFloor && Ready(v) && !low;
        case 'F': case 'L': return menu && Ready(v) && v.hunger >= 0 && !low;
        case 'X': return menu && low;
        case 'H': return v.hand != null && Math.Abs(v.hand.Value.x - c.at.x) <= 5 && Math.Abs(v.hand.Value.y - c.at.y) <= 5;
        } return false;
    }
    void WatchWallet(RunView v) { if (cash != null && v.cash != null) charged |= LiftSee.CashChanged(cash, v.cash); }
    Cmd? PressKey(Tile? key, long now) {
        bool hold = grind.Waiting(now - since);
        if (key != null) {
            bool same = last != null && last.Value.Same(key.Value);
            lastSeen = now; ended = absent = -1;
            if (!same && !hold) { last = key; grind.Pressed(now); presses++; Cmd c = new Cmd(); c.kind = 'K'; c.key = key.Value.key; return c; }
        } else { if (absent < 0) absent = now; if (now - absent >= 28) last = null; }
        return null;
    }
    Cmd? Click(Cmd c, long now) {      // needs the same thing in two looks
        S to; int wait, max; string why;
        switch (c.kind) {
        case 'A': to = S.Approach; wait = 400; max = 6; why = "Move closer to the treadmill"; break;
        case 'F': to = S.Focus; wait = 480; max = 5; why = "Stat choice did not open levels"; break;
        case 'L': to = S.Levels; wait = 1450; max = 2; why = "Check treadmill level and cash"; break;
        case 'H': to = S.Hand; wait = 250; max = 6; why = "Start hand did not respond"; break;
        default: to = S.Leaving; wait = 650; max = 3; why = "Leave the treadmill to eat"; break;
        }
        if (phase != to) Enter(to, now);
        if (candidate == null || !candidate.Value.Equals(c)) { candidate = c; return null; }
        if (now < due) return null;
        if (tries >= max) return Fail(why);
        tries++; due = now + wait; candidate = null; return c;
    }
    bool GetUp(RunView v, bool low, long now) {
        if (phase != S.Playing || v.page != 0 || v.hand != null || low || v.hunger < 0 || v.timer == 2 || now < nextStation || presses == 0 || (now - since < 55000 && !(single >= 0 && now - single >= 5000))) return false;
        nextStation = now + 56; return true;
    }
    int RateWait { get { long ms = rates.Capacity; return ms <= 30000 ? -1 : (int)((Math.Max(0, 60000 - ms) + 500) / 1000); } }
    void Sample(long now, int px) {
        if (!Checks) return;
        long elapsed = now - since; bool hold = elapsed < grind.deadline; int slope = rates.Observe(hold ? 1 : 2, now, px);
        if (Pacing != 0 || level < 1) return;
        if (hold) {
            if (slope == 0 || px < 0) return;
            if (slope < 0) { DrainsIdle |= 1 << (level - 1); Waits[level - 1] = 0; Learned(); grind = new Grind(0); rates.StartRound(); }      // standing here costs stamina, so never wait on this level
            else grind.Adjust(elapsed, px, slope);
            return;
        }
        if ((DrainsIdle & 1 << (level - 1)) != 0 || grind.measured) return;
        int seconds = grind.Observe(now, px);
        if (grind.measured) { rates.Freeze(); if (seconds > 0) Learn(level, Math.Min(30, RateWait >= 0 ? RateWait : Math.Max(seconds, grind.wait))); }
    }
    void Finish(long now) {
        if (Pacing == 0 && !grind.measured && grind.wait > 0 && level > 0 && RateWait >= 0) Learn(level, Math.Min(Waits[level - 1], RateWait));
        Rounds++; phase = S.Approach; since = now; due = nextStation = lastSeen = 0; single = absent = ended = -1; tries = presses = 0; level = -1;
        grind = new Grind(0); candidate = null; cash = null; charged = waiting = late = sawLeave = false; last = null;
    }
    Cmd? Play(RunView v, long now) {
        long elapsed = now - since;
        if (elapsed > 75000) return Fail("Treadmill timer did not finish");
        sawLeave |= v.leave && v.page == 0;
        if (v.timer == 1) { if (single < 0) single = now; } else if (v.timer == 2) single = -1;
        late = single >= 0;
        if (v.page == 0 && !(sawLeave && v.OnFloor)) Sample(now, v.stamina);
        Cmd? key = PressKey(v.key, now);
        if (v.key != null) return key;
        bool nearEnd = late || elapsed >= 53500;
        if ((v.OnFloor || v.page != 0) && nearEnd && (sawLeave || v.page != 0 || elapsed >= 60000)) {
            if (ended < 0) ended = now;
            if (now - ended >= (sawLeave || v.page != 0 ? 350 : 1400)) Finish(now);
            return null;
        }
        ended = -1;
        if (v.page != 0 && !nearEnd) return Fail("Treadmill ended early");
        if (grind.remaining == 0 && now - Math.Max(lastSeen, since + grind.deadline) > 10000) return Fail("WASD prompts stopped");
        return null;
    }
    Cmd? Step(RunView v, bool low, long now) {
        error = null;
        if (phase == S.Playing) return Play(v, now);
        WatchWallet(v);
        if (!waiting && now - since > 9000)
            return Fail(phase == S.Hand ? "No WASD prompt. Check treadmill" : phase == S.Levels ? (charged ? "Cash changed. Check the treadmill" : "No start hand. Check level and cash") : phase == S.Leaving ? "Leave the treadmill to eat"
                : phase == S.Focus ? "Stat menu changed. Check the treadmill" : v.leave ? "Cannot read treadmill buttons" : "Treadmill menu not found");
        if (v.key != null || v.timer != 0) {      // a round can already run at the start, never disturb a paid one
            if (phase != S.Hand && !(v.key != null && v.leave && v.timer != 0)) return null;
            waiting = false; Enter(S.Playing, now); grind = new Grind(WaitFor(level)); rates.StartRound(); lastSeen = now; return Play(v, now);
        }
        if (v.hand != null) { waiting = false; Cmd c = new Cmd(); c.kind = 'H'; c.at = v.hand.Value; return Click(c, now); }
        if (phase == S.Hand || charged) { candidate = null; return null; }
        if (Checks) rates.Observe(0, now, v.stamina);
        if (phase == S.Levels && tries > 0) {      // a level can cost money: only again when the same menu is back and the money did not change
            if (v.page == 2 && cash != null && v.cash != null && !low && Ready(v) && v.hunger >= 0) {
                int n = Choose(v.best); if (n < 0) return null;
                if (n == level) { Cmd c = Of('L', v); c.level = n; return Click(c, now); }
            }
            candidate = null; return null;
        }
        if (phase == S.Leaving && v.OnFloor) Enter(S.Approach, now);
        if (v.page == 0 && (!v.OnFloor || phase != S.Approach)) { candidate = null; return null; }
        if (low) { waiting = false; if (v.page != 0) return Click(Of('X', v), now); candidate = null; return Of('E', null); }
        if (!Ready(v)) { waiting = true; refill = v.stamina; candidate = null; since = now; return null; }
        if (waiting) { waiting = false; since = now; }
        if (v.hunger < 0) { candidate = null; return null; }
        if (v.page == 0) return Click(Of('A', null), now);
        if (v.page == 1) return Click(Of('F', v), now);
        int pick = Choose(v.best); if (pick < 0) return null;
        Cmd l = Of('L', v); l.level = pick; Cmd? act = Click(l, now);
        if (act != null) { cash = v.cash; level = pick; }
        return act;
    }

    public override bool Starting { get { return Now < 350 && input == null && phase == S.Approach && tries == 0 && !Eating; } }
    public override int Wait { get { return Eating ? 20 : grind.remaining > 1 ? 60 : phase == S.Playing ? 6 : input != null ? 8 : waiting ? 60 : 16; } }
    static string Signed(int r, string sign) { return r == 0 ? "?" : sign + (r / 100.0).ToString("0.0", System.Globalization.CultureInfo.InvariantCulture) + "%/s"; }
    public override string Line { get { return Rounds + " rounds, " + presses + " keys" + (Checks ? ", " + Signed(rates.drain, "-") + ", " + Signed(rates.regen, "+") : ""); } }
    public override string Label { get {
        string pct = rates.percent < 0 ? "" : " " + rates.percent + "%", name = level > 0 ? Stat + " level " + level : Stat;
        if (phase == S.Playing) return grind.remaining > 0 ? "Waiting " + grind.remaining + " s for stamina" + pct : name + pct;
        if (waiting) { int s = refill < 0 ? -1 : rates.Refill(refill); return refill < 0 ? "Waiting for the stamina bar" : "Refilling stamina " + refill * 100 / 232 + "%" + (s > 0 ? ", about " + s + " s" : ""); }
        return phase == S.Approach ? "Finding treadmill" : phase == S.Focus ? "Choosing " + Stat : phase == S.Levels ? "Selecting level " + (level > 0 ? "" + level : "") : phase == S.Hand ? "Starting treadmill" : "Leaving to eat";
    } }
    public override void Release() { Press.Drop(ref input); }
    void Hit(char key) { inputCmd = Of('K', null); input = Press.MenuKey(g, key); if (input == null) Stop("WASD blocked. Release keys and start again"); }
    bool PollInput() {
        if (input == null) return true;
        int r = input.Poll(g);
        if (r > 0) { input = null; return true; }
        if (r < 0) Stop("Input blocked. Check Roblox focus");
        return false;
    }
    void Food(long now) { eat.Tick(g, mode, false); if (eat.StopReason != null) Stop(eat.StopReason); else { Eating = eat.Busy; since = now; } }

    public override void Tick() {
        long now = Now;
        if (now < 48) return;
        if (!W.RightSize(g)) { Stop("Roblox changed its size"); return; }
        if (Eating) { if (!Fought()) Food(now); return; }
        if (input != null && !input.AimingButton && !PollInput()) return;
        bool playing = phase == S.Playing;
        if (playing && grind.remaining <= 1 && now < nextFull && !fight.ScanDue) {      // only the lane of the letters
            Frame s = Cam.Screen(g, 144, 140, 512, 176);
            if (s != null) {
                Tile? key = RunSee.Prompt(s, last);
                if (key != null || last == null || RunSee.InLane(last.Value.at)) { Cmd? k = PressKey(key, now); if (k != null) Hit(k.Value.key); }
                return;
            }
        }
        Frame f = Cam.Window(g);
        if (f == null) { Stop("Could not see Roblox"); return; }
        now = Now; nextFull = now + (playing && (now - since >= 54000 || late) ? 56 : 82);
        if (Fought(f)) return;
        RunView v = RunSee.Read(f, last, Checks); bool low = Low(v.hunger);
        if (input != null) {
            WatchWallet(v); bool isLevel = inputCmd.kind == 'L';
            if (!StillThere(inputCmd, v, low) || (charged && isLevel)) {
                Press.Drop(ref input);
                if (isLevel && !charged && tries == 1) { cash = null; level = -1; tries = 0; }      // nothing was clicked yet
                return;
            }
            P spot = aim;
            if (!W.ClientToScreen(g, ref spot) || !input.AimedAt(spot)) { Stop("Roblox moved. Start again"); return; }
            PollInput(); return;
        }
        Cmd? act = Step(v, low, now); bool up = act == null && error == null && GetUp(v, low, now);
        if (((act != null && (act.Value.kind == 'E' || act.Value.kind == 'A')) || (up && v.OnFloor)) && f.Hotbar().inventory) { Stop("Close inventory first"); return; }
        if (error != null) { Stop(error); return; }
        if (act == null && !up) return;
        Cmd cmd = act == null ? Of('A', null) : act.Value;
        if (cmd.kind == 'K') { Hit(cmd.key); return; }
        if (cmd.kind == 'E') { Food(now); return; }
        inputCmd = cmd;
        if (cmd.kind == 'A') { face = (face + 30 + dice.Next(66)) % 125; input = Press.Station(g, new P(340 + face, 216)); }      // another spot on the machine each time
        else {
            aim = PointOf(cmd);
            if (cmd.kind == 'F') { right = !right; aim.x += right ? dice.Next(31, 45) : dice.Next(-44, -30); }
            input = Press.Button(g, aim);
        }
        if (input == null) Stop("Treadmill click blocked. Check focus");
    }
}

// ---------- running away from a fight ----------

// Sees that the character runs against a wall: it is animated, but the scenery stands still.
sealed class WallWatch {
    static readonly P[] Scene = {new P(48, 182), new P(180, 182), new P(48, 285), new P(180, 285), new P(48, 389), new P(180, 389), new P(306, 180), new P(426, 180)};
    sealed class Look { public long at; public int[] dx = new int[8 * 224], dy = new int[8 * 224], body = new int[224]; }
    Look last; long since = -1, ignore; int quiet;
    static int Luma(Frame f, int x, int y) { C c = f.At(x, y); return (77 * c.r + 150 * c.g + 29 * c.b) >> 8; }
    static Look Read(Frame f, long now) {
        Look s = new Look(); s.at = now;
        for (int i = 0; i < 224; i++) {
            int a = 6 + i % 16 * 6, b = 6 + i / 16 * 6;
            for (int k = 0; k < 8; k++) { int x = Scene[k].x + a, y = Scene[k].y + b; s.dx[k * 224 + i] = Luma(f, x + 6, y) - Luma(f, x - 6, y); s.dy[k * 224 + i] = Luma(f, x, y + 6) - Luma(f, x, y - 6); }
            s.body[i] = Luma(f, 350 + a, 342 + b);
        }
        return s;
    }
    static bool Stalled(Look now, Look old) {
        if (now.at - old.at > 325) return false;
        int moved = 0; for (int i = 0; i < 224; i++) if (Math.Abs(now.body[i] - old.body[i]) >= 7) moved++;
        if (moved < 8) return false;
        int edges = 0, matched = 0, stable = 0, near = 0, nearSame = 0;
        for (int k = 0; k < 8; k++) {
            int n = 0, same = 0;
            for (int i = k * 224; i < k * 224 + 224; i++)
                if (Math.Max(Math.Abs(old.dx[i]), Math.Abs(old.dy[i])) >= 16) { n++; if (Math.Max(Math.Abs(old.dx[i] - now.dx[i]), Math.Abs(old.dy[i] - now.dy[i])) <= 9) same++; }
            if (n >= 4 && 2 * same >= n) stable++;
            if (Scene[k].y >= 285) { near += n; nearSame += same; }
            edges += n; matched += same;
        }
        if (near >= 35 && 100 * nearSame < 15 * near) return false;      // far houses stand still while the road moves
        return edges >= 64 && stable >= 2 && matched * 100 >= edges * 32;
    }
    public void Reset() { last = null; since = -1; quiet = 0; }
    public void Turned(long now) { Reset(); ignore = Math.Max(ignore, now + 160); }
    public bool Blocked(Frame f, long now) {
        if (now < ignore) return false;
        Look s = Read(f, now), prev = last; last = s;
        if (prev == null) return false;
        if (!Stalled(s, prev)) { since = -1; quiet = 0; return false; }
        quiet++; if (since < 0) since = prev.at;
        if (quiet < 3 || now - since < 400) return false;
        Reset(); ignore = now + 1500; return true;
    }
}

// Plans the keys of the escape: double tap W, strafe, dash, jump and camera turns, in random order.
sealed class Sprint {
    public struct Ev { public long wait; public int key, flick; public bool down; }
    const int VW = 'W', VA = 'A', VS = 'S', VD = 'D', VQ = 'Q', SP = 0x20;
    static readonly int[][] Routes = {new int[] {VA, -1, 10, 1}, new int[] {VD, 1, 10, 1}, new int[] {VA, -1, 11, 1}, new int[] {VD, 1, 11, 1}, new int[] {VW, -1, 12, 0}, new int[] {VW, 1, 12, 0}, new int[] {VA, -1, 16, 0}, new int[] {VD, 1, 16, 0}};      // side, turn, length in 50 ms, dash
    readonly Random dice; public readonly List<Ev> queue = new List<Ev>();
    public long next, tap = -1, fullSince = -1, recover; public bool retry, walking, reverse; public int side, round, direction, lastRoute; readonly int[] turns = new int[3];
    public int dashUsed, dashLast; public long dashRefill;
    public Sprint(int seed) { dice = new Random(seed); }
    static Ev K(long wait, int key, bool down) { Ev e = new Ev(); e.wait = wait; e.key = key; e.down = down; return e; }
    static Ev F(long wait, int sign) { Ev e = new Ev(); e.wait = wait; e.flick = sign; return e; }
    static int Other(int k) { return k == VA ? VD : k == VD ? VA : k == VW ? VS : VW; }
    public int DashLeft(long now) { return now >= dashRefill ? 3 : 3 - dashUsed; }
    public bool DashOk(long now, int k) { return (k == VA || k == VD) && dashLast != k && DashLeft(now) > 0; }
    public void Dashed(long now, int k) { dashUsed = 4 - DashLeft(now); dashLast = k; dashRefill = now + 3000; }
    void PlanWalk() {
        int key; long ms;
        if (reverse) { key = Other(direction); ms = dice.Next(450, 701); }
        else { key = direction == 0 ? VA : direction == VA || direction == VD ? VW : dice.Next(2) == 0 ? VA : VD; ms = dice.Next(1100, 1601); }
        round++; direction = key; reverse = !reverse;
        queue.Add(K(ms, key, true)); queue.Add(K(0, key, false));
    }
    // Does not circle around one spot or go the same way forth and back.
    public int Steer(int dx) { return turns[0] != 0 && turns[0] == turns[2] && turns[1] == Math.Sign(dx) ? -dx : dx; }
    public void Turned(int dx) { turns[0] = turns[1]; turns[1] = turns[2]; turns[2] = Math.Sign(dx); }
    public void ForgetTurns() { turns[0] = turns[1] = turns[2] = 0; }
    public bool BreakAway(long now, List<int> held) {
        if (walking || tap >= 0 || now < recover || !held.Contains(VW) || held.Contains(SP) || held.Contains(VQ)) return false;
        int old = held.Find(delegate(int k) { return k == VA || k == VD; }), to = old != 0 ? Other(old) : dice.Next(2) == 0 ? VA : VD;
        queue.Clear(); next = now; side = 0; retry = false; fullSince = -1;
        if (old != 0) queue.Add(K(0, old, false));
        queue.Add(K(0, to, true)); queue.Add(F(dice.Next(610, 761), to == VA ? -1 : 1)); queue.Add(K(105, VW, false)); queue.Add(K(0, to, false));
        return true;
    }
    public void Plan(long now) {
        bool again = retry; retry = false;
        lastRoute = round == 0 ? dice.Next(8) : (lastRoute + 1 + dice.Next(7)) % 8;      // never the same one twice
        int[] r = Routes[lastRoute]; int carry = side; side = 0; bool dash = r[3] == 1;
        bool mirror = carry != 0 && r[0] != VW ? carry != r[0] : carry == 0 && dash && dashLast != 0 ? dashLast == r[0] : dice.Next(2) == 0;
        int pace = dice.Next(92, 109), hold = again ? 720 : U.Clamp(r[2] * 50 * pace / 100, 440, 1500), gap = carry != 0 ? 50 : dice.Next(50, 59);
        int key = again || r[0] == VW ? 0 : mirror ? Other(r[0]) : r[0], end = hold + 110;
        round++; direction = carry != 0 ? carry : key != 0 ? key : VW;
        List<Ev> list = new List<Ev>();      // here "wait" is the moment after the second W
        list.Add(K(hold, VW, false));
        bool canDash = dash && key != 0 && DashOk(now + 30 + gap + hold, key);
        if (!again) {
            if (canDash) { list.Add(K(hold, VQ, true)); list.Add(K(hold + 50, VQ, false)); end = Math.Max(end, hold + 135); }
            if (r[0] == VW) { list.Add(K(hold / 2, SP, true)); list.Add(K(hold / 2 + 50, SP, false)); }
        }
        if (key != 0) {
            if (carry == 0) queue.Add(K(0, key, true));
            if (r[2] == 16) { int cut = U.Clamp(400 * pace / 100, carry != 0 ? 90 : 35, end - 40); list.Add(K(cut, key, false)); key = Other(key); list.Add(K(cut, key, true)); }
            if (canDash) side = key; else list.Add(K(end, key, false));
        } else if (carry != 0) list.Add(K(90, carry, false));
        queue.Add(K(30, VW, true)); queue.Add(K(gap, VW, false)); queue.Add(K(0, VW, true));
        if (!again) list.Add(F((hold - 440) * (r[1] < 0 ? 1 : 3) / 4, mirror ? -r[1] : r[1]));
        for (int i = 1; i < list.Count; i++) for (int j = i; j > 0 && list[j - 1].wait > list[j].wait; j--) { Ev t = list[j]; list[j] = list[j - 1]; list[j - 1] = t; }      // keeps the order of equal moments
        long before = 0;
        foreach (Ev e in list) { Ev b = queue[queue.Count - 1]; b.wait = e.wait - before; queue[queue.Count - 1] = b; before = e.wait; Ev n = e; n.wait = 0; queue.Add(n); }
    }
    public bool Advance(long now, out Ev e) {
        e = new Ev();
        if (now < next) return false;
        if (queue.Count == 0) { if (walking) PlanWalk(); else if (now < recover) return false; else Plan(now); }
        e = queue[0]; queue.RemoveAt(0); next = now + e.wait;
        if (walking || e.flick != 0) return true;
        if (e.key == VW && e.down) tap = tap < 0 ? now : -1;
        else if (e.key == VW && tap < 0) recover = Math.Max(recover, now + 120);
        else if (e.key == VQ && !e.down) recover = Math.Max(recover, now + 220);
        else if ((e.key == VA || e.key == VD) && e.down) direction = e.key;
        return true;
    }
}

// Turns the camera with a short drag of the right button.
sealed class Turn {
    enum S { Nudge, Return, Refresh, Settle, Held, Drag, Flicked, Released }
    IntPtr g; P origin, anchor; bool again; public int left; S step; long next, expires;
    bool Owns { get { return step == S.Held || step == S.Drag || step == S.Flicked; } }
    public static Turn Start(IntPtr g, int dx, long now) {
        if (W.Down(W.RB) || !W.Front(g)) return null;
        Turn t = new Turn(); t.g = g; t.origin = W.Origin(g); t.anchor = new P(t.origin.x + 400, t.origin.y + 299);
        if (!W.Over(t.anchor, g) || (!W.MoveTo(t.anchor) && !W.SetCursorPos(t.anchor.x, t.anchor.y))) return null;
        t.left = dx; t.next = now + 40; t.expires = now + 1000; return t;
    }
    public bool Advance(long now) {
        P p;
        if (now >= expires) return false;
        if (now < next) return true;
        if (W.Down(W.RB) != Owns || !W.Front(g) || !W.GetCursorPos(out p) || W.Origin(g) != origin) return false;
        if (step == S.Released) { if (!W.Over(p, g) && W.Over(anchor, g)) W.MoveTo(anchor); return false; }
        if (step == S.Flicked) { if (!W.Mouse(W.RUP)) return false; step = S.Released; next = now + 110; return true; }
        if (step <= S.Settle) {
            if (!W.Over(anchor, g)) return false;
            if (step != S.Return && p != anchor) {
                if (again || !W.SetCursorPos(anchor.x, anchor.y)) return false;
                again = true; if (step == S.Settle) step = S.Refresh; next = now + 40; return true;
            }
            if (!W.Over(p, g)) return false;
            if (step == S.Settle) { if (!W.Mouse(W.RDOWN)) return false; step = S.Held; next = now + 60; return true; }
            W.Move(step == S.Nudge ? 3 : step == S.Return ? -3 : 0); next = now + (step == S.Refresh ? 80 : 40); step++; return true;
        }
        if (!W.Over(p, g) || Math.Abs(p.x - anchor.x) > (step == S.Drag ? 64 : 5) || Math.Abs(p.y - anchor.y) > 3) return false;
        int dx = step == S.Held ? U.Clamp(left, -12, 12) : left;      // the first movement only makes the game start turning
        W.Move(dx); left -= dx; next = now + (step == S.Held ? 40 : 55); step++; return true;
    }
    public static void Drop(ref Turn t) { if (t != null && t.Owns) W.Mouse(W.RUP); t = null; }
}

sealed class Fight {
    public bool Escape = true; public int Critical, RunHp = 80, StopHp = 10, Power = 1500;      // critical 1 = stop the macro, 2 = close Roblox
    enum Answer { Normal, Run, Stop, Close }
    Answer answer; int hits, low, critical; public int Hp = -1; long scan; bool sent; public bool Emergency;
    readonly Sprint sprint = new Sprint(Environment.TickCount); readonly List<int> held = new List<int>(); Turn turn; long deferredAt = -1; int deferred; readonly WallWatch walls = new WallWatch(); public Players players; Frame seen;

    public bool Evading { get { return answer == Answer.Run; } }
    public bool ScanDue { get { return answer != Answer.Normal || Due(Clock.Now); } }
    bool Due(long now) { return now >= scan && sprint.tap < 0; }
    public static Fight Test(bool escape, int critical, int[] hp, bool red) {      // only for the self-check
        Fight f = new Fight(); f.Escape = escape; f.Critical = critical; foreach (int h in hp) f.Judge(red, h); return f;
    }
    public string Now { get { return answer.ToString(); } }
    void Judge(bool red, int hp) {
        if (!red || hp < 0) { hits = low = critical = 0; Hp = -1; answer = Answer.Normal; return; }
        if (++hits >= 2) Hp = hp;
        low = hp <= RunHp ? low + 1 : 0; critical = hp <= StopHp ? critical + 1 : 0;
        answer = Critical != 0 && critical >= 3 ? (Critical == 2 ? Answer.Close : Answer.Stop) : Escape && low >= 2 ? Answer.Run : Answer.Normal;
    }
    void LetGo() {
        if (turn != null && players != null) players.Released(Clock.Now);
        Turn.Drop(ref turn); deferredAt = -1;
        for (int i = held.Count - 1; i >= 0; i--) W.Key(held[i], false);
        held.Clear(); walls.Reset(); sprint.queue.Clear(); sprint.side = 0; sprint.next = 0; sprint.tap = -1;
    }
    void Halt() {
        if (answer == Answer.Run) answer = Answer.Normal;
        if (players != null) players.Stop();
        LetGo(); sprint.round = 0; sprint.ForgetTurns(); sprint.fullSince = -1; sprint.retry = false;
    }
    public void Suspend() { Halt(); hits = low = critical = 0; Hp = -1; answer = Answer.Normal; scan = 0; sent = Emergency = false; }
    void SeeStamina(int pct, long now) {
        bool walk = pct < 0 ? sprint.walking : pct < (sprint.walking ? 40 : 15);
        if (!walk && !sprint.walking && sprint.round > 0 && pct >= 99) {
            if (sprint.fullSince < 0) sprint.fullSince = now;
            if (now - sprint.fullSince >= 1750 && sprint.tap < 0) { sprint.fullSince = -1; sprint.retry = true; return; }      // a full bar means that the sprint did not start
        } else sprint.fullSince = -1;
        if (walk == sprint.walking) return;
        LetGo(); sprint.walking = walk; sprint.retry = !walk; sprint.reverse = false; sprint.direction = 0; sprint.recover = now + 120;
    }
    void Observe(Frame f, long now) {
        int pct = f == null ? -1 : f.StaminaPct(); SeeStamina(pct, now);
        if (pct < 0 || sprint.walking || sprint.round == 0 || turn != null || held.Contains(W.SPACE) || held.Contains('Q')) { walls.Reset(); return; }
        if (walls.Blocked(f, now) && sprint.BreakAway(now, held)) deferredAt = -1;
    }
    bool FreeMouse(long now) { return players == null || players.Free(now); }
    bool Drive(IntPtr g) {
        long now = Clock.Now;
        if (sprint.tap < 0 && turn != null) {
            int before = turn.left; bool goes = turn.Advance(now);
            if (before != 0 && turn.left == 0) { sprint.Turned(before); walls.Turned(now); }
            if (!goes) { Turn.Drop(ref turn); if (players != null) players.Released(now); }
        }
        now = Clock.Now;
        if (sprint.tap >= 0 && now - sprint.tap > 110) { LetGo(); sprint.recover = now + 120; return true; }      // too late for a double tap, so start over
        if (sprint.tap < 0 && turn == null && FreeMouse(now) && !sprint.walking && deferredAt >= 0) { long at = deferredAt; deferredAt = -1; if (now - at <= 850) turn = Turn.Start(g, sprint.Steer(deferred), now); }
        Sprint.Ev e;
        while (sprint.Advance(now, out e)) {
            if (e.flick != 0) {
                int dx = e.flick * Power;
                if (turn == null && FreeMouse(now)) { deferredAt = -1; turn = Turn.Start(g, sprint.Steer(dx), now); } else { deferredAt = now; deferred = dx; }
                continue;
            }
            if ((e.down && W.Down(e.key)) || !W.Front(g) || !W.Key(e.key, e.down)) { Halt(); return false; }
            if (e.down) { if (e.key == 'Q') sprint.Dashed(Clock.Now, sprint.direction); held.Add(e.key); } else held.Remove(e.key);
            if (e.key == 'W' && sprint.tap >= 0) {      // the double tap is done in one go, so that nothing can delay it
                long start = sprint.tap; Thread.Sleep((int)Math.Max(0, sprint.next - now)); now = Clock.Now;
                if (!W.Front(g)) { LetGo(); return false; }
                if (now - start > 110) { LetGo(); sprint.recover = now + 150; return true; }
            }
        }
        return true;
    }
    public bool Tick(IntPtr g, bool active, bool may) { return Look(g, active, may, null); }
    public bool TickOn(IntPtr g, Frame f) { return Look(g, true, true, f); }
    // True while a fight takes over.
    bool Look(IntPtr g, bool active, bool may, Frame given) {
        long now = Clock.Now; seen = null;
        if (!active || W.IsIconic(g) || (Due(now) && !W.IsPlayer(g))) { Suspend(); return false; }
        if (Due(now)) {
            scan = now + 150; Frame f = given ?? Cam.Window(g); Observe(f, now); seen = f == null || f.crop ? null : f;
            bool red = false; int hp = f == null ? -1 : f.Combat(out red);
            Judge(red, hp); if (Hp < 0) sent = false;
        }
        if (!may || !W.Front(g) || W.Down(W.CTRL) || W.Down(W.ALT) || W.Down(W.LWIN) || W.Down(W.RWIN) || W.Down(W.LB)) { Halt(); return false; }
        if (answer == Answer.Normal) { Halt(); return false; }
        if (answer == Answer.Run) {
            if (players != null && seen != null) players.Step(g, seen, now, turn != null, deferredAt >= 0 && now - deferredAt <= 850);
            seen = null; Drive(g); return true;
        }
        Halt(); if (!sent) sent = Emergency = true;
        return true;
    }
    // Ten seconds of running away, to try the turn strength. False = something blocked the keys.
    public bool Practice(IntPtr g) {
        long now = Clock.Now;
        if (Due(now)) { scan = now + 150; Observe(Cam.Window(g), now); }
        return Drive(g);
    }
}

sealed class RunTest : Job {
    public override string Label { get { return "Escape test, " + Math.Max(0, 10 - Now / 1000) + " s"; } }
    public override string Line { get { return "Turn strength " + fight.Power; } }
    public override void Release() { fight.Suspend(); }
    public override void Tick() { if (Now < 48) return; if (Now > 10000) Stop("Escape test finished"); else if (!fight.Practice(g)) Stop("Escape test blocked"); }
}

// Eats like the chosen training would, without training.
sealed class FoodTry : Job {
    int from = -1;
    public override string Label { get { return "Food test"; } }
    public override string Line { get { return eat.Meals + " eaten"; } }
    public override void Tick() {
        if (Now < 350 || Fought()) return;
        eat.Tick(g, mode, false); Eating = eat.Busy;
        if (eat.StopReason != null) { Stop(eat.StopReason); return; }
        if (eat.Percent < 0) { if (Now > 6000) Stop("Hunger bar not readable"); return; }
        if (from < 0) from = eat.Percent;
        if (!Eating) Stop(eat.Meals == 0 ? "Hunger is " + eat.Percent + "%, it eats at " + eat.Low + "% or below" : "Hunger " + from + "% to " + eat.Percent + "%, " + eat.Meals + " eaten");
    }
}
// Films the player list while standing still.
sealed class ListTry : Job {      // with an own list, because the fight watch ends its film whenever there is no fight
    long next; public readonly Players list = new Players();
    public override string Label { get { return "Player list test"; } }
    public override string Line { get { return list.Status; } }
    public override void Release() { list.Stop(); }
    public override void Tick() {
        if (Now < 350 || Clock.Now < next || Fought()) return;
        next = Clock.Now + 150; Frame f = Cam.Window(g); if (f == null) return;
        if (f.Hotbar().inventory) { Stop("Close the inventory first"); return; }
        list.Step(g, f, Clock.Now, false, false);
        if (list.Done) Stop("Player list: " + list.Status);
    }
}

// ---------- pictures as rows of 64 dots ----------

static class Mask {
    public static ulong Row(Frame f, int x, int y, bool red) {
        ulong w = 0; int at = y * 800 + x;
        for (int i = 0; i < 64; i++) {
            int p = f.d[at + i], r = p >> 16 & 255, g = p >> 8 & 255;
            if (red ? r > 135 && r > g + 45 : r > 140 && g > 140 && (p & 255) > 140) w |= 1ul << i;
        }
        return w;
    }
    public static bool Is(Frame f, int x, int y, ulong[] want, bool red, int limit) {
        int bad = 0;
        for (int i = 0; i < want.Length; i++) { bad += U.Bits(Row(f, x, y + i, red) ^ want[i]); if (bad > limit) return false; }
        return true;
    }
}

// ---------- striking speed: buys the training in a shop, then punches when the glove shows ----------

static class SpeedSee {
    static readonly ulong[] ToolText = {0x2000001e0005003c, 0x100040100, 0x3c71c7800e453304, 0x228a288c01011118, 0x228a2810111d1100, 0x2208288001251100, 0x3c71c79e0e45133c, 0, 0, 0, 0, 0x200001f000, 0, 0x78f27c1dc4000, 0x4412442044000, 0x402042c44000, 0x4402042044000, 0x7802042444000, 0x4000000000000, 0x3800000000000};
    public static readonly ulong[] Near = {0x4400000000020006, 0x400000000020029, 0x5d9d58636663bb22, 0x5555688142a2aa24, 0x545568c166a2ab28, 0x555568a152a2aaa9, 0x559598e176a3aba6, 0x80000000000};
    public static readonly ulong[] Hit = {0x80, 0, 0x79c3c70e07473881, 0x224488004488082, 0xf3e0481e00508283, 0x8800481100508280, 0x8824489100488080, 0xf9c3c71600473883};
    public static bool Tool(Frame f, int c) {
        for (int y = 514; y <= 520; y++) for (int dx = -3; dx <= 3; dx++) if (Mask.Is(f, c - 32 + dx, y, ToolText, false, 46)) return true;
        return false;
    }
    static bool Search(Frame f, ulong[] want, bool red, int x0, int x1, int y0, int y1) {
        int least = U.Bits(want[2]) - 7, most = 128 - (57 - U.Bits(want[2]));
        for (int y = y0; y < y1; y++) {
            ulong a = Mask.Row(f, x0, y + 2, red);
            for (int x = x0; x < x1; x += 64) {
                ulong b = Mask.Row(f, x + 64, y + 2, red), lo = a, hi = b; int n = U.Bits(a) + U.Bits(b);
                if (n >= least && n <= most)
                    for (int i = x; i < Math.Min(x + 64, x1); i++) {
                        if (U.Bits(lo ^ want[2]) <= 7 && Mask.Is(f, i, y, want, red, 26)) return true;
                        lo = lo >> 1 | hi << 63; hi >>= 1;
                    }
                a = b;
            }
        }
        return false;
    }
    // Red = "stand near a bag", white = "hit the bag". The usual place first, then the rest.
    public static bool Prompt(Frame f, bool red) {
        ulong[] w = red ? Near : Hit; int x0 = red ? 302 : 366, x1 = red ? 386 : 430, y0 = red ? 332 : 466, y1 = red ? 406 : 501;
        return Search(f, w, red, x0, x1, y0, y1) || Search(f, w, red, 130, x0, y0, y1) || Search(f, w, red, x1, 521, y0, y1) || Search(f, w, red, 130, 521, 0, y0) || Search(f, w, red, 130, 521, y1, 592);
    }
    static readonly int[][] Areas = {new int[] {210, 591, 125, 398}, new int[] {12, 210, 125, 398}, new int[] {591, 788, 125, 398}, new int[] {12, 788, 50, 125}, new int[] {12, 788, 398, 490}};
    static readonly int[] Shape = {5, -4, 12, -4, 19, -4, 6, 5, 13, 6, 19, 5, 15, 10}, Cuff = {1, 12, 5, 13, 8, 15, 6, 17}, Around = {-3, 0, 28, 0, 21, 14, 12, -14};
    static bool Red(Frame f, int x, int y) { C c = f.At(x, y); return c.r >= 120 && c.r > 2 * c.g && c.r > 2 * c.b && c.g > 24 && Math.Abs(c.g - c.b) < 40; }
    // The red glove on the bag: its shape scales with the width of one red line.
    public static bool Glove(Frame f) {
        foreach (int[] a in Areas) for (int y = a[2]; y < a[3]; y += 3) for (int x = a[0]; x < a[1];) {
            if (!Red(f, x, y)) { x += 3; continue; }
            int left = x; while (left > 0 && Red(f, left - 1, y)) left--;
            while (x < 800 && Red(f, x, y)) x++;
            int w = x - left, row = y;
            if (!U.In(w, 10, 120) || left < w / 2 || x + w / 2 >= 800 || y < w || y + w >= 599) continue;
            Func<int[], Predicate<P>, int> n = delegate(int[] dots, Predicate<P> t) { int k = 0; for (int i = 0; i < dots.Length; i += 2) if (t(new P(left + w * dots[i] / 25, row + w * dots[i + 1] / 25))) k++; return k; };
            if (n(Shape, delegate(P p) { return Red(f, p.x, p.y); }) < 6) continue;
            if (n(Cuff, delegate(P p) { C c = f.At(p.x, p.y); return c.b >= 44 && c.b > c.r && c.g >= c.r && c.b - c.g < 45 && c.b - c.r < 65; }) < 2) continue;
            if (n(Around, delegate(P p) { return f.At(p.x, p.y).Hi < 75; }) >= 3) return true;
        }
        return false;
    }
}

// Four left punches and one right punch for every glove.
sealed class Combo {
    public int sent, step; public long ready = -1, styleLost = -1; long clear = -1; bool latched, queued;
    // 0 = nothing, 1 = left, 2 = right.
    public int Next(long now, bool glove, int[] delays) {
        if (glove) { clear = -1; if (!latched && step == 0) queued = true; latched = true; }
        else { if (clear < 0) clear = now; if (now - clear >= 30) latched = false; }
        if (ready >= 0 && now < ready) return 0;
        if (step == 4) { step = 0; sent++; ready = now + delays[4]; return 2; }
        if (step == 0 && !queued) return 0;
        queued = false; ready = now + delays[step]; step++; sent++; return 1;
    }
}

sealed class Speed : Job {
    enum S { Inspect, Aiming, Bought, Selected, Used, Combat, Punching, Clear }
    public P? Spot; public int Goal; public bool Preview; public int[] Delays = {1050, 1050, 1050, 1050, 250};
    public Live live = new Live();
    S phase; Press input; long next, deadline, emptySince = -1, until = -1, unitStart; int misses, last, average; bool retried, sawPrompt; Combo combo = new Combo(); string message = "";

    public void Begin() { unitStart = Clock.Now; if (!Preview && Goal > 0) live.Begin(); Inspect("Checking slot 2"); }
    void Inspect(string text) { emptySince = until = -1; combo = new Combo(); misses = 0; phase = S.Inspect; message = text; next = Clock.Now + 450; deadline = next + 3000; }
    public override bool Starting { get { return phase == S.Inspect && Rounds == 0 && misses == 0 && Clock.Now < next; } }
    public override int Wait { get { return 12; } }
    public override void Release() { Press.Drop(ref input); }
    public override string Label { get { return Preview ? "Preview: no click" : message; } }
    public override string Line { get {
        string s = "Round " + (Rounds + 1) + ": " + combo.sent + "/20" + (Rounds > 0 ? ", last " + last + (last == 20 ? " valid" : last < 20 ? " too few" : " too many") : "");
        return s + live.Eta(Goal, average > 0 ? average : 4 * (Delays[0] + Delays[1] + Delays[2] + Delays[3] + Delays[4]));
    } }
    void Issue(Press p, S to, string text) { if (p == null) { Stop("Input blocked. Check Roblox focus"); return; } phase = to; input = p; message = text; deadline = Clock.Now + 5000; }
    // Using the tool can end an older training. It is started again once, and only when the slot stays empty without a prompt.
    void SeeStart(long now, bool empty, bool prompt) {
        sawPrompt |= prompt;
        if (!empty || sawPrompt) { emptySince = -1; misses = 0; return; }
        misses++; if (emptySince < 0) emptySince = now;
        if (misses < 4 || now - emptySince < 1500) return;
        if (retried) Stop("Tool disappeared twice. Check training"); else if (Spot == null) Stop("Tool gone. Set a buy spot"); else { retried = true; Inspect("Restarting training"); }
    }
    bool SeeTool(bool there) {
        if (there) { misses = 0; return true; }
        if (++misses < 4) return false;
        if (combo.sent == 0) { Stop("Tool lost before the first punch"); return false; }
        retried = false; last = combo.sent; Rounds++; int ms = (int)(Clock.Now - unitStart); unitStart = Clock.Now;
        average = Rounds == 1 ? ms : (3 * average + ms) / 4; if (Goal > 0) live.AfterUnit();
        Inspect("Round done. Checking tool"); return false;
    }
    static bool ToolIn(Frame f, View v) { return v.slots.Count > 1 && !v.slots[1].empty && SpeedSee.Tool(f, v.slots[1].at.x); }

    public override void Tick() {
        if (!Preview) {
            if (Fought()) return;
            if (input == null && combo.step == 0 && (phase == S.Inspect || phase == S.Punching) && Clock.Now >= next) eat.Tick(g, 1, false);
            if (eat.StopReason != null) { Stop(eat.StopReason); return; }
            if (eat.Busy) { Eating = true; return; }
        }
        if (live.Waiting) {
            message = "Checking fatigue"; string why; int r = live.Poll(g, out why);
            if (r == 0) return;
            if (r < 0) { Stop(why); return; }
            if (live.Reached(Goal)) { Stop(Goal + "% fatigue reached"); return; }
            Inspect("Checking slot 2");
        }
        if (input != null) {
            int r = input.Poll(g);
            if (r == 0) return;
            if (r < 0) { if (phase == S.Punching) combo.sent--; Stop(phase == S.Aiming ? "Pointer missed the buy spot. Unlock the mouse" : "Input interrupted"); return; }
            input = null;
            if (phase == S.Aiming) { if (Preview) { Stop("Preview reached the buy spot. Nothing was clicked"); return; } phase = S.Bought; message = "Clicked. Checking slot 2"; deadline = Clock.Now + 5000; }
        }
        long now = Clock.Now;
        if (now < next) return;
        if (Eating) { deadline = now + 3000; Eating = false; }
        next = now + (phase == S.Punching ? 16 : 80);
        if (until >= 0 && now >= until) { Stop("Tool still there. Check training"); return; }
        if (now >= deadline) { Stop(phase == S.Bought ? "Purchase not confirmed. Check slot 2" : phase == S.Selected ? "Slot 2 not equipped" : phase == S.Used ? "No training prompt found" : phase == S.Combat ? "Slot 1 not equipped" : phase == S.Clear ? "Could not unequip" : "Cannot read the hotbar"); return; }
        // The fast picture only while the training runs well. Any change is checked with the picture of the window.
        Frame f = null; View v = null; bool sure = false;
        if (phase == S.Punching && (f = Cam.Screen(g)) != null) { v = f.Hotbar(); sure = !v.inventory && v.Equipped == 0 && ToolIn(f, v); }
        if (!sure) { f = Cam.Window(g); if (f == null) { emptySince = -1; return; } v = f.Hotbar(); }
        if (phase != S.Punching && SpeedSee.Prompt(f, true)) { Stop("Stand near a punching bag"); return; }
        if (v.inventory) { Stop("Close inventory first"); return; }
        if (v.slots.Count == 0) { emptySince = -1; return; }
        bool there = sure || ToolIn(f, v), filled = v.slots.Count > 1 && !v.slots[1].empty;
        if (Preview && (there || v.Equipped >= 0 || filled)) { Stop("The preview needs an empty slot 2 and nothing equipped"); return; }
        if (phase == S.Combat || phase == S.Punching) {
            if (!there && filled) { misses = 0; return; }      // a covered text is not a used up tool
            if (!SeeTool(there)) return;
            if (v.Equipped != 0) { if (phase == S.Punching) { if (combo.styleLost < 0) combo.styleLost = now; if (now - combo.styleLost >= 400) Stop("Fighting style unequipped"); } return; }
            combo.styleLost = -1; phase = S.Punching; deadline = now + 2000;
            if (combo.step == 0 && (combo.ready < 0 || now >= combo.ready)) message = "Watching for the glove";
            int act = combo.Next(now, SpeedSee.Glove(f), Delays);
            if (act == 0) return;
            input = Press.Punch(g, act == 2);
            if (input == null) { combo.sent--; Stop("Punch blocked. Check Roblox focus"); } else message = combo.step == 0 ? "Right punch" : "Left punch " + combo.step + "/4";
            return;
        }
        if (phase == S.Clear) { if (v.Equipped < 0) { phase = S.Inspect; misses = 0; } return; }
        bool prompt = (there || phase == S.Used) && SpeedSee.Prompt(f, false);
        if (there && prompt) {
            misses = 0; until = now + 90000;
            if (v.Equipped == 0) { phase = S.Combat; deadline = now + 3000; } else Issue(Press.Key(g, '1'), S.Combat, "Equipping style");
            return;
        }
        if (phase == S.Used) { SeeStart(now, !there && !filled, prompt); return; }
        if (there) {
            if (v.slots[1].selected) { sawPrompt = false; misses = 0; emptySince = -1; Issue(Press.Button(g, new P(400, 310)), S.Used, "Starting training"); }
            else if (phase != S.Selected) Issue(Press.Key(g, '2'), S.Selected, "Equipping slot 2");
            return;
        }
        if (phase != S.Inspect) return;
        if (filled) { Stop("Check the item in slot 2"); return; }
        if (++misses < 3) return;
        if (Spot == null) { Stop("Set a buy spot first"); return; }
        if (v.Equipped >= 0) { Issue(Press.Key(g, Eat.Digit(v.Equipped)), S.Clear, "Unequipping"); return; }
        Issue(Press.Shop(g, Spot.Value, Preview), S.Aiming, "Aiming at the buy spot");
    }
}

// ---------- solo durability: drains HP, stops in time, heals and starts again ----------

// Its own HP reader, because here the end of the bar decides over life and death.
static class SoloSee {
    public const int Hidden = -1, RedBar = -2;
    static readonly ulong[] ToolText = {0x0000101e0000, 0x000010000000, 0x000393820000, 0x0004544c0000, 0x000454500000, 0x000454500000, 0x0003938e0000, 0, 0, 0, 0x0025040000f0, 0x000404000010, 0x45a53ce28a10, 0x002504028a10, 0x28a544a28a10,
        0x002504128810, 0x11253ca2f0f0, 0x100000000000, 0x0c0000000000, 0, 0x000040200f80, 0x000000000200, 0x058d4f276200, 0x045141282200, 0x045141282200, 0x045141282200, 0x079141292200, 0x040000000000, 0x038000000000};
    public static bool Tool(Frame f, int c) {
        ulong[] rows = new ulong[35]; for (int j = 0; j < 35; j++) rows[j] = Mask.Row(f, c - 27, j + 509, false);
        for (int top = 0; top <= 6; top++) for (int dx = 0; dx < 7; dx++) {
            int bad = 0; bool ok = true;
            for (int i = 0; i < 29 && ok; i++) { bad += U.Bits((rows[top + i] >> dx & 0xffffffffffff) ^ ToolText[i]); ok = !(bad > 30 || (i == 6 && bad > 11) || (i == 18 && bad > 23)); }
            if (ok) return true;
        }
        return false;
    }
    static bool DeepRed(C c) { return c.r >= 75 && c.r > 2 * c.g && c.g <= 35 && c.b <= 30; }
    static bool Bright(C c) { return c.g > 86 && c.g > c.b + 34 && Math.Max(c.r, c.g) > 145 && c.b < 96; }
    static bool Spent(C c) {
        return (U.In(c.r, 30, 92) && c.Hi - c.Lo <= 9) || (U.In(c.r, 121, 201) && U.In(c.g, 27, 96) && U.In(c.b, 25, 98) && Math.Abs(c.g - c.b) <= 26 && c.r >= Math.Max(c.g, c.b) + 42)
            || (U.In(c.g, 28, 78) && Math.Abs(c.g - c.b) <= 10 && c.r > c.g && c.r <= 180 && c.r <= 3 * c.g);
    }
    static int Width(Frame f, int y) {
        int streak = 0, n = -1, filled = 0, last = 0, shaded = 0; bool orange = false, green = false;
        for (int i = 0; i < 238; i++) {
            C c = f.At(18 + i, y);
            if (Spent(c)) { streak++; if (streak == 3 || i == 237) { n = i + 1 - streak; break; } continue; }
            streak = 0; bool lit = Bright(c);
            if (lit || (U.In(c.b, 24, 80) && c.g >= 46 && c.g > c.b + 13 && Math.Max(c.r, c.g) >= 69)) { filled++; last = i + 1; if (!lit) shaded++; orange |= c.r > c.g + 10; green |= c.g > c.r + 10; }
        }
        if (shaded > 4 && !(orange && green)) return -1;
        if (n < 0) return filled >= 228 && last >= 235 ? last : -1;
        if (filled * 4 < n * 3) return -1;
        int tail = 238 - n;
        if (tail >= 12) {      // a second lit part or a missing bar behind the edge
            int bright = 0, spent = 0;
            foreach (int i in new int[] {n + tail / 2, n + 3 * tail / 4, 235}) { C c = f.At(18 + i, y); if (Bright(c)) bright++; if (Spent(c)) spent++; }
            if (bright == 3 || (n == 0 && spent < 2)) return -1;
        }
        return n;
    }
    public static int Hp(Frame f) {
        List<int> rows = new List<int>(); int red = 0;
        for (int y = 108; y < 113; y++) {
            C c = f.At(218, y);
            if (DeepRed(f.At(30, y)) && DeepRed(f.At(55, y)) && c.r >= 65 && c.r > c.g + 20 && c.g > c.b + 8) { red++; continue; }
            int n = Width(f, y); if (n >= 0) rows.Add(n);
        }
        if (red >= 3) return RedBar;
        if (rows.Count < 3) return Hidden;
        rows.Sort(); int mid = rows[rows.Count / 2];
        foreach (int n in rows) if (Math.Abs(n - mid) > 4) return Hidden;
        return mid;
    }
    public static SoloView Read(Frame f) {
        SoloView v = new SoloView(); View bar = f.Hotbar();
        v.hp = Hp(f); v.hunger = f.Meter(); v.equipped = bar.Equipped;
        if (bar.inventory) v.slot = Tile1.Inventory;
        else if (bar.slots.Count > 0) {
            Slot first = bar.slots[0];
            if (!first.empty && Tool(f, first.at.x)) v.slot = Tile1.Tool;
            else if (bar.slots.FindIndex(1, delegate(Slot s) { return !s.empty && !s.stack && Tool(f, s.at.x); }) > 0) v.slot = Tile1.Misplaced;
            else v.slot = first.empty ? Tile1.Empty : Tile1.Other;
        } else v.slot = v.hunger >= 0 && f.Stamina() >= 0 && !f.MaybeHotbar() ? Tile1.Empty : Tile1.Unreadable;      // without any item the game hides the hotbar
        return v;
    }
}
enum Tile1 { Unreadable, Empty, Tool, Other, Misplaced, Inventory }
sealed class SoloView { public int hp = SoloSee.Hidden, hunger = -1, equipped = -1; public Tile1 slot; }

sealed class SoloRound {
    public enum S { Inspect, Clearing, Bought, Equipping, Active, Stopping, Healing }
    public enum Do { None, Buy, Key, Start, Stop, StopHidden, Eat }
    public S phase; public int hp = -1, target = -1, rounds, peak, key; public string error;
    long since, full = -1, missing = -1, unreadable = -1, stableAt = -1, lastDrop, lastChange; Tile1 stableSlot; int stableEquipped, low, afterStop;
    readonly Queue<KeyValuePair<long, int>> recent = new Queue<KeyValuePair<long, int>>();      // several hits can land before the stop click works

    public bool Rechecking { get { return missing >= 0; } }
    public bool Watching { get { return phase == S.Active || phase == S.Stopping; } }
    public bool Draining { get { return phase == S.Active && peak > 1; } }
    void Enter(S p, long now) { phase = p; since = now; stableAt = missing = unreadable = -1; }
    Do Fail(string why) { error = why; return Do.None; }
    void Observe(long now, int n) {
        if (n >= low) return;
        while (recent.Count > 0 && now - recent.Peek().Key >= 200) recent.Dequeue();
        recent.Enqueue(new KeyValuePair<long, int>(now, low)); low = n; lastDrop = now; peak = Math.Max(peak, recent.Peek().Value - n);
    }
    bool Settled(SoloView v, long now) {
        if (stableAt >= 0 && stableSlot == v.slot && stableEquipped == v.equipped) return now - stableAt >= 80;
        stableAt = now; stableSlot = v.slot; stableEquipped = v.equipped; return false;
    }
    public static bool SafeToBuy(SoloView v, bool hungry) { return v.hp >= 0 && Frame.HealthPct(v.hp) == 100 && v.hunger >= 0 && v.slot == Tile1.Empty && v.equipped < 0 && !hungry; }
    // False = wait, or see error.
    public bool SampleHp(int m, long now) {
        error = null;
        if (m == SoloSee.RedBar) { hp = -1; error = "Red HP bar. Solo durability stopped"; return false; }
        if (m >= 0) { hp = m; if (Frame.HealthPct(m) == 0) { error = "0% HP. Solo durability stopped"; return false; } missing = -1; return true; }
        hp = -1; full = stableAt = -1; if (missing < 0) missing = now;
        if (now - missing >= (phase == S.Active ? 240 : 2200)) error = phase == S.Active ? "HP hidden during training. Check the tool" : "HP hidden. Check the game's bars";
        return false;
    }
    public Do StepChecked(SoloView v, bool hungry, long now, Func<SoloView> again) {
        Do act = Step(v, hungry, now);
        if (v.hp == SoloSee.Hidden && error != null && Draining) {      // look at everything once more before an emergency stop
            SoloView w = again();
            if (w != null && w.hp != SoloSee.Hidden) return Step(w, false, now);
            if (w != null && w.slot == Tile1.Tool && w.equipped == 0 && w.hunger >= 0) { error = null; return Do.StopHidden; }
        }
        return act;
    }
    public Do Step(SoloView v, bool hungry, long now) {
        if (!SampleHp(v.hp, now)) return Do.None;
        long elapsed = now - since;
        switch (phase) {
        case S.Active:
            Observe(now, hp); target = peak == 0 ? -1 : hp - Math.Max(0, hp - 6) / peak * peak;
            if (hp <= peak + 5) { target = hp; Enter(S.Stopping, now); afterStop = hp; lastChange = now; return Do.Stop; }
            if (Draining && hp >= low + 3 && now - lastDrop >= 2000) { target = afterStop = low; Enter(S.Healing, now); }      // the game ended it itself, never switch it on again
            else if (now - lastDrop >= 8000) return Fail("HP does not go down. Check the durability tool");
            return Do.None;
        case S.Stopping:
            if (hp < afterStop) { afterStop = target = hp; lastChange = now; if (elapsed > 600) return Fail("HP still falling. Check the tool now"); }
            if (hp >= afterStop + 2 && now - lastChange >= 350) Enter(S.Healing, now); else if (elapsed > 25000) return Fail("Healing not detected. Check the tool");
            return Do.None;
        case S.Healing: if (hp + 2 < afterStop) return Fail("HP still falling. Check the tool now"); if (elapsed > 300000) return Fail("Healing took too long. Check HP"); break;
        case S.Inspect: if (elapsed > 300000) return Fail("Healing took too long. Check HP"); break;
        case S.Bought: if (elapsed > 5500) return Fail("Purchase not confirmed. Check slot 1 and cash"); break;
        case S.Equipping: if (elapsed > 3000) return Fail("Slot 1 not equipped"); break;
        case S.Clearing: if (elapsed > 3000) return Fail("Could not unequip the item"); break;
        }
        if (v.slot == Tile1.Inventory) return Fail("Close inventory first");
        if (v.hunger < 0 || v.slot == Tile1.Unreadable) { full = stableAt = -1; if (unreadable < 0) unreadable = now; return now - unreadable > 4000 ? Fail("Cannot read hotbar or hunger") : Do.None; }
        unreadable = -1; bool settled = Settled(v, now);
        if (v.slot == Tile1.Other || v.slot == Tile1.Misplaced) return !settled ? Do.None : Fail(v.slot == Tile1.Other ? "Clear slot 1 or put Solo Durability there" : "Move Solo Durability to slot 1");
        if (phase == S.Bought) { if (v.slot != Tile1.Tool || !settled) return Do.None; Enter(S.Inspect, now); }
        if (phase == S.Clearing) { if (v.equipped >= 0 || !settled) return Do.None; Enter(S.Inspect, now); }
        if (phase == S.Equipping) { if (v.slot != Tile1.Tool || v.equipped != 0 || !settled) return Do.None; Enter(S.Inspect, now); }
        if (hungry) { full = stableAt = -1; return Do.Eat; }
        if (Frame.HealthPct(hp) != 100) { full = -1; return Do.None; }
        if (full < 0) full = now;
        if (now - full < 240 || !settled) return Do.None;
        if (phase == S.Healing) { rounds++; Enter(S.Inspect, now); }
        if (v.slot == Tile1.Tool) {
            if (v.equipped != 0) { Enter(S.Equipping, now); key = 0; return Do.Key; }
            peak = 0; low = hp; lastDrop = now; recent.Clear(); full = target = -1; Enter(S.Active, now); return Do.Start;
        }
        if (v.equipped >= 0) { Enter(S.Clearing, now); key = v.equipped; return Do.Key; }
        if (!SafeToBuy(v, hungry)) return Do.None;
        Enter(S.Bought, now); return Do.Buy;
    }
}

sealed class Solo : Job {
    public P? Spot; public bool Preview;
    readonly SoloRound s = new SoloRound(); Press input; string after; long next = 200;

    public override bool Starting { get { return Now < 350 && input == null && s.phase == SoloRound.S.Inspect; } }
    public override int Wait { get { return s.Watching ? 8 : 16; } }
    public override void Release() { Press.Drop(ref input); after = null; }
    static string Pct(int w) { return w < 0 ? "?" : Frame.HealthPct(w) + "%"; }
    public override string Label { get {
        if (Preview) return "Preview: no click";
        if (s.Rechecking) return "Looking for the HP bar";
        string t = s.phase == SoloRound.S.Active ? (s.Draining ? "Training" : "Watching HP") : s.phase == SoloRound.S.Stopping ? "Checking recovery" : s.phase == SoloRound.S.Bought ? "Buying tool" : s.phase == SoloRound.S.Equipping ? "Equipping tool"
            : s.phase == SoloRound.S.Clearing ? "Unequipping" : s.phase == SoloRound.S.Healing || (s.hp >= 0 && Frame.HealthPct(s.hp) < 100) ? "Healing" : "Checking slot 1";
        return t + ", HP " + Pct(s.hp);
    } }
    public override string Line { get { return s.Draining ? "-" + Pct(s.peak) + " per hit, stops at about " + Pct(s.target) : Rounds + " rounds"; } }
    int ReadHp() {
        Frame f = Cam.Screen(g, 18, 108, 238, 5); int n = f == null ? SoloSee.Hidden : SoloSee.Hp(f);
        if (n != SoloSee.Hidden) return n;
        f = Cam.Window(g); return f == null ? SoloSee.Hidden : SoloSee.Hp(f);
    }
    // The stop key switches a running tool off with one click before it quits. Escape and a lost window never click.
    public void Cancel(bool focused, bool click) {
        if (after != null) return;
        if (Preview || s.phase != SoloRound.S.Active) { Stop(focused ? "Stopped" : "Roblox lost focus"); return; }
        if (focused && click && s.Draining && input == null) {
            int n = ReadHp();
            if (n >= 0 && Frame.HealthPct(n) > 0 && (input = Press.Tool(g)) != null) { after = "Stopped. Sent a stop click to the tool"; return; }
        }
        Stop("Stopped. Check if the tool is still active");
    }
    bool PollInput() {
        if (input == null) return true;
        int r = input.Poll(g);
        if (r == 0) return false;
        if (r < 0) { Stop("Input interrupted. Check the tool"); return false; }
        input = null;
        if (after != null) Stop(after); else if (Preview) Stop("Preview reached the buy spot. Nothing was clicked");
        return Ended == null;
    }
    void Issue(Press p, string why) { input = p; if (p == null) Stop(why); }
    void Food() { eat.Tick(g, 4, false); if (eat.StopReason != null) Stop(eat.StopReason); else Eating = eat.Busy; }

    public override void Tick() {
        if (!W.RightSize(g)) { Stop("Roblox changed its size. Check the tool"); return; }
        if (input != null && input.AboutToBuy) {
            Frame f = Cam.Window(g); if (f == null) { Stop("Could not check the buy spot"); return; }
            SoloView v = SoloSee.Read(f); P aim = Spot.Value;
            if (!SoloRound.SafeToBuy(v, Low(v.hunger)) || !W.ClientToScreen(g, ref aim) || !input.AimedAt(aim)) { Stop("Purchase cancelled. HP, slot or window changed"); return; }
        }
        if (!PollInput()) return;
        long now = Now;
        if (now < next) return;
        if (Preview) { Issue(Spot == null ? null : Press.Shop(g, Spot.Value, true), Spot == null ? "Set a buy spot first" : "Preview blocked. Check Roblox focus"); return; }
        if (Eating) {
            if (s.SampleHp(ReadHp(), now)) Food(); else if (s.error != null) Stop(s.error); else { eat.PauseForHud(); next = now + 40; }
            return;
        }
        SoloView view;
        if (s.Watching) { view = new SoloView(); view.hp = ReadHp(); } else { Frame f = Cam.Window(g); view = f == null ? new SoloView() : SoloSee.Read(f); }
        now = Now;
        SoloRound.Do act = s.StepChecked(view, Low(view.hunger), now, delegate() { Frame f = Cam.Window(g); return f == null || (SoloSee.Hp(f) == SoloSee.Hidden && f.Stamina() < 0) ? null : SoloSee.Read(f); });
        Rounds = s.rounds; next = now + (s.Watching ? 16 : s.phase == SoloRound.S.Healing ? 140 : 70);
        if (s.error != null) { Stop(s.error); return; }
        switch (act) {
        case SoloRound.Do.Eat: Food(); break;
        case SoloRound.Do.Buy: Issue(Spot == null ? null : Press.Shop(g, Spot.Value, false), Spot == null ? "Set the solo buy spot first" : "Buy spot blocked. Check window and mouse"); break;
        case SoloRound.Do.Key: Issue(Press.Key(g, Eat.Digit(s.key)), "Slot key blocked"); break;
        case SoloRound.Do.Start: Issue(Press.Tool(g), "Start click blocked. Check Roblox focus"); break;
        case SoloRound.Do.Stop: Issue(Press.Tool(g), "Stop click blocked. Stop the tool yourself"); break;
        case SoloRound.Do.StopHidden: input = Press.Tool(g); if (input == null) Stop("HP hidden. Stop the tool yourself"); else after = "HP hidden. Sent a stop click. Check the tool"; break;
        }
    }
}

// ---------- the "Body Fatigue: 12.34%" text ----------

static class Tired {
    static bool Ink(C c) { return c.r >= 130 && Math.Abs(5 * c.g - 4 * c.r) < 28 && Math.Abs(25 * c.b - 18 * c.r) < 145; }
    static readonly ulong[] Label = {0x1e000078, 0x19023f430a2c6c, 0x272326610eae38, 0xfa5a677872148, 0x2fca2f184e968, 0x3e67a200826738}, Compact = {0x180001c, 0xc823e0628336, 0x139324c23bb9c, 0x1794a4af18084, 0x17c80e21bef4, 0x733808009b8c};
    static bool Anchor(Frame f, out P at) {
        ulong[] rows = new ulong[14]; at = new P();
        for (int y = 103; y <= 111; y++) for (int x = 244; x <= 278; x++) {
            int wide = 0, narrow = 0;
            for (int j = 0; j < 6; j++) {
                ulong m = 0; for (int k = 0; k < 54; k++) if (Ink(f.At(x + k, y + j))) m |= 1ul << k;
                wide += U.Bits(m ^ Label[j]); narrow += U.Bits((m & (1ul << 51) - 1) ^ Compact[j]);
                if (wide > 35 && narrow > 35) break;
            }
            if (wide <= 35) { at = new P(x + 58, y); return true; }
            if (narrow <= 35) { at = new P(x + 53, y); return true; }
        }
        return false;
    }
    static byte[] Columns(Frame f, P p) {
        byte[] c = new byte[42];
        for (int i = 0; i < 42; i++) for (int j = 0; j < 6; j++) if (Ink(f.At(p.x + i, p.y + j))) c[i] |= (byte)(1 << j);
        return c;
    }
    // Shape of the text, to see whether it changes. null = not visible.
    public static byte[] Signature(Frame f) {
        P p; if (!Anchor(f, out p)) return null;
        byte[] c = Columns(f, p); return Array.FindAll(c, delegate(byte b) { return b != 0; }).Length >= 6 ? c : null;
    }
    // "12.34%" becomes 1234. -1 = not a possible value.
    public static int Parse(string s) {
        if (!s.EndsWith("%")) return -1;
        s = s.Substring(0, s.Length - 1); int dot = s.IndexOf('.');
        if (s.Length == 0 || s.Length > 6 || dot == 0 || dot == s.Length - 1 || dot != s.LastIndexOf('.') || (dot >= 0 && s.Length - dot > 3)) return -1;
        foreach (char ch in s) if (ch != '.' && (ch < '0' || ch > '9')) return -1;
        int v = (int)Math.Round(double.Parse(s, System.Globalization.CultureInfo.InvariantCulture) * 100); return v > 10000 ? -1 : v;
    }
    // Columns of six dots, as the game draws them. The same digit has several shapes.
    static readonly Dictionary<string, char> Glyphs = MakeGlyphs();
    static Dictionary<string, char> MakeGlyphs() {
        Dictionary<string, char> d = new Dictionary<string, char>();
        foreach (string part in ("0:48 44 38 39 60|56 36 38 62 24;1:48 30|48 14|63;2:16 59 63 55 18|48 59 63 54 16|49 59 63 54 48|59 61 55 18 48|59 61 55 50 48;3:35 47 63 27|39 47 31|39 47 63;6:60 27 25;8:30 61 22 3|63 61 22 3;7:9 57 15 12;4:4 60 6 4|6 28 14 4|6 4 60 7;.:32;"
            + "%:32 19 44 50 3|50 11 52 50|50 11 52 58 1|34 27 44 54|19 11 52 18|34 27 44 54 3|32 19 10 52 18").Split(';'))
            foreach (string g in part.Substring(2).Split('|')) d[Key(Array.ConvertAll<string, byte>(g.Split(' '), byte.Parse), 0, -1)] = part[0];
        return d;
    }
    static string Key(byte[] c, int at, int n) { if (n < 0) n = c.Length; char[] k = new char[n]; for (int i = 0; i < n; i++) k[i] = (char)(c[at + i] + 1); return new string(k); }
    // Letters can touch, so every split is tried. Only one single meaning counts.
    static bool Decode(byte[] c, int at, string text, ref string result) {
        while (at < c.Length && c[at] == 0) at++;
        if (at == c.Length) { if (Parse(text) >= 0) { if (result != null && result != text) return false; result = text; } return true; }
        if (text.Length >= 7 || text.EndsWith("%")) return true;
        for (int n = 1; n <= Math.Min(5, c.Length - at); n++) { char ch; if (Glyphs.TryGetValue(Key(c, at, n), out ch) && !Decode(c, at + n, text + ch, ref result)) return false; }
        return true;
    }
    public static string FromColumns(byte[] c) { string r = null; return Decode(c, 0, "", ref r) ? r : null; }
    // The same with the text recognition of Windows. Slow, so only when Read has failed.
    public static int Backup(Frame f) {
        P p; if (!Anchor(f, out p)) return -1;
        byte[] g = new byte[58 * 16];
        for (int j = 0; j < 16; j++) for (int i = 0; i < 58; i++) g[j * 58 + i] = (byte)(i >= 3 && j >= 4 && j < 12 && Ink(f.At(p.x - 4 + i, p.y - 5 + j)) ? 0 : 255);
        return Ocr.Twice(g, 58, 16, 6, 9, delegate(string s) { return Parse(s.Replace(" ", "")); });
    }
    // Fatigue in hundredths of a percent, -1 = not readable.
    public static int Read(Frame f) {
        P p; if (!Anchor(f, out p)) return -1;
        byte[] c = Columns(f, p);
        for (int i = 1; i < 41; i++) if (c[i] == 0 && c[i - 1] != 0 && c[i + 1] == 0) {      // a pale decimal point
            C q = f.At(p.x + i, p.y + 5); if (q.r >= 150 && Math.Abs(5 * q.g - 4 * q.r) < 60 && Math.Abs(25 * q.b - 18 * q.r) < 300) c[i] = 32;
        }
        string s = FromColumns(c);
        if (s == null) {
            byte[][] tones = new byte[42][];
            for (int i = 0; i < 42; i++) { tones[i] = new byte[6]; for (int j = 0; j < 6; j++) { C q = f.At(p.x + i, p.y + j); if (q.r >= 45 && Math.Abs(5 * q.g - 4 * q.r) < 55 && Math.Abs(25 * q.b - 18 * q.r) < 280) tones[i][j] = (byte)q.r; } }
            s = Marker.Read(tones);
        }
        if (s == null) {      // one wrong dot, but only when all repairs mean the same
            string found = null;
            for (int k = 0; k < 42; k++) for (int bit = 0; bit < 6 && c[k] != 0; bit++) {
                byte[] v = (byte[])c.Clone(); v[k] ^= (byte)(1 << bit); if (v[k] == 0) continue;
                string t = FromColumns(v); if (t == null) continue;
                if (found != null && found != t) return -1;
                found = t;
            }
            s = found;
        }
        return s == null ? -1 : Parse(s);
    }
}

// Compares the tones with the letters of the font, in eleven positions each.
static class Marker {
    static readonly byte[] Tones = Convert.FromBase64String(@"
        AAAqmcN6AE/br4fhS96DAk/hyuGGJ63AIESZ3t9GAAAADBgAAAAAAAAAAAAAAAAAAAAPbJZOAC3K0KngKtOkDkbhyeFlBJTOQXHE1+FkAAADNkQBAAAAAAAAAAAAAAAAAAABP2kpABWq38nXE7/BK0
        HhteFKAH3ZbZ7brt2BAAAXY3EGAAAAAAAAAAAAAAAAAAAAFjwOAAd+3eHGBaDVV0fhluFKAGnfmsrMgdKaAAE/kJ4UAAAAAAAAAAAAAAAAAAAAAQ8AAABRxuGmAHrghGfhbuFjAFrhveGoVMKvCRhs
        vcsqAAAAAAAAAAAAAAAAAAAAAAAAAAAqmcN6AE/br4fhS96DAk/hyuGGJ63AIESZ3t9GAAAADBgAAAAAAAAAAAAAAAAAAAAPbJZOAC3K0KngKtOkDkbhyeFlBJTOQXHE1+FkAAADNkQBAAAAAAAAAA
        AAAAAAAAABP2kpABWq38nXE7/BK0HhteFKAH3ZbZ7brt2BAAAXY3EGAAAAAAAAAAAAAAAAAAAAFjwOAAd+3eHGBaDVV0fhluFKAGnfmsrMgdKaAAE/kJ4UAAAAAAAAAAAAAAAAAAAAAQ8AAABRxuGm
        AHrghGfhbuFjAFrhveGoVMKvCRhsvcsqAAAAAAAAAAAAAAAAAAAAAAAAAAAqmcN6AE/br4fhS96DAk/hyuGGJ63AIESZ3t9GAAAADBgALy0YT5imb+Hh3qtfABIlCwAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAACwcAImt5jtrM4dOMBj9SNQUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABT5Mi7Sf0eG5FGx/YiQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        ABMhdIdyqd/WK5msj1ENAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACVFpFfMXQSsbZvH4yAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALy0YT5imb+Hh3qtfAB
        IlCwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACwcAImt5jtrM4dOMBj9SNQUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABT5Mi7Sf0eG5FGx/YiQAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAABMhdIdyqd/WK5msj1ENAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACVFpFfMXQSsbZvH4yAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAALy0YT5imb+Hh3qtfABIlCwAAAAAAAAAAAAAAAAAAAAAAAAAANEEACGdOpbENr+HbtJGd1ZfQj9rgQZCnD5ZXALh7AAAAAGYrAAAAAAAAAAAAAAAAGB8AADoonbICiuHVtZN73qvWncvh
        ZIiwJMODAbCDAAAAAI9AAAAAAAAAAAAAAAAAAwIAABAJkKwAXt7Hs5tV4cHbp7nbiIC5P9irB6iMABcFALJWAAAAAAQBAAAAAAAAAAAAAAAAcYkAN8GjsKQ22tXerqjOqH3BXODGE6CVAD0XAMJkAA
        AAABkLAAAAAAAAAAAAAAAAUWQAG5R4q6weyuDespi5w4XJe+HXJZieAWkzAMBvAAAAAD0bAAAAAAAAAAAAAAAANEEACGdOpbENr+HbtJGd1ZfQj9rgQZCnD5ZXALh7AAAAAGYrAAAAAAAAAAAAAAAA
        GB8AADoonbICiuHVtZN73qvWncvhZIiwJMODAbCDAAAAAI9AAAAAAAAAAAAAAAAAAwIAABAJkKwAXt7Hs5tV4cHbp7nbiIC5P9irB6iMABcFALJWAAAAAAQBAAAAAAAAAAAAAAAAcYkAN8GjsKQ22t
        XerqjOqH3BXODGE6CVAD0XAMJkAAAAABkLAAAAAAAAAAAAAAAAUWQAG5R4q6weyuDespi5w4XJe+HXJZieAWkzAMBvAAAAAD0bAAAAAAAAAAAAAAAANEEACGdOpbENr+HbtJGd1ZfQj9rgQZCnD5ZX
        ALh7AAAAAGYrR+AhBT2cfeHbhmDPnOHg0pypnOBPvd9DDz8ABBcAAAAAAAAAAAAAAAAAAAAAAAAAM7wUACtydeG6aV3RmOHhxoS1o+F51eFdKWsBGUIBAAAAAAAAAAAAAAAAAAAAAAAAIY8OABdIbO
        GTSl7Rk+HhuHS+o+Gg4Nd1SZgHO28JAAAAAAAAAAAAAAAAAAAAAAAAEWIIAAQfY+FsLl7QjOHhqWvGouHA38aJacUVZ5wXAAAAAAAAAAAAAAAAAAAAAAAABDUDAAABWOFEFk/EheHhmWTLoOHU2rKa
        idotlMkrARgAAAAAAAAAAAAAAAAAAAAAAAkAAAAAR+AhBT2cfeHbhmDPnOHg0pypnOBPvd9DDz8ABBcAAAAAAAAAAAAAAAAAAAAAAAAAM7wUACtydeG6aV3RmOHhxoS1o+F51eFdKWsBGUIBAAAAAA
        AAAAAAAAAAAAAAAAAAIY8OABdIbOGTSl7Rk+HhuHS+o+Gg4Nd1SZgHO28JAAAAAAAAAAAAAAAAAAAAAAAAEWIIAAQfY+FsLl7QjOHhqWvGouHA38aJacUVZ5wXAAAAAAAAAAAAAAAAAAAAAAAABDUD
        AAABWOFEFk/EheHhmWTLoOHU2rKaidotlMkrARgAAAAAAAAAAAAAAAAAAAAAAAkAAAAAR+AhBT2cfeHbhmDPnOHg0pypnOBPvd9DDz8ABBcAAAAAAAAAEYBlHgAAAFC6qwoHHD2h3tzYirTYkxAoAA
        BhIQAAAAAAAAAAAAAAAAAAAAAAAAAACVM4CQAACH3PmwAAABCN1ryzpd7grTlVAQOGNAAAAAAAAAAAAAAAAAAAAAAAAAAAASYMAAAAEKrfgQAAAAB/zY+Gk8TdxGaCEy2ySgAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAEce/XgAAAAmRw2JZcpfK15OvNFrLXwAAAAAVBQAAAAAAAAAAAAAAAAAAAAAAAAAAEaqSPAAAACamuDUsR2q24cDTXofSdgAJAAA6EQAAAAAAAAAAAAAAAAAAAAAAAAAAEYBlHg
        AAAFC6qwoHHD2h3tzYirTYkxAoAABhIQAAAAAAAAAAAAAAAAAAAAAAAAAACVM4CQAACH3PmwAAABCN1ryzpd7grTlVAQOGNAAAAAAAAAAAAAAAAAAAAAAAAAAAASYMAAAAEKrfgQAAAAB/zY+Gk8Td
        xGaCEy2ySgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEce/XgAAAAmRw2JZcpfK15OvNFrLXwAAAAAVBQAAAAAAAAAAAAAAAAAAAAAAAAAAEaqSPAAAACamuDUsR2q24cDTXofSdgAJAAA6EQAAAA
        AAAAAAAAAAAAAAAAAAAAAAEYBlHgAAAFC6qwoHHD2h3tzYirTYkxAoAABhIQAAAAAAAAAAAFd8ETw/R+HhgGHFd+Gu05rGLuEsas9jO+ALAAAAASoAAAAAAAAAAAAAAAAAAAAAAC9PBCcfLtzhbGO7
        g+HGyIHNL+E7l+GGO+ERABsBDFYAAAAAAAAAAAAAAAAAAAAAAA8iABEIG87hUmapheHWuWvOOOFQu9ygOeEXCEgOGIMBAAAAAAAAAAAAAAAAAAAAAAAAAAAADLHWOGSKeOHgpmPOSuFr08uxNeEcHn
        UlJrAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4SpIlBkYOHhkmHMYuGN27O8MeEjPqJCMdUHAAAAAAgAAAAAAAAAAAAAAAAAAAAAAFd8ETw/R+HhgGHFd+Gu05rGLuEsas9jO+ALAAAAASoAAAAAAAAA
        AAAAAAAAAAAAAC9PBCcfLtzhbGO7g+HGyIHNL+E7l+GGO+ERABsBDFYAAAAAAAAAAAAAAAAAAAAAAA8iABEIG87hUmapheHWuWvOOOFQu9ygOeEXCEgOGIMBAAAAAAAAAAAAAAAAAAAAAAAAAAAADL
        HWOGSKeOHgpmPOSuFr08uxNeEcHnUlJrAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4SpIlBkYOHhkmHMYuGN27O8MeEjPqJCMdUHAAAAAAgAAAAAAAAAAAAAAAAAAAAAAFd8ETw/R+HhgGHFd+Gu05rG
        LuEsas9jO+ALAAAAASoAAAAAAAtfuODNO8u+m8Dan6MDzuGbAg4AZJ8YAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAyi76mIKnaqsDfo7gVweGsGSYAj8wvAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAPXpF5C3zXwMDhlMs7q+G8PEAAtd9LAAAABhoAAAAAAAAAAAAAAAAAAAAAAAAAAAABMWRMAU+41cDhe9lomeHJYF8AzeFqAAAAGkUBAAAAAAAAAAAAAAAAAAAAAAAAAAAACjckACaM29HcWd2V
        ktDSgoUA0+GFAAAAO3IJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAoGAAtfuODNO8u+m8Dan6MDzuGbAg4AZJ8YAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAyi76mIKnaqsDfo7gVweGsGSYAj8wvAA
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPXpF5C3zXwMDhlMs7q+G8PEAAtd9LAAAABhoAAAAAAAAAAAAAAAAAAAAAAAAAAAABMWRMAU+41cDhe9lomeHJYF8AzeFqAAAAGkUBAAAAAAAAAAAAAAAA
        AAAAAAAAAAAACjckACaM29HcWd2VktDSgoUA0+GFAAAAO3IJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAoGAAtfuODNO8u+m8Dan6MDzuGbAg4AZJ8YAAAAAAAAAAAAAAAAdooAThgAqZgB2ZeIjb5E4c
        5kL8fW3hYAAAAorQAAAAAAAAAAAAAAAAAAAAAAAAAAVmsAJwgAqZcA03lclbEb4d6QSNvd4DMAABlJxAAAAAABFAAAAAAAAAAAAAAAAAAANksABwAAppcAx1YxnKcN4N+6Y92+4V0BAEBszwAAAAAK
        NQAAAAAAAAAAAAAAAAAAGSoAAAAAoZoAojsHoqAI387SdtWW4YkSCG2Q1gEAAAAUWwAAAAAAAAAAAAAAAAAABAoAAAAAlZ0AdykApZsE3bK0g8pt4bE3Gpq02wYAAAAdgwAAAAAAAAAAAAAAAAAAAA
        AAAAAAdooAThgAqZgB2ZeIjb5E4c5kL8fW3hYAAAAorQAAAAAAAAAAAAAAAAAAAAAAAAAAVmsAJwgAqZcA03lclbEb4d6QSNvd4DMAABlJxAAAAAABFAAAAAAAAAAAAAAAAAAANksABwAAppcAx1Yx
        nKcN4N+6Y92+4V0BAEBszwAAAAAKNQAAAAAAAAAAAAAAAAAAGSoAAAAAoZoAojsHoqAI387SdtWW4YkSCG2Q1gEAAAAUWwAAAAAAAAAAAAAAAAAABAoAAAAAlZ0AdykApZsE3bK0g8pt4bE3Gpq02w
        YAAAAdgwAAAAAAAAAAAAAAAAAAAAAAAAAAdooAThgAqZgB2ZeIjb5E4c5kL8fW3hYAAAAorQAAAAAAAAAACWFSIlAXjsHO4anOr7Km3cTSUbbSGT0gPpA4AAAAAAAAAAAAAAAAAAAAAAAAAAAAADQn
        ByMDc9bbz8m1tZ2a4aXcTrbaQmpDYL1aAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwJAAAAUd3RqdeLtZSf4Y3hWrzVb5dsdtmEAAAAAAoAAAAAAAAAAAAAAAAAAAAAAAAAAAAANLusfKpfr5mr4Y3gfN
        TJmsSYcb2oAwAABzYIAAAAAAAAAAAAAAAAAAAAAAAAAAAAGo5/T304o6q74ZHancm5v9rAXrbBChIFHmMcAAAAAAAAAAAAAAAAAAAAAAAAAAAACWFSIlAXjsHO4anOr7Km3cTSUbbSGT0gPpA4AAAA
        AAAAAAAAAAAAAAAAAAAAAAAAADQnByMDc9bbz8m1tZ2a4aXcTrbaQmpDYL1aAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwJAAAAUd3RqdeLtZSf4Y3hWrzVb5dsdtmEAAAAAAoAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAANLusfKpfr5mr4Y3gfNTJmsSYcb2oAwAABzYIAAAAAAAAAAAAAAAAAAAAAAAAAAAAGo5/T304o6q74ZHancm5v9rAXrbBChIFHmMcAAAAAAAAAAAAAAAAAAAAAAAAAAAACWFSIlAXjsHO
        4anOr7Km3cTSUbbSGT0gPpA4AAAAAAAAAAAAAFCSGwAATdrgUwAArp7hfYekUdXdlWM0AAQoAAAAAAAAAAAAAAAAAAAAAAAAAAAAACllDgAAMtvhUQAAo57gX1p3d9rhwpBhACVRAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAw4AwAAHMvhTAAAlK7gRS1KmMrh3L2OBFJ+EAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMAAAADKrgPQAAgb/gSAYdq7rhv9m7FH+rOwsAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        An2/LAAAac7gTwAAsqrhnbTLL6zQaDYNAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFCSGwAATdrgUwAArp7hfYekUdXdlWM0AAQoAAAAAAAAAAAAAAAAAAAAAAAAAAAAACllDgAAMtvhUQAAo57gX1
        p3d9rhwpBhACVRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAw4AwAAHMvhTAAAlK7gRS1KmMrh3L2OBFJ+EAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMAAAADKrgPQAAgb/gSAYdq7rhv9m7FH+rOwsAAAAA
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAn2/LAAAac7gTwAAsqrhnbTLL6zQaDYNAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFCSGwAATdrgUwAArp7hfYekUdXdlWM0AAQoAAAAAAAAAAAAAAAAAB7fAA
        AAAAEXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABrLAAAAAARCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABSfAAAAAApvAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA1yAAAAABGcAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANFAAAAABvJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAZAAAAAB7fAAAAAAEXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABAAAAABrLAAAAAARCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        ABSfAAAAAApvAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA1yAAAAABGcAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANFAAAAABvJAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZAAAAAB7fAAAAAAEXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFVbADyHWsSuQrdHJn+NtWVjAD+2acS4PcEaInhUHw4AAAAAAAAAAAAA
        AAAAAAAAACw3ABtbO8CyJsFzRqyRuVU9ACK5Zb68I8IzP6V2OSoAAAAAAAAAAAAAAAAAAAAAAA8YAAYwIb2vEbaeX8WYrFgbABSzb7i6D7JUV8GTTU8AAAUHAAAAAAAAAAAAAAAAAAABAAAID6yiBJ
        LCcsadj3UGACeniKeuA5J+aMWkWXsBACAbAAAAAAAAAAAAAAAAAAAAAAAABIJ/AGWucsSnZ50hC1KWo4OJAGaicMSwWagJCUs2AwAAAAAAAAAAAAAAAAAAAAAAAFVbADyHWsSuQrdHJn+NtWVjAD+2
        acS4PcEaInhUHw4AAAAAAAAAAAAAAAAAAAAAACw3ABtbO8CyJsFzRqyRuVU9ACK5Zb68I8IzP6V2OSoAAAAAAAAAAAAAAAAAAAAAAA8YAAYwIb2vEbaeX8WYrFgbABSzb7i6D7JUV8GTTU8AAAUHAA
        AAAAAAAAAAAAAAAAABAAAID6yiBJLCcsadj3UGACeniKeuA5J+aMWkWXsBACAbAAAAAAAAAAAAAAAAAAAAAAAABIJ/AGWucsSnZ50hC1KWo4OJAGaicMSwWagJCUs2AwAAAAAAAAAAAAAAAAAAAAAA
        AFVbADyHWsSuQrdHJn+NtWVjAD+2acS4PcEaInhUHw4AAAAA");
    static readonly int[] Width = {55, 26, 52, 45, 47, 46, 40, 46, 43, 42, 18, 51}; const string Chars = "0123456789.%";
    struct Path { public long cost; public string text; }
    static long Cost(byte[][] c, int from, int w, int digit) {
        long best = long.MaxValue;
        for (int phase = 0; phase < 11; phase++) {
            int shift = phase * 2 - 10, end = shift + Width[digit] - 10 * w; if (Math.Abs(end) > 11) continue;
            int at = (digit * 11 + phase) * 48 + 6; long e = (shift * shift + end * end) * 100;
            for (int i = 0; i < w * 6; i++) { int d = c[from + i / 6][i % 6] - Tones[at + i]; e += d * d; }
            best = Math.Min(best, e);
        }
        return best;
    }
    public static string Read(byte[][] raw) {
        Predicate<byte[]> lit = delegate(byte[] b) { return Array.Exists(b, delegate(byte v) { return v >= 125; }); };
        int first = Array.FindIndex(raw, lit), last = Array.FindLastIndex(raw, lit), n = last - first + 1;
        if (first < 0 || !U.In(n, 6, 40)) return null;
        Path[,,] paths = new Path[n + 1, 7, 2];      // the two best texts for every place and state
        for (int i = 0; i <= n; i++) for (int s = 0; s < 7; s++) for (int r = 0; r < 2; r++) { paths[i, s, r].cost = long.MaxValue; paths[i, s, r].text = ""; }
        paths[0, 0, 0].cost = 0; List<Path> done = new List<Path>();
        for (int x = 0; x < n; x++) for (int d = 0; d < 12; d++) for (int w = 1; w <= Math.Min(6, n - x); w++) {
            char ch = Chars[d];
            if (Math.Abs(w * 10 - Width[d]) > 13 || (ch == '%') != (x + w == n)) continue;
            if (ch == '.') { bool dot = false; for (int i = 0; i < w; i++) dot |= raw[first + x + i][5] >= 100; if (!dot) continue; }
            long score = Cost(raw, first + x, w, d); if (score > w * 6 * 5800) continue;
            for (int s = 0; s < 7; s++) {
                int next = s == 2 && ch == '0' ? 6 : (s == 1 || s == 2 || s == 6) && ch == '.' ? 3 : s != 0 && s != 3 && ch == '%' ? 7 : (s == 0 || s == 1 || s == 3 || s == 4) && d < 10 ? s + 1 : -1;
                if (next < 0) continue;
                for (int r = 0; r < 2; r++) {
                    Path p = paths[x, s, r];
                    if (p.cost == long.MaxValue || (next == 6 && p.text != "10") || (s == 1 && next == 2 && p.text == "0")) continue;
                    Path q = new Path(); q.cost = p.cost + score; q.text = p.text + ch;
                    if (next == 7) { done.Add(q); continue; }
                    int at = x + w;
                    if (paths[at, next, 0].text == q.text) paths[at, next, 0].cost = Math.Min(paths[at, next, 0].cost, q.cost);
                    else if (paths[at, next, 1].text == q.text) paths[at, next, 1].cost = Math.Min(paths[at, next, 1].cost, q.cost);
                    else if (q.cost < paths[at, next, 1].cost) paths[at, next, 1] = q;
                    if (paths[at, next, 0].cost > paths[at, next, 1].cost) { Path t = paths[at, next, 0]; paths[at, next, 0] = paths[at, next, 1]; paths[at, next, 1] = t; }
                }
            }
        }
        if (done.Count == 0) return null;
        done.Sort(delegate(Path a, Path b) { return a.cost.CompareTo(b.cost); });
        Path best = done[0];
        if (best.cost > n * 6 * 2800) return null;
        foreach (Path p in done) if (p.text != best.text && p.cost - best.cost < 12000) return null;
        return Tired.Parse(best.text) >= 0 ? best.text : null;
    }
}

// Reads the fatigue between two sets. Two looks in a row have to agree.
sealed class Live {
    public int value = -1, start = -1, completed; long since = -1, next; int last = -1, looks, limit;
    void Ask(long delay) { since = Clock.Now; next = since + delay; last = -1; looks = 0; limit = value < 0 ? 24 : 4; }
    public void Begin() { value = start = -1; completed = 0; Ask(0); }
    public void AfterUnit() { completed++; Recheck(); }
    public void Recheck() { Ask(160); }
    public bool Waiting { get { return since >= 0; } }
    public bool Reached(int goal) { return goal > 0 && value >= goal * 100; }
    public static string Text(int v) { return v < 0 ? "?" : (v / 100.0).ToString("0.00", System.Globalization.CultureInfo.InvariantCulture) + "%"; }
    // Progress for the status line. "ms" is how long one set takes.
    public string Eta(int goal, double ms) {
        if (goal == 0) return "";
        string s = ", fatigue " + Text(value) + " of " + goal + "%";
        if (value < 0 || completed == 0 || value <= start) return s;
        TimeSpan t = TimeSpan.FromMilliseconds(Math.Ceiling(Math.Max(0, goal * 100 - value) * (double)completed / (value - start)) * ms);
        return s + " in " + (int)t.TotalHours + t.ToString("'h 'mm'm'");
    }
    public int Accept(int v, out string why) {
        why = null; since = -1;
        if (v < 0) why = "Fatigue not readable. Check the game's text"; else if (value >= 0 && (v < value || v - value > 500)) why = "Unexpected fatigue change. Check the game's text";
        if (why != null) { value = -1; return -1; }
        if (start < 0) start = v;
        value = v; return 1;
    }
    // 0 = still reading, 1 = done, -1 = failed, see "why".
    public int Poll(IntPtr g, out string why) {
        why = null; long now = Clock.Now;
        if (now < next) return 0;
        next = now + 60; Frame f = Cam.Window(g);
        if (f != null && Invite.Visible(f, false)) return now - since > 3000 ? Accept(-1, out why) : 0;      // the invitation covers the digits
        int v = f == null ? -1 : Tired.Read(f); looks++; if (v < 0 && f != null) v = Tired.Backup(f);
        if (v >= 0 && v == last) return Accept(v, out why);
        last = v; return looks >= limit || now - since > 4000 ? Accept(-1, out why) : 0;
    }
}

// Stops after seven sets without any change of the fatigue text: then the bag is out of reach.
sealed class Bag {
    byte[] seen; int sets, missed; bool sampled, tried;
    public bool Needs { get { return !sampled; } }
    public bool Stalled { get { return sets >= 7; } }
    public void Look(Frame f) { tried = true; if (sampled) return; byte[] c = Tired.Signature(f); if (c != null) Record(c); }
    public void Record(byte[] c) {
        int diff = 99; if (seen != null) { diff = 0; for (int i = 0; i < 42; i++) diff += U.Bits((uint)(seen[i] ^ c[i])); }
        if (diff > 2) { seen = c; sets = 0; } else sets++;
        sampled = true; missed = 0;
    }
    public bool Finished() { if (!sampled && tried) missed++; sampled = tried = false; return missed < 7; }
}

// ---------- striking power: four left punches, a right one, four left ones ----------

// Finds the moments when stamina falls, one for every punch that was thrown.
sealed class Drops {
    int last, lastStep, stable, candidate = -1; long lastMs, candidateAt; bool locked; int low; public readonly List<long> list = new List<long>(), falls = new List<long>();
    public Drops(int px) { last = low = px; }
    public bool Pending { get { return candidate >= 0; } }
    public void Observe(int px, long ms) {
        int sure = Math.Max(px, last); if (sure < low) { low = sure; falls.Add(lastMs); }
        int step = Math.Max(0, last - px); long since = ms - (list.Count > 0 ? list[list.Count - 1] : 0);
        if (locked && candidate < 0 && stable >= 2 && since >= 100) locked = false;
        if (candidate >= 0) { if (px < candidate) { list.Add(candidateAt); locked = true; stable = px >= last ? 1 : 0; } candidate = -1; }
        else if (locked && since >= 125 && ms - lastMs <= 55 && step >= lastStep + 2 && lastStep <= 1) { stable = 0; candidate = last - 1; candidateAt = ms; }      // a steep step inside a smooth fall is another hit
        else if (locked) stable = px >= last ? stable + 1 : 0;
        else if (px < last) { candidate = last; candidateAt = ms; }
        last = px; lastStep = step; lastMs = ms;
    }
}
// Times the lowest point of the stamina bar after a string, for the timing check.
sealed class Recovery {
    readonly int first; int prev; public int low; public long lowMs; long prevMs, rise = -1; public bool done;
    public Recovery(int px) { first = low = prev = px; }
    public void Observe(int px, long ms) {
        if (done) return;
        int was = prev; long at = prevMs; prev = px; prevMs = ms;
        int sure = Math.Max(px, was); if (sure < low) { low = sure; lowMs = was >= px ? at : ms; }
        if (first - low >= 3 && px >= low + 2) { if (rise >= 0 && px >= was) done = true; else rise = ms; } else rise = -1;
    }
    public int Suggested { get { return done ? U.Clamp((int)((lowMs + 24) / 25 * 25), 600, 1500) : -1; } }
}
// Runs on the spot (W tap, then S and W together) until stamina is low enough to train.
sealed class Warmup {
    enum S { Start, Gap, Hold }
    S step; bool held; long progressAt; int progressPx; public int percent, target, retries;
    public Warmup(int refills) { target = refills >= 2 ? 50 : 70; }
    public bool Fresh { get { return step == S.Start && !held; } }
    public static Func<int, bool, int, bool, bool> Send = delegate(int a, bool down, int b, bool down2) { return W.Batch(W.KeyEvent(a, down), W.KeyEvent(b, down2)) == 2; };
    public void Release() { if (held) { held = false; Send('S', false, 'W', false); } }
    // Time to the next look, 0 = ready to punch, -1 = blocked.
    public int Advance(long now, int px) {
        percent = px * 100 / 232;
        if (px * 100 <= target * 232) { Release(); return 0; }
        if (step == S.Start) { step = S.Gap; return Send('W', true, 'W', false) ? 100 : -1; }
        if (step == S.Gap) { held = true; step = S.Hold; progressAt = now; progressPx = px; return Send('S', true, 'W', true) ? 100 : -1; }
        if (progressPx - px >= 2) { progressAt = now; progressPx = px; }
        else if (now - progressAt >= 3000) { retries++; step = S.Start; Release(); return 200; }
        return 100;
    }
}
// The bar of the Rhythm style next to the character: 0 = none, 1 = filling, 2 = full.
sealed class Charge {
    static int Tone(Frame f, int x, int y) {
        C c = f.At(x, y);
        if (Math.Abs(c.r - 87) <= 14 && Math.Abs(c.g - 126) <= 15 && Math.Abs(c.b - 110) <= 13 && c.g > c.r + 18 && c.g > c.b + 5) return 1;
        return Math.Abs(c.r - 151) <= 16 && Math.Abs(c.g - 108) <= 14 && Math.Abs(c.b - 182) <= 18 && c.b > c.r + 14 && c.r > c.g + 18 ? 2 : 0;
    }
    public static int Read(Frame f) {
        int best = 0, bestGreen = 0;
        for (int x = 60; x < 740; x += 2) {
            int hits = 0, green = 0, gap = 0;
            for (int y = 155; y < 584; y += 3) {
                int c = Tone(f, x, y);
                if (c != 0 && (Tone(f, x + 1, y) == c || Tone(f, x - 1, y) == c) && Tone(f, x - 22, y) == 0 && Tone(f, x + 22, y) == 0) {
                    hits++; if (c == 1) green++;
                    gap = 0; if (hits > best || (hits == best && green > bestGreen)) { best = hits; bestGreen = green; }
                } else if (++gap >= 5) hits = green = 0;
            }
        }
        return best <= 12 ? 0 : bestGreen == 0 ? 2 : 1;
    }
    bool missing, fullSeen; long waiting = -1, tapped = -1;
    public bool Missing { get { return missing; } }
    public bool Waiting { get { return waiting >= 0; } }
    // Training taps R once and never waits for it.
    public bool TapNow(int charge, long now) { if (charge != 0) { tapped = -1; return false; } if (tapped >= 0) return false; tapped = now; return true; }
    // The checks need a full bar: 'T' tap R, 'W' wait, 'R' ready, 'X' took too long.
    public char Check(int charge, long now, bool full) {
        if (waiting >= 0 && now - waiting >= 15000) return 'X';
        if (charge == 0) {
            fullSeen = false;
            if (waiting >= 0) return 'W';
            if (!missing) { missing = true; return 'W'; }
            tapped = waiting = now; missing = false; return 'T';
        }
        missing = false;
        if (waiting < 0 && (!full || charge == 2)) return 'R';
        if (waiting < 0) waiting = now;
        if (charge != 2) { fullSeen = false; return 'W'; }
        bool stable = fullSeen; fullSeen = true;
        if (!stable || (tapped >= 0 && now - tapped < 7000)) return 'W';
        waiting = tapped = -1; fullSeen = false; return 'R';
    }
}

sealed class Strike : Job {
    public enum Ph { First, Heavy, Second }
    public int Kind, Delay = 1000, Goal; public int[] Gaps = {350, 975}; public bool Rhythm = true, Scalar;      // kind 0 = training, 1 = timing check, 2 = seven sets to measure the fatigue
    public Live live = new Live(); readonly Bag bag = new Bag(); Boost boost = new Boost(); Charge charge = new Charge(); Press rhythmKey;
    public Ph phase; public Warmup run; public long next, started = -1; public int drops, clicks, suggestion = -1, resting = -1; public bool retry, defaults; public Drops meter; public Recovery recovery;
    int refills; bool fullSample; long unreadable = -1, burstAt, sampleAt, setStart = -1, releaseAt = -1; double average = -1;
    long previousEnd = -1; public readonly List<long> clickTimes = new List<long>(); readonly int[] trialGaps = new int[2];
    Ears ears;
    static long m2Ready;      // the right punch needs four seconds, also after a restart

    public void Begin() { next = Clock.Now + 700; if (Kind != 1) run = new Warmup(0); if (Kind == 2 || (Kind == 0 && Goal > 0)) live.Begin(); }
    bool Training { get { return Kind == 0; } }
    bool Checking { get { return Kind == 1; } }
    bool Probing { get { return Checking && suggestion < 0; } }
    int Target { get { return phase == Ph.Heavy ? 1 : 4; } }
    bool UsesScalar { get { return Training && Scalar; } }
    bool FreeMouse { get { return !boost.Busy && unreadable < 0 && run == null && resting < 0 && releaseAt < 0 && rhythmKey == null; } }
    public override bool Starting { get { return Now < 700; } }
    public override int Wait { get { return 4; } }
    void Up() { if (releaseAt >= 0) { releaseAt = -1; W.Mouse(phase == Ph.Heavy ? W.RUP : W.LUP); } }
    void EndRun() { if (run != null) run.Release(); run = null; }
    public override void Release() { Up(); EndRun(); Press.Drop(ref rhythmKey); boost.Drop(); if (ears != null) ears.Close(); }
    public override string Line { get {
        double ms = average; if (ms < 0) { ms = 2 * Delay + 50 + Gaps[0] + Gaps[1]; while (ms < 4000) ms += Delay + 50; ms += 500; }
        return Rounds + " sets" + (Kind == 2 ? " of 7, fatigue " + Live.Text(live.value) : live.Eta(Goal, ms)) + (Scalar && boost.Note != "" ? ", scalar: " + boost.Note : "");
    } }
    public override string Label { get {
        if (boost.Busy) return "Checking scalar in slot 2";
        if (unreadable >= 0) return "Reading stamina";
        if (charge.Waiting) return "Charging Rhythm";
        if (resting >= 0) return "Resting, stamina " + resting + "% of 60%";
        if (run != null) return "Running on the spot to " + run.target + "%" + (run.percent > 0 ? ", now " + run.percent + "%" : "");
        if (defaults) return "Watch for four punches";
        if (Probing) return "Checking the punch speed";
        return (retry ? "Again: " : Checking ? "Check: " : "") + (phase == Ph.Heavy ? "right punch" : "left punches " + drops + "/4");
    } }
    int Window { get {
        if (defaults) return 1000;
        if (Checking) return phase == Ph.First ? (suggestion < 0 ? 4000 : suggestion) : phase == Ph.Heavy ? 1500 : (suggestion < 0 ? 1000 : suggestion) + 1500;
        return phase == Ph.Heavy ? 750 : Delay;
    } }
    public void Start(long now, int px) {
        if (phase == Ph.First && setStart < 0) setStart = now;
        clickTimes.Clear(); started = burstAt = now; sampleAt = now + 25; meter = new Drops(px); recovery = new Recovery(px); drops = clicks = 0; if (ears != null) ears.Begin(now);
    }
    void RetryCheck(long now) {
        defaults = retry; retry = true; suggestion = defaults ? 1000 : suggestion < 0 ? -1 : Math.Min(1500, suggestion + 225);
        previousEnd = -1; phase = Ph.First; drops = 0; next = Math.Max(m2Ready, now + 1500);
    }
    void NextString(long now) { phase = Ph.First; retry = false; drops = 0; next = now + 50; }
    void Schedule(long at) { next = phase == Ph.Heavy ? Math.Max(at, m2Ready) : at; }
    // One missed fall of the bar does not repeat a whole string.
    public bool Timed(long elapsed) { return Training && phase != Ph.Heavy && drops == 3 && clicks >= 4 && elapsed >= Delay; }
    bool Transition(int i, long start, long drop) {
        if (previousEnd < 0) return false;
        long click = clickTimes.FindLast(delegate(long t) { return t <= start + drop; });
        if (click == 0 || click - previousEnd > 1500) return false;
        trialGaps[i] = U.Clamp((int)((click - previousEnd + 12) / 25 * 25), 50, 1500); return true;
    }
    public void Finish(long now) {
        Up(); long start = started; started = -1;
        if (defaults) { Stop("Tried the default timing. If four punches landed, use the default timings"); return; }
        if (Probing) {
            suggestion = recovery.Suggested;
            if (suggestion < 0) RetryCheck(now); else { drops = 0; next = now + 1500; }
            return;
        }
        if (Checking) {
            if (drops < Target) { if (phase == Ph.Heavy) Stop("No stamina drop from the right punch"); else RetryCheck(now); return; }
            if (phase != Ph.First && !Transition(phase == Ph.Second ? 1 : 0, start, meter.list[0])) { if (phase == Ph.Second) RetryCheck(now); else Stop("Timing not readable"); return; }
            previousEnd = now;
            if (phase == Ph.Second) { Tell("timing", suggestion + " " + trialGaps[0] + " " + trialGaps[1]); Stop("Punch timings saved"); return; }
        }
        if (drops < Target && !(start >= 0 && Timed(now - start))) {
            if (Training && phase == Ph.Heavy) NextString(now);
            else if (phase == Ph.Heavy && retry) Stop("Right punch not seen twice");
            else if (retry && Training) { if (Goal > 0) live.Recheck(); NextString(now); }
            else if (retry) Stop("Left punches not seen twice. Run the timing check first");
            else { retry = true; drops = 0; Schedule(now + (Training ? 50 : 1200)); }
            return;
        }
        if (!Checking) retry = false;
        int cool;
        if (phase == Ph.First) {
            if (Training && m2Ready > now + Gaps[0]) { NextString(now); return; }      // more left strings until the right punch is ready
            phase = Ph.Heavy; cool = Gaps[0];
        } else if (phase == Ph.Heavy) { phase = Ph.Second; cool = Gaps[1]; }
        else {
            boost.Boundary(); phase = Ph.First; Rounds++; cool = Training ? 50 : 1500;
            if (Training && !bag.Finished()) { Stop("Fatigue text hidden. Check your position"); return; }
            if (setStart >= 0) { double ms = now - setStart + cool; average = average < 0 ? ms : 0.75 * average + 0.25 * ms; setStart = -1; }
            if (Goal > 0 || Kind == 2) live.AfterUnit();
        }
        drops = 0; Schedule(now + (Checking ? 50 : cool));
    }
    public bool Due(long now) { return started >= 0 && now - started < Window && now >= burstAt && !(Probing && drops >= 4) && releaseAt < 0 && (phase != Ph.Heavy || !meter.Pending); }
    public void Clicked(long now) {
        if (Checking) clickTimes.Add(now);
        clicks++; bool heavy = phase == Ph.Heavy; if (heavy) m2Ready = now + 4000;
        releaseAt = now + (heavy ? 30 : 20); burstAt = now + (heavy ? 125 : 50);
    }
    // Rests at 10% stamina until 60%, and runs again when the bar is full. True = no punch now.
    public bool Pause(long now, int px) {
        if (px <= 23 || resting >= 0) {
            Up(); EndRun(); fullSample = false; started = setStart = -1; drops = 0; phase = Ph.First;
            if (Checking) { previousEnd = -1; suggestion = defaults ? 1000 : -1; } else retry = false;
            resting = px < 140 ? px * 100 / 232 : -1; next = now + 150; return true;
        }
        if (Checking || run != null || phase == Ph.Heavy || px < 230) { fullSample = false; return false; }
        if (!fullSample) { fullSample = true; if (started >= 0) return false; next = now + 50; return true; }
        Up(); fullSample = false; refills++; run = new Warmup(refills); started = -1; drops = 0; next = now + 100; return true;
    }

    public override void Tick() {
        if (Kind != 1) {
            if (Fought()) return;
            if (FreeMouse) {
                eat.Tick(g, 0, UsesScalar);
                if (eat.StopReason != null) { Stop(eat.StopReason); return; }
                Eating = eat.Busy;
                if (Eating) { boost.Boundary(); phase = Ph.First; retry = false; started = -1; drops = 0; next = Clock.Now; return; }
            }
        }
        long now = Clock.Now;
        if (releaseAt >= 0 && now >= releaseAt) Up();
        if (live.Waiting) {
            string why; int r = live.Poll(g, out why);
            if (r == 0) return;
            if (r < 0) { Stop(why); return; }
            if (live.Reached(Goal)) { Stop(Goal + "% fatigue reached"); return; }
            if (Kind == 2 && Rounds >= 7) { Stop("7 sets gave " + Live.Text(live.value - live.start) + " fatigue"); return; }
        }
        if (Checking && ears == null) ears = Ears.For(g);
        if (rhythmKey != null) {
            int r = rhythmKey.Poll(g);
            if (r > 0) rhythmKey = null; else if (r < 0) { Stop("Rhythm key interrupted"); return; } else if (!Training) return;
        }
        if (now < next) return;
        if (UsesScalar && !boost.Done) {
            if (releaseAt >= 0 || rhythmKey != null) return;
            if (phase == Ph.First && started < 0 && !retry && resting < 0 && (run == null || run.Fresh)) { if (boost.Tick(g, true) < 0) Stop(boost.Error); return; }
        }
        if (started < 0 || now >= sampleAt) {
            // During a string only the stamina bar matters, the rest needs the whole picture.
            Frame f = null, full = null; int px = -1;
            if (started >= 0 && (!Training || !bag.Needs)) { f = Cam.Screen(g, 18, 121, 232, 5); if (f != null) px = f.Stamina(); }
            if (px < 0) { full = Cam.Screen(g) ?? Cam.Window(g); if (full != null) px = full.Stamina(); }
            if (px < 0) {
                Up(); if (run != null) { run.Release(); run = new Warmup(refills); }      // never holds a key while it cannot see
                if (unreadable < 0) unreadable = now;
                next = now + 60; if (now - unreadable >= 1500) Stop(!W.RightSize(g) ? "Roblox changed its size" : full != null ? "Stamina bar hidden" : "Could not see Roblox");
                return;
            }
            unreadable = -1;
            if (Training && full != null) { bag.Look(full); if (bag.Stalled) { Stop("No fatigue for 7 sets. Check the bag"); return; } }
            if (Pause(now, px)) return;
            if (run != null) {
                if (!W.Ready(g) || (run.Fresh && (W.Down('W') || W.Down('S')))) { Stop("Let go of the movement keys and start again"); return; }
                int ms = run.Advance(Clock.Now, px);
                if (ms < 0) { Stop("Running on the spot was blocked"); return; }
                if (ms == 0) run = null;
                next = Clock.Now + (ms == 0 ? 150 : ms); return;
            }
            if (started >= 0) {
                long ms = Clock.Now - started;
                if (Probing) recovery.Observe(px, ms);
                meter.Observe(px, ms); drops = meter.list.Count; sampleAt = now + 25;
            } else {
                if (Rhythm && phase != Ph.Heavy) {
                    int c = Charge.Read(full); now = Clock.Now;
                    if (Training) { if (charge.TapNow(c, now)) rhythmKey = Press.Key(g, 'R'); }
                    else {
                        bool waited = charge.Waiting;
                        switch (charge.Check(c, now, Checking)) {
                        case 'T': rhythmKey = Press.Key(g, 'R'); if (rhythmKey == null) Stop("Rhythm key blocked"); next = now + 150; return;
                        case 'W': next = now + (charge.Missing ? 45 : 150); return;
                        case 'X': Stop("Rhythm is not full. Is its bar visible?"); return;
                        default: if (Checking && waited && phase == Ph.Second) { phase = Ph.First; previousEnd = -1; next = Math.Max(now, m2Ready); return; } break;      // charging spoiled the measurement
                        }
                    }
                }
                Start(Clock.Now, px);
            }
        }
        now = Clock.Now; long gone = now - started;
        // The sound of four punches counts when the bar did not show each of them.
        if (Checking && !Probing && phase != Ph.Heavy && U.In(drops, 1, 3) && clicks >= 4 && !meter.Pending && ears.Supports(meter.list, meter.falls)) drops = 4;
        if (Probing ? recovery.done || gone >= Window : drops >= Target || Timed(gone) || gone >= Window + 300) { Finish(now); return; }
        if (!Due(now)) return;
        P p = new P(400, 255), at;
        if (!W.Ready(g) || !W.ClientToScreen(g, ref p) || !W.Over(p, g) || (clicks == 0 && !W.SetCursorPos(p.x, p.y)) || !W.GetCursorPos(out at) || !W.Over(at, g) || Math.Abs(at.x - p.x) > 100 || Math.Abs(at.y - p.y) > 100 || !W.Ready(g)
            || !W.Mouse(phase == Ph.Heavy ? W.RDOWN : W.LDOWN)) { Stop("Punch blocked. Check Roblox focus"); return; }
        Clicked(Clock.Now);
    }
}

// ---------- event invitations and the "Disconnected" window ----------

sealed class Invite {
    static readonly uint[] Decline = {0x1a8b6e0, 0xb88ea0, 0x388aa0, 0x1a9b6e0}, Accept = {0x1bb6640, 0x2b12c0, 0x3912e0, 0xb6e20}, Timer = {0x4100040, 0x410001e, 0xfd19f48, 0x5d1d548, 0x4505548, 0x5d19548}, Caption = {0xd0000, 0x9768c, 0x9572e, 0x15162, 0x5564c};
    static bool Is(Frame f, int x, int y, uint[] rows) {
        int bad = 0;
        for (int j = 0; j < rows.Length; j++) { uint m = 0; for (int i = 0; i < 28; i++) if (f.At(x + i, y + j).Lo > 90) m |= 1u << i; bad += U.Bits(m ^ rows[j]); }
        return bad <= 12;
    }
    // While aiming, the pointer may cover the word "Decline".
    public static bool Visible(Frame f, bool aiming) {
        foreach (int x in new int[] {325, 326, 473, 474}) foreach (int y in new int[] {115, 129, 146, 162}) if (f.At(x, y).Lo <= 205) return false;
        int red = 0;
        foreach (int y in new int[] {134, 145}) foreach (int x in new int[] {366, 377, 388}) {
            C c = f.At(x, y), d = f.At(x + 44, y);
            if (d.r >= 80 && d.r - d.g >= 55 && d.r - d.b >= 55) red++;
            if (c.g < 56 || c.g - c.r < 22 || c.g - c.b < 36) return false;
        }
        return red >= 4 && (aiming || Is(f, 407, 138, Decline)) && Is(f, 363, 139, Accept) && Is(f, 369, 156, Timer) && Is(f, 389, 122, Caption);
    }
    long next; Press click; bool verify; int attempts;
    public void Reset() { Press.Drop(ref click); verify = false; attempts = 0; next = 0; }
    // True while the pointer is needed for the click.
    public bool Tick(IntPtr g, bool active) {
        if (!active || !W.Front(g)) { Reset(); return false; }
        long now = Clock.Now;
        if (click != null) {
            if (click.AimingButton) {
                P p = new P(422, 140); W.ClientToScreen(g, ref p); Frame f = Cam.Window(g);
                if (!click.AimedAt(p) || f == null || !Visible(f, true)) { Press.Drop(ref click); return false; }
            }
            int r = click.Poll(g); if (r != 0) { click = null; verify = r > 0; next = Clock.Now + 180; }
            return true;
        }
        if (now < next) return verify;
        bool again = verify; verify = false;
        if (!W.Ready(g)) return false;
        next = now + 400; Frame s = Cam.Window(g); if (s == null) return false;
        if (!again) attempts = 0;
        if (attempts < 2 && Visible(s, again)) { click = Press.Button(g, new P(422, 140)); attempts++; }
        return click != null;
    }
}

static class Lost {
    static readonly ulong[] Title = {0x40000000000018e, 0x400c0000000001e, 0x79dfce3df339db2, 0x4b6c696db48c7b2, 0x4fec6f6d3cccdb2, 0x4c6c616d34cd1b2, 0x79ddef6d37bdf9e, 0x519886012310c8e};
    static bool Light(Frame f, int x, int y) { return f.At(x, y).Lo > 150; }
    // The line under the title first, then the word "Disconnected" above it.
    public static bool Visible(Frame f) {
        for (int y = 125; y <= 265; y++) {
            bool line = true; foreach (int x in new int[] {225, 300, 400, 500, 574}) line = line && Light(f, x, y) && !Light(f, x, y - 2) && !Light(f, x, y + 2);
            for (int k = 0; k < 9 && line; k++) {
                int bad = 0;
                for (int j = 0; j < 8 && bad <= 48; j++) {
                    ulong bits = 0; int top = y - 34 + k % 3 + 2 * j;
                    for (int i = 0; i < 60; i++) { int left = 339 + k / 3 + 2 * i, n = 0; for (int q = 0; q < 4; q++) if (Light(f, left + q % 2, top + q / 2)) n++; if (n >= 2) bits |= 1ul << i; }
                    bad += U.Bits(bits ^ Title[j]);
                }
                if (bad <= 48) return true;
            }
        }
        return false;
    }
}

// ---------- text recognition of Windows ----------

// Reached by name, because the C# compiler of Windows does not know these classes. Every failure means "not readable".
static class Ocr {
    static object engine; static System.Reflection.MethodInfo wait; static bool broken; static readonly object gate = new object();
    static Type Win(string name) { return Type.GetType("Windows." + name + ", Windows.Foundation, ContentType=WindowsRuntime", true); }
    static object Call(string type, string name, params object[] a) {
        foreach (System.Reflection.MethodInfo m in Win(type).GetMethods()) if (m.IsStatic && m.Name == name && m.GetParameters().Length == a.Length) return m.Invoke(null, a);
        throw new MissingMethodException(name);
    }
    public static string Text(byte[] gray, int w, int h) {
        lock (gate) {
            if (broken) return "";
            try {
                if (engine == null) {
                    engine = Call("Media.Ocr.OcrEngine", "TryCreateFromUserProfileLanguages"); if (engine == null) { broken = true; return ""; }
                    Type ext = System.Reflection.Assembly.Load("System.Runtime.WindowsRuntime, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089").GetType("System.WindowsRuntimeSystemExtensions");
                    foreach (System.Reflection.MethodInfo m in ext.GetMethods()) if (m.Name == "AsTask" && m.GetParameters().Length == 1 && m.GetParameters()[0].ParameterType.Name == "IAsyncOperation`1") wait = m.MakeGenericMethod(Win("Media.Ocr.OcrResult"));
                }
                object data = Call("Security.Cryptography.CryptographicBuffer", "CreateFromByteArray", gray);
                object map = Call("Graphics.Imaging.SoftwareBitmap", "CreateCopyFromBuffer", data, Enum.ToObject(Win("Graphics.Imaging.BitmapPixelFormat"), 62), w, h);
                object job = Win("Media.Ocr.OcrEngine").GetMethod("RecognizeAsync").Invoke(engine, new object[] {map});
                System.Threading.Tasks.Task task = (System.Threading.Tasks.Task)wait.Invoke(null, new object[] {job});
                if (!task.Wait(2000)) return "";
                return (string)Win("Media.Ocr.OcrResult").GetProperty("Text").GetValue(task.GetType().GetProperty("Result").GetValue(task, null), null);
            } catch (Exception) { broken = true; return ""; }
        }
    }
    public static byte[] Scale(byte[] g, int w, int h, int nw, int nh) {
        byte[] o = new byte[nw * nh];
        for (int y = 0; y < nh; y++) {
            double v = Math.Max(0, Math.Min(h - 1, (y + 0.5) * h / nh - 0.5)); int y0 = (int)v, y1 = Math.Min(h - 1, y0 + 1); v -= y0;
            for (int x = 0; x < nw; x++) {
                double u = Math.Max(0, Math.Min(w - 1, (x + 0.5) * w / nw - 0.5)); int x0 = (int)u, x1 = Math.Min(w - 1, x0 + 1); u -= x0;
                o[y * nw + x] = (byte)((g[y0 * w + x0] * (1 - u) + g[y0 * w + x1] * u) * (1 - v) + (g[y1 * w + x0] * (1 - u) + g[y1 * w + x1] * u) * v + 0.5);
            }
        }
        return o;
    }
    // Reads it in two sizes. Only the same answer twice counts, else -1.
    public static int Twice(byte[] g, int w, int h, int a, int b, Func<string, int> parse) {
        int v = parse(Text(Scale(g, w, h, w * a, h * a), w * a, h * a));
        return v >= 0 && v == parse(Text(Scale(g, w, h, w * b, h * b), w * b, h * b)) ? v : -1;
    }
}

// ---------- calls into Windows objects by their place in the table ----------

static class Com {
    public delegate int F0(IntPtr t); public delegate int FP(IntPtr t, IntPtr a); public delegate int FI(IntPtr t, int a); public delegate int FL(IntPtr t, long a); public delegate int FO(IntPtr t, out int a);
    public delegate int FIP(IntPtr t, int a, IntPtr b); public delegate int FIPP(IntPtr t, int a, IntPtr b, IntPtr c); public delegate int FPO(IntPtr t, IntPtr a, out int b); public delegate int FOP(IntPtr t, out int a, out IntPtr b);
    public delegate int FGI(IntPtr t, ref Guid g, int v); public delegate int FGL(IntPtr t, ref Guid g, long v); public delegate int FGG(IntPtr t, ref Guid g, ref Guid v); public delegate int FGP(IntPtr t, ref Guid g, out IntPtr v);
    public delegate int FLock(IntPtr t, out IntPtr data, out int max, out int now); public delegate int FGet(IntPtr t, out IntPtr data, out int frames, out int flags, IntPtr a, IntPtr b); public delegate int FInit(IntPtr t, int mode, uint flags, long buffer, long period, IntPtr format, IntPtr session);
    public static T Of<T>(IntPtr p, int slot) where T : class { return (T)(object)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(p), slot * IntPtr.Size), typeof(T)); }
    public static void Ok(int hr) { if (hr < 0) Marshal.ThrowExceptionForHR(hr); }
    public static void Free(ref IntPtr p) { if (p != IntPtr.Zero) Marshal.Release(p); p = IntPtr.Zero; }
}

// ---------- MP4 films, written with the video encoder of Windows ----------

sealed class Film {
    [DllImport("mfplat")] static extern int MFStartup(uint version, uint flags);
    [DllImport("mfplat")] static extern int MFShutdown();
    [DllImport("mfplat")] static extern int MFCreateMediaType(out IntPtr t);
    [DllImport("mfplat")] static extern int MFCreateSample(out IntPtr s);
    [DllImport("mfplat")] static extern int MFCreateMemoryBuffer(int size, out IntPtr b);
    [DllImport("mfreadwrite", CharSet = CharSet.Unicode)] static extern int MFCreateSinkWriterFromURL(string file, IntPtr stream, IntPtr attributes, out IntPtr w);
    struct Pic { public long at; public byte[] jpeg; }
    readonly List<Pic> pics = new List<Pic>(); readonly int keep;
    static readonly System.Drawing.Imaging.ImageCodecInfo Codec = Array.Find(System.Drawing.Imaging.ImageCodecInfo.GetImageEncoders(), delegate(System.Drawing.Imaging.ImageCodecInfo c) { return c.MimeType == "image/jpeg"; });
    public Film(int keepMs) { keep = keepMs; }      // 0 = everything
    public int Count { get { lock (pics) return pics.Count; } }
    // The pictures stay packed as JPEG, about 15 MB for 15 seconds.
    public void Add(System.Drawing.Bitmap b, long at) {
        Pic p = new Pic(); p.at = at;
        using (System.IO.MemoryStream m = new System.IO.MemoryStream()) using (System.Drawing.Imaging.EncoderParameters q = new System.Drawing.Imaging.EncoderParameters(1)) {
            q.Param[0] = new System.Drawing.Imaging.EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 88L); b.Save(m, Codec, q); p.jpeg = m.ToArray();
        }
        lock (pics) { pics.Add(p); while (keep > 0 && at - pics[0].at > keep) pics.RemoveAt(0); }
    }
    public static string Folder = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyVideos), "MO Macro");
    public static string NewFile(string name) {
        string dir = Folder; System.IO.Directory.CreateDirectory(dir);
        string path = System.IO.Path.Combine(dir, name + DateTime.Now.ToString(" yyyy-MM-dd HH-mm-ss", System.Globalization.CultureInfo.InvariantCulture)), free = path;
        for (int i = 2; System.IO.Directory.GetFiles(dir, System.IO.Path.GetFileName(free) + ".*").Length > 0; i++) free = path + " (" + i + ")";      // two films in one second
        return free;
    }
    static Guid G(string s) { return new Guid(s); }
    static Guid V(int code) { return new Guid(code, 0, 16, 128, 0, 0, 170, 0, 56, 155, 113); }
    static IntPtr Kind(int code, int fps) {
        IntPtr t; Com.Ok(MFCreateMediaType(out t)); Guid key = G("48eba18e-f8c9-4687-bf11-0a74c9f96a8f"), val = V(0x73646976);
        Com.FGG id = Com.Of<Com.FGG>(t, 24); Com.FGL two = Com.Of<Com.FGL>(t, 22); Com.FGI one = Com.Of<Com.FGI>(t, 21);
        Com.Ok(id(t, ref key, ref val)); key = G("f7e34c9a-42e8-4714-b74b-cb29d72c35e5"); val = V(code); Com.Ok(id(t, ref key, ref val));
        key = G("1652c33d-d6b2-4012-b834-72030849a37d"); Com.Ok(two(t, ref key, 800L << 32 | 600)); key = G("c459a2e8-3d2c-4e44-b132-fee5156c7bb0"); Com.Ok(two(t, ref key, (long)fps << 32 | 1)); key = G("c6376a1e-8d0a-4027-be45-6d9a0ad39bb6"); Com.Ok(two(t, ref key, 1L << 32 | 1));
        key = G("e2724bb8-e676-4806-b4b2-a8d6efb44ccd"); Com.Ok(one(t, ref key, 2));
        if (code == 22) { key = G("644b4e48-1e02-4516-b0eb-c01ca9d49ac6"); Com.Ok(one(t, ref key, 3200)); }      // rows from top to bottom
        else { key = G("20332624-fb0d-4d9e-bd0d-cbf6786c102e"); Com.Ok(one(t, ref key, 2500000)); }
        return t;
    }
    // It gets its real name only when it is complete.
    public void Save(string path, int fps) {
        Pic[] all; lock (pics) all = pics.ToArray();
        if (all.Length == 0) throw new InvalidOperationException("no pictures yet");
        string part = path.Substring(0, path.Length - 4) + ".part.mp4"; IntPtr w = IntPtr.Zero, to = IntPtr.Zero, from = IntPtr.Zero; bool done = false;
        Com.Ok(MFStartup(0x20070, 1));
        try {
            int stream; Com.Ok(MFCreateSinkWriterFromURL(part, IntPtr.Zero, IntPtr.Zero, out w)); to = Kind(0x34363248, fps); from = Kind(22, fps);
            Com.Ok(Com.Of<Com.FPO>(w, 3)(w, to, out stream)); Com.Ok(Com.Of<Com.FIPP>(w, 4)(w, stream, from, IntPtr.Zero)); Com.Ok(Com.Of<Com.F0>(w, 5)(w));
            using (System.Drawing.Bitmap page = new System.Drawing.Bitmap(800, 600, System.Drawing.Imaging.PixelFormat.Format32bppRgb)) using (System.Drawing.Graphics draw = System.Drawing.Graphics.FromImage(page)) {
                byte[] bytes = new byte[800 * 600 * 4];
                for (int i = 0; i < all.Length; i++) {
                    using (System.IO.MemoryStream m = new System.IO.MemoryStream(all[i].jpeg)) using (System.Drawing.Image img = System.Drawing.Image.FromStream(m)) draw.DrawImage(img, 0, 0, 800, 599);
                    System.Drawing.Imaging.BitmapData d = page.LockBits(new System.Drawing.Rectangle(0, 0, 800, 600), System.Drawing.Imaging.ImageLockMode.ReadOnly, page.PixelFormat); Marshal.Copy(d.Scan0, bytes, 0, bytes.Length); page.UnlockBits(d);
                    IntPtr b = IntPtr.Zero, s = IntPtr.Zero, data; int max, now;
                    try {
                        Com.Ok(MFCreateMemoryBuffer(bytes.Length, out b)); Com.Ok(Com.Of<Com.FLock>(b, 3)(b, out data, out max, out now)); Marshal.Copy(bytes, 0, data, bytes.Length); Com.Of<Com.F0>(b, 4)(b); Com.Ok(Com.Of<Com.FI>(b, 6)(b, bytes.Length));
                        long at = (all[i].at - all[0].at) * 10000, len = i + 1 < all.Length ? (all[i + 1].at - all[i].at) * 10000 : 10000000 / fps;
                        Com.Ok(MFCreateSample(out s)); Com.Ok(Com.Of<Com.FP>(s, 42)(s, b)); Com.Ok(Com.Of<Com.FL>(s, 36)(s, at)); Com.Ok(Com.Of<Com.FL>(s, 38)(s, Math.Max(1, len))); Com.Ok(Com.Of<Com.FIP>(w, 6)(w, stream, s));
                    } finally { Com.Free(ref s); Com.Free(ref b); }
                }
            }
            Com.Ok(Com.Of<Com.F0>(w, 11)(w)); done = true;
        } finally {
            Com.Free(ref from); Com.Free(ref to); Com.Free(ref w); MFShutdown();
            if (!done) try { System.IO.File.Delete(part); } catch (Exception) { }
        }
        System.IO.File.Move(part, path);
    }
}

// Keeps the last 15 seconds of the game window, only that window and without sound.
sealed class Tape {
    const int Fps = 15;
    readonly Film film = new Film(15000); readonly IntPtr g; readonly Action<string, string> tell; volatile bool stop; readonly Thread thread; Thread saving;
    public Tape(IntPtr game, Action<string, string> say) { g = game; tell = say; thread = new Thread(Run); thread.IsBackground = true; thread.Priority = ThreadPriority.BelowNormal; thread.Start(); }
    void Run() {
        try {
            W.SetThreadDpiAwarenessContext(new IntPtr(-4)); Cam.Pic p = Cam.Make();
            using (System.Drawing.Bitmap b = new System.Drawing.Bitmap(800, 599, 3200, System.Drawing.Imaging.PixelFormat.Format32bppRgb, p.bits)) {
                long next = Clock.Now;
                while (!stop && W.IsWindow(g)) {
                    if (W.IsIconic(g) || !W.RightSize(g) || !W.PrintWindow(g, p.dc, 3) || !W.GdiFlush()) { Thread.Sleep(200); next = Clock.Now; continue; }
                    film.Add(b, Clock.Now); next += 1000 / Fps; long left = next - Clock.Now; if (left > 0) Thread.Sleep((int)left); else next = Clock.Now;
                }
            }
        } catch (Exception e) { tell("clip", "0 Recording failed: " + e.Message.Replace('\n', ' ')); }
    }
    public void Save() {
        if (saving != null && saving.IsAlive) return;
        saving = new Thread(delegate() {
            try { string f = Film.NewFile("Clip") + ".mp4"; film.Save(f, Fps); tell("clip", "1 " + f); } catch (Exception e) { tell("clip", "0 The clip was not saved: " + e.Message.Replace("\r", "").Replace('\n', ' ')); }
        }); saving.IsBackground = true; saving.Priority = ThreadPriority.BelowNormal; saving.Start();
    }
    public void Close() { stop = true; thread.Join(1000); if (saving != null) saving.Join(20000); }
}

// ---------- the player list, filmed while running away ----------

// Opens the list, points at every name so that the game shows the user name, scrolls down, and saves it all as a film.
sealed class Players {
    static bool White(Frame f, int x, int y) { C c = f.At(x, y); return c.Lo > 180 && c.Hi - c.Lo < 40; }
    public static readonly ulong[] Label = {287, 307, 291, 291, 984021754147, 10063414858035, 10038182451487, 142577533187, 280219926787, 554087002371, 9899935830275, 10038181140739, 1241617846531, 829401706755};      // "Players:"
    public static bool Header(Frame f, out P at) {
        at = new P();
        for (int y = 68; y < 80; y++) for (int x = 560; x < 584; x++) {
            int diff = 0, missing = 0;
            for (int j = 0; j < 14 && diff <= 140 && missing <= 38; j++) { ulong row = 0; for (int i = 0; i < 44; i++) if (White(f, x + i, y + j)) row |= 1ul << i; missing += U.Bits(Label[j] & ~row); diff += U.Bits(row ^ Label[j]); }
            if (diff <= 38 || (missing <= 16 && diff <= 140)) { at = new P(x, y); return true; }
        }
        return false;
    }
    static int Total(byte[] g) {
        Func<string, int> parse = delegate(string s) { string[] p = s.Trim().Split(':', ' '); int n; return int.TryParse(p[p.Length - 1], out n) && U.In(n, 1, 200) ? n : -1; };
        int v = Ocr.Twice(Ocr.Scale(g, 86, 27, 140, 27), 140, 27, 3, 5, parse); return v >= 0 ? v : Ocr.Twice(g, 86, 27, 3, 5, parse);
    }
    static byte[] Digits(Frame f, P p) {
        byte[] g = new byte[86 * 27]; for (int j = 0; j < 27; j++) for (int i = 0; i < 86; i++) g[j * 86 + i] = (byte)(U.In(i, 5, 79) && White(f, p.x - 5 + i, p.y + j - 5) ? 0 : 255); return g;
    }
    public sealed class Row {
        public int y; public int[] ink = new int[180];
        public bool Same(Row b) { int diff = 0, sum = 0; for (int i = 0; i < 180; i++) { diff += Math.Abs(ink[i] - b.ink[i]); sum += ink[i] + b.ink[i]; } return diff * 5 < sum; }
    }
    public static List<Row> Rows(Frame f) {
        List<Row> list = new List<Row>(); int first = 0;
        for (int y = 100; y < 436; y++) {
            int n = 0; if (y < 435) for (int x = 556; x < 736 && n < 4; x++) if (White(f, x, y)) n++;
            if (n == 4) { if (first == 0) first = y; continue; }
            if (first == 0) continue;
            if (U.In(y - first, 7, 20) && first > 101 && y < 435) {
                Row r = new Row(); r.y = (first + y) / 2; int sum = 0;
                for (int i = 0; i < 180; i++) { for (int j = first; j < y; j++) if (White(f, 556 + i, j)) r.ink[i]++; sum += r.ink[i]; }
                if (sum >= 60) list.Add(r);
            }
            first = 0;
        }
        if (list.Count > 2) {      // names stand 36 dots apart
            int[] ys = list.ConvertAll<int>(delegate(Row r) { return r.y; }).ToArray(); int best = 0;
            Func<int, int> score = delegate(int y) { int n = 0; foreach (int a in ys) if (((a - y + 4) % 36 + 36) % 36 <= 8) n++; return n; };
            foreach (int y in ys) best = Math.Max(best, score(y));
            list.RemoveAll(delegate(Row r) { return score(r.y) * 2 < best; });
        }
        return list;
    }
    static bool Still(List<Row> a, List<Row> b) {
        if (a == null || b == null || a.Count == 0 || a.Count != b.Count) return false;
        int n = 0; for (int i = 0; i < a.Count; i++) if (Math.Abs(a[i].y - b[i].y) <= 3 && a[i].Same(b[i])) n++;
        return n * 4 >= 3 * a.Count;
    }
    static bool Revealed(List<Row> page, Row row) { return page.Exists(delegate(Row r) { return Math.Abs(r.y - row.y) <= 5 && !row.Same(r); }); }
    static bool Near(P a, P b) { return Math.Abs(a.x - b.x) < 6 && Math.Abs(a.y - b.y) < 6; }
    static bool Point(IntPtr g, int x, int y) {
        P p = new P(x, y), at; if (!W.Front(g) || !W.ClientToScreen(g, ref p) || !W.Over(p, g) || !W.MoveTo(p)) return false;
        W.Move(0); return W.GetCursorPos(out at) && Near(p, at) && W.Over(at, g) && W.Front(g);
    }
    static bool At(IntPtr g, int x, int y) { P p = new P(x, y), at; return W.Front(g) && W.ClientToScreen(g, ref p) && W.GetCursorPos(out at) && W.Over(at, g) && Near(p, at); }

    enum S { Start, Read, Wheel, Next, Recheck, Park, Hover }
    const int Pages = 3;
    public string Status = ""; public Action<string, string> Tell = delegate { };
    S step; long started = -1, missing = -1, countAt, ready, allowTurn; bool done, top, opened; volatile int target = -1; volatile bool counting; int blocked, scrolls, hoverX, ticks, verified; Row row;
    Press tab; Film film; string file; Thread saving; readonly List<Row> seen = new List<Row>(), missed = new List<Row>(), pending = new List<Row>(); List<Row> previous, before;
    public int Seen { get { return seen.Count; } }
    public bool Done { get { return started >= 0 && done; } }
    public bool Free(long now) { return started < 0 || done || now < allowTurn; }
    public void Released(long now) { if (film != null) { ready = Math.Max(ready, now + 150); allowTurn = 0; } }
    public void Stop() { if (started >= 0 && !done) Finish("Interrupted"); Press.Drop(ref tab); started = -1; }
    public void Close() { Stop(); if (saving != null) saving.Join(20000); }
    void Finish(string why) {
        done = true; step = S.Start; Press.Drop(ref tab); Status = why + ", " + seen.Count + " of " + (target < 0 ? "?" : "" + target) + " players";
        if (film == null) return;
        Film f = film; string name = file, text = Status; Action<string, string> tell = Tell; film = null;
        if (saving != null) saving.Join(20000);
        saving = new Thread(delegate() { try { f.Save(name + ".mp4", 7); tell("players", "1 " + text); } catch (Exception e) { tell("players", "0 The player list was not saved: " + e.Message.Replace("\r", "").Replace('\n', ' ')); } });
        saving.IsBackground = true; saving.Priority = ThreadPriority.BelowNormal; saving.Start();
    }
    void Shoot(Frame f, long now) {
        using (System.Drawing.Bitmap b = new System.Drawing.Bitmap(800, 599, System.Drawing.Imaging.PixelFormat.Format32bppRgb)) {
            System.Drawing.Imaging.BitmapData d = b.LockBits(new System.Drawing.Rectangle(0, 0, 800, 599), System.Drawing.Imaging.ImageLockMode.WriteOnly, b.PixelFormat); Marshal.Copy(f.d, 0, d.Scan0, f.d.Length); b.UnlockBits(d);
            if (film == null) { file = Film.NewFile("Players"); film = new Film(0); b.Save(file + ".png", System.Drawing.Imaging.ImageFormat.Png); }
            if (step == S.Hover) using (System.Drawing.Graphics q = System.Drawing.Graphics.FromImage(b)) q.FillRectangle(System.Drawing.Brushes.Red, 549, row.y - 9, 4, 19);
            film.Add(b, now);
        }
    }
    void AimScroll(IntPtr g, long now) { if (!Point(g, 694, 244)) { Finish("Pointer blocked"); return; } step = S.Wheel; ready = now + 130; }
    void Hover(Row r, int x) { step = S.Hover; row = r; hoverX = x; ticks = verified = 0; }
    void NextRow(IntPtr g, long now) {
        if (pending.Count > 0) {
            if (!Point(g, 590, pending[0].y)) { step = S.Next; blocked = 1; Status = "Waiting for the pointer"; return; }
            Row r = pending[0]; pending.RemoveAt(0); Hover(r, 590); return;
        }
        if (target == seen.Count && missed.Count == 0) Finish("Complete"); else if (scrolls >= Pages) Finish("Page limit"); else { before = previous; previous = null; AimScroll(g, now); }
    }
    // One look, about every 150 ms. "turning" = the camera has the mouse, "waiting" = it wants it.
    public void Step(IntPtr g, Frame f, long now, bool turning, bool waiting) {
        if (f.Hotbar().inventory) return;
        if (started < 0) {
            started = now; done = opened = false; ready = allowTurn = countAt = 0; missing = -1; scrolls = blocked = 0; step = S.Start; top = true; target = -1;
            seen.Clear(); missed.Clear(); pending.Clear(); previous = before = null; Status = "Looking for the player list";
        }
        if (done) return;
        if (now - started > 42000) { Finish("Timed out"); return; }
        if (tab != null) { int k = tab.Poll(g); if (k == 0) return; tab = null; if (k < 0) { Finish("Tab key interrupted"); return; } }
        P pos;
        if (!Header(f, out pos)) {
            if (missing < 0) missing = now;
            if (film == null && !opened && now - missing >= 350 && !turning && !W.Down(9) && !W.Down(W.RB)) { tab = Press.Key(g, 9); if (tab != null) { opened = true; Status = "Opening the player list"; } }
            if (now - missing > 3000) Finish("List hidden");
            return;
        }
        missing = -1;
        if (target < 0 && !counting && now >= countAt) { byte[] img = Digits(f, pos); counting = true; countAt = now + 2500; ThreadPool.QueueUserWorkItem(delegate { target = Total(img); counting = false; }); }
        try { Shoot(f, now); } catch (Exception e) { Finish("Film failed: " + e.Message); return; }
        if (now < ready || turning || W.Down(W.RB)) return;
        if (blocked > 0) { if (Point(g, 525, 230)) { blocked = 0; ready = now + 180; } else if (++blocked >= 8) Finish("Pointer locked"); return; }
        List<Row> page = Rows(f); Status = "Player list " + seen.Count + " of " + (target < 0 ? "?" : "" + target);
        switch (step) {
        case S.Start: AimScroll(g, now); break;
        case S.Wheel:
            if (!At(g, 694, 244)) { AimScroll(g, now); return; }
            if (!top && scrolls >= Pages) { Finish("Page limit"); return; }
            Input wheel = W.MouseEvent(0x800, 0, 0); wheel.u.mi.data = unchecked((uint)(top ? 2400 : -360)); W.Send(wheel);      // first up to the top
            if (!top) scrolls++;
            top = false; step = S.Park; ready = now + 310; break;
        case S.Park: if (!Point(g, 525, 230)) { Finish("Pointer blocked"); return; } previous = null; step = S.Read; ready = now + 230; break;
        case S.Read:
            if (!Still(page, previous)) { previous = page; return; }
            if (before != null) { List<Row> old = before; before = null; if (Still(page, old)) { Finish(target == seen.Count ? "Complete" : "End of the list"); return; } }
            pending.Clear(); foreach (Row r in page) if (!seen.Exists(r.Same) && !missed.Exists(r.Same)) pending.Add(r);
            NextRow(g, now); break;
        case S.Next: NextRow(g, now); break;
        case S.Recheck:
            Row fresh = page.Find(delegate(Row r) { return Math.Abs(r.y - row.y) <= 5; });
            if (fresh == null) { missed.Add(row); NextRow(g, now); } else if (!Point(g, 608, fresh.y)) Finish("Pointer blocked"); else Hover(fresh, 608);
            break;
        case S.Hover:
            bool ok = At(g, hoverX, row.y) && Revealed(page, row); verified = ok ? verified + 1 : 0;
            if (verified >= 2) seen.Add(row);
            else if (ticks < 4) { if (ticks == 1 && !ok && hoverX != 608) { hoverX = 636; if (!Point(g, 636, row.y)) { Finish("Pointer blocked"); return; } } ticks++; return; }
            else if (hoverX != 608) { if (!Point(g, 503, 250)) { Finish("Pointer blocked"); return; } step = S.Recheck; ready = now + 280; return; }
            else missed.Add(row);
            if (waiting && pending.Count > 0 && (seen.Count + missed.Count) % 2 == 0) { allowTurn = now + 210; ready = now + 250; step = S.Next; }      // lets the camera turn between two names
            else NextRow(g, now);
            break;
        }
    }
}

// ---------- the sound of the punches, only for the timing check ----------

[ComImport, Guid("41D949AB-9862-444A-80F6-C261334DA5EB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IAudioReady { void Done(IntPtr operation); }
[ComImport, Guid("94ea2b94-e9cc-49e0-c0ff-ee64ca8f5b90"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IAgile { }
sealed class AudioReady : IAudioReady, IAgile { public readonly ManualResetEvent Set = new ManualResetEvent(false); public void Done(IntPtr operation) { Set.Set(); } }

// Listens to the game alone, not to the microphone or other programs, and only remembers when something got loud. Without it the stamina bar decides.
sealed class Ears {
    [DllImport("mmdevapi", CharSet = CharSet.Unicode)] static extern int ActivateAudioInterfaceAsync(string device, ref Guid iid, IntPtr how, IAudioReady done, out IntPtr operation);
    readonly List<long> sounds = new List<long>(); long from = -1; volatile bool stop; public volatile bool Ready; public string Error = "";
    public static Ears For(IntPtr g) { uint pid; W.GetWindowThreadProcessId(g, out pid); return new Ears((int)pid); }
    public Ears(int pid) { if (pid == 0) return; Thread t = new Thread(delegate() { try { Listen(pid); } catch (Exception e) { Error = e.Message; } Ready = false; lock (sounds) sounds.Clear(); }); t.IsBackground = true; t.Start(); }
    public void Close() { stop = true; }
    public void Begin(long now) { lock (sounds) { sounds.Clear(); from = now; } }
    void Heard(long now) { lock (sounds) if (from >= 0 && now >= from && sounds.Count < 5) sounds.Add(now - from); }
    public long[] Sounds { get { lock (sounds) return sounds.ToArray(); } }
    public bool Supports(List<long> drops, List<long> falls) { long[] s = Sounds; return Match(s, drops) || Merged(s, drops, falls); }

    double level, last; long lastAt = -1000;
    public bool Onset(double energy, long now) {
        bool spike = energy > 0.000004 && energy > level * 4 && energy > last * 1.8; level = 0.88 * level + 0.12 * energy; last = energy;
        if (!spike || now - lastAt < 125) return false;
        lastAt = now; return true;
    }
    static bool Regular(long[] s) {
        if (s.Length != 4 || s[0] < 15) return false;
        long min = long.MaxValue, max = 0; for (int i = 1; i < 4; i++) { min = Math.Min(min, s[i] - s[i - 1]); max = Math.Max(max, s[i] - s[i - 1]); }
        return min >= 130 && max <= 650 && max <= 2 * min;
    }
    // Three falls of the bar and four sounds that fit to them.
    public static bool Match(long[] s, List<long> drops) {
        if (drops.Count != 3 || !Regular(s)) return false;
        for (int gap = 1; gap < 4; gap++) { long[] o = new long[3]; for (int i = 0; i < 3; i++) o[i] = s[i + (i >= gap ? 1 : 0)] - drops[i]; Array.Sort(o); if (o[0] >= -100 && o[2] <= 180 && o[2] - o[0] <= 85) return true; }
        return false;
    }
    // One or two falls: then the bar has to sink near every sound as well.
    public static bool Merged(long[] s, List<long> drops, List<long> falls) {
        if (!U.In(drops.Count, 1, 2) || !Regular(s)) return false;
        long lag = s[0] - drops[0]; if (lag < -100 || lag > 180) return false;
        foreach (long a in s) if (!falls.Exists(delegate(long b) { return Math.Abs(a - b - lag) <= 55; })) return false;
        foreach (long b in drops) if (!Array.Exists(s, delegate(long a) { return Math.Abs(a - b - lag) <= 55; })) return false;
        return true;
    }
    void Listen(int pid) {
        IntPtr how = Marshal.AllocHGlobal(64), op = IntPtr.Zero, raw = IntPtr.Zero, client = IntPtr.Zero, audio = IntPtr.Zero; AudioReady ready = new AudioReady();
        try {
            for (int i = 0; i < 64; i += 4) Marshal.WriteInt32(how, i, 0);
            Marshal.WriteInt16(how, 65); Marshal.WriteInt32(how, 8, 12); Marshal.WriteIntPtr(how, 16, IntPtr.Add(how, 24)); Marshal.WriteInt32(how, 24, 1); Marshal.WriteInt32(how, 28, pid);      // sound of this process and its children
            Guid iid = new Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"); Com.Ok(ActivateAudioInterfaceAsync("VAD\\Process_Loopback", ref iid, how, ready, out op));
            if (!ready.Set.WaitOne(3000)) { how = IntPtr.Zero; Error = "no answer"; return; }      // Windows may still read that memory
            int hr; Com.Ok(Com.Of<Com.FOP>(op, 3)(op, out hr, out raw)); Com.Ok(hr); Com.Ok(Marshal.QueryInterface(raw, ref iid, out client));
            Marshal.WriteInt32(how, 40, 2 << 16 | 1); Marshal.WriteInt32(how, 44, 44100); Marshal.WriteInt32(how, 48, 176400); Marshal.WriteInt32(how, 52, 16 << 16 | 4); Marshal.WriteInt16(how, 56, 0);
            Com.Ok(Com.Of<Com.FInit>(client, 3)(client, 0, 0x80020000, 2000000, 0, IntPtr.Add(how, 40), IntPtr.Zero));
            Guid cap = new Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"); Com.Ok(Com.Of<Com.FGP>(client, 14)(client, ref cap, out audio)); Com.Ok(Com.Of<Com.F0>(client, 10)(client)); Ready = true;
            Com.FO size = Com.Of<Com.FO>(audio, 5); Com.FGet get = Com.Of<Com.FGet>(audio, 3); Com.FI back = Com.Of<Com.FI>(audio, 4); short[] wave = new short[0];
            while (!stop) {
                Thread.Sleep(8); int n;
                while (true) {
                    Com.Ok(size(audio, out n)); if (n == 0) break;
                    IntPtr data; int flags; Com.Ok(get(audio, out data, out n, out flags, IntPtr.Zero, IntPtr.Zero)); double e = 0;
                    if (data != IntPtr.Zero && n > 0 && (flags & 2) == 0) { if (wave.Length < n * 2) wave = new short[n * 2]; Marshal.Copy(data, wave, 0, n * 2); for (int i = 0; i < n * 2; i++) { double v = wave[i] / 32768.0; e += v * v; } e /= n * 2; }
                    Com.Ok(back(audio, n)); long now = Clock.Now; if (Onset(e, now)) Heard(now);
                }
            }
            Com.Of<Com.F0>(client, 11)(client);
        } finally { Com.Free(ref audio); Com.Free(ref client); Com.Free(ref raw); Com.Free(ref op); if (how != IntPtr.Zero) Marshal.FreeHGlobal(how); GC.KeepAlive(ready); }
    }
}

// ---------- what AutoHotkey talks to ----------

public sealed class Engine {
    [DllImport("user32")] static extern bool PostMessageW(IntPtr h, uint msg, IntPtr w, IntPtr l);
    Thread thread; IntPtr g; Job job; Eat eat; Fight fight; readonly Dictionary<string, string> opt = new Dictionary<string, string>();
    readonly object gate = new object(); readonly StringBuilder news = new StringBuilder(); string state = "";
    volatile string stopWhy; volatile bool stopClick, wantFatigue; bool attacked, closed; long replayAt = -5000; volatile Tape tape;
    void Tell(string kind, string text) { lock (gate) news.Append(kind).Append('\t').Append(text).Append('\n'); }
    string S(string key) { string v; return opt.TryGetValue(key, out v) ? v : ""; }
    int I(string key, int or) { int v; return int.TryParse(S(key), out v) ? v : or; }
    int[] Many(string key, int n) { string[] p = S(key).Split(' '); int[] r = new int[n]; if (p.Length != n) return null; for (int i = 0; i < n; i++) if (!int.TryParse(p[i], out r[i])) return null; return r; }

    public bool Running() { return thread != null && thread.IsAlive; }
    // "options" has one key=value per line. Gives an error, or "" when it runs.
    public string Start(int mode, string hwnd, string options) {
        if (Running()) return "The training already runs";
        g = new IntPtr(hwnd.StartsWith("0x") ? Convert.ToInt64(hwnd, 16) : long.Parse(hwnd)); opt.Clear();
        foreach (string line in options.Split('\n')) { int i = line.IndexOf('='); if (i > 0) opt[line.Substring(0, i)] = line.Substring(i + 1).Trim(); }
        stopWhy = null; stopClick = wantFatigue = attacked = closed = false; lock (gate) { news.Length = 0; state = ""; }
        eat = new Eat(); eat.Low = I("low", 30); eat.High = Math.Max(eat.Low + 5, I("high", 80)); eat.InvKey = I("inv", 0xC0);
        for (int i = 0; i < 7; i++) eat.On[i] = I("eat", 1) == 1;
        fight = new Fight(); fight.Escape = I("escape", 1) == 1; fight.Critical = I("critical", 0); fight.RunHp = I("runhp", 80); fight.StopHp = I("stophp", 10); fight.Power = I("power", 1500);
        int[] at = Many("spot", 2); P? spot = at == null || !U.In(at[0], 0, 799) || !U.In(at[1], 0, 598) ? (P?)null : new P(at[0], at[1]);
        bool preview = I("preview", 0) == 1;
        if (I("food", 0) == 1) { eat.On[mode] = true; job = new FoodTry(); }
        else if (I("list", 0) == 1) job = new ListTry();
        else if (mode == 0) { Strike s = new Strike(); s.Kind = I("kind", 0); s.Delay = I("delay", 1000); s.Gaps = Many("gaps", 2) ?? s.Gaps; s.Goal = I("goal", 65); s.Rhythm = I("rhythm", 1) == 1; s.Scalar = I("scalar", 0) == 1; job = s; }
        else if (mode == 1) { Speed s = new Speed(); s.Spot = spot; s.Preview = preview; s.Goal = I("goal", 65); s.Delays = Many("delays", 5) ?? s.Delays; job = s; }
        else if (mode == 2 || mode == 3) { Lift s = new Lift(); s.Level = I("level", 0); s.Protein = I("protein", 0) == 1; job = s; }
        else if (mode == 4) { Solo s = new Solo(); s.Spot = spot; s.Preview = preview; job = s; }
        else if (mode == 5 || mode == 6) { Treadmill s = new Treadmill(); s.Level = I("level", 0); s.Pacing = I("pacing", 0); s.Waits = Many("waits", 5) ?? s.Waits; s.DrainsIdle = I("drains", 0); job = s; }
        else if (mode == 7) job = new RunTest();
        else return "Unknown training";
        if (preview && spot == null) return "Set a buy spot first";
        if (I("players", 0) == 1) { fight.players = new Players(); fight.players.Tell = Tell; }
        ListTry only = job as ListTry; if (only != null) only.list.Tell = Tell;
        job.mode = mode; job.g = g; job.eat = eat; job.fight = fight; job.Tell = Tell;
        thread = new Thread(Loop); thread.IsBackground = true; thread.Priority = ThreadPriority.AboveNormal; thread.Start();
        return "";
    }
    // "click" switches a running durability tool off first.
    public void Stop(string why, bool click) { stopClick = click; stopWhy = why; }
    public bool Wait(int ms) { return !Running() || thread.Join(ms); }
    public void AskFatigue() { wantFatigue = true; }
    public void SaveClip() { Tape t = tape; if (t != null) t.Save(); }
    // First line: running, label, line, hunger. Then the news, one per line.
    public string Poll() { lock (gate) { string s = (Running() ? "1" : "0") + "\t" + state + "\n" + news; news.Length = 0; return s; } }

    // Presses the shortcut of a screen recorder. Its settings are "key modifiers", with 1 = Ctrl, 2 = Alt, 4 = Shift.
    void Replay(string when) {
        if (tape != null) { if (S("replay") == when) tape.Save(); return; }      // the macro records by itself
        int[] k = Many("replaykey", 2);
        if (S("replay") != when || k == null || k[0] == 0 || Clock.Now - replayAt < 3000 || !W.Front(g)) return;
        List<int> keys = new List<int>(); if ((k[1] & 1) != 0) keys.Add(W.CTRL); if ((k[1] & 2) != 0) keys.Add(W.ALT); if ((k[1] & 4) != 0) keys.Add(W.SHIFT);
        keys.Add(k[0]); foreach (int vk in new int[] {W.CTRL, W.ALT, W.SHIFT, W.LWIN, W.RWIN, k[0]}) if (W.Down(vk)) { Tell("replay", "0"); return; }
        List<Input> list = new List<Input>(); foreach (int vk in keys) list.Add(W.KeyEvent(vk, true));
        W.Batch(list.ToArray()); list.Clear(); keys.Reverse(); foreach (int vk in keys) list.Add(W.KeyEvent(vk, false));
        Thread.Sleep(30); W.Batch(list.ToArray()); replayAt = Clock.Now; Tell("replay", "1");
    }
    void Watch(int mode) {
        bool now = fight.Hp >= 0 && mode < 7 && mode != 4;
        if (now && !attacked) { Tell("attack", "" + fight.Hp); Replay("attack"); }
        attacked = now;
        if (!fight.Emergency) return;
        bool close = fight.Critical == 2; job.Stop("Low HP"); job.Ended = close ? "Low HP, Roblox closed" : "Stopped at " + fight.Hp + "% HP"; fight.Suspend();
        Tell("log", job.Ended);
        if (close) { Replay("log"); if (W.Front(g) && W.IsPlayer(g)) closed = PostMessageW(g, 0x10, IntPtr.Zero, IntPtr.Zero); if (!closed) job.Ended = "Low HP. Roblox did not close"; }
    }
    void Loop() {
        try { W.SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) { }
        W.timeBeginPeriod(1);
        Invite invite = new Invite(); Solo solo = job as Solo; long nextLost = 0, nextState = 0, quiet = -1; int meals = 0, rounds = 0; bool told = false, declines = I("invite", 1) == 1;
        try {
            if (I("record", 0) == 1) tape = new Tape(g, Tell);
            job.began = Clock.Now; eat.Reset(); fight.Suspend();
            Strike st = job as Strike; if (st != null) st.Begin(); Speed sp = job as Speed; if (sp != null) sp.Begin();
            Tell("start", "");
            while (true) {
                long now = Clock.Now;
                if (job.Ended == null) {
                    if (!W.IsWindow(g)) { job.Stop("Roblox closed"); if (!closed) Tell("gone", ""); }
                    else if (stopWhy != null) { if (solo != null) solo.Cancel(W.Front(g), stopClick); else job.Stop(stopWhy); }
                    else if (!W.Front(g)) { if (!job.Starting) { if (solo != null) solo.Cancel(false, false); else job.Stop("Roblox lost focus"); } }
                    else if (now >= nextLost) {
                        nextLost = now + 300; Frame f = Cam.Screen(g) ?? Cam.Window(g);
                        if (f != null && Lost.Visible(f)) { job.Stop("Roblox disconnected"); Tell("lost", ""); }
                        else if (wantFatigue && f != null) { wantFatigue = false; int v = Tired.Read(f);
                            if (v >= 0) Tell("fatigue", Live.Text(v)); else { Frame copy = new Frame((int[])f.d.Clone()); ThreadPool.QueueUserWorkItem(delegate { Tell("fatigue", Live.Text(Tired.Backup(copy))); }); } }
                    }
                    if (job.Ended == null && (stopWhy != null || !declines || !invite.Tick(g, !job.Eating && !job.Starting && !fight.Evading)) && (W.Front(g) || job.Starting)) job.Tick();
                    Watch(job.mode);
                } else {      // the training is over, but a run for life goes on until it is safe
                    if (!told) { told = true; invite.Reset(); eat.Interrupt(); Tell("stop", job.Ended); Replay("stop"); }
                    if (stopWhy != null || !W.Front(g)) break;
                    if (fight.Evading) quiet = -1; else if (quiet < 0) quiet = now;
                    if (job.Ended != "Combat interrupted training" || (quiet >= 0 && now - quiet > 3000)) break;
                    fight.Tick(g, true, true); Watch(job.mode);
                }
                if (eat.Meals > meals) { Tell("meal", "" + (eat.Meals - meals)); meals = eat.Meals; }
                if (job.Rounds > rounds) { Tell("round", "" + (job.Rounds - rounds)); rounds = job.Rounds; }
                if (now >= nextState) {
                    nextState = now + 100; string label = fight.Evading ? "Running away, HP " + fight.Hp + "%" + (fight.players == null ? "" : ". " + fight.players.Status) : job.Ended ?? (job.Eating ? "Eating: " + eat.Status : job.Label);
                    lock (gate) state = label + "\t" + job.Line + "\t" + eat.Percent;
                }
                Thread.Sleep(fight.Evading ? 4 : job.Wait);
            }
        } catch (Exception e) { job.Ended = "Training error: " + e.Message; Tell("error", e.ToString().Replace("\r", "").Replace('\n', ' ')); }
        finally {
            job.Release(); invite.Reset(); eat.Reset(); fight.Suspend(); W.ReleaseKeys(); W.timeEndPeriod(1);
            ListTry only = job as ListTry;
            if (tape != null || fight.players != null || only != null) { lock (gate) state = "Saving the film\t" + job.Line + "\t" + eat.Percent; if (fight.players != null) fight.players.Close(); if (only != null) only.list.Close(); if (tape != null) tape.Close(); tape = null; }
            if (!told) Tell("stop", job.Ended ?? stopWhy ?? "Stopped");
            lock (gate) state = (job.Ended ?? "Stopped") + "\t" + job.Line + "\t" + eat.Percent;
        }
    }
}
}
*/
