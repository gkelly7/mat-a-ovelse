#Requires AutoHotkey v2.0
; ==========================================================================
;  RPN35 - an HP 35s style RPN calculator in a small two-line window.
;
;  Run it on its own (double-click), or #Include it from another script and
;  use:   RPN35.Show()   RPN35.Hide()   RPN35.Toggle()   RPN35.ResultText()
;
;  Settings, window position/size and the stack are kept in
;  %AppData%\RPN35\rpn35.ini   (press ? or F1 in the window for the keys)
; ==========================================================================

class RPN35 {
    ; ---- appearance (can also be changed in the [Window] section of the ini)
    static fontName := "Consolas", fontSize := 14, fg := "CCCCCC", bg := "0C0C0C"
    static alwaysOnTop := 0, copyDecimal := "radix"

    ; ---- calculator state
    static stack := [0.0, 0.0, 0.0, 0.0]      ; [x, y, z, t]
    static lastX := 0.0, lift := true, angle := "DEG", dmode := "FIX", dn := 4, radix := ".", frac := false, maxDen := 4095
    static regs := Map()
    static entry := "", prefix := "", message := ""

    ; ---- window
    static gui := "", l1 := "", l2 := "", helpGui := ""
    static standalone := false, shownOnce := false, saveTimer := ""
    static winX := "", winY := "", winW := 260, winH := ""
    static iniDir := A_AppData "\RPN35"
    static iniFile := A_AppData "\RPN35\rpn35.ini"

    static PI := 3.141592653589793
    ; [name, description, value]  (CODATA 2018 / exact SI values)
    static CONSTS := [
        ["e", "Euler's number", 2.718281828459045],
        ["π", "pi", 3.141592653589793],
        ["φ", "golden ratio", 1.618033988749895],
        ["c", "light m/s", 299792458.0],
        ["g", "gravity m/s²", 9.80665],
        ["G", "gravitation", 6.67430e-11],
        ["Vm", "molar vol. STP m³/mol", 0.022413969545],
        ["NA", "Avogadro 1/mol", 6.02214076e23],
        ["R", "gas J/(mol·K)", 8.314462618],
        ["k", "Boltzmann J/K", 1.380649e-23],
        ["h", "Planck J·s", 6.62607015e-34],
        ["ħ", "Planck/2π J·s", 1.054571817e-34],
        ["qe", "elem. charge C", 1.602176634e-19],
        ["me", "electron kg", 9.1093837015e-31],
        ["mp", "proton kg", 1.67262192369e-27],
        ["mn", "neutron kg", 1.67492749804e-27],
        ["u", "atomic mass kg", 1.66053906660e-27],
        ["ε0", "permittivity F/m", 8.8541878128e-12],
        ["μ0", "permeability N/A²", 1.25663706212e-6],
        ["σ", "Stefan-Boltzmann", 5.670374419e-8],
        ["F", "Faraday C/mol", 96485.33212],
        ["a0", "Bohr radius m", 5.29177210903e-11],
        ["R∞", "Rydberg 1/m", 10973731.568160],
        ["atm", "std. atmosphere Pa", 101325.0],
        ["T0", "0 °C in K", 273.15]
    ]
    static MENUS := Map("DISPLAY", "1FIX 2SCI 3ENG 4ALL 5. 6,", "MODE", "1DEG 2RAD 3GRD", "CLEAR", "1x 2VARS 3ALL")

    ; ======================================================================
    ;  Public API
    ; ======================================================================
    static Show() {
        this.Build()
        hwnd := this.gui.Hwnd
        if !this.shownOnce {
            this.shownOnce := true
            opts := "w" this.winW " h" (this.winH != "" ? this.winH : 2 * this.LineHeight() + 8)
            if (this.winX != "" && this.OnScreen(this.winX, this.winY))
                opts .= " x" this.winX " y" this.winY
            this.gui.Show(opts)
        } else {
            if DllCall("IsIconic", "ptr", hwnd)
                DllCall("ShowWindow", "ptr", hwnd, "int", 9)   ; SW_RESTORE
            this.gui.Show()
        }
        this.Render()
        try WinActivate("ahk_id " hwnd)
    }

    static Hide() {
        if !this.gui
            return
        this.SaveWindow()
        this.gui.Hide()
        if this.helpGui
            this.helpGui.Hide()
        this.Save()
    }

    static Toggle() {
        if this.gui && DllCall("IsWindowVisible", "ptr", this.gui.Hwnd)
            this.Hide()
        else
            this.Show()
    }

    ; The x register as plain text (12 significant digits), ready to paste.
    static ResultText() {
        try this.Finalize()
        catch Error as err
            this.message := err.Message
        v := this.R12(this.stack[1])
        s := Format("{:.12g}", v)
        if RegExMatch(s, "i)^(-?[\d.]+)e([+-]?\d+)$", &m)
            s := m[1] "E" this.ExpInt(m[2])
        dec := this.DecimalChar()
        if (dec != ".")
            s := StrReplace(s, ".", dec)
        this.Render()
        return s
    }

