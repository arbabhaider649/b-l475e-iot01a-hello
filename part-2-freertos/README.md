# Part 2 — FreeRTOS on the B-L475E-IOT01A (STM32L475VGT6)

Builds directly on [Part 1](../part-1-hello-world/): the same startup file,
linker script and register-level USART2 driver. On top of that it ports
**FreeRTOS V11.1.0** (MIT) — kernel core vendored in `lib/freertos/`,
GCC/ARM_CM4F port, `heap_4` allocator.

What this part teaches:

- What an RTOS port actually needs: a tick source (SysTick), context
  switching (SVC + PendSV), and a vector table wired to the port's handlers
- FreeRTOS V11 "direct routing": the vector table must install the port's
  `vPortSVCHandler` / `xPortPendSVHandler` / `xPortSysTickHandler` by name
  (see `src/startup_stm32l475vg.s` — compare with Part 1's weak aliases)
- `FreeRTOSConfig.h`: tick rate, priorities, NVIC priority layout (4 bits on
  STM32L4), heap size
- Blocking (`vTaskDelay`) as the driver of scheduling — two equal-priority
  tasks interleave on the same UART, each keeping its own counter

## Layout

```
part-2-freertos/
├── Makefile
├── ld/STM32L475VGTx_FLASH.ld        # same linker script as Part 1
├── src/
│   ├── startup_stm32l475vg.s        # vector table with FreeRTOS handlers
│   ├── FreeRTOSConfig.h             # RTOS configuration
│   └── main.c                       # UART driver + 2 tasks + scheduler start
├── lib/freertos/                    # FreeRTOS V11.1.0 kernel (vendored, MIT)
│   ├── include/                     # kernel headers
│   ├── tasks.c queue.c list.c       # kernel core
│   └── portable/
│       ├── GCC/ARM_CM4F/            # Cortex-M4F port (port.c, portmacro.h)
│       └── MemMang/heap_4.c         # malloc/free heap with coalescing
└── sim/                             # Renode: same setup as Part 1
```

## Build

```bash
make
```

(or install GNU Arm toolchain + `make`, or use the manual gcc commands in
`WINDOWS.md`).

## Run on hardware

```bash
make flash          # STM32CubeProgrammer over SWD (ST-Link)
```

Open the ST-Link VCP at **115200 8N1** — you should see:

```
FreeRTOS V11.1.0 on B-L475E-IOT01A
Scheduler starting...
Task1: running #0
Task2: running #0
Task1: running #1
Task1: running #2
Task2: running #1
...
```

Task1 prints every 1 s, Task2 every 2 s — the counters prove each task's
context survives the context switches.

## Test in Renode (no hardware)

```bash
make sim RENODE=/path/to/renode
```

The same virtual board as Part 1 (`sim/b_l475e_iot01a.repl`) works because
FreeRTOS only needs the SysTick inside NVIC, and the firmware touches the
same RCC/GPIO/USART registers. Expect `TEST RESULT: PASS`.

On Windows use `sim\sim.ps1` / `sim\interactive.ps1` (see `WINDOWS.md`).

## Key porting notes

- `configCPU_CLOCK_HZ` must match the HSI16 clock (16 MHz) — the port
  programs SysTick from it (16000 counts per 1 ms tick).
- `configPRIO_BITS 4`: STM32L4 NVIC implements 4 priority bits; kernel
  interrupts are set to the lowest priority, SVCall to the highest.
- The build stays `-mfloat-abi=soft`; the ARM_CM4F port enables the VFP and
  uses lazy stacking regardless — harmless on silicon and in Renode.

## Next

Part 3 ideas: LED blink task, queues between tasks, hardware timer as tick.
