# B-L475E-IOT01A — How To Do It From Scratch

Build and run a bare-metal "Hello, World!" for the **B-L475E-IOT01A**
discovery board (STM32L475VGT6, Cortex-M4F) with nothing but a plain text
editor, `arm-none-eabi-gcc` and `make`. No IDE, no HAL, no CMSIS.

The result: a ~1.2 KB firmware that prints over USART2 (the on-board
ST-Link virtual COM port), verified on real hardware and in the Renode
simulator.

> Code-level explanations of every file live in the companion document
> `CODE_EXPLANATION.md`. This guide is about the *steps*.

---

## 1. What you need

| Tool | Why |
|---|---|
| `arm-none-eabi-gcc` | Cross compiler (ARM Cortex-M toolchain) |
| `make` | Build automation |
| a text editor | `vim`, `nano`, VS Code — anything |
| the board (optional) | real-hardware smoke test |
| Renode (optional) | headless simulator test, no hardware needed |

**Board facts you will need:**

| Resource | Address | Size |
|---|---|---|
| Flash | `0x0800_0000` | 1 MBytes |
| SRAM1 | `0x2000_0000` | 96 KBytes |
| USART2 (ST-Link VCP) | `0x4000_4400` | TX=PA2, RX=PA3, AF7 |
| GPIOA | `0x4800_0000` | on AHB2 |
| RCC | `0x4002_1000` | clock control |

---

## 2. Step 1 — Install the toolchain

**Linux (Debian/Ubuntu):**

```bash
sudo apt update
sudo apt install gcc-arm-none-eabi make
```

**Windows / macOS / other Linux** (official ARM tarball, no admin needed):

```bash
# newest "Arm GNU Toolchain" from developer.arm.com/downloads
wget https://developer.arm.com/-/media/Files/downloads/gnu/14.2.rel1/binrel/\
arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz
tar xJf arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz
export PATH=$PWD/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi/bin:$PATH
```

**Verify:**

```bash
arm-none-eabi-gcc --version      # e.g. "14.2.1"
```

---

## 3. Step 2 — Create the project

```bash
mkdir -p b-l475e-iot01a-hello/{ld,src,sim}
cd b-l475e-iot01a-hello
```

Final structure (you will create every file in the next steps):

```
b-l475e-iot01a-hello/
├── Makefile
├── ld/STM32L475VGTx_FLASH.ld
├── src/startup_stm32l475vg.s
├── src/main.c
└── sim/b_l475e_iot01a.repl      (Renode only)
    sim/hello.resc               (Renode only)
    sim/test.sh                  (Renode only)
```

---

## 4. Step 3 — Write the linker script

File `ld/STM32L475VGTx_FLASH.ld`:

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

SECTIONS
{
  .isr_vector :
  {
    . = ALIGN(4);
    KEEP(*(.isr_vector))
    . = ALIGN(4);
  } >FLASH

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

  .rodata :
  {
    *(.rodata)
    *(.rodata*)
    . = ALIGN(4);
  } >FLASH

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

  . = ALIGN(8);
  PROVIDE (end = .);
  _sheap = .;

  _eheap = _estack - _Min_Stack_Size;
  _sstack = _eheap;
}
```

This file tells the linker which addresses to use: code/constants in flash,
variables in RAM, and defines the `_sdata/_edata/_sbss/_ebss` symbols that
the startup code needs.

---

## 5. Step 4 — Write the startup code

File `src/startup_stm32l475vg.s`:

```asm
  .syntax unified
  .cpu   cortex-m4
  .fpu   softvfp
  .thumb

  .section .isr_vector, "a", %progbits
  .align 2
  .globl  g_pfnVectors
  .type   g_pfnVectors, %object