    ; ======================================================================
    ;  Window
    ; ======================================================================
    static Build() {
        if this.gui
            return
        this.Load()
        g := Gui("+Resize -MaximizeBox -DPIScale +MinSize120x30" (this.alwaysOnTop ? " +AlwaysOnTop" : ""), "RPN35")
        g.BackColor := this.bg
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s" this.fontSize " c" this.fg, this.fontName)
        ; 0x80 = no & prefix, 0x200 = single line, vertically centred
        this.l1 := g.Add("Text", "x8 y4 w240 h20 +0x80 +0x200", "")
        this.l2 := g.Add("Text", "x8 y24 w240 h20 +0x80 +0x200", "")
        g.OnEvent("Size", ObjBindMethod(this, "OnSize"))
        g.OnEvent("Close", ObjBindMethod(this, "OnClose"))
        this.gui := g
        this.saveTimer := ObjBindMethod(this, "Save")
        OnMessage(0x0100, ObjBindMethod(this, "OnKeyDown"))   ; WM_KEYDOWN
        OnMessage(0x0102, ObjBindMethod(this, "OnChar"))      ; WM_CHAR
        OnExit(ObjBindMethod(this, "OnExitSave"))
    }

    static LineHeight() => Round(this.fontSize * A_ScreenDPI / 72 * 1.3)

    static OnSize(g, minMax, w, h) {
        if (minMax = -1)
            return
        this.Layout(w, h)
    }

    static Layout(w, h) {
        lh := this.LineHeight()
        top := Max(0, (h - 2 * lh) // 2)
        this.l1.Move(8, top, Max(10, w - 12), lh)
        this.l2.Move(8, top + lh, Max(10, w - 12), lh)
    }

    static Zoom(d) {
        this.fontSize := Min(48, Max(6, this.fontSize + d))
        this.l1.SetFont("s" this.fontSize)
        this.l2.SetFont("s" this.fontSize)
        this.gui.GetClientPos(, , &w, &h)
        this.gui.Show("w" w " h" (2 * this.LineHeight() + 8))
        this.SaveWindow()
    }

    static OnClose(*) {
        if this.standalone
            ExitApp()
        this.Hide()
        return true
    }

    static OnExitSave(*) {
        this.SaveWindow()
        this.Save()
    }

    static OnScreen(x, y) {
        Loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
            if (x + 30 >= l && x + 30 < r && y + 10 >= t && y + 10 < b)
                return true
        }
        return false
    }

    static IsOurs(hwnd) {
        if !this.gui
            return false
        return hwnd = this.gui.Hwnd || DllCall("GetAncestor", "ptr", hwnd, "uint", 2, "ptr") = this.gui.Hwnd
    }

    static OnKeyDown(wParam, lParam, msg, hwnd) {
        if !this.IsOurs(hwnd)
            return
        static named := Map(0x0D, "Enter", 0x08, "Backspace", 0x1B, "Escape", 0x2E, "Delete", 0x26, "Up", 0x28, "Down")
        if (GetKeyState("Ctrl") && !GetKeyState("Alt")) {
            switch wParam {
                case 0x43: A_Clipboard := this.ResultText()      ; Ctrl+C
                case 0x56: this.Paste()                          ; Ctrl+V
                case 0xBB, 0x6B: this.Zoom(1)                    ; Ctrl +
                case 0xBD, 0x6D: this.Zoom(-1)                   ; Ctrl -
                default: return
            }
            return 0
        }
        if (wParam = 0x70) {                                     ; F1
            this.ToggleHelp()
            return 0
        }
        if named.Has(wParam) {
            this.Press(named[wParam])
            return 0
        }
    }

    static OnChar(wParam, lParam, msg, hwnd) {
        if !this.IsOurs(hwnd)
            return
        if (wParam < 32)
            return 0
        ch := Chr(wParam)
        if (ch = "?" || ch = "h") {
            this.ToggleHelp()
            return 0
        }
        this.Press(ch)
        return 0
    }

    static ToggleHelp() {
        if !this.helpGui {
            h := Gui("+Owner" this.gui.Hwnd " -MinimizeBox", "RPN35 keys")
            h.BackColor := this.bg
            h.SetFont("s10 c" this.fg, this.fontName)
            h.Add("Text", , this.HelpText())
            h.OnEvent("Escape", (g) => g.Hide())
            h.OnEvent("Close", (g) => g.Hide())
            this.helpGui := h
        }
        if DllCall("IsWindowVisible", "ptr", this.helpGui.Hwnd)
            this.helpGui.Hide()
        else
            this.helpGui.Show("NA")
    }

