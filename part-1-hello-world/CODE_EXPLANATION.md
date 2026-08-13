# B-L475E-IOT01A — Code Explanation

A line-by-line walkthrough of every file in the bare-metal "Hello, World!"
project:

| File | What it is |
|---|---|
| `ld/STM32L475VGTx_FLASH.ld` | linker script — memory layout |
| `src/startup_stm32l475vg.s` | vector table + reset handler (assembly) |
| `src/main.c` | clock, UART driver, `main()` |
| `Makefile` | build automation |
| `sim/*` | Renode virtual board + headless test |

> The companion document `GUIDE_FROM_SCRATCH.md` contains the step-by-step
> instructions (toolchain, build, flash, test). This document explains the
> code itself.

---

## 1. The big picture: what happens from power-on

```
        power on / reset
              │
              ▼
  CPU reads vector table from 0x0800_0000  ──►  word 0: _estack  (main stack pointer)
              │                                 word 1: Reset_Handler
              ▼
  Reset_Handler:
      set SP, call SystemInit()   (clock on HSI16, 16 MHz)
      copy .data  flash → RAM
      zero .bss
      call main()
              │
              ▼
  main():
      usart2_init()               (USART2 @115200 8N1 on PA2/PA3)
      print "Hello, World!"
      loop: print "tick #N" every second
```

The compiler turns C into code, but *nothing runs until the startup code
puts the machine in the state C expects*: stack pointer set, initialized
variables copied in, and zeroed variables cleared. That is why the linker
script and the startup file exist.

---

## 2. The linker script — `ld/STM32L475VGTx_FLASH.ld`

### 2.1 Entry point and stack

```ld
ENTRY(Reset_Handler)
```

Tells the linker which symbol is the entry point (used by the ELF header,
debuggers, and as a sanity check that something is bootable).

```ld
_estack = ORIGIN(RAM) + LENGTH(RAM);
```

The stack pointer at reset = the **top of RAM** = `0x2000_0000 + 0x18000` =
`0x2001_8000`. Cortex-M stacks grow *downward*, so the stack occupies the
top of SRAM1 and grows toward `.data`/`.bss` below it. Word 0 of the vector
table (`_estack`) is what the CPU loads into SP on reset — this one symbol
is why the linker script and the vector table must agree.

```ld
_Min_Heap_Size  = 0x200;
_Min_Stack_Size = 0x400;
```

Reservations used later to define the heap/stack boundary symbols. 512
bytes heap + 1 KB stack is plenty for this firmware.

### 2.2 MEMORY

```ld
MEMORY
{
  FLASH (rx)   : ORIGIN = 0x08000000, LENGTH = 1024K
  RAM   (xrw)  : ORIGIN = 0x20000000, LENGTH = 96K
}
```

Declares the two physical address spaces:

- **FLASH** — read + execute, 1 MBytes at `0x0800_0000` (where the CPU
  boots from).
- **RAM** — read/write/execute, 96 KBytes at `0x2000_0000` (SRAM1).

`rx`/`xrw` are just hints; the linker script is what actually places
sections.

### 2.3 SECTIONS — where each kind of data goes

#### `.isr_vector` — must be first

```ld
  .isr_vector :
  {
    . = ALIGN(4);
    KEEP(*(.isr_vector))
    . = ALIGN(4);
  } >FLASH
```

- The vector table output section goes **first in the link order** so it
  lands at exactly `0x0800_0000` — the only address the CPU will look at
  after reset.
- `*(.isr_vector)` includes the vector table section emitted by
  `startup_stm32l475vg.s`.
- `KEEP()` protects it from `-Wl,--gc-sections` (the linker would otherwise
  discard it as "unreferenced" — nothing calls a vector table).
- `ALIGN(4)` keeps 4-byte alignment (vector entries are 32-bit words).

#### `.text` — the program code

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

- `.text` and `.text*` collect all compiled code. With
  `-ffunction-sections`, every function is in its own section (e.g.
  `.text.main`, `.text.usart2_init`), and `*(.text*)` gathers them all so
  `--gc-sections` can drop unused ones.
