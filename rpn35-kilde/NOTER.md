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
  - `SHIFT SETUP CONST x! %`
  - `yˣ(ˣ√y) √x(x²) 1/x(|x|) LOG(10ˣ) LN(eˣ)`
  - `SIN(ASIN) COS(ACOS) TAN(ATAN) π(e) x⇄y`
  - `STO RCL R↓(R↑) LASTx ←(CLEAR)`
  - `ENTER(wide) +/− E`, then `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / C 0 . +`
  - Shifted function printed above the key; SHIFT inverts those labels and releases after one key.
  - STO/RCL turns the keypad into an A–Z letter pad (+ − × ÷ for STO+ etc., Cancel).
  - CONST turns the keypad into a 2-column list of the constants (name + value + description); tap one to push it, or Cancel. Euler's number **e** is also on SHIFT+π because the user uses it a lot.
  - **SETUP** replaces the old MODE and DISP keys (user's wish, to save space) and opens a settings screen: Angle (DEG/RAD/GRAD), Display (FIX/SCI/ENG/ALL), Digits 0–11, Decimal mark (`1,234.5` / `1.234,5`), Show numbers as (Decimals / Fractions), Clear (x, VARS, ALL – VARS and ALL ask "Sure?" first), Done. Current choices are shown inverted (black); changes apply at once. Further settings should go in this screen too.
  - With the comma decimal mark the keypad's `.` key is labelled `,`.

## Keyboard map (desktop + AHK)

Lowercase = primary, Shift (uppercase) = shifted/inverse.

- Entry: `0-9 .` digits, `Enter` ENTER, `E` (Shift+e) EEX, `n` +/−, `-` right after EEX = negative exponent, `Backspace` ← (delete digit, else CLx), `Esc` CLx / cancel prompt, `Del` CLEAR menu (1x 2VARS 3ALL).
- Arithmetic: `+ - * /`, `^`/`y` yˣ, `Y` ˣ√y, `q` √x, `Q` x², `i` 1/x, `%` (y·x/100, y kept), `!` x! (Γ for non-integers), `|` ABS.
- Scientific: `s c t` SIN COS TAN, `S C T` ASIN ACOS ATAN, `l`/`L` LN/eˣ, `g`/`G` LOG/10ˣ, `p` π, `e` Euler's number e.
- Constants: `k` opens the CONST list (line 1 = name + description, line 2 = value). ↑/↓ or `k` to browse, Enter pushes it, Esc cancels.
- Stack: `x` x⇄y, `r`/↓ R↓, `R`/↑ R↑, `a` LASTx.
- Memory: `>` STO, `<` RCL, then letter A–Z (or `+ - * /` first for STO+/RCL+ …).
- Fractions: two decimal points while typing = fraction (see below). `F` (Shift+f) switches fraction display on/off.
- Modes: `f` DISPLAY menu `1FIX 2SCI 3ENG 4ALL 5. 6,` – 1–3 then digits (`.0`/`.1` = 10/11), 5 = `.` decimal mark, 6 = `,` decimal mark; `d` MODE menu `1DEG 2RAD 3GRD`.
- Copy/paste x: `Ctrl+C` / `Ctrl+V`. `?`/`F1` help. AHK only: `Ctrl +`/`Ctrl -` text size.

## Constants (CONST)

Pushed like π (respects stack lift), rounded to 12 digits. Order in the list:

e (Euler) · π · φ golden ratio · c 299792458 m/s · g 9.80665 · G 6.67430E-11 · Vm 0.022413969545 m³/mol (STP) · NA 6.02214076E23 · R 8.314462618 · k 1.380649E-23 · h 6.62607015E-34 · ħ 1.054571817E-34 · qe 1.602176634E-19 · me 9.1093837015E-31 · mp 1.67262192369E-27 · mn 1.67492749804E-27 · u 1.66053906660E-27 · ε0 8.8541878128E-12 · μ0 1.25663706212E-6 · σ 5.670374419E-8 · F 96485.33212 · a0 5.29177210903E-11 · R∞ 10973731.568160 · atm 101325 · T0 273.15 (0 °C in K).

Values are CODATA 2018 / exact SI. The table is `CONSTS` in the engine (`rpn35.html`) and `RPN35.CONSTS` in `RPN35.ahk`.

## Display

- Line 1 = Y (or menu / error message), line 2 = X (or entry / prompt such as `STO _`, `FIX _`).
- Default **FIX 4**. FIX switches to SCI when |x| ≥ 1E12 or too small to show. FIX 0 shows a trailing `.`.
- SCI n, ENG n (exponent multiple of 3, n+1 significant digits), ALL (up to 12 significant digits, trailing zeros removed, SCI when it doesn't fit).
- **Decimal mark setting** (`radix`): `.` (default, `1,234.5`) or `,` (`1.234,5` – thousands separator becomes `.`). Applies to the display, number entry, the constants list and copied results. Both the `.` and `,` keys type the decimal mark.
- Copy gives plain text: 12 digits, no grouping, the chosen decimal mark (e.g. `3,25`). Paste accepts both styles (`3,25`, `3.25`, `1.234,5`, `1,234.5`); a lone `,`/`.` with groups of three is read as a thousands separator unless it is the chosen decimal mark.
- Exponent shown as `E`.
- **Fraction display** (`st.frac`, like the 35s FDISP): numbers with |x| < 100000 are shown as `1 2/3`, `4/5`, `-2`, `1,234 1/2`, using the closest fraction with denominator ≤ 4095 (35s default /c, continued fractions). If the fraction is not exact (compared at 12 digits) a ` ▲` (true value a bit higher) or ` ▼` (a bit lower) is added, e.g. π = `3 16/113 ▼`. Larger numbers use the normal display mode. Because of 12-digit arithmetic, `1 2/3 ÷ 2` shows `5/6 ▲` – same as the real 35s.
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
- **Fraction entry** (HP 35s style): a second decimal point turns the entry into a fraction: `1.2.3` = 1 2/3 (shown `1 2/3_` while typing), `.4.5` = 4/5 (`4/5_`). With the comma mark it is `1,2,3`. Further points and EEX are ignored; Backspace removes denominator digits, then returns to the decimal `1.2_`. Missing or zero denominator → `INVALID DATA`. Works the same whether fraction display is on or off.

## What is saved

Stack (X Y Z T), LASTx, variables A–Z, angle mode, display mode + digits, decimal mark (`radix`), fraction display on/off (`frac`). Desktop/phone: `localStorage` key `rpn35-state-v1`. AHK: `%AppData%\RPN35\rpn35.ini`, which also stores window X/Y/W/H, font, colours, AlwaysOnTop and `CopyDecimal` (`radix` = follow the decimal-mark setting (default); `.` or `,` to force one).