g_pfnVectors:
  .word _estack
  .word Reset_Handler
  .word NMI_Handler
  .word HardFault_Handler
  .word MemManage_Handler
  .word BusFault_Handler
  .word UsageFault_Handler
  .word 0
  .word 0
  .word 0
  .word 0
  .word SVC_Handler
  .word DebugMon_Handler
  .word 0
  .word PendSV_Handler
  .word SysTick_Handler

  .word WWDG_IRQHandler
  .word PVD_PVM_IRQHandler
  .word TAMP_STAMP_IRQHandler
  .word RTC_WKUP_IRQHandler
  .word FLASH_IRQHandler
  .word RCC_IRQHandler
  .word EXTI0_IRQHandler
  .word EXTI1_IRQHandler
  .word EXTI2_IRQHandler
  .word EXTI3_IRQHandler
  .word EXTI4_IRQHandler
  .word DMA1_Channel1_IRQHandler
  .word DMA1_Channel2_IRQHandler
  .word DMA1_Channel3_IRQHandler
  .word DMA1_Channel4_IRQHandler
  .word DMA1_Channel5_IRQHandler
  .word DMA1_Channel6_IRQHandler
  .word DMA1_Channel7_IRQHandler
  .word ADC1_2_IRQHandler
  .word CAN1_TX_IRQHandler
  .word CAN1_RX0_IRQHandler
  .word CAN1_RX1_IRQHandler
  .word CAN1_SCE_IRQHandler
  .word EXTI9_5_IRQHandler
  .word TIM1_BRK_TIM15_IRQHandler
  .word TIM1_UP_TIM16_IRQHandler
  .word TIM1_TRG_COM_TIM17_IRQHandler
  .word TIM1_CC_IRQHandler
  .word TIM2_IRQHandler
  .word TIM3_IRQHandler
  .word TIM4_IRQHandler
  .word I2C1_EV_IRQHandler
  .word I2C1_ER_IRQHandler
  .word I2C2_EV_IRQHandler
  .word I2C2_ER_IRQHandler
  .word SPI1_IRQHandler
  .word SPI2_IRQHandler
  .word USART1_IRQHandler
  .word USART2_IRQHandler
  .word USART3_IRQHandler
  .word EXTI15_10_IRQHandler
  .word RTC_Alarm_IRQHandler
  .word DFSDM1_FLT3_IRQHandler
  .word TIM8_BRK_IRQHandler
  .word TIM8_UP_IRQHandler
  .word TIM8_TRG_COM_IRQHandler
  .word TIM8_CC_IRQHandler
  .word ADC3_IRQHandler
  .word FMC_IRQHandler
  .word SDMMC1_IRQHandler
  .word TIM5_IRQHandler
  .word SPI3_IRQHandler
  .word UART4_IRQHandler
  .word UART5_IRQHandler
  .word TIM6_DAC_IRQHandler
  .word TIM7_IRQHandler
  .word DMA2_Channel1_IRQHandler
  .word DMA2_Channel2_IRQHandler
  .word DMA2_Channel3_IRQHandler
  .word DMA2_Channel4_IRQHandler
  .word DMA2_Channel5_IRQHandler
  .word DFSDM1_FLT0_IRQHandler
  .word DFSDM1_FLT1_IRQHandler
  .word DFSDM1_FLT2_IRQHandler
  .word COMP_IRQHandler
  .word LPTIM1_IRQHandler
  .word LPTIM2_IRQHandler
  .word OTG_FS_IRQHandler
  .word DMA2_Channel6_IRQHandler
  .word DMA2_Channel7_IRQHandler
  .word LPUART1_IRQHandler
  .word QUADSPI_IRQHandler
  .word I2C3_EV_IRQHandler
  .word I2C3_ER_IRQHandler
  .word SAI1_IRQHandler
  .word SAI2_IRQHandler
  .word SWPMI1_IRQHandler
  .word TSC_IRQHandler
  .word 0
  .word 0
  .word RNG_IRQHandler
  .word FPU_IRQHandler
  .size g_pfnVectors, .-g_pfnVectors

  .section .text
  .align 2

  .thumb_func
  .weak   Default_Handler
  .type   Default_Handler, %function
Default_Handler:
  b Default_Handler
  .size Default_Handler, .-Default_Handler

  .thumb_func
  .globl  Reset_Handler
  .type   Reset_Handler, %function
Reset_Handler:
  ldr sp, =_estack
  bl  SystemInit

  ldr r0, =_sidata
  ldr r1, =_sdata
  ldr r2, =_edata
copy_data:
  cmp r1, r2
  bcs copy_data_done
  ldr r3, [r0], #4
  str r3, [r1], #4
  b   copy_data
copy_data_done:

  ldr r0, =_sbss
  ldr r1, =_ebss
  movs r2, #0
zero_bss:
  cmp r0, r1
  bcs zero_bss_done
  str r2, [r0], #4
  b   zero_bss
zero_bss_done:

  bl  main

loop_forever:
  b   loop_forever
  .size Reset_Handler, .-Reset_Handler

  .macro weak_handler name
  .thumb_func
  .weak \name
  .type \name, %function
