# RPN35 – notes / current spec

An HP 35s–style RPN calculator. This folder holds every version so it can be turned into a phone app (PWA).

## Files

| File | What it is |
|---|---|
| `rpn35.html` | Desktop browser version: two-line display only, driven by the laptop keyboard. Holds the **shared engine** between `/*ENGINE-START*/` and `/*ENGINE-END*/`. |
| `mobile-template.html` | Phone layout (keypad) with an `/*__ENGINE__*/` placeholder. |
| `build.py` | Builds `rpn35-mobile.html` = template + engine from `rpn35.html`. Edit the engine in `rpn35.html` only, then run `python3 build.py`. |
| `rpn35-mobile.html` | Built phone version (single file, works offline). |
| `RPN35.ahk` | Native Windows version in AutoHotkey v2 (same behaviour, ported by hand – not generated from the engine). Not yet tested on Windows. |
| `calculator-hotkey.ahk` | The user's hotkey section: hold `½` = show RPN35, release = hide and keep x, `Ctrl+½` = paste result. |
| `install-shortcut.ps1` | Older: Edge "app mode" shortcut for `rpn35.html` (superseded by the AHK version). |

## User's wishes

- **Display left-aligned** (both Windows and phone). Numbers being typed show a `_` cursor.
- Windows: small plain window like a terminal, two lines, no fancy fonts; remembers size/position.
- Phone: Bigme HiBreak (Android **e-ink**). Pure black on white, no greys/gradients/animations, big flat keys, short press feedback (key inverts) + tiny vibration.
- Phone keypad layout (5 keys per row on top, 4 on the number block):
  - `SHIFT MODE DISP x! %`
  - `yˣ(ˣ√y) √x(x²) 1/x(|x|) LOG(10ˣ) LN(eˣ)`
  - `SIN(ASIN) COS(ACOS) TAN(ATAN) π x⇄y`
  - `STO RCL R↓(R↑) LASTx ←(CLEAR)`
  - `ENTER(wide) +/− E`, then `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / C 0 . +`
  - Shifted function printed above the key; SHIFT inverts those labels and releases after one key.
  - STO/RCL turns the keypad into an A–Z letter pad (+ − × ÷ for STO+ etc., Cancel).

## Keyboard map (desktop + AHK)

Lowercase = primary, Shift (uppercase) = shifted/inverse.

- Entry: `0-9 .` digits, `Enter` ENTER, `e` EEX, `n` +/−, `-` right after EEX = negative exponent, `Backspace` ← (delete digit, else CLx), `Esc` CLx / cancel prompt, `Del` CLEAR menu (1x 2VARS 3ALL).
- Arithmetic: `+ - * /`, `^`/`y` yˣ, `Y` ˣ√y, `q` √x, `Q` x², `i` 1/x, `%` (y·x/100, y kept), `!` x! (Γ for non-integers), `|` ABS.
- Scientific: `s c t` SIN COS TAN, `S C T` ASIN ACOS ATAN, `l`/`L` LN/eˣ, `g`/`G` LOG/10ˣ, `p` π.
- Stack: `x` x⇄y, `r`/↓ R↓, `R`/↑ R↑, `a` LASTx.
- Memory: `>` STO, `<` RCL, then letter A–Z (or `+ - * /` first for STO+/RCL+ …).
- Modes: `f` DISPLAY menu `1FIX 2SCI 3ENG 4ALL` then digits (`.0`/`.1` = 10/11); `d` MODE menu `1DEG 2RAD 3GRD`.
- Copy/paste x: `Ctrl+C` / `Ctrl+V`. `?`/`F1` help. AHK only: `Ctrl +`/`Ctrl -` text size.

## Display

- Line 1 = Y (or menu / error message), line 2 = X (or entry / prompt such as `STO _`, `FIX _`).
- Default **FIX 4**. FIX switches to SCI when |x| ≥ 1E12 or too small to show. FIX 0 shows a trailing `.`.
- SCI n, ENG n (exponent multiple of 3, n+1 significant digits), ALL (up to 12 significant digits, trailing zeros removed, SCI when it doesn't fit).
- Thousands separator `,` and decimal `.` (HP default). Exponent shown as `E`.
- Annunciators: RAD / GRAD shown only when not in DEG (AHK: in the window title).
- Errors (HP wording): `DIVIDE BY 0`, `SQRT(NEG)`, `LOG(0)`, `LOG(NEG)`, `INVALID DATA`, `INVALID y^x`, `OVERFLOW`. The message sits on line 1; next key clears it (Backspace/Esc only clear it).

## Stack behaviour

- 4 levels X Y Z T; T is copied down when the stack drops.
- ENTER copies X into Y and **disables stack lift**; the next number overwrites X.
- CLx (Esc/Backspace when not typing) sets X = 0 and disables lift.
- Every other operation enables lift; π, LASTx, RCL, paste push a value (respecting lift).
- Binary ops: X = Y op X, stack drops. Unary ops replace X. Both save LASTx.
- All results rounded to **12 significant digits** (so 1 ÷ 3 × 3 = 0.999999999999 like the real 35s).
- DEG/GRAD trig gives exact 0 at multiples of 180°/90° (sin 180° = 0); tan 90° = INVALID DATA.
- Entry: max 12 significant digits, 3 exponent digits.

## What is saved

Stack (X Y Z T), LASTx, variables A–Z, angle mode, display mode + digits. Desktop/phone: `localStorage` key `rpn35-state-v1`. AHK: `%AppData%\RPN35\rpn35.ini`, which also stores window X/Y/W/H, font, colours, AlwaysOnTop and `CopyDecimal` (`auto` = Windows locale, so `3,5` on Danish Windows).