    static HelpText() {
        return "
        (
ENTRY                          SCIENTIFIC   (Shift = inverse)
  0-9 .     digits               s  S       SIN   ASIN
  Enter     ENTER                c  C       COS   ACOS
  E         EEX (Shift+e)        t  T       TAN   ATAN
  n         +/-                  l  L       LN    e^x
  -         (after E) neg. exp   g  G       LOG   10^x
  Bksp      <- / CLx             p  e       pi    e
  Esc       CLx / cancel         k          constants: Up/Down (or k),
  Del       CLEAR menu                      Enter to use
  1.2.3     fraction 1 2/3     STACK
                                 x          x<>y
ARITHMETIC                       r  Down    R-down
  + - * /   y op x               R  Up      R-up
  ^ or y    y^x                  a          LASTx
  Y         x-th root of y
  q  Q      sqrt x, x^2        MEMORY
  i         1/x                  >  <       STO / RCL, then A-Z
  %         y*x/100                         (+ - * / first: STO+ ...)
  !         x!
  |         ABS                MODES
                                 f          DISPLAY 1FIX 2SCI 3ENG 4ALL
                                            5 = . decimals  6 = , decimals
                                 F          fractions on/off (Shift+f)
                                            ▲/▼ true value a bit higher/lower
WINDOW                           d          MODE 1DEG 2RAD 3GRD
  Ctrl+C / Ctrl+V   copy x / paste into x
  Ctrl+ / Ctrl-     bigger / smaller text
  ? or F1           this help
        )"
    }

    ; ======================================================================
    ;  Persistence
    ; ======================================================================
    static Load() {
        f := this.iniFile
        s := IniRead(f, "State", "Stack", "")
        parts := StrSplit(s, "|")
        if (parts.Length = 4)
            Loop 4
                this.stack[A_Index] := this.Num(parts[A_Index])
        this.lastX := this.Num(IniRead(f, "State", "LastX", "0"))
        a := IniRead(f, "State", "Angle", "DEG")
        this.angle := (a = "RAD" || a = "GRAD") ? StrUpper(a) : "DEG"
        m := StrUpper(IniRead(f, "State", "DispMode", "FIX"))
        this.dmode := (m = "SCI" || m = "ENG" || m = "ALL") ? m : "FIX"
        try this.dn := Min(11, Max(0, Integer(IniRead(f, "State", "DispDigits", "4"))))
        this.radix := IniRead(f, "State", "Radix", ".") = "," ? "," : "."
        this.frac := IniRead(f, "State", "Fractions", "0") = "1"
        this.regs := Map()
        for item in StrSplit(IniRead(f, "State", "Regs", ""), "|")
            if RegExMatch(item, "^([A-Z]):(.+)$", &mm)
                this.regs[mm[1]] := this.Num(mm[2])

        this.fontName := IniRead(f, "Window", "FontName", this.fontName)
        try this.fontSize := Integer(IniRead(f, "Window", "FontSize", this.fontSize))
        this.fg := IniRead(f, "Window", "TextColor", this.fg)
        this.bg := IniRead(f, "Window", "BackColor", this.bg)
        try this.alwaysOnTop := Integer(IniRead(f, "Window", "AlwaysOnTop", "0"))
        this.copyDecimal := IniRead(f, "Window", "CopyDecimal", "radix")
        x := IniRead(f, "Window", "X", ""), y := IniRead(f, "Window", "Y", "")
        if (IsInteger(x) && IsInteger(y))
            this.winX := Integer(x), this.winY := Integer(y)
        w := IniRead(f, "Window", "W", ""), h := IniRead(f, "Window", "H", "")
        if (IsInteger(w) && IsInteger(h) && w >= 80 && h >= 20)
            this.winW := Integer(w), this.winH := Integer(h)
    }

    static Num(s) {
        try return Float(s)
        return 0.0
    }

    static Save(*) {
        f := this.iniFile
        try {
            DirCreate(this.iniDir)
            s := ""
            for v in this.stack
                s .= (A_Index > 1 ? "|" : "") Format("{:.17g}", v)
            IniWrite(s, f, "State", "Stack")
            IniWrite(Format("{:.17g}", this.lastX), f, "State", "LastX")
            IniWrite(this.angle, f, "State", "Angle")
            IniWrite(this.dmode, f, "State", "DispMode")
            IniWrite(this.dn, f, "State", "DispDigits")
            IniWrite(this.radix, f, "State", "Radix")
            IniWrite(this.frac ? 1 : 0, f, "State", "Fractions")
            r := ""
            for k, v in this.regs
                r .= (r = "" ? "" : "|") k ":" Format("{:.17g}", v)
            IniWrite(r, f, "State", "Regs")
        }
    }

    static SaveWindow() {
        if !this.gui || !this.shownOnce
            return
        hwnd := this.gui.Hwnd
        if DllCall("IsIconic", "ptr", hwnd) || !DllCall("IsWindowVisible", "ptr", hwnd)
            return
        try {
            this.gui.GetPos(&x, &y)
            this.gui.GetClientPos(, , &w, &h)
            this.winX := x, this.winY := y, this.winW := w, this.winH := h
            DirCreate(this.iniDir)
            f := this.iniFile
            IniWrite(x, f, "Window", "X")
            IniWrite(y, f, "Window", "Y")
            IniWrite(w, f, "Window", "W")
            IniWrite(h, f, "Window", "H")
            IniWrite(this.fontSize, f, "Window", "FontSize")
            IniWrite(this.fontName, f, "Window", "FontName")
            IniWrite(this.fg, f, "Window", "TextColor")
            IniWrite(this.bg, f, "Window", "BackColor")
            IniWrite(this.alwaysOnTop, f, "Window", "AlwaysOnTop")
            IniWrite(this.copyDecimal, f, "Window", "CopyDecimal")
        }
    }