\name:
  b Default_Handler
  .size \name, .- \name
  .endm

  weak_handler NMI_Handler
  weak_handler HardFault_Handler
  weak_handler MemManage_Handler
  weak_handler BusFault_Handler
  weak_handler UsageFault_Handler
  weak_handler SVC_Handler
  weak_handler DebugMon_Handler
  weak_handler PendSV_Handler
  weak_handler SysTick_Handler

  weak_handler WWDG_IRQHandler
  weak_handler PVD_PVM_IRQHandler
  weak_handler TAMP_STAMP_IRQHandler
  weak_handler RTC_WKUP_IRQHandler
  weak_handler FLASH_IRQHandler
  weak_handler RCC_IRQHandler
  weak_handler EXTI0_IRQHandler
  weak_handler EXTI1_IRQHandler
  weak_handler EXTI2_IRQHandler
  weak_handler EXTI3_IRQHandler
  weak_handler EXTI4_IRQHandler
  weak_handler DMA1_Channel1_IRQHandler
  weak_handler DMA1_Channel2_IRQHandler
  weak_handler DMA1_Channel3_IRQHandler
  weak_handler DMA1_Channel4_IRQHandler
  weak_handler DMA1_Channel5_IRQHandler
  weak_handler DMA1_Channel6_IRQHandler
  weak_handler DMA1_Channel7_IRQHandler
  weak_handler ADC1_2_IRQHandler
  weak_handler CAN1_TX_IRQHandler
  weak_handler CAN1_RX0_IRQHandler
  weak_handler CAN1_RX1_IRQHandler
  weak_handler CAN1_SCE_IRQHandler
  weak_handler EXTI9_5_IRQHandler
  weak_handler TIM1_BRK_TIM15_IRQHandler
  weak_handler TIM1_UP_TIM16_IRQHandler
  weak_handler TIM1_TRG_COM_TIM17_IRQHandler
  weak_handler TIM1_CC_IRQHandler
  weak_handler TIM2_IRQHandler
  weak_handler TIM3_IRQHandler
  weak_handler TIM4_IRQHandler
  weak_handler I2C1_EV_IRQHandler
  weak_handler I2C1_ER_IRQHandler
  weak_handler I2C2_EV_IRQHandler
  weak_handler I2C2_ER_IRQHandler
  weak_handler SPI1_IRQHandler
  weak_handler SPI2_IRQHandler
  weak_handler USART1_IRQHandler
  weak_handler USART2_IRQHandler
  weak_handler USART3_IRQHandler
  weak_handler EXTI15_10_IRQHandler
  weak_handler RTC_Alarm_IRQHandler
  weak_handler DFSDM1_FLT3_IRQHandler
  weak_handler TIM8_BRK_IRQHandler
  weak_handler TIM8_UP_IRQHandler
  weak_handler TIM8_TRG_COM_IRQHandler
  weak_handler TIM8_CC_IRQHandler
  weak_handler ADC3_IRQHandler
  weak_handler FMC_IRQHandler
  weak_handler SDMMC1_IRQHandler
  weak_handler TIM5_IRQHandler
  weak_handler SPI3_IRQHandler
  weak_handler UART4_IRQHandler
  weak_handler UART5_IRQHandler
  weak_handler TIM6_DAC_IRQHandler
  weak_handler TIM7_IRQHandler
  weak_handler DMA2_Channel1_IRQHandler
  weak_handler DMA2_Channel2_IRQHandler
  weak_handler DMA2_Channel3_IRQHandler
  weak_handler DMA2_Channel4_IRQHandler
  weak_handler DMA2_Channel5_IRQHandler
  weak_handler DFSDM1_FLT0_IRQHandler
  weak_handler DFSDM1_FLT1_IRQHandler
  weak_handler DFSDM1_FLT2_IRQHandler
  weak_handler COMP_IRQHandler
  weak_handler LPTIM1_IRQHandler
  weak_handler LPTIM2_IRQHandler
  weak_handler OTG_FS_IRQHandler
  weak_handler DMA2_Channel6_IRQHandler
  weak_handler DMA2_Channel7_IRQHandler
  weak_handler LPUART1_IRQHandler
  weak_handler QUADSPI_IRQHandler
  weak_handler I2C3_EV_IRQHandler
  weak_handler I2C3_ER_IRQHandler
  weak_handler SAI1_IRQHandler
  weak_handler SAI2_IRQHandler
  weak_handler SWPMI1_IRQHandler
  weak_handler TSC_IRQHandler
  weak_handler RNG_IRQHandler
  weak_handler FPU_IRQHandler

  .end
