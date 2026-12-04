# Creates "RPN 35" shortcuts (Start menu + Desktop) that open rpn35.html
# in a chromeless Microsoft Edge app window.
# Usage: right-click this file > "Run with PowerShell"
# (keep rpn35.html in the same folder as this script).

$html = Join-Path $PSScriptRoot "rpn35.html"
if (-not (Test-Path $html)) { Write-Error "rpn35.html not found next to this script."; exit 1 }

$edge = @(
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $edge) { Write-Error "Microsoft Edge not found."; exit 1 }

$url  = ([System.Uri]$html).AbsoluteUri
$edgeArgs = "--app=`"$url`" --window-size=560,230"

$shell = New-Object -ComObject WScript.Shell
$targets = @(
  (Join-Path ([Environment]::GetFolderPath("Programs")) "RPN 35.lnk"),
  (Join-Path ([Environment]::GetFolderPath("Desktop"))  "RPN 35.lnk")
)
foreach ($lnk in $targets) {
  $s = $shell.CreateShortcut($lnk)
  $s.TargetPath = $edge
  $s.Arguments = $edgeArgs
  $s.WorkingDirectory = $PSScriptRoot
  $s.IconLocation = "$env:SystemRoot\System32\calc.exe,0"
  $s.Description = "RPN calculator"
  $s.Save()
  Write-Host "Created $lnk"
}
Write-Host "Done. Launch 'RPN 35' from the Start menu or Desktop (you can pin it to the taskbar)."