    static ScheduleSave() {
        if this.saveTimer
            SetTimer(this.saveTimer, -800)
    }

    ; Decimal mark used when copying a result out: the display setting,
    ; unless CopyDecimal in the ini is set to "." or ","
    static DecimalChar() {
        d := this.copyDecimal
        return (d = "." || d = ",") ? d : this.radix
    }

    ; Swap . and , for the comma decimal mark (1,234.5 -> 1.234,5)
    static Rdx(s) {
        if (this.radix != ",")
            return s
        s := StrReplace(s, ".", Chr(1))
        s := StrReplace(s, ",", ".")
        return StrReplace(s, Chr(1), ",")
    }

    static Paste() {
        t := RegExReplace(A_Clipboard, "[\s\x{00A0}']")
        t := RegExReplace(t, "[ᴇ]", "E")
        if (InStr(t, ",") && InStr(t, ".")) {
            if (InStr(t, ",", , -1) > InStr(t, ".", , -1))
                t := StrReplace(StrReplace(t, "."), ",", ".")
            else
                t := StrReplace(t, ",")
        } else if InStr(t, ",") {
            if (this.radix != "," && RegExMatch(t, "^-?\d{1,3}(,\d{3})+$"))
                t := StrReplace(t, ",")
            else
                t := StrReplace(t, ",", ".")
        } else if (this.radix = "," && RegExMatch(t, "^-?\d{1,3}(\.\d{3})+$")) {
            t := StrReplace(t, ".")
        }
        if !RegExMatch(t, "i)^([-+]?)(\d+\.?\d*|\.\d+)(?:e([-+]?\d+))?$", &m) {
            this.message := "INVALID DATA"
            this.Render()
            return
        }
        try {
            v := this.ParseNum(m[1] = "-", m[2], m[3])
            this.Finalize()
            this.Value(this.R12(v))
        } catch Error as err {
            this.message := err.Extra = "RPN35" ? err.Message : "INVALID DATA"
        }
        this.Render()
    }

    ; ======================================================================
    ;  Number helpers
    ; ======================================================================
    static Fail(msg) {
        throw Error(msg, -1, "RPN35")
    }

    static Same(a, b) => StrCompare(a, b, true) = 0

    static IsBad(v) => RegExMatch(String(v), "i)inf|nan")

    static ExpInt(s) {
        neg := SubStr(s, 1, 1) = "-"
        d := LTrim(RegExReplace(s, "[+-]"), "0")
        return d = "" ? 0 : (neg ? -Integer(d) : Integer(d))
    }

    ; Builds a float from sign / mantissa digits / exponent digits.
    static ParseNum(neg, mant, ex) {
        if (mant = "" || this.Same(mant, "."))
            mant := "0"
        if (SubStr(mant, 1, 1) = ".")
            mant := "0" mant
        if !InStr(mant, ".")
            mant .= ".0"
        else if (SubStr(mant, -1) = ".")
            mant .= "0"
        s := (neg ? "-" : "") mant
        if (ex != "")
            s .= "e" this.ExpInt(ex)
        v := Float(s)
        if this.IsBad(v)
            this.Fail("OVERFLOW")
        return v
    }

    ; HP-style 12 significant digits
    static R12(v) {
        if (v = 0)
            return 0.0
        if this.IsBad(v)
            return v
        RegExMatch(Format("{:.11e}", v), "i)^(-?[\d.]+)e([+-]?\d+)$", &m)
        return Float(m[1] "e" this.ExpInt(m[2]))
    }

    static Check(v) {
        if this.IsBad(v)
            this.Fail(InStr(String(v), "nan") ? "INVALID DATA" : "OVERFLOW")
        if (Abs(v) > 1.0e308)
            this.Fail("OVERFLOW")
        return this.R12(v)
    }

    ; ======================================================================
    ;  Display formatting
    ; ======================================================================
    static SepInt(s) => RegExReplace(s, "\B(?=(\d{3})+(?!\d))", ",")

    static WithSep(s) {
        neg := SubStr(s, 1, 1) = "-"
        if neg
            s := SubStr(s, 2)
        p := InStr(s, ".")
        ip := p ? SubStr(s, 1, p - 1) : s
        fp := p ? SubStr(s, p) : ""
        return (neg ? "-" : "") this.SepInt(ip) fp
    }

    static StripZeros(s) => InStr(s, ".") ? RegExReplace(RegExReplace(s, "0+$"), "\.$") : s

    static SplitExp(s, &mant, &ex) {
        RegExMatch(s, "i)^(-?[\d.]+)e([+-]?\d+)$", &m)
        mant := m[1], ex := this.ExpInt(m[2])
    }

    static FmtSci(v, n) {
        n := Min(n, 11)
        this.SplitExp(Format("{:." n "e}", v), &m, &e)
        return m "E" e
    }

