# Part 2 — Running the Renode simulation on Windows

The README targets Linux. On Windows (PowerShell) use the scripts in
`sim/` instead of `make sim` / `sim/test.sh` — they handle the platform
differences automatically:

- `sim/sim.ps1` — headless test, same pass/fail as `sim/test.sh`
- `sim/interactive.ps1` — Renode GUI session that stays open
- `.resc` `@`-paths are rewritten to absolute (Renode resolves them
  against the current working directory, not the script file)
- `/tmp/opencode/...` is replaced with `%TEMP%\opencode\...` (created
  automatically — Windows has no `/tmp`)
- Renode is shut down via the Monitor `quit` command because it only
  flushes the captured UART file on graceful exit

## 1. Install

Prerequisites: `arm-none-eabi-gcc` (GNU Arm Embedded Toolchain) and Git.

```powershell
winget install Renode.Renode
```

Installs to `C:\Program Files\Renode\bin\Renode.exe`. Open a **new**
terminal afterwards so `renode` is on PATH.

## 2. Build the firmware

If you have `make` (e.g. from Git for Windows or Chocolatey), use the
Makefile. Otherwise, with the ARM toolchain on PATH:

```powershell
New-Item -ItemType Directory -Path build -Force

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c src/startup_stm32l475vg.s -o build/startup_stm32l475vg.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -Os -g3 -Wall -Wextra -ffunction-sections -fdata-sections `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c src/main.c -o build/main.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c lib/freertos/tasks.c -o build/tasks.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c lib/freertos/queue.c -o build/queue.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c lib/freertos/list.c -o build/list.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c lib/freertos/portable/GCC/ARM_CM4F/port.c -o build/port.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -I src -I lib/freertos/include -I lib/freertos/portable/GCC/ARM_CM4F `
    -c lib/freertos/portable/MemMang/heap_4.c -o build/heap_4.o

arm-none-eabi-gcc -mcpu=cortex-m4 -mthumb -mfloat-abi=soft `
    -T ld/STM32L475VGTx_FLASH.ld -nostartfiles --specs=nano.specs `
    "-Wl,--gc-sections" "-Wl,-Map=build/freertos_hello.map" `
    -o build/freertos_hello.elf build/main.o build/startup_stm32l475vg.o `
    build/tasks.o build/queue.o build/list.o build/port.o build/heap_4.o
```

## 3. Run the automated test

```powershell
powershell -ExecutionPolicy Bypass -File sim\sim.ps1
```

Pass `-Renode "C:\Program Files\Renode\bin\Renode.exe"` if `renode` is
not on PATH (old terminal).

Expected output: the captured UART stream with the `FreeRTOS V` banner and
`Task1: running #N` / `Task2: running #N` lines, then `TEST RESULT: PASS`.
Exit code 0 = PASS, 1 = FAIL.

## 4. Watch it interactively (GUI stays open)

```powershell
powershell -ExecutionPolicy Bypass -File sim\interactive.ps1
```

Renode opens with a UART analyzer showing the live output. Close the
Renode window when done.
