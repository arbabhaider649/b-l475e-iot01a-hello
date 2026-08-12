# sim/interactive.ps1 - Launch Renode with the GUI so it stays open for inspection.
# Usage:  powershell -ExecutionPolicy Bypass -File sim/interactive.ps1 [-Renode <path>]

param(
    [string]$Renode = "renode"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$resc  = Join-Path $root "sim\hello.resc"
$elf   = Join-Path $root "build\hello.elf"

if (-not (Test-Path -LiteralPath $elf)) {
    Write-Host "ERROR: firmware not found at $elf - build it first"
    exit 1
}

if (Get-Command $Renode -ErrorAction SilentlyContinue) {
    $renodeCmd = (Get-Command $Renode).Source
} elseif (Test-Path -LiteralPath $Renode) {
    $renodeCmd = $Renode
} else {
    Write-Host "ERROR: Renode not found at '$Renode'"
    exit 1
}

# rewrite relative @paths (resolved against CWD) and the /tmp output path
$repl = (Join-Path $root "sim\b_l475e_iot01a.repl") -replace "\\", "/"
$elfAbs = $elf -replace "\\", "/"
$out = Join-Path $env:TEMP "opencode\renode_uart_out.txt"
$rescContent = Get-Content -LiteralPath $resc -Raw
$rescContent = $rescContent -replace "include @b_l475e_iot01a.repl", "include @$repl"
$rescContent = $rescContent -replace "sysbus LoadELF @\.\./build/hello\.elf", "sysbus LoadELF @$elfAbs"
$rescContent = $rescContent -replace "/tmp/opencode/renode_uart_out.txt", ($out -replace "\\", "/")
# show the UART in the GUI
$rescContent = $rescContent -replace "start", "showAnalyzer usart2`r`nstart"
$rescTmp = Join-Path $env:TEMP "opencode\hello_interactive.resc"
Set-Content -LiteralPath $rescTmp -Value $rescContent -Encoding UTF8

Write-Host "Launching Renode (GUI) - close the Renode window when done."
Write-Host "UART output also lands in: $out"
Start-Process -FilePath $renodeCmd -ArgumentList "-p","`"$rescTmp`""