    static FmtEng(v, n) {
        n := Min(n, 11)
        if (v = 0)
            return Format("{:." n "f}", 0.0) "E0"
        neg := v < 0
        this.SplitExp(Format("{:." n "e}", Abs(v)), &m, &e)
        sh := Mod(Mod(e, 3) + 3, 3)
        digits := StrReplace(m, ".")
        while (StrLen(digits) < sh + 1)
            digits .= "0"
        ip := SubStr(digits, 1, sh + 1)
        fp := SubStr(digits, sh + 2)
        return (neg ? "-" : "") ip (fp != "" ? "." fp : "") "E" (e - sh)
    }

    static FmtFix(v, n) {
        if (v = 0)
            return n = 0 ? "0." : Format("{:." n "f}", 0.0)
        a := Abs(v)
        if (a >= 1.0e12 || a < 0.5 * 10.0 ** (-n))
            return this.FmtSci(v, n)
        s := Format("{:." n "f}", v)
        if (Abs(Float(s)) >= 1.0e12)
            return this.FmtSci(v, n)
        return this.WithSep(s) . (n = 0 ? "." : "")
    }

    static FmtAll(v) {
        if (v = 0)
            return "0"
        p := this.R12(v)
        this.SplitExp(Format("{:.11e}", Abs(p)), &m, &e)
        if (e < 12) {
            s := this.StripZeros(Format("{:." Max(0, 11 - e) "f}", p))
            if (StrLen(RegExReplace(RegExReplace(s, "[-.]"), "^0")) <= 12)
                return this.WithSep(s)
        }
        this.SplitExp(Format("{:.11e}", p), &m, &e)
        return this.StripZeros(m) "E" e
    }

    static Fmt(v) => this.Rdx(this.FmtRaw(v))

    ; Best fraction n/d (d <= maxDen) for 0 <= x < 1 (continued fractions)
    static BestRat(x, maxDen, &n, &d) {
        h0 := 0, h1 := 1, k0 := 1, k1 := 0, f := x
        Loop 64 {
            a := Floor(f)
            h2 := a * h1 + h0, k2 := a * k1 + k0
            if (k2 > maxDen) {
                t := (maxDen - k0) // k1
                hs := t * h1 + h0, ks := t * k1 + k0
                if (Abs(x - hs / ks) < Abs(x - h1 / k1))
                    h1 := hs, k1 := ks
                break
            }
            h0 := h1, h1 := h2, k0 := k1, k1 := k2
            r := f - a
            if (r < 0.000000000001)
                break
            f := 1 / r
        }
        n := h1, d := k1
    }

    ; "1 2/3", "4/5", "-2", with ▲ / ▼ when the true value is a bit higher / lower
    static FmtFrac(v) {
        neg := v < 0
        a := Abs(v)
        w := Floor(a)
        this.BestRat(a - w, this.maxDen, &n, &d)
        if (n >= d)
            w += 1, n := 0, d := 1
        shown := (neg ? -1 : 1) * (w + n / d)
        s := (w ? this.SepInt(String(w)) : "") . ((w && n) ? " " : "") . (n ? n "/" d : "")
        if (s = "")
            s := "0"
        else if neg
            s := "-" s
        if (this.R12(shown) != this.R12(v))
            s .= v > shown ? " ▲" : " ▼"
        return s
    }

    static FmtRaw(v) {
        if (this.frac && Abs(v) < 100000)
            return this.FmtFrac(v)
        switch this.dmode {
            case "ALL": return this.FmtAll(v)
            case "SCI": return this.FmtSci(v, this.dn)
            case "ENG": return this.FmtEng(v, this.dn)
            default:    return this.FmtFix(v, this.dn)
        }
    }

    static EntryString() {
        e := this.entry
        if e.frac {
            w := (e.fw != "" && !RegExMatch(e.fw, "^0+$")) ? this.SepInt(e.fw) " " : ""
            return this.Rdx((e.neg ? "-" : "") w e.fn "/" e.fd) "_"
        }
        mant := e.mant != "" ? e.mant : (e.hasExp ? "1" : "")
        s := (e.neg ? "-" : "") this.WithSep(mant)
        if e.hasExp
            s .= "E" (e.expNeg ? "-" : "") e.exp
        return this.Rdx(s) "_"
    }

    static Render() {
        p := this.prefix
        cst := (IsObject(p) && p.type = "CONST") ? this.CONSTS[p.i] : ""
        if (this.message != "")
            top := this.message
        else if IsObject(cst)
            top := cst[1] "  " cst[2]
        else if (IsObject(p) && this.MENUS.Has(p.type))
            top := this.MENUS[p.type]
        else
            top := this.Fmt(this.stack[2])

        if IsObject(cst)
            bot := this.Rdx(this.FmtAll(this.R12(cst[3])))
        else if (IsObject(p) && (p.type = "STO" || p.type = "RCL"))
            bot := p.type p.op " _"
        else if (IsObject(p) && p.type = "DIGITS")
            bot := p.mode " " (p.dot ? "." : "") "_"
        else if IsObject(this.entry)
            bot := this.EntryString()
        else
            bot := this.Fmt(this.stack[1])

        if this.gui {
            this.l1.Value := top
            this.l2.Value := bot
            title := "RPN35" (this.angle != "DEG" ? "   " this.angle : "")
            if (this.gui.Title != title)
                this.gui.Title := title
        }
        this.ScheduleSave()
    }

