# STM32L475 Bare-Metal Series (B-L475E-IOT01A)

A series of self-contained projects for the B-L475E-IOT01A (STM32L475VGT6),
built from scratch with `arm-none-eabi-gcc` — no HAL, no CMSIS, no IDE —
and verified in the Renode simulator as well as on real hardware.

Every part follows the same conventions:

- Plain GCC + a Makefile (or documented manual commands), `-mcpu=cortex-m4 -mfloat-abi=soft`
- A startup file with the full STM32L475 vector table and a `Default_Handler` catch-all
- USART2 @ 115200 8N1 to the ST-Link VCP (PA2/PA3, AF7), system clock on HSI16 (16 MHz)
- Renode headless simulation with pass/fail assertion (`sim/`)
- Companion docs for the curious

| Part | Topic | Link | What you learn |
|---|---|---|---|
| 1 | Hello World (bare metal) | [part-1-hello-world/](part-1-hello-world/) | Reset path, linker script, clock setup, register-level UART |
| 2 | FreeRTOS port | [part-2-freertos/](part-2-freertos/) | RTOS bring-up: kernel sources, SysTick tick, tasks, scheduling |

## Quick start

```bash
# Part 1 - bare-metal hello world, verified in Renode
cd part-1-hello-world
make sim RENODE=/path/to/renode        # headless test, prints PASS/FAIL

# Part 2 - FreeRTOS with two tasks over the same UART
cd part-2-freertos
make sim RENODE=/path/to/renode
```

On Windows use the PowerShell equivalents (`sim\sim.ps1` for the automated
test, `sim\interactive.ps1` for the GUI) — see each part's `WINDOWS.md`.

## Hardware

- MCU: STM32L475VGT6, Cortex-M4F @ up to 80 MHz
- Flash: 1 MB @ 0x0800_0000, SRAM1: 96 KB @ 0x2000_0000
- On-board ST-Link: SWD flashing + virtual COM port on USART2 (PA2/PA3)

## Suggested next parts

3. GPIO/LED blink with a hardware timer
4. Interrupt-driven UART (RX + ring buffer)
5. I2C sensors (LIS3MDL magnetometer, HTS221 humidity, LPS22HH pressure)
6. BLE (SPBTLE-RF module), LoRa, or ethernet-on-SPI
