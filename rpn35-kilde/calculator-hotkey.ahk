; ==========================================
; Calculator (½ , ctrl + ½)  -  RPN35 version
;   Tap ½        = types ½ as normal
;   Hold ½       = shows RPN35, release hides it and keeps x as the result
;   Ctrl + ½     = pastes the kept result
; RPN35.ahk must sit in the same folder as this script.
; ==========================================
#Include %A_ScriptDir%\RPN35.ahk

Global CalcClipboard := ""

$½:: {
    ; Wait up to 250 milliseconds for the key to be released
    if KeyWait("½", "T0.25") {
        Send("½")
        return
    }

    ; --- HOLD DETECTED ---
    PrevWindow := WinActive("A")
    RPN35.Show()

    ; Pause here while you hold the key (the calculator keeps working)
    KeyWait("½")

    ; --- KEY RELEASED ---
    Global CalcClipboard := RPN35.ResultText()
    RPN35.Hide()

    ; Return focus to the window you were using
    if (PrevWindow && WinExist("ahk_id " PrevWindow))
        WinActivate(PrevWindow)
}

; Ctrl + ½ hotkey to paste the saved calculator result
$^½:: {
    if (CalcClipboard = "") {
        return
    }

    OldClip := A_Clipboard
    A_Clipboard := CalcClipboard
    Send("^v")
    Sleep(150)
    A_Clipboard := OldClip
}