    ; ======================================================================
    ;  Stack engine
    ; ======================================================================
    static Push(v) {
        s := this.stack
        this.stack := [v, s[1], s[2], s[3]]
    }

    static Finalize() {
        if !IsObject(this.entry)
            return
        e := this.entry
        this.entry := ""
        if e.frac {                         ; a b/c typed with two decimal points
            den := e.fd = "" ? 0 : Integer(e.fd)
            if (den = 0) {
                this.stack[1] := 0.0
                this.lift := false
                this.Fail("INVALID DATA")
            }
            v := (e.fw = "" ? 0 : Integer(e.fw)) + (e.fn = "" ? 0 : Integer(e.fn)) / den
            this.stack[1] := this.R12(e.neg ? -v : v)
            return
        }
        ex := ""
        if e.hasExp
            ex := (e.expNeg ? "-" : "") . (e.exp != "" ? e.exp : "0")
        try v := this.ParseNum(e.neg, e.mant, ex)
        catch {
            this.stack[1] := 0.0
            this.lift := false
            this.Fail("OVERFLOW")
        }
        this.stack[1] := this.R12(v)
    }

    static Value(v) {            ; pi, RCL, LASTx, paste
        this.Finalize()
        if this.lift
            this.Push(v)
        else
            this.stack[1] := v
        this.lift := true
    }

    static Unary(fn) {
        this.Finalize()
        x := this.stack[1]
        r := this.Check(fn(x))
        this.lastX := x
        this.stack[1] := r
        this.lift := true
    }

    static Binary(fn) {
        this.Finalize()
        s := this.stack
        r := this.Check(fn(s[2], s[1]))
        this.lastX := s[1]
        this.stack := [r, s[3], s[4], s[4]]
        this.lift := true
    }

    static ClX() {
        this.entry := ""
        this.stack[1] := 0.0
        this.lift := false
    }

    ; ---- math --------------------------------------------------------------
    static ToRad(x) => this.angle = "DEG" ? x * this.PI / 180 : this.angle = "GRAD" ? x * this.PI / 200 : x
    static FromRad(x) => this.angle = "DEG" ? x * 180 / this.PI : this.angle = "GRAD" ? x * 200 / this.PI : x

    static Trig(name, x) {
        if (this.angle != "RAD") {
            full := this.angle = "DEG" ? 360.0 : 400.0
            q := full / 4
            m := Mod(Mod(x, full) + full, full)
            if (name = "sin" && Mod(m, 2 * q) = 0)
                return 0.0
            if (name = "cos" && (m = q || m = 3 * q))
                return 0.0
            if (name = "tan") {
                if (Mod(m, 2 * q) = 0)
                    return 0.0
                if (m = q || m = 3 * q)
                    this.Fail("INVALID DATA")
            }
            x := m
        }
        r := this.ToRad(x)
        return name = "sin" ? Sin(r) : name = "cos" ? Cos(r) : Tan(r)
    }

    static InvTrig(name, x) {
        if (name != "atan" && Abs(x) > 1)
            this.Fail("INVALID DATA")
        return this.FromRad(name = "asin" ? ASin(x) : name = "acos" ? ACos(x) : ATan(x))
    }

    static Gamma(z) {
        static c := [0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
            -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
            1.5056327351493116e-7]
        if (z < 0.5)
            return this.PI / (Sin(this.PI * z) * this.Gamma(1 - z))
        z -= 1
        a := c[1]
        t := z + 7.5
        Loop 8
            a += c[A_Index + 1] / (z + A_Index)
        return Sqrt(2 * this.PI) * (t ** (z + 0.5)) * Exp(-t) * a
    }

    static Fact(x) {
        if (x = Floor(x)) {
            if (x < 0)
                this.Fail("INVALID DATA")
            if (x > 170)
                this.Fail("OVERFLOW")
            r := 1.0
            if (x >= 2)
                Loop Integer(x) - 1
                    r *= A_Index + 1
            return r
        }
        return this.Gamma(x + 1)
    }

    static Pow(y, x) {
        if (y = 0 && x <= 0)
            this.Fail("INVALID y^x")
        if (y < 0) {
            if (x != Floor(x))
                this.Fail("INVALID y^x")
            r := Abs(y) ** x
            return Mod(Abs(x), 2) = 1 ? -r : r
        }
        return y ** x
    }

    static Root(y, x) {
        if (x = 0)
            this.Fail("INVALID x-ROOT")
        if (y < 0) {
            if (x = Floor(x) && Mod(Abs(x), 2) = 1)
                return -((-y) ** (1 / x))
            this.Fail("INVALID x-ROOT")
        }
        if (y = 0 && x < 0)
            this.Fail("DIVIDE BY 0")
        return y ** (1 / x)
    }

    static Div(y, x) {
        if (x = 0)
            this.Fail("DIVIDE BY 0")
        return y / x
    }