- `.glue_7`/`.glue_7t` are ARM/Thumb interworking stubs (empty for a
  pure-Thumb build, harmless to keep).
- `_etext = .` records the end of code in flash (handy for checksums).

#### `.rodata` — constants and strings

```ld
  .rodata :
  {
    *(.rodata)
    *(.rodata*)
    . = ALIGN(4);
  } >FLASH
```

`"Hello, World!"` and every other string literal lives here, in **flash**
(flash can be read directly, so constants never need to occupy RAM).
This is why the size report shows 0 bytes of `.data`: nothing is
initialized into RAM.

#### `.ARM.extab` / `.ARM` — exception unwind tables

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

Metadata for C++ exceptions / `__attribute__((noreturn))` unwinding.
Harmless on this firmware, but a well-formed ELF includes them.

#### `.data` — initialized variables (the interesting one)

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

This is a **two-address** section:

- **VMA** (`>RAM`): the variables' runtime address in RAM — where the CPU
  reads/writes them.
- **LMA** (`AT> FLASH`): their initial values are stored in flash,
  because RAM is volatile — values must survive reset.

`_sidata = LOADADDR(.data)` computes the LMA (source address in flash).
`_sdata` and `_edata` mark the RAM destination range. The startup code
performs exactly this copy:

```asm
ldr r0, =_sidata        ; source: flash
ldr r1, =_sdata         ; dest:   RAM
ldr r2, =_edata         ; end
copy_data: ...
```

#### `.bss` — zero-initialized variables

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

Uninitialized globals (e.g. a future `static char buffer[64]`). They occupy
**no flash space**; the startup code writes zeros from `_sbss` to `_ebss`.
`*(COMMON)` catches Fortran-style common blocks / uninitialized globals
that GCC may emit into `COMMON`.

#### Heap and stack symbols

```ld
  . = ALIGN(8);
  PROVIDE (end = .);
  _sheap = .;

  _eheap = _estack - _Min_Stack_Size;
  _sstack = _eheap;
```

- `end`/`_sheap`: the classic `sbrk()` boundary for `malloc()`.
- The stack is not a linker section — it is simply the RAM above `_eheap`,
  up to `_estack`. `_eheap = _estack - _Min_Stack_Size` guarantees at
  least 1 KB of stack headroom.
- Memory layout, bottom to top:
  `.isr_vector → .text → .rodata → .data → .bss → [heap ↑] ... [stack ↓] → _estack`.

---

## 3. The startup code — `src/startup_stm32l475vg.s`

### 3.1 Directives

```asm
  .syntax unified
  .cpu   cortex-m4
  .fpu   softvfp
  .thumb
```

- `.syntax unified` — modern unified ARM/Thumb assembly syntax.
- `.cpu cortex-m4` — the assembler can use M4 instructions.
- `.fpu softvfp` — generate no floating-point instructions (keeps the
  binary independent of FPU support).
- `.thumb` — Thumb-2 instruction set, mandatory on Cortex-M.

### 3.2 The vector table

```asm
  .section .isr_vector, "a", %progbits
  .align 2
  .globl  g_pfnVectors
g_pfnVectors:
  .word _estack                 /*  0: initial main stack pointer */
  .word Reset_Handler           /*  1: reset                       */
  .word NMI_Handler             /*  2: non-maskable interrupt      */
  .word HardFault_Handler       /*  3: hard fault                  */
  .word MemManage_Handler       /*  4: memory management fault     */
  .word BusFault_Handler        /*  5: bus fault                   */
  .word UsageFault_Handler      /*  6: usage fault                 */
  .word 0                       /*  7: reserved                    */
  .word 0                       /*  8: reserved                    */
  .word 0                       /*  9: reserved                    */
  .word 0                       /* 10: reserved                    */
  .word SVC_Handler             /* 11: supervisor call             */
  .word DebugMon_Handler        /* 12: debug monitor               */
  .word 0                       /* 13: reserved                    */
  .word PendSV_Handler          /* 14: pendable system service     */
  .word SysTick_Handler         /* 15: system tick                 */
```