```

---

## 6. Step 5 — Write main.c

File `src/main.c`:

```c
#include <stdint.h>

#define PERIPH_BASE       0x40000000UL
#define AHB2PERIPH_BASE   (PERIPH_BASE + 0x08000000UL)

#define RCC_BASE          (PERIPH_BASE + 0x00021000UL)
#define RCC_CR            (*(volatile uint32_t *)(RCC_BASE + 0x0000UL))
#define RCC_CFGR          (*(volatile uint32_t *)(RCC_BASE + 0x0008UL))
#define RCC_AHB2ENR       (*(volatile uint32_t *)(RCC_BASE + 0x004CUL))
#define RCC_APB1ENR1      (*(volatile uint32_t *)(RCC_BASE + 0x0058UL))

#define RCC_CR_HSION        (1UL <<  8)
#define RCC_CR_HSIRDY       (1UL << 10)
#define RCC_CFGR_SW_Msk     (3UL <<  0)
#define RCC_CFGR_SW_HSI     (1UL <<  0)
#define RCC_CFGR_SWS_Msk    (3UL <<  2)

#define RCC_AHB2ENR_GPIOAEN   (1UL << 0)
#define RCC_APB1ENR1_USART2EN (1UL << 17)

#define GPIOA_BASE        (AHB2PERIPH_BASE + 0x0000UL)
#define GPIOA_MODER       (*(volatile uint32_t *)(GPIOA_BASE + 0x00UL))
#define GPIOA_OSPEEDR     (*(volatile uint32_t *)(GPIOA_BASE + 0x08UL))
#define GPIOA_PUPDR       (*(volatile uint32_t *)(GPIOA_BASE + 0x0CUL))
#define GPIOA_AFRL        (*(volatile uint32_t *)(GPIOA_BASE + 0x20UL))

#define USART2_BASE       (PERIPH_BASE + 0x00004400UL)
#define USART2_CR1        (*(volatile uint32_t *)(USART2_BASE + 0x00UL))
#define USART2_BRR        (*(volatile uint32_t *)(USART2_BASE + 0x0CUL))
#define USART2_ISR        (*(volatile uint32_t *)(USART2_BASE + 0x1CUL))
#define USART2_TDR        (*(volatile uint32_t *)(USART2_BASE + 0x28UL))

#define USART_CR1_UE      (1UL << 0)
#define USART_CR1_RE      (1UL << 2)
#define USART_CR1_TE      (1UL << 3)
#define USART_ISR_TXE     (1UL << 7)

#define SYSCLK_HZ         16000000UL
#define BAUD_RATE         115200UL

#define UART_BRR(pclk, baud) (((pclk) + ((baud) / 2U)) / (baud))

void SystemInit(void)
{
    RCC_CR |= RCC_CR_HSION;
    while (!(RCC_CR & RCC_CR_HSIRDY)) { }

    RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI;

    while ((RCC_CFGR & RCC_CFGR_SWS_Msk) != (RCC_CFGR_SW_HSI << 2)) { }
}

void usart2_init(void)
{
    RCC_AHB2ENR  |= RCC_AHB2ENR_GPIOAEN;
    RCC_APB1ENR1 |= RCC_APB1ENR1_USART2EN;

    GPIOA_MODER   = (GPIOA_MODER  & ~((3UL <<  4) | (3UL <<  6))) | ((2UL <<  4) | (2UL <<  6));
    GPIOA_OSPEEDR = (GPIOA_OSPEEDR & ~((3UL <<  4) | (3UL <<  6))) | ((3UL <<  4) | (3UL <<  6));
    GPIOA_PUPDR   = (GPIOA_PUPDR  & ~((3UL <<  4) | (3UL <<  6))) | (2UL << 6);
    GPIOA_AFRL    = (GPIOA_AFRL   & ~((0xFUL << 8) | (0xFUL << 12))) | ((7UL << 8) | (7UL << 12));

    USART2_BRR = UART_BRR(SYSCLK_HZ, BAUD_RATE);
    USART2_CR1 = USART_CR1_UE | USART_CR1_RE | USART_CR1_TE;
}

void uart_putc(char c)
{
    while (!(USART2_ISR & USART_ISR_TXE)) { }
    USART2_TDR = (uint32_t)c;
}

void uart_puts(const char *s)
{
    while (*s) {
        uart_putc(*s++);
    }
}