    static LnChk(x) {
        if (x = 0)
            this.Fail("LOG(0)")
        if (x < 0)
            this.Fail("LOG(NEG)")
    }

    static LnX(x) {
        this.LnChk(x)
        return Ln(x)
    }

    static LogX(x) {
        this.LnChk(x)
        return Log(x)
    }

    static SqrtChk(x) {
        if (x < 0)
            this.Fail("SQRT(NEG)")
        return Sqrt(x)
    }

    ; ---- number entry -----------------------------------------------------
    static StartEntry() {
        if IsObject(this.entry)
            return
        if this.lift
            this.Push(0.0)
        else
            this.stack[1] := 0.0
        this.lift := true
        this.entry := {neg: false, mant: "", exp: "", hasExp: false, expNeg: false,
            frac: false, fw: "", fn: "", fd: ""}
    }

    static SigDigits(m) => StrLen(LTrim(StrReplace(m, "."), "0"))

    static Digit(d) {
        this.StartEntry()
        e := this.entry
        if e.hasExp {
            if (StrLen(e.exp) < 3)
                e.exp := (this.Same(e.exp, "0") ? "" : e.exp) d
            return
        }
        if e.frac {
            if (StrLen(e.fw e.fn e.fd) < 12)
                e.fd .= d
            return
        }
        if this.Same(e.mant, "0")
            e.mant := d
        else if (this.SigDigits(e.mant) < 12 || (d = "0" && !RegExMatch(e.mant, "[1-9]")))
            e.mant .= d
    }

    static Point() {
        this.StartEntry()
        e := this.entry
        if (e.hasExp || e.frac)
            return
        if (p := InStr(e.mant, ".")) {      ; second point: whole.numerator.denominator
            e.fw := SubStr(e.mant, 1, p - 1)
            e.fn := SubStr(e.mant, p + 1)
            e.fd := ""
            e.frac := true
            return
        }
        e.mant := (e.mant = "" ? "0" : e.mant) "."
    }

    static Eex() {
        this.StartEntry()
        e := this.entry
        if (e.hasExp || e.frac)
            return
        if (e.mant = "")
            e.mant := "1"
        e.hasExp := true
        e.exp := ""
    }

    static Chs() {
        if IsObject(this.entry) {
            e := this.entry
            if e.hasExp
                e.expNeg := !e.expNeg
            else
                e.neg := !e.neg
            return
        }
        if (this.stack[1] != 0)
            this.stack[1] := -this.stack[1]
    }

    static Back() {
        if !IsObject(this.entry) {
            this.ClX()
            return
        }
        e := this.entry
        if e.frac {
            if (e.fd != "")
                e.fd := SubStr(e.fd, 1, -1)
            else {
                e.frac := false
                e.mant := e.fw "." e.fn
            }
            return
        }
        if e.hasExp {
            if (e.exp != "")
                e.exp := SubStr(e.exp, 1, -1)
            else if e.expNeg
                e.expNeg := false
            else
                e.hasExp := false
            return
        }
        e.mant := SubStr(e.mant, 1, -1)
        if this.Same(e.mant, "0")
            e.mant := ""
        if (e.mant = "")
            this.ClX()
    }

    ; ---- key dispatch -----------------------------------------------------
    static Press(k) {
        if (this.message != "") {
            this.message := ""
            if (k = "Backspace" || k = "Escape") {
                this.Render()
                return
            }
        }
        try {
            if IsObject(this.prefix)
                this.HandlePrefix(k)
            else
                this.Key(k)
        } catch Error as err {
            this.message := err.Extra = "RPN35" ? err.Message : "ERROR"
        }
        this.Render()
    }