- `.section .isr_vector, "a", %progbits` — this code belongs to the
  `.isr_vector` output section that the linker script places at
  `0x0800_0000`.
- `.align 2` — 4-byte alignment.
- Each `.word` is a 32-bit **function address**. The CPU does not
  *call* these as code; it reads them as a data table at reset and on
  every interrupt.
- The first 16 entries are fixed by the Cortex-M architecture.
- Reserved slots must be present (zero) or every following entry shifts
  and the chip silently misbehaves.
- The assembler/linker automatically sets the **Thumb bit** (LSB=1) of each
  address, which the CPU requires.

Then come the 82 peripheral IRQ vectors:

```asm
  .word WWDG_IRQHandler        /* IRQ 0  */
  .word PVD_PVM_IRQHandler     /* IRQ 1  */
  ...
  .word USART2_IRQHandler      /* IRQ 38 — USART2 */
  ...
  .word RNG_IRQHandler         /* IRQ 80 */
  .word FPU_IRQHandler         /* IRQ 81 */
```

Their **positions are fixed by silicon** — the STM32L475's NVIC numbers
USART2 as IRQ 38, so `USART2_IRQHandler` must be at word index
16 + 38 = 54. The whole list was verified against ST's official
`startup_stm32l475xx.s`. Total: 16 + 82 = 98 words = 392 bytes =
`0x188` bytes, which is what the linker script places at the start of
flash.

### 3.3 Default_Handler — the trap

```asm
Default_Handler:
  b Default_Handler
```

An infinite loop. Every handler we did not implement branches here, so an
unexpected interrupt stops the program instead of corrupting it silently —
very visible in a debugger.

### 3.4 Reset_Handler — the boot sequence

```asm
Reset_Handler:
  ldr sp, =_estack
  bl  SystemInit
```

1. Load SP with `_estack` (vector[0] already did this, but being explicit
   is robust).
2. Call `SystemInit()` (defined in `main.c`) to move the system clock to
   HSI16.

```asm
  ldr r0, =_sidata            ; .data source   (flash)
  ldr r1, =_sdata             ; .data dest     (RAM)
  ldr r2, =_edata             ; .data end      (RAM)
copy_data:
  cmp r1, r2
  bcs copy_data_done          ; done when dest >= end
  ldr r3, [r0], #4            ; load word from flash, r0 += 4
  str r3, [r1], #4            ; store to RAM, r1 += 4
  b   copy_data
copy_data_done:
```

3. Copy initialized variables. `#4` post-increment walks both pointers
   word by word. If `.data` is empty (`_sdata == _edata`), the `cmp/bcs`
   skips the loop entirely.

```asm
  ldr r0, =_sbss
  ldr r1, =_ebss
  movs r2, #0
zero_bss:
  cmp r0, r1
  bcs zero_bss_done
  str r2, [r0], #4            ; write 0, r0 += 4
  b   zero_bss
zero_bss_done:
```

4. Zero all uninitialized globals (C requires them to start at 0).

```asm
  bl  main

loop_forever:
  b   loop_forever
```

5. Jump to `main()`. The C standard says `main` returns to the runtime —
   we have no runtime, so if it ever returns, spin forever.

### 3.5 weak_handler macro — one stub for every IRQ

```asm
  .macro weak_handler name
  .thumb_func
  .weak \name
  .type \name, %function
\name:
  b Default_Handler
  .size \name, .- \name
  .endm

  weak_handler WWDG_IRQHandler
  weak_handler USART2_IRQHandler
  ...
```

- `.macro` defines an assembler macro that emits a tiny handler.
- `.weak` is the key: the symbol starts out as the default loop, but if
  your C code later defines a *strong* `USART2_IRQHandler()`, the linker
  uses yours instead — no startup file editing needed.
- `.thumb_func` marks it as a Thumb function so the vector table entry
  gets the correct LSB.