void uart_put_u32(uint32_t v)
{
    char buf[11];
    int  i = 0;

    if (v == 0) {
        uart_putc('0');
        return;
    }
    while (v > 0) {
        buf[i++] = (char)('0' + (v % 10));
        v /= 10;
    }
    while (i > 0) {
        uart_putc(buf[--i]);
    }
}

static void busy_delay(void)
{
    volatile uint32_t i;
    for (i = 0; i < 4000000UL; i++) { }
}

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

---

## 7. Step 6 — Write the Makefile

File `Makefile`:

```make
TOOLCHAIN  := arm-none-eabi
CC         := $(TOOLCHAIN)-gcc
OBJCOPY    := $(TOOLCHAIN)-objcopy
SIZE       := $(TOOLCHAIN)-size

TARGET    := hello
BUILD_DIR := build
SRC_DIR   := src
LINKER    := ld/STM32L475VGTx_FLASH.ld

CFLAGS  := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -Os -g3 -Wall -Wextra -ffunction-sections -fdata-sections
ASFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft
LDFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=soft \
           -T $(LINKER) -nostartfiles --specs=nano.specs \
           -Wl,--gc-sections -Wl,-Map=$(BUILD_DIR)/$(TARGET).map

SRCS_C   := $(wildcard $(SRC_DIR)/*.c)
SRCS_S   := $(wildcard $(SRC_DIR)/*.s)
OBJS     := $(addprefix $(BUILD_DIR)/,$(notdir $(SRCS_C:.c=.o))) \
            $(addprefix $(BUILD_DIR)/,$(notdir $(SRCS_S:.s=.o)))

all: $(BUILD_DIR)/$(TARGET).elf $(BUILD_DIR)/$(TARGET).hex $(BUILD_DIR)/$(TARGET).bin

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

size: $(BUILD_DIR)/$(TARGET).elf
	$(SIZE) $<

flash: $(BUILD_DIR)/$(TARGET).hex
	STM32_Programmer_CLI -c port=SWD reset=hwrst -w $< --go

sim: $(BUILD_DIR)/$(TARGET).elf
	./sim/test.sh $(RENODE)

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all size flash sim clean
```

Note: the `sim` target assumes the Renode files from Step 9 exist.

---

## 8. Step 7 — Build

```bash
make
```

Expected output:

```
arm-none-eabi-gcc ... -c src/main.c -o build/main.o
arm-none-eabi-gcc ... -c src/startup_stm32l475vg.s -o build/startup_stm32l475vg.o
arm-none-eabi-gcc ... -o build/hello.elf build/main.o build/startup_stm32l475vg.o
arm-none-eabi-objcopy -O ihex build/hello.elf build/hello.hex
arm-none-eabi-objcopy -O binary build/hello.elf build/hello.bin
```

Result: **0 warnings, 0 errors**, firmware size ~1.2 KB:

```bash
make size
#    text   data    bss    dec    hex   filename
#    1228      0      0   1228    4cc   build/hello.elf
```

Artifacts in `build/`:

| File | Use |
|---|---|
| `hello.elf` | debugger, Renode |
| `hello.hex` | STM32CubeProgrammer, drag-and-drop |
| `hello.bin` | drag-and-drop mass storage |
| `hello.map` | full memory map |

---

## 9. Step 8 — Flash the real board (optional)

Connect the **top** USB connector (CN1, ST-Link side). Then:

**Option 1 — STM32CubeProgrammer:**

```bash
make flash
# STM32_Programmer_CLI -c port=SWD reset=hwrst -w build/hello.hex --go
```

**Option 2 — drag and drop:** copy `build/hello.bin` onto the USB drive
named `DIS_L4IOT`.

**Option 3 — OpenOCD:**

```bash
openocd -f board/st_nucleo_l4.cfg -c "program build/hello.elf verify reset exit"
```

**Watch the console** (USART2 → ST-Link VCP, 115200 8N1):

```bash
screen /dev/ttyACM0 115200      # Linux
# or minicom -D /dev/ttyACM0 -b 115200
# Windows: Putty on the COM port, 115200 8N1
```

Expected:

```
Hello, World!
B-L475E-IOT01A bare metal (arm-none-eabi-gcc, no IDE)
tick #0
tick #1
...
```

---

## 10. Step 9 — Test in Renode (no hardware needed)

### 10.1 Install Renode

```bash
wget https://github.com/renode/renode/releases/download/v1.16.1/\
renode-1.16.1.linux-portable-dotnet.tar.gz
tar xzf renode-1.16.1.linux-portable-dotnet.tar.gz
```

The `linux-portable-dotnet` package bundles the .NET runtime — nothing else
to install.

