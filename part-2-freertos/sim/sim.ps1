# sim/sim.ps1 - Boot the firmware in Renode (headless) and assert the UART output.
# Usage:  powershell -ExecutionPolicy Bypass -File sim/sim.ps1 [-Renode <path>] [-Seconds <n>]
# Exit code 0 = PASS, 1 = FAIL.

param(
    [string]$Renode = "renode",
    [int]$Seconds = 5
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$resc  = Join-Path $root "sim\hello.resc"
$elf   = Join-Path $root "build\freertos_hello.elf"
$out   = Join-Path $env:TEMP "opencode\renode_uart_out.txt"
$log   = Join-Path $env:TEMP "opencode\renode_test.log"

if (-not (Test-Path -LiteralPath $elf)) {
    Write-Host "ERROR: firmware not found at $elf - run 'make' (or the manual gcc build) first"
    exit 1
}

if (Get-Command $Renode -ErrorAction SilentlyContinue) {
    $renodeCmd = (Get-Command $Renode).Source
} elseif (Test-Path -LiteralPath $Renode) {
    $renodeCmd = $Renode
} else {
    Write-Host "ERROR: Renode not found at '$Renode'"
    Write-Host "       set it with:  powershell -File sim/sim.ps1 -Renode C:\path\to\Renode.exe"
    exit 1
}

New-Item -ItemType Directory -Path (Split-Path -Parent $out) -Force | Out-Null
Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue

# rewrite relative paths in the .resc to absolute (Renode resolves @paths against CWD)
$repl = (Join-Path $root "sim\b_l475e_iot01a.repl") -replace "\\", "/"
$elfAbs = $elf -replace "\\", "/"
$rescContent = Get-Content -LiteralPath $resc -Raw
$rescContent = $rescContent -replace "include @b_l475e_iot01a.repl", "include @$repl"
$rescContent = $rescContent -replace "sysbus LoadELF @[^\r\n]*", "sysbus LoadELF @$elfAbs"
$rescContent = $rescContent -replace "/tmp/opencode/renode_uart_out.txt", ($out -replace "\\", "/")
$rescTmp = Join-Path $env:TEMP "opencode\hello_win.resc"
Set-Content -LiteralPath $rescTmp -Value $rescContent -Encoding UTF8

$proc = Start-Process -FilePath $renodeCmd -ArgumentList "--disable-xwt","-p","-P","12345","`"$rescTmp`"" -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru

try {
    $started = $false
    for ($i = 0; $i -lt 50; $i++) {
        if (Test-Path -LiteralPath $log) {
            $content = Get-Content -LiteralPath $log -Raw -ErrorAction SilentlyContinue
            if ($content -match "Machine started") { $started = $true; break }
        }
        Start-Sleep -Milliseconds 200
    }

    Start-Sleep -Seconds $Seconds
    if (-not $proc.HasExited) {
        # graceful shutdown via the Monitor port - Renode flushes UART backends only on exit
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $client.Connect("127.0.0.1", 12345)
            $stream = $client.GetStream()
            Start-Sleep -Milliseconds 500
            while ($stream.DataAvailable) {
                $buf = New-Object byte[] 8192
                $null = $stream.Read($buf, 0, $buf.Length)
            }
            $writer = New-Object System.IO.StreamWriter($stream)
            $writer.AutoFlush = $true
            $writer.Write("quit`n")
            $client.Close()
        } catch {
            Write-Host "WARN: could not reach Monitor port, forcing shutdown"
        }
        $proc.WaitForExit(10000)
    }
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
    $proc.WaitForExit()
} finally {
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
}

Write-Host "--- UART output captured ---"
if (Test-Path -LiteralPath $out) { Get-Content -LiteralPath $out } else { Write-Host "(no output file)" }
Write-Host "----------------------------"

$pass = $true
if (-not (Test-Path -LiteralPath $out)) { $pass = $false; Write-Host "FAIL: no UART output captured" }

$contentOut = if (Test-Path -LiteralPath $out) { Get-Content -LiteralPath $out -Raw } else { "" }
if ($contentOut -match "FreeRTOS V") {
    Write-Host "PASS: FreeRTOS banner received"
} else {
    Write-Host "FAIL: no FreeRTOS banner"
    $pass = $false
}

if ($contentOut -match "Task1" -and $contentOut -match "Task2") {
    Write-Host "PASS: both tasks running"
} else {
    Write-Host "FAIL: Task1/Task2 output not received"
    $pass = $false
}

if ($pass) { Write-Host "TEST RESULT: PASS"; exit 0 }
Write-Host "TEST RESULT: FAIL"
exit 1