    static Key(k) {
        switch k, true {
            case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
                this.Digit(k)
            case ".", ",":
                this.Point()
            case "e":
                this.Value(this.R12(2.718281828459045))
            case "E":
                this.Eex()
            case "F":
                this.frac := !this.frac
            case "k", "K":
                this.Finalize()
                this.prefix := {type: "CONST", i: 1}
            case "n", "N":
                this.Chs()
            case "Enter", "=":
                this.Finalize()
                this.Push(this.stack[1])
                this.lift := false
            case "Backspace":
                this.Back()
            case "Escape":
                this.ClX()
            case "+":
                this.Binary((y, x) => y + x)
            case "-":
                e := this.entry
                if (IsObject(e) && e.hasExp && e.exp = "")
                    e.expNeg := !e.expNeg
                else
                    this.Binary((y, x) => y - x)
            case "*":
                this.Binary((y, x) => y * x)
            case "/":
                this.Binary((y, x) => this.Div(y, x))
            case "^", "y":
                this.Binary((y, x) => this.Pow(y, x))
            case "Y":
                this.Binary((y, x) => this.Root(y, x))
            case "q":
                this.Unary((x) => this.SqrtChk(x))
            case "Q":
                this.Unary((x) => x * x)
            case "i":
                this.Unary((x) => this.Div(1.0, x))
            case "%":
                this.Finalize()
                x := this.stack[1]
                r := this.Check(this.stack[2] * x / 100)
                this.lastX := x, this.stack[1] := r, this.lift := true
            case "!":
                this.Unary((x) => this.Fact(x))
            case "|":
                this.Unary((x) => Abs(x))
            case "s":
                this.Unary((x) => this.Trig("sin", x))
            case "c":
                this.Unary((x) => this.Trig("cos", x))
            case "t":
                this.Unary((x) => this.Trig("tan", x))
            case "S":
                this.Unary((x) => this.InvTrig("asin", x))
            case "C":
                this.Unary((x) => this.InvTrig("acos", x))
            case "T":
                this.Unary((x) => this.InvTrig("atan", x))
            case "l":
                this.Unary((x) => this.LnX(x))
            case "L":
                this.Unary((x) => Exp(x))
            case "g":
                this.Unary((x) => this.LogX(x))
            case "G":
                this.Unary((x) => 10.0 ** x)
            case "p", "P":
                this.Value(this.R12(this.PI))
            case "a":
                this.Value(this.lastX)
            case "x":
                this.Finalize()
                s := this.stack
                this.stack := [s[2], s[1], s[3], s[4]]
                this.lift := true
            case "r", "Down":
                this.Finalize()
                s := this.stack
                this.stack := [s[2], s[3], s[4], s[1]]
                this.lift := true
            case "R", "Up":
                this.Finalize()
                s := this.stack
                this.stack := [s[4], s[1], s[2], s[3]]
                this.lift := true
            case ">":
                this.Finalize()
                this.prefix := {type: "STO", op: ""}
            case "<":
                this.Finalize()
                this.prefix := {type: "RCL", op: ""}
            case "f":
                this.Finalize()
                this.prefix := {type: "DISPLAY"}
            case "d":
                this.Finalize()
                this.prefix := {type: "MODE"}
            case "Delete":
                this.Finalize()
                this.prefix := {type: "CLEAR"}
        }
    }

    static Op(op, a, b) {
        switch op {
            case "+": return a + b
            case "-": return a - b
            case "*": return a * b
            case "/": return this.Div(a, b)
        }
    }

    static HandlePrefix(k) {
        p := this.prefix
        if (k = "Escape" || k = "Backspace") {
            this.prefix := ""
            return
        }
        switch p.type {
            case "CONST":
                n := this.CONSTS.Length
                if (k = "Down" || k = "k")
                    p.i := Mod(p.i, n) + 1
                else if (k = "Up")
                    p.i := Mod(p.i + n - 2, n) + 1
                else if (k = "Enter") {
                    v := this.CONSTS[p.i][3]
                    this.prefix := ""
                    this.Value(this.R12(v))
                }
            case "STO", "RCL":
                if (p.op = "" && InStr("+-*/", k) && StrLen(k) = 1) {
                    p.op := k
                    return
                }
                if (StrLen(k) = 1 && RegExMatch(k, "^[a-zA-Z]$")) {
                    name := StrUpper(k)
                    this.prefix := ""
                    r := this.regs.Has(name) ? this.regs[name] : 0.0
                    if (p.type = "STO") {
                        this.regs[name] := p.op != "" ? this.Check(this.Op(p.op, r, this.stack[1])) : this.stack[1]
                        this.lift := true
                    } else if (p.op != "") {
                        x := this.stack[1]
                        this.stack[1] := this.Check(this.Op(p.op, x, r))
                        this.lastX := x, this.lift := true
                    } else {
                        this.Value(r)
                    }
                }
            case "DISPLAY":
                switch k {
                    case "1": this.prefix := {type: "DIGITS", mode: "FIX", dot: false}
                    case "2": this.prefix := {type: "DIGITS", mode: "SCI", dot: false}
                    case "3": this.prefix := {type: "DIGITS", mode: "ENG", dot: false}
                    case "4":
                        this.dmode := "ALL"
                        this.prefix := ""
                    case "5", "6":
                        this.radix := k = "5" ? "." : ","
                        this.prefix := ""
                }
            case "DIGITS":
                if ((k = "." || k = ",") && !p.dot) {
                    p.dot := true
                    return
                }
                if (StrLen(k) = 1 && IsDigit(k)) {
                    n := p.dot ? 10 + Integer(k) : Integer(k)
                    if (n <= 11) {
                        this.dmode := p.mode, this.dn := n
                        this.prefix := ""
                    }
                }
            case "MODE":
                switch k {
                    case "1": this.angle := "DEG"
                    case "2": this.angle := "RAD"
                    case "3": this.angle := "GRAD"
                    default: return
                }
                this.prefix := ""
            case "CLEAR":
                switch k {
                    case "1": this.ClX()
                    case "2": this.regs := Map()
                    case "3":
                        this.stack := [0.0, 0.0, 0.0, 0.0]
                        this.regs := Map(), this.lastX := 0.0, this.lift := true, this.entry := ""
                    default: return
                }
                this.prefix := ""
        }
    }
}

; Started directly (not #Included): open the window, closing it exits.
if (A_LineFile = A_ScriptFullPath) {
    RPN35.standalone := true
    RPN35.Show()
}