---

## 4. main.c

### 4.1 Register access — the whole "driver"

```c
#define RCC_BASE          (PERIPH_BASE + 0x00021000UL)
#define RCC_CR            (*(volatile uint32_t *)(RCC_BASE + 0x0000UL))
```

A register is just a memory address. The macro casts the address to a
pointer and immediately dereferences it, producing an *lvalue* that reads
and writes the hardware register. `volatile` is mandatory: without it the
compiler may cache reads/writes in registers and "optimize away" the
polling loops.

Offsets (verified against ST's `stm32l475xx.h`):

| Macro | Address | Register |
|---|---|---|
| `RCC_CR` | `0x4002_1000` | clock control (HSI16 enable/ready) |
| `RCC_CFGR` | `0x4002_1008` | clock source selection |
| `RCC_AHB2ENR` | `0x4002_104C` | AHB2 peripheral clocks (GPIOA) |
| `RCC_APB1ENR1` | `0x4002_1058` | APB1 peripheral clocks (USART2) |
| `GPIOA_MODER` | `0x4800_0000` | pin mode (input/output/alternate) |
| `GPIOA_OSPEEDR` | `0x4800_0008` | pin speed |
| `GPIOA_PUPDR` | `0x4800_000C` | pull-up/pull-down |
| `GPIOA_AFRL` | `0x4800_0020` | alternate function of pins 0–7 |
| `USART2_CR1` | `0x4000_4400` | UART control (enable, TX, RX) |
| `USART2_BRR` | `0x4000_440C` | baud rate divisor |
| `USART2_ISR` | `0x4000_441C` | status flags (TXE) |
| `USART2_TDR` | `0x4000_4428` | transmit data register |

Note the L4-specific RCC offsets: `AHB2ENR = +0x4C`, `APB1ENR1 = +0x58`.
Copying STM32F4-style offsets (`0x34`/`0x3C`) would silently do nothing
on this chip.

### 4.2 SystemInit() — clock setup

```c
void SystemInit(void)
{
    RCC_CR |= RCC_CR_HSION;                      /* turn HSI16 on      */
    while (!(RCC_CR & RCC_CR_HSIRDY)) { }        /* wait until stable  */

    RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI;

    while ((RCC_CFGR & RCC_CFGR_SWS_Msk) != (RCC_CFGR_SW_HSI << 2)) { }
}
```

Called by `Reset_Handler` before `main`.

1. **After reset** the chip runs from the internal MSI oscillator at
   4 MHz — slow, and unused by the UART math below.
2. `RCC_CR |= RCC_CR_HSION` — switch on the HSI16 oscillator (16 MHz,
   no external crystal needed). `|=` preserves other bits.
3. `while (!(RCC_CR & RCC_CR_HSIRDY))` — HSI16 takes a few microseconds to
   stabilize; the `HSIRDY` flag in the same register reports when it is
   ready. This *busy-wait* pattern appears everywhere in bare-metal code.
4. `RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI` — the `SW`
   bits (1:0) choose the system clock: `01` = HSI16. The read-modify-write
   clears only the SW field. **Crucially, the `SWS` bits (3:2) are left
   untouched** — they are a read-only *status*; writing them is
   meaningless on silicon and harmful in simulators with plain-memory
   register semantics.
5. The second `while` waits until `SWS` reports that the switch to HSI16
   actually completed.

After this, `SYSCLK = HSI16 = 16 MHz`, and with the default prescalers
APB1 = 16 MHz too — which is the clock USART2 will use.

### 4.3 usart2_init() — UART on PA2/PA3

**Step 1 — enable peripheral clocks:**

```c
RCC_AHB2ENR  |= RCC_AHB2ENR_GPIOAEN;      /* gate GPIOA clock on */
RCC_APB1ENR1 |= RCC_APB1ENR1_USART2EN;    /* gate USART2 clock on */
```

Every peripheral on STM32 is clock-gated (power saving). Accessing a
disabled peripheral reads as garbage or bus-errors. GPIOA lives on AHB2,
USART2 on APB1 — each has its own enable bit in its own register.
`|=` keeps other peripherals that may already be enabled.

**Step 2 — pin configuration (PA2 = TX, PA3 = RX):**

```c
GPIOA_MODER   = (GPIOA_MODER  & ~((3UL <<  4) | (3UL <<  6))) | ((2UL <<  4) | (2UL <<  6));
GPIOA_OSPEEDR = (GPIOA_OSPEEDR & ~((3UL <<  4) | (3UL <<  6))) | ((3UL <<  4) | (3UL <<  6));
GPIOA_PUPDR   = (GPIOA_PUPDR  & ~((3UL <<  4) | (3UL <<  6))) | (2UL << 6);
GPIOA_AFRL    = (GPIOA_AFRL   & ~((0xFUL << 8) | (0xFUL << 12))) | ((7UL << 8) | (7UL << 12));
```

Each GPIO pin has a 2-bit mode field: `00` input, `01` output, `10`
alternate function (peripheral owns the pin), `11` analog. The pattern
`(REG & ~mask) | value` (clear-then-set) changes only the target pins:

- `3UL << 4` = bits 5:4 = **pin 2** (PA2); `3UL << 6` = bits 7:6 =
  **pin 3** (PA3).
- MODER → `10` (alternate function) on both pins.
- OSPEEDR → `11` (very high speed) — safe for UART.
- PUPDR → PA3 = `10` (pull-up, good for a floating RX line); PA2 = `00`
  (no pull — the UART drives it).
- `GPIOA_AFRL` holds 4-bit AF numbers for pins 0–7:
  - `7UL << 8` → AF **7** for PA2 = `USART2_TX`
  - `7UL << 12` → AF **7** for PA3 = `USART2_RX`

**Step 3 — the UART itself:**

```c
USART2_BRR = UART_BRR(SYSCLK_HZ, BAUD_RATE);
USART2_CR1 = USART_CR1_UE | USART_CR1_RE | USART_CR1_TE;
```

Baud rate math. With oversampling ×16 the relationship is:

```
baud = PCLK / (16 · USARTDIV),   where USARTDIV = (BRR >> 4) + (BRR & 0xF)/16
```

For 115200 at 16 MHz: `16e6 / (16 · 115200) = 8.68`. In BRR fixed-point
form (`USARTDIV × 16`) that is `138.89 → 139`:

```c
#define UART_BRR(pclk, baud) (((pclk) + ((baud) / 2U)) / (baud))
```

`(16e6 + 115200/2) / 115200 = 139`. Resulting actual baud
`16e6/139 = 115108` — 0.08 % error, well inside the ±2 % tolerance.

Finally `CR1` enables the UART:
`UE` = UART enable (must be last — writing it first is undefined),
`RE` = receiver enable, `TE` = transmitter enable.

### 4.4 Output functions

```c
void uart_putc(char c)
{
    while (!(USART2_ISR & USART_ISR_TXE)) { }   /* wait TX register empty */
    USART2_TDR = (uint32_t)c;
}
```

- `TXE` (ISR bit 7) = "transmit data register empty". You may only load
  `TDR` when it is set; otherwise the previous byte could be overwritten.
- The busy-wait makes this **blocking**: the CPU waits until the byte can
  be accepted. Perfect for hello-world, wasteful for high throughput.

```c
void uart_puts(const char *s)
{
    while (*s) {
        uart_putc(*s++);
    }
}
```

Send a NUL-terminated string, one byte at a time.

```c
void uart_put_u32(uint32_t v)
{
    char buf[11];
    int  i = 0;

    if (v == 0) {
        uart_putc('0');
        return;
    }
    while (v > 0) {
        buf[i++] = (char)('0' + (v % 10));   /* digits, least significant first */
        v /= 10;
    }
    while (i > 0) {
        uart_putc(buf[--i]);                 /* print them back-to-front        */
    }
}
```

Convert an unsigned int to decimal ASCII without any libc. Digits are
produced least-significant-first (e.g. `1234` → `4,3,2,1`), stored in a
local buffer, then emitted in reverse.

```c
static void busy_delay(void)
{
    volatile uint32_t i;
    for (i = 0; i < 4000000UL; i++) { }
}
```

Approximately a 1-second delay. `volatile` stops the optimiser from
deleting the empty loop.

### 4.5 main()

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

- `\r\n` — serial terminals need carriage-return **and** line-feed; `\n`
  alone often renders as a vertical-only scroll.
- The endless loop prints an incrementing counter every delay period,
  proving the firmware is alive and the UART works.
- `main` never returns (and must not — there is no runtime to return to).

---

## 5. The Makefile

```make
TOOLCHAIN  := arm-none-eabi
CC         := $(TOOLCHAIN)-gcc
OBJCOPY    := $(TOOLCHAIN)-objcopy
SIZE       := $(TOOLCHAIN)-size
```

One `TOOLCHAIN` variable guarantees every tool is the ARM cross-toolchain
(never the host `gcc`).

```make
CFLAGS  := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -Os -g3 -Wall -Wextra -ffunction-sections -fdata-sections
```

| Flag | Meaning |
|---|---|
| `-mcpu=cortex-m4` | generate code for the M4 core |
| `-mthumb` | Thumb-2 instruction set |
| `-mfloat-abi=soft` | no FPU instructions (portable binaries) |
| `-Os` | optimize for size |
| `-g3` | full debug info |
| `-Wall -Wextra` | enable all warnings |
| `-ffunction-sections -fdata-sections` | one section per function/variable so `--gc-sections` can drop the unused ones |

```make
LDFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -T $(LINKER) -nostartfiles --specs=nano.specs \
           -Wl,--gc-sections -Wl,-Map=$(BUILD_DIR)/$(TARGET).map
```

| Flag | Meaning |
|---|---|
| `-T ld/STM32L475VGTx_FLASH.ld` | use our linker script |
| `-nostartfiles` | do **not** link the C runtime `crt0` — our `Reset_Handler` is the entry point |
| `--specs=nano.specs` | newlib-nano: small libc (adds `printf` support later if wanted) |
| `-Wl,--gc-sections` | strip unreferenced sections (requires `-ffunction-sections`) |
| `-Wl,-Map=...` | write the memory map file for debugging placement |

Rules:

```make
$(BUILD_DIR)/%.o: $(SRC_DIR)/%.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s
	@mkdir -p $(BUILD_DIR)
	$(CC) $(ASFLAGS) -c $< -o $@

$(BUILD_DIR)/$(TARGET).elf: $(OBJS) $(LINKER)
	$(CC) $(LDFLAGS) -o $@ $(OBJS)

$(BUILD_DIR)/$(TARGET).hex: $(BUILD_DIR)/$(TARGET).elf
	$(OBJCOPY) -O ihex $< $@

$(BUILD_DIR)/$(TARGET).bin: $(BUILD_DIR)/$(TARGET).elf
	$(OBJCOPY) -O binary $< $@
```

- Pattern rules compile each `.c`/`.s` into `build/*.o`.
- The ELF is the linker's output; `.hex` (Intel HEX for flash tools) and
  `.bin` (raw image) are `objcopy` conversions.
- `make size` prints the section sizes; `make flash` drives
  STM32CubeProgrammer over SWD; `make sim` runs the Renode test;
  `make clean` removes `build/`.

---

## 6. The Renode files

### 6.1 `sim/b_l475e_iot01a.repl` — the virtual board

Renode ships no STM32L4 model, so the `.repl` describes the parts the
firmware uses:

```
nvic: IRQControllers.NVIC @ sysbus 0xE000E000
    priorityMask: 0xF0
    systickFrequency: 16000000
    IRQ -> cpu@0

cpu: CPU.CortexM @ sysbus
    cpuType: "cortex-m4"
    nvic: nvic
```

- NVIC at the architecturally fixed address `0xE000E000`, feeding the CPU.
- `cpuType: "cortex-m4"` matches the `-mcpu=cortex-m4` build flags.

```
sram: Memory.MappedMemory @ sysbus 0x20000000
    size: 0x18000

flash: Memory.MappedMemory @ sysbus 0x08000000
    size: 0x100000
```

96 KB RAM and 1 MB flash at the real addresses.

```
usart2: UART.STM32F7_USART @ sysbus 0x40004400
    frequency: 16000000
    IRQ -> nvic@38

gpioPortA: GPIOPort.STM32_GPIOPort @ sysbus <0x48000000, +0x400>
    numberOfAFs: 16
```

- USART2 uses Renode's STM32 "usart v2" model (same register layout as the
  L4's USART) at `0x4000_4400`, IRQ 38 like real silicon.
- GPIOA on AHB2 at `0x4800_0000`.

```
sysbus:
    init:
        Tag <0x40021000 4> "RCC_CR" 0x502
        Tag <0x40021008 4> "RCC_CFGR" 0x4
```

The clever part. Renode has no L4 RCC model, so `Tag` hard-sets the two
registers the firmware polls:

- `RCC_CR = 0x502` already contains `HSIRDY` (bit 10) and `HSION` (bit 8) →
  `SystemInit`'s first wait passes instantly.
- `RCC_CFGR = 0x4` already reports `SWS = 01` (HSI16 selected) → the
  second wait passes instantly.

This is the same technique Renode's official STM32L552 platform uses.
The firmware itself does not change for simulation.

### 6.2 `sim/hello.resc` — boot script

```
:name: B-L475E-IOT01A Hello World
:machines: demo

include @b_l475e_iot01a.repl

sysbus LoadELF @../build/hello.elf

usart2 CreateFileBackend @/tmp/opencode/renode_uart_out.txt

start
```

1. Load the platform definition.
2. `LoadELF` puts the ELF image into flash (vector table at
   `0x0800_0000`, and the Renode loader also zeroes `.bss` — although our
   own startup code would do it anyway).
3. `CreateFileBackend` redirects every USART2 byte to a file so the test
   can inspect it later.
4. `start` runs the emulation.

### 6.3 `sim/test.sh` — headless test

```
run Renode in background (monitor port 12345)
wait for "Machine started"
let the machine run N seconds
kill Renode
assert: output file contains "Hello, World!"
assert: output file contains "tick #"
exit 0 on both, 1 otherwise
```

Renode is started with `--disable-xwt -p -P 12345` (no GUI, plain output,
TCP monitor port) so it can run in CI without a display. The UART file
backend is what makes the assertions possible — the file contains exactly
the bytes the firmware would send over a real USART2.

---

## 7. How the pieces fit together

| Layer | File | Job |
|---|---|---|
| Linker script | `.ld` | decides *where* things go (flash/RAM), defines copy/zero symbols |
| Startup | `.s` | sets SP, clock init, `.data` copy, `.bss` zero, calls `main` |
| Application | `main.c` | clock config, GPIO+UART init, prints hello world |
| Build | `Makefile` | compiles/link-optimizes/objcopy, provides `flash`/`sim` targets |
| Simulation | `sim/*` | virtual board + boot script + assertions |

Boot verification (from the Renode log):

```
sysbus: Loading block of 1228 bytes length at 0x8000000.
cpu: Guessing VectorTableOffset value to be 0x8000000.
cpu: Setting initial values: PC = 0x800018D, SP = 0x20018000.
```

The disassembly confirms each step:

```
Reset_Handler:
  ldr.w sp, [pc, #404]        ; SP = 0x20018000
  bl    800033c <SystemInit>   ; clock on HSI16
  ; .data copy loop  (empty here, skipped)
  ; .bss zero loop   (empty here, skipped)
  bl    8000428 <main>
```

And the captured UART output:

```
Hello, World!
B-L475E-IOT01A bare metal (arm-none-eabi-gcc, no IDE)
tick #0
tick #1
...
```

That is the complete story of the firmware, from the reset vector to the
serial terminal.
