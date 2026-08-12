# B-L475E-IOT01A — Bare-Metal "Hello, World!" From Scratch

Complete, step-by-step guide to build and run a bare-metal firmware for the
**B-L475E-IOT01A** discovery board (STM32L475VGT6, Cortex-M4F) using nothing
but a plain text editor, `arm-none-eabi-gcc` and `make` — **no IDE, no HAL,
no CMSIS**.

The firmware prints "Hello, World!" over USART2 (the on-board ST-Link virtual
COM port) and is verified two ways:

1. On real hardware (flash + serial terminal)
2. In Renode, a headless simulator (repeatable automated test)

---

## Table of contents

1. [Project structure](#1-project-structure)
2. [Part A — From scratch: do everything yourself](#part-a--from-scratch-do-everything-yourself)
   - [A.1 Install the toolchain](#a1-install-the-toolchain)
   - [A.2 Create the project](#a2-create-the-project)
   - [A.3 Write the code](#a3-write-the-code)
   - [A.4 Build](#a4-build)
   - [A.5 Flash the real board](#a5-flash-the-real-board)
   - [A.6 See the output on hardware](#a6-see-the-output-on-hardware)
   - [A.7 Test with Renode](#a7-test-with-renode)
3. [Part B — What every line of code does](#part-b--what-every-line-of-code-does)
   - [B.1 Linker script](#b1-linker-script)
   - [B.2 Startup code](#b2-startup-code)
   - [B.3 main.c](#b3-mainc)
   - [B.4 Makefile](#b4-makefile)
   - [B.5 Renode platform and test](#b5-renode-platform-and-test)
4. [Test results](#4-test-results)
5. [Troubleshooting](#5-troubleshooting)

---

## 1. Project structure

```
b-l475e-iot01a-hello/
├── Makefile                        # build automation (gcc/make, no IDE)
├── ld/
│   └── STM32L475VGTx_FLASH.ld      # linker script: where code/data goes
├── src/
│   ├── startup_stm32l475vg.s       # reset vector table + Reset_Handler
│   └── main.c                      # clock, UART, "Hello, World!" logic
└── sim/
    ├── b_l475e_iot01a.repl         # Renode virtual board (STM32L475)
    ├── hello.resc                  # Renode boot script (load elf, start)
    ├── test.sh                     # headless test: run + assert output (Linux/macOS/Git Bash)
    ├── sim.ps1                     # headless test for Windows PowerShell
    └── interactive.ps1             # Renode GUI session for Windows (stays open)
```

Key facts about the MCU used everywhere below:

| Resource | Address | Size |
|---|---|---|
| Flash | `0x0800_0000` | 1 MBytes |
| SRAM1 | `0x2000_0000` | 96 KBytes |
| SRAM2 | `0x1000_0000` | 32 KBytes (unused here) |
| USART2 (ST-Link VCP) | `0x4000_4400` | TX=PA2, RX=PA3, AF7 |
| GPIOA | `0x4800_0000` | AHB2 |
| RCC | `0x4002_1000` | clock control |

---

## Part A — From scratch: do everything yourself

### A.1 Install the toolchain

**Linux (Debian/Ubuntu):**

```bash
sudo apt update
sudo apt install gcc-arm-none-eabi make
```

**Windows / macOS / any Linux** (official ARM tarball, no admin needed):

```bash
# pick the newest "Arm GNU Toolchain" release from developer.arm.com
wget https://developer.arm.com/-/media/Files/downloads/gnu/14.2.rel1/binrel/\
arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz
tar xJf arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz
export PATH=$PWD/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi/bin:$PATH
```

Verify:

```bash
arm-none-eabi-gcc --version    # e.g. 14.2.1
```

**Renode** (only needed for the simulator test — no root required):

```bash
wget https://github.com/renode/renode/releases/download/v1.16.1/\
renode-1.16.1.linux-portable-dotnet.tar.gz
tar xzf renode-1.16.1.linux-portable-dotnet.tar.gz
export RENODE=$PWD/renode-1.16.1.linux-portable-dotnet/renode   # or wherever you extracted it
```

The `linux-portable-dotnet` package bundles the .NET runtime, so no
dependencies are needed.

### A.2 Create the project

```bash
mkdir -p b-l475e-iot01a-hello/{ld,src,sim}
cd b-l475e-iot01a-hello
```

### A.3 Write the code

Use any plain text editor (`vim`, `nano`, VS Code without the STM32 plugins…).
The files and their complete contents are described and explained in
[Part B](#part-b--what-every-line-of-code-does). Create them in this order:

1. `ld/STM32L475VGTx_FLASH.ld` — memory layout
2. `src/startup_stm32l475vg.s` — vector table + reset handler
3. `src/main.c` — clock, UART driver, `main()`
4. `Makefile` — build automation
5. `sim/*` — Renode platform, boot script, test script

### A.4 Build

```bash
make
```

Expected:

```
arm-none-eabi-gcc ... -c src/main.c -o build/main.o
arm-none-eabi-gcc ... -c src/startup_stm32l475vg.s -o build/startup_stm32l475vg.o
arm-none-eabi-gcc ... -o build/hello.elf build/main.o build/startup_stm32l475vg.o
arm-none-eabi-objcopy -O ihex build/hello.elf build/hello.hex
arm-none-eabi-objcopy -O binary build/hello.elf build/hello.bin
```

Artifacts in `build/`:

| File | Use |
|---|---|
| `hello.elf` | debugger / Renode |
| `hello.hex` | STM32CubeProgrammer / drag-and-drop |
| `hello.bin` | drag-and-drop mass storage, QEMU-style loaders |
| `hello.map` | memory map (read it to learn where symbols landed) |

Check the size (should be ~1.2 KB):

```bash
make size
```

### A.5 Flash the real board

Plug the board's **top** USB connector (CN1, the ST-Link side). Three options:

**Option 1 — STM32CubeProgrammer (recommended):**

```bash
make flash
# runs: STM32_Programmer_CLI -c port=SWD reset=hwrst -w build/hello.hex --go
```

**Option 2 — drag and drop:** copy `build/hello.bin` onto the USB drive named
`DIS_L4IOT` that appears when you plug the board in. It flashes and reboots.

**Option 3 — OpenOCD:**

```bash
openocd -f board/st_nucleo_l4.cfg \
        -c "program build/hello.elf verify reset exit"
```

### A.6 See the output on hardware

USART2 is wired to the ST-Link virtual COM port. Open a terminal on it:

```bash
# Linux
ls /dev/ttyACM*                    # -> /dev/ttyACM0
screen /dev/ttyACM0 115200         # or: minicom -D /dev/ttyACM0 -b 115200
                                   #     picocom -b 115200 /dev/ttyACM0
```

Windows: Putty/TeraTerm on the COM port at **115200, 8N1, no flow control**.
macOS: `screen /dev/tty.usbmodem* 115200`.

Expected:

```
Hello, World!
B-L475E-IOT01A bare metal (arm-none-eabi-gcc, no IDE)
tick #0
tick #1
...
```

Press the user reset button (B1) to restart it.

### A.7 Test with Renode

Simulate the exact same firmware without hardware:

```bash
make sim RENODE=/path/to/renode      # runs sim/test.sh
```

`test.sh` boots `build/hello.elf` in Renode, lets it run a few seconds,
captures the USART2 output to a file, and asserts it contains
`Hello, World!` and `tick #`. It exits 0 on PASS, 1 on FAIL — ready for CI.

**Windows** (PowerShell, no `make` needed): install Renode with
`winget install Renode.Renode`, build the firmware (see A.1/A.2 or the
manual `arm-none-eabi-gcc` commands), then:

```powershell
powershell -ExecutionPolicy Bypass -File sim\sim.ps1 -Renode "C:\Program Files\Renode\bin\Renode.exe"
```

`sim.ps1` works like `test.sh` (headless run, UART capture, PASS/FAIL,
exit code 0/1), but it rewrites the `.resc`'s Unix `@`-relative paths to
absolute and points the UART capture at `%TEMP%\opencode\` (auto-created),
which Windows does not have as `/tmp`. It shuts Renode down through the
Monitor `quit` command — Renode only flushes the captured UART file on
graceful exit. Omit `-Renode` in a new terminal once `renode` is on PATH.

To watch the simulation interactively with the GUI (stays open):

```powershell
powershell -ExecutionPolicy Bypass -File sim\interactive.ps1
```

---

## Part B — What every line of code does

### B.1 Linker script

`ld/STM32L475VGTx_FLASH.ld`

```ld
ENTRY(Reset_Handler)

_estack = ORIGIN(RAM) + LENGTH(RAM);

_Min_Heap_Size  = 0x200;
_Min_Stack_Size = 0x400;

MEMORY
{
  FLASH (rx)   : ORIGIN = 0x08000000, LENGTH = 1024K
  RAM   (xrw)  : ORIGIN = 0x20000000, LENGTH = 96K
}
```

| Line | Meaning |
|---|---|
| `ENTRY(Reset_Handler)` | Tells the linker/debugger the entry point symbol |
| `_estack = ...` | Stack pointer reset value = **top** of RAM (stack grows down) |
| `_Min_Heap_Size` / `_Min_Stack_Size` | Reservations for malloc / stack (used for symbols below) |
| `MEMORY` | The physical address ranges available; `rx` = read/execute (flash), `xrw` = read/write/execute (RAM) |

```ld
SECTIONS
{
  .isr_vector :
  {
    . = ALIGN(4);
    KEEP(*(.isr_vector))
    . = ALIGN(4);
  } >FLASH
```

`.isr_vector` — the Cortex-M vector table must live at the **very first**
address of flash (`0x0800_0000`) because that is where the CPU looks after
reset. `KEEP()` stops `--gc-sections` from discarding it (nothing references
it by name).

```ld
  .text :
  {
    *(.text)
    *(.text*)
    *(.glue_7)
    *(.glue_7t)
    *(.eh_frame)
    . = ALIGN(4);
    _etext = .;
  } >FLASH
```

`.text` — the compiled program code, placed in flash. `.text*` also picks up
the per-function sections (`-ffunction-sections` splits the code into many
sections so the linker can drop unused functions).

```ld
  .rodata :
  {
    *(.rodata)
    *(.rodata*)
    . = ALIGN(4);
  } >FLASH
```

`.rodata` — string literals like `"Hello, World!"` and other constants.
They live in flash, which is why `size` reports 0 bytes of `.data`/`.bss`
for this program.

```ld
  .ARM.extab :
  {
    *(.ARM.extab* .gnu.linkonce.armextab.*)
  } >FLASH

  .ARM :
  {
    __exidx_start = .;
    *(.ARM.exidx*)
    __exidx_end = .;
  } >FLASH
```

Exception-unwind tables for C++/`__attribute__((naked))` support; harmless
on bare metal but keeps the ELF well-formed.

```ld
  _sidata = LOADADDR(.data);

  .data :
  {
    . = ALIGN(4);
    _sdata = .;
    *(.data)
    *(.data*)
    . = ALIGN(4);
    _edata = .;
  } >RAM AT> FLASH
```

`.data` — **initialised** global/static variables. `AT> FLASH` means: the
values live in flash (the LMA, *load memory address*) but the variables must
be read/write, so the *runtime* location (VMA) is RAM.
`_sidata = LOADADDR(.data)` computes where the initial values sit in flash,
`_sdata/_edata` are the RAM start/end. **The startup code copies
`_sidata → _sdata .. _edata` before `main()`.**

```ld
  .bss :
  {
    . = ALIGN(4);
    _sbss = .;
    *(.bss)
    *(.bss*)
    *(COMMON)
    . = ALIGN(4);
    _ebss = .;
  } >RAM
```

`.bss` — **zero-initialised** variables. No flash image bytes are used; the
startup code zeroes `_sbss .. _ebss` at boot.

```ld
  . = ALIGN(8);
  PROVIDE (end = .);
  _sheap = .;

  _eheap = _estack - _Min_Stack_Size;
  _sstack = _eheap;
```

`end`/`_sheap` are the classic `sbrk()` boundary for `malloc`. The stack is
reserved at the top of RAM (`_estack`, set by `_estack = ORIGIN(RAM) +
LENGTH(RAM)`), so heap grows up from `.bss` while the stack grows down from
`_estack`; `_eheap`/`_sstack` mark the meeting point. (The stack area itself
is not reserved by a section — it is whatever is between the heap top and
`_estack`.)

### B.2 Startup code

`src/startup_stm32l475vg.s` — GNU assembler, Thumb-2, Cortex-M4.

```asm
  .syntax unified
  .cpu   cortex-m4
  .fpu   softvfp
  .thumb
```

Assembler directives: unified syntax, M4 core, no FPU instructions, Thumb
instruction set (mandatory on Cortex-M).

```asm
  .section .isr_vector, "a", %progbits
  .align 2
  .globl  g_pfnVectors
  .type   g_pfnVectors, %object
g_pfnVectors:
  .word _estack                 /* 0x00  Initial main stack pointer        */
  .word Reset_Handler           /* 0x04  Reset                             */
  .word NMI_Handler
  .word HardFault_Handler
  .word MemManage_Handler
  .word BusFault_Handler
  .word UsageFault_Handler
  .word 0                       /* reserved x4 */
  .word SVC_Handler
  .word DebugMon_Handler
  .word 0
  .word PendSV_Handler
  .word SysTick_Handler
```

This is the **vector table**. Cortex-M reads these words from address
`0x0800_0000` on reset:
- Word 0 → the initial **main stack pointer** (`_estack`),
- Word 1 → the **reset handler** address (with the Thumb bit set — the
  linker sets the low bit automatically),
- Words 2–15 → exception handlers (NMI, faults, SVC, PendSV, SysTick).

Each `_Handler` symbol below is **weak**, so if you later write a real
`HardFault_Handler()` in C, your strong definition replaces the stub.

Then 82 external (peripheral) IRQ vectors. Positions are **hardware
defined** — they must match the STM32L475 interrupt table exactly
(e.g. `USART2_IRQHandler` is entry 38 because the NVIC knows USART2 as IRQ
38). Order was verified against ST's `startup_stm32l475xx.s`.

```asm
  .word WWDG_IRQHandler
  .word PVD_PVM_IRQHandler
  ...
  .word USART2_IRQHandler        /* 0xD8  38 */
  ...
  .word FPU_IRQHandler           /* 0x184 81 */
```

`Default_Handler` — every unimplemented handler jumps here; an infinite loop
makes a stray interrupt visible (program "stops" instead of silently running
garbage):

```asm
Default_Handler:
  b Default_Handler
```

`Reset_Handler` — the real boot sequence:

```asm
Reset_Handler:
  ldr sp, =_estack          /* 1. stack pointer (vector[0] does it too) */
  bl  SystemInit            /* 2. clock setup (defined in main.c)       */

  ldr r0, =_sidata          /* 3. copy .data: flash -> RAM               */
  ldr r1, =_sdata
  ldr r2, =_edata
copy_data:
  cmp r1, r2
  bcs copy_data_done
  ldr r3, [r0], #4
  str r3, [r1], #4
  b   copy_data
copy_data_done:

  ldr r0, =_sbss            /* 4. zero .bss                              */
  ldr r1, =_ebss
  movs r2, #0
zero_bss:
  cmp r0, r1
  bcs zero_bss_done
  str r2, [r0], #4
  b   zero_bss
zero_bss_done:

  bl  main                  /* 5. call C main()                          */

loop_forever:
  b   loop_forever          /* main() must never return                  */
```

Each step maps to the symbols defined in the linker script (B.1):
`.data` values are in flash at `_sidata`, copied word-by-word into RAM at
`_sdata`; `.bss` is filled with zeroes; then the C world starts.

Finally a macro defines one weak stub for every IRQ handler:

```asm
  .macro weak_handler name
  .thumb_func
  .weak \name
  .type \name, %function
\name:
  b Default_Handler
  .size \name, .- \name
  .endm

  weak_handler USART2_IRQHandler
  ...
```

`weak_handler` expands each name into a tiny function that branches to
`Default_Handler`, declared **weak** so real implementations can override.

### B.3 main.c

Register addresses are written directly, no headers from ST needed.

**Register map (lines 21–57).** Every peripheral register is declared as a
`volatile` pointer so the compiler can never optimise away reads/writes:

```c
#define RCC_BASE          (PERIPH_BASE + 0x00021000UL)
#define RCC_CR            (*(volatile uint32_t *)(RCC_BASE + 0x0000UL))
#define RCC_AHB2ENR       (*(volatile uint32_t *)(RCC_BASE + 0x004CUL))
#define RCC_APB1ENR1      (*(volatile uint32_t *)(RCC_BASE + 0x0058UL))
```

All offsets were verified against ST's `stm32l475xx.h`. Note the L4-specific
offsets: `RCC_AHB2ENR` is at `+0x4C` and `RCC_APB1ENR1` at `+0x58` (older
STM32F4-style offsets would be wrong here).

**`SystemInit()` (lines 68–77)** — called by the startup code before `main`:

```c
void SystemInit(void)
{
    RCC_CR |= RCC_CR_HSION;                      /* turn HSI16 on      */
    while (!(RCC_CR & RCC_CR_HSIRDY)) { }        /* wait until stable  */

    RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI;

    while ((RCC_CFGR & RCC_CFGR_SWS_Msk) != (RCC_CFGR_SW_HSI << 2)) { }
}
```

1. After reset the chip runs from the internal MSI oscillator at 4 MHz.
2. `RCC_CR |= HSION` switches on the HSI16 oscillator (16 MHz); the flag
   `HSIRDY` confirms it is stable.
3. `RCC_CFGR` `SW` bits select the system clock source: `01` = HSI16.
   Only the `SW` bits are modified — `SWS` (bits 3:2) is a **read-only**
   status that hardware updates when the switch completes. (Earlier versions
   of this file cleared `SWS` too; on silicon that write is ignored, but on
   a plain-memory simulator it breaks the wait — another reason to never
   write read-only bits.)
4. The second `while` waits until `SWS` reports HSI16.

**`usart2_init()` (lines 82–97)** — one-time UART setup:

```c
RCC_AHB2ENR  |= RCC_AHB2ENR_GPIOAEN;      /* gate GPIOA clock on */
RCC_APB1ENR1 |= RCC_APB1ENR1_USART2EN;    /* gate USART2 clock on */
```

Every peripheral is power-gated; its clock must be enabled first
(`|=` keeps any other already-enabled peripherals on).

```c
GPIOA_MODER   = (GPIOA_MODER  & ~((3UL <<  4) | (3UL <<  6))) | ((2UL <<  4) | (2UL <<  6));
GPIOA_OSPEEDR = (GPIOA_OSPEEDR & ~((3UL <<  4) | (3UL <<  6))) | ((3UL <<  4) | (3UL <<  6));
GPIOA_PUPDR   = (GPIOA_PUPDR  & ~((3UL <<  4) | (3UL <<  6))) | (2UL << 6);
GPIOA_AFRL    = (GPIOA_AFRL   & ~((0xFUL << 8) | (0xFUL << 12))) | ((7UL << 8) | (7UL << 12));
```

PA2 and PA3 are configured as **alternate-function** pins (MODER = `10`) so
the USART peripheral (not GPIO) drives them. Every 2-bit field covers one
pin: `3UL << 4` = bits 5:4 = pin 2, `3UL << 6` = bits 7:6 = pin 3. The
read-modify-write pattern (mask off, then OR in) preserves all other pins.
`AFRL` selects alternate function **7** = `USART2_TX/RX` on PA2/PA3.
RX (PA3) gets a pull-up; TX needs none.

```c
USART2_BRR = UART_BRR(SYSCLK_HZ, BAUD_RATE);   /* = 139 */
USART2_CR1 = USART_CR1_UE | USART_CR1_RE | USART_CR1_TE;
```

`BRR` = `(16e6 + 115200/2) / 115200` = **139**. The baud formula for
oversampling ×16 is `baud = PCLK / (16 · USARTDIV)` where `USARTDIV =
BRR>>4 + (BRR&0xF)/16`; the rounding trick `(PCLK + baud/2)/baud` gives
115108 baud (0.08 % error — within tolerance). Finally `UE` (UART enable),
`RE` (receiver) and `TE` (transmitter) switch the port on.

**Output helpers (lines 102–131):**

```c
void uart_putc(char c)
{
    while (!(USART2_ISR & USART_ISR_TXE)) { }   /* wait TX register empty */
    USART2_TDR = (uint32_t)c;
}
```

Polling transmit: `TXE` (transmit data register empty, ISR bit 7) must be
set before loading a new byte into `TDR`. `uart_puts` sends a NUL-terminated
string character by character. `uart_put_u32` converts an integer to ASCII
(the digits are generated reversed, then emitted back-to-front).

**`main()` (lines 142–158):**

```c
int main(void)
{
    uint32_t count = 0;

    usart2_init();

    uart_puts("\r\n");
    uart_puts("Hello, World!\r\n");
    uart_puts("B-L475E-IOT01A bare metal (arm-none-eabi-gcc, no IDE)\r\n");

    for (;;) {
        uart_puts("tick #");
        uart_put_u32(count++);
        uart_puts("\r\n");
        busy_delay();
    }
}
```

`\r\n` because serial terminals need carriage-return + line-feed. The loop
prints an incrementing counter every `busy_delay()` (~1 s), proving the
firmware keeps running. `busy_delay` uses a `volatile` counter so the
optimiser cannot delete the loop.

### B.4 Makefile

```make
TOOLCHAIN  := arm-none-eabi
CC         := $(TOOLCHAIN)-gcc
OBJCOPY    := $(TOOLCHAIN)-objcopy
SIZE       := $(TOOLCHAIN)-size
```

One variable keeps every tool prefixed consistently
(`arm-none-eabi-gcc`, `arm-none-eabi-objcopy`, …).

```make
CFLAGS  := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -Os -g3 -Wall -Wextra -ffunction-sections -fdata-sections
```

| Flag | Why |
|---|---|
| `-mcpu=cortex-m4 -mthumb` | Generate Thumb-2 code for the M4 core |
| `-mfloat-abi=soft` | No FPU instructions (keeps everything portable) |
| `-Os` | Optimise for size |
| `-g3` | Debug info |
| `-Wall -Wextra` | Warnings on |
| `-ffunction-sections -fdata-sections` | One section per function/variable → dead code can be removed |

```make
LDFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -T $(LINKER) -nostartfiles --specs=nano.specs \
           -Wl,--gc-sections -Wl,-Map=$(BUILD_DIR)/$(TARGET).map
```

| Flag | Why |
|---|---|
| `-T ld/STM32L475VGTx_FLASH.ld` | Use our linker script |
| `-nostartfiles` | Do **not** link the C runtime startup (`crt0`); our own `Reset_Handler` replaces it |
| `--specs=nano.specs` | Use newlib-nano (small libc; allows `printf` later) |
| `--gc-sections` | Drop unused sections (works with `-ffunction-sections`) |
| `-Wl,-Map=...` | Produce the memory map file |

The pattern rules compile `src/*.c` and `src/*.s` into `build/*.o`, link
them with the linker script, then `objcopy` produces `.hex` and `.bin`.
`make flash` runs `STM32_Programmer_CLI` over SWD; `make sim` runs the
Renode test; `make clean` removes `build/`.

### B.5 Renode platform and test

`sim/b_l475e_iot01a.repl` — the virtual board. Renode has no official
STM32L4 model, so we describe one:

```
nvic: IRQControllers.NVIC @ sysbus 0xE000E000
    priorityMask: 0xF0
    systickFrequency: 16000000
    IRQ -> cpu@0

cpu: CPU.CortexM @ sysbus
    cpuType: "cortex-m4"
    nvic: nvic
```

CPU + NVIC: `cortex-m4` matches our `-mcpu`. The NVIC's IRQ output feeds
the CPU's interrupt input.

```
sram: Memory.MappedMemory @ sysbus 0x20000000
    size: 0x18000

flash: Memory.MappedMemory @ sysbus 0x08000000
    size: 0x100000
```

Plain RAM (96 KB) and flash (1 MB).

```
usart2: UART.STM32F7_USART @ sysbus 0x40004400
    frequency: 16000000
    IRQ -> nvic@38

gpioPortA: GPIOPort.STM32_GPIOPort @ sysbus <0x48000000, +0x400>
    numberOfAFs: 16
```

USART2 uses Renode's STM32 usart-v2 model at the same address as silicon
(IRQ 38, matching the real NVIC mapping). GPIOA sits on AHB2 like the real
part.

```
sysbus:
    init:
        Tag <0x40021000 4> "RCC_CR" 0x502
        Tag <0x40021008 4> "RCC_CFGR" 0x4
```

Renode has **no L4 RCC model**, so `Tag` hard-sets the two registers the
firmware polls: `RCC_CR = 0x502` already contains `HSIRDY` (and `HSION`),
and `RCC_CFGR = 0x4` already reports `SWS = 01` (HSI16 selected). The clock
waits in `SystemInit()` therefore pass instantly — the same trick used by
Renode's official STM32L552 platform.

`sim/hello.resc` — the boot script:

```
include @b_l475e_iot01a.repl
sysbus LoadELF @../build/hello.elf
usart2 CreateFileBackend @/tmp/opencode/renode_uart_out.txt
start
```

Load the ELF (vector table lands at `0x0800_0000`, `.data`/`.bss` handled by
our own startup code), redirect every USART2 byte to a file, start the
emulation.

`sim/test.sh` — the headless test:

```bash
"$RENODE" --disable-xwt -p -P 12345 "$(pwd)/hello.resc" &
# wait for "Machine started", let it run N seconds, kill it
grep -q "Hello, World!" "$OUT" && echo "PASS: 'Hello, World!' received"
grep -q "tick #"       "$OUT" && echo "PASS: tick counter running"
```

Run the firmware, capture the UART file, assert the expected strings.
Exit code 0 = PASS, 1 = FAIL — scriptable in CI.

---

## 4. Test results

| Check | Tool | Result |
|---|---|---|
| Compile/link | `arm-none-eabi-gcc 14.2.1` | PASS — 0 warnings, 0 errors |
| Firmware size | `arm-none-eabi-size` | 1228 bytes (text 0x4CC) |
| Vector table | `arm-none-eabi-objdump` | 98 entries; `[0]=0x20018000`, `[1]=Reset_Handler` |
| Boot sequence | disassembly | SP → SystemInit → .data copy → .bss zero → main |
| UART init | disassembly | AHB2ENR+0x4C, APB1ENR1+0x58, BRR=139 written |
| Functional (hardware) | ST-Link VCP @115200 | `Hello, World!` + `tick #N` |
| Functional (simulated) | Renode 1.16.1 | PASS — `Hello, World!` + counter verified |

Renode boot log confirms correct startup:
`cpu: Guessing VectorTableOffset value to be 0x8000000` and
`Setting initial values: PC = 0x800018D, SP = 0x20018000`.

---

## 5. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `arm-none-eabi-gcc: command not found` | Toolchain not in `PATH` (see A.1) |
| `make sim` prints "Renode not found" | Pass the path: `make sim RENODE=/path/to/renode` |
| Terminal shows garbage | Wrong baud/parity — must be **115200 8N1**, no flow control |
| No output on hardware | Wrong tty (use the VCP, `ttyACM0`, not the mass-storage device); press B1 to reset |
| Output stops after banner | Check `tick #` counter — if absent the firmware hung in a poll; enable `-g3` and single-step with GDB |
| Simulation hangs in `SystemInit` | `RCC_CR`/`RCC_CFGR` tags missing in the `.repl` (see B.5) |
| Want `printf()` support | Keep `--specs=nano.specs`, add a `_write()` retarget that calls `uart_putc` |