### 10.2 Write the Renode files

File `sim/b_l475e_iot01a.repl` (virtual board — Renode has no STM32L4
model, so we define one):

```
nvic: IRQControllers.NVIC @ sysbus 0xE000E000
    priorityMask: 0xF0
    systickFrequency: 16000000
    IRQ -> cpu@0

cpu: CPU.CortexM @ sysbus
    cpuType: "cortex-m4"
    nvic: nvic

sram: Memory.MappedMemory @ sysbus 0x20000000
    size: 0x18000

flash: Memory.MappedMemory @ sysbus 0x08000000
    size: 0x100000

usart2: UART.STM32F7_USART @ sysbus 0x40004400
    frequency: 16000000
    IRQ -> nvic@38

gpioPortA: GPIOPort.STM32_GPIOPort @ sysbus <0x48000000, +0x400>
    numberOfAFs: 16

sysbus:
    init:
        Tag <0x40021000 4> "RCC_CR" 0x502
        Tag <0x40021008 4> "RCC_CFGR" 0x4
```

File `sim/hello.resc` (boot script):

```
:name: B-L475E-IOT01A Hello World
:machines: demo

include @b_l475e_iot01a.repl

sysbus LoadELF @../build/hello.elf

usart2 CreateFileBackend @/tmp/opencode/renode_uart_out.txt

start
```

File `sim/test.sh` (automated pass/fail test):

```bash
#!/usr/bin/env bash
set -u

RENODE="${1:-renode}"
RUN_SECONDS="${2:-5}"
OUT=/tmp/opencode/renode_uart_out.txt
LOG=/tmp/opencode/renode_test.log

cd "$(dirname "$0")" || exit 1

if ! command -v "$RENODE" >/dev/null 2>&1 && [ ! -x "$RENODE" ]; then
    echo "ERROR: Renode not found at '$RENODE'"
    echo "       set it with:  sim/test.sh /path/to/renode"
    exit 1
fi

rm -f "$OUT"

"$RENODE" --disable-xwt -p -P 12345 "$(pwd)/hello.resc" >"$LOG" 2>&1 &
RENODE_PID=$!

for _ in $(seq 1 50); do
    grep -q "Machine started" "$LOG" 2>/dev/null && break
    sleep 0.2
done

sleep "$RUN_SECONDS"
kill "$RENODE_PID" 2>/dev/null
wait "$RENODE_PID" 2>/dev/null

echo "--- UART output captured ---"
cat "$OUT" 2>/dev/null
echo "----------------------------"

PASS=1
grep -q "Hello, World!" "$OUT" \
    && echo "PASS: 'Hello, World!' received" \
    || { echo "FAIL: 'Hello, World!' not received"; PASS=0; }

grep -q "tick #" "$OUT" \
    && echo "PASS: tick counter running" \
    || { echo "FAIL: no tick output"; PASS=0; }

[ "$PASS" = 1 ] && echo "TEST RESULT: PASS" && exit 0
echo "TEST RESULT: FAIL" && exit 1
```

Make it executable:

```bash
chmod +x sim/test.sh
```

### 10.3 Run the test

```bash
make sim RENODE=/path/to/renode
```

Expected result:

```
--- UART output captured ---

Hello, World!
B-L475E-IOT01A bare metal (arm-none-eabi-gcc, no IDE)
tick #0
tick #1
...
----------------------------
PASS: 'Hello, World!' received
PASS: tick counter running
TEST RESULT: PASS
```

Exit code 0 = PASS (CI-friendly).

---

## 11. Verified results

| Check | Result |
|---|---|
| Compile/link (gcc 14.2.1) | PASS — 0 warnings, 0 errors |
| Firmware size | 1228 bytes |
| Vector table | 98 entries, SP=0x20018000, Reset_Handler second |
| Renode boot | VectorTableOffset 0x8000000, PC=0x800018D, SP=0x20018000 |
| Functional (Renode) | `Hello, World!` + tick counter, TEST RESULT: PASS |

---

## 12. Troubleshooting

| Symptom | Fix |
|---|---|
| `arm-none-eabi-gcc: command not found` | toolchain not in PATH — see Step 1 |
| `make sim` says Renode not found | `make sim RENODE=/path/to/renode` |
| garbage on terminal | use **115200 8N1**, no flow control |
| no output on hardware | correct tty — use the VCP (`ttyACM0`), press B1 |
| want `printf()` | keep `--specs=nano.specs`, add a `_write()` retarget to `uart_putc` |
