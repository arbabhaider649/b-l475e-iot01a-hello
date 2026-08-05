/* startup_stm32l475vg.s
 *
 * Minimal Cortex-M4 startup for the B-L475E-IOT01A (STM32L475VGT6).
 * Built with the GNU assembler / arm-none-eabi-gcc. No IDE required.
 *
 * Vector table order verified against ST's startup_stm32l475xx.s (cmsis_device_l4).
 */

  .syntax unified
  .cpu   cortex-m4
  .fpu   softvfp
  .thumb

  .section .isr_vector, "a", %progbits
  .align 2
  .globl  g_pfnVectors
  .type   g_pfnVectors, %object
g_pfnVectors:
  /* Core exception vectors (16 entries) */
  .word _estack                 /* 0x00  Initial main stack pointer        */
  .word Reset_Handler           /* 0x04  Reset                             */
  .word NMI_Handler             /* 0x08  Non maskable interrupt            */
  .word HardFault_Handler       /* 0x0C  Hard fault                        */
  .word MemManage_Handler       /* 0x10  MemManage                         */
  .word BusFault_Handler        /* 0x14  Bus fault                         */
  .word UsageFault_Handler      /* 0x18  Usage fault                       */
  .word 0                       /* 0x1C  Reserved                          */
  .word 0                       /* 0x20  Reserved                          */
  .word 0                       /* 0x24  Reserved                          */
  .word 0                       /* 0x28  Reserved                          */
  .word SVC_Handler             /* 0x2C  Supervisor call                   */
  .word DebugMon_Handler        /* 0x30  Debug monitor                     */
  .word 0                       /* 0x34  Reserved                          */
  .word PendSV_Handler          /* 0x38  Pendable request for system svc   */
  .word SysTick_Handler         /* 0x3C  System tick timer                 */

  /* External interrupt vectors, order per STM32L475xx reference manual      */
  .word WWDG_IRQHandler            /* 0x40  0 */
  .word PVD_PVM_IRQHandler         /* 0x44  1 */
  .word TAMP_STAMP_IRQHandler      /* 0x48  2 */
  .word RTC_WKUP_IRQHandler        /* 0x4C  3 */
  .word FLASH_IRQHandler           /* 0x50  4 */
  .word RCC_IRQHandler             /* 0x54  5 */
  .word EXTI0_IRQHandler           /* 0x58  6 */
  .word EXTI1_IRQHandler           /* 0x5C  7 */
  .word EXTI2_IRQHandler           /* 0x60  8 */
  .word EXTI3_IRQHandler           /* 0x64  9 */
  .word EXTI4_IRQHandler           /* 0x68 10 */
  .word DMA1_Channel1_IRQHandler   /* 0x6C 11 */
  .word DMA1_Channel2_IRQHandler   /* 0x70 12 */
  .word DMA1_Channel3_IRQHandler   /* 0x74 13 */
  .word DMA1_Channel4_IRQHandler   /* 0x78 14 */
  .word DMA1_Channel5_IRQHandler   /* 0x7C 15 */
  .word DMA1_Channel6_IRQHandler   /* 0x80 16 */
  .word DMA1_Channel7_IRQHandler   /* 0x84 17 */
  .word ADC1_2_IRQHandler          /* 0x88 18 */
  .word CAN1_TX_IRQHandler         /* 0x8C 19 */
  .word CAN1_RX0_IRQHandler        /* 0x90 20 */
  .word CAN1_RX1_IRQHandler        /* 0x94 21 */
  .word CAN1_SCE_IRQHandler        /* 0x98 22 */
  .word EXTI9_5_IRQHandler         /* 0x9C 23 */
  .word TIM1_BRK_TIM15_IRQHandler  /* 0xA0 24 */
  .word TIM1_UP_TIM16_IRQHandler   /* 0xA4 25 */
  .word TIM1_TRG_COM_TIM17_IRQHandler /* 0xA8 26 */
  .word TIM1_CC_IRQHandler         /* 0xAC 27 */
  .word TIM2_IRQHandler            /* 0xB0 28 */
  .word TIM3_IRQHandler            /* 0xB4 29 */
  .word TIM4_IRQHandler            /* 0xB8 30 */
  .word I2C1_EV_IRQHandler         /* 0xBC 31 */
  .word I2C1_ER_IRQHandler         /* 0xC0 32 */
  .word I2C2_EV_IRQHandler         /* 0xC4 33 */
  .word I2C2_ER_IRQHandler         /* 0xC8 34 */
  .word SPI1_IRQHandler            /* 0xCC 35 */
  .word SPI2_IRQHandler            /* 0xD0 36 */
  .word USART1_IRQHandler          /* 0xD4 37 */
  .word USART2_IRQHandler          /* 0xD8 38 */
  .word USART3_IRQHandler          /* 0xDC 39 */
  .word EXTI15_10_IRQHandler       /* 0xE0 40 */
  .word RTC_Alarm_IRQHandler       /* 0xE4 41 */
  .word DFSDM1_FLT3_IRQHandler     /* 0xE8 42 */
  .word TIM8_BRK_IRQHandler        /* 0xEC 43 */
  .word TIM8_UP_IRQHandler         /* 0xF0 44 */
  .word TIM8_TRG_COM_IRQHandler    /* 0xF4 45 */
  .word TIM8_CC_IRQHandler         /* 0xF8 46 */
  .word ADC3_IRQHandler            /* 0xFC 47 */
  .word FMC_IRQHandler             /* 0x100 48 */
  .word SDMMC1_IRQHandler          /* 0x104 49 */
  .word TIM5_IRQHandler            /* 0x108 50 */
  .word SPI3_IRQHandler            /* 0x10C 51 */
  .word UART4_IRQHandler           /* 0x110 52 */
  .word UART5_IRQHandler           /* 0x114 53 */
  .word TIM6_DAC_IRQHandler        /* 0x118 54 */
  .word TIM7_IRQHandler            /* 0x11C 55 */
  .word DMA2_Channel1_IRQHandler   /* 0x120 56 */
  .word DMA2_Channel2_IRQHandler   /* 0x124 57 */
  .word DMA2_Channel3_IRQHandler   /* 0x128 58 */
  .word DMA2_Channel4_IRQHandler   /* 0x12C 59 */
  .word DMA2_Channel5_IRQHandler   /* 0x130 60 */
  .word DFSDM1_FLT0_IRQHandler     /* 0x134 61 */
  .word DFSDM1_FLT1_IRQHandler     /* 0x138 62 */
  .word DFSDM1_FLT2_IRQHandler     /* 0x13C 63 */
  .word COMP_IRQHandler            /* 0x140 64 */
  .word LPTIM1_IRQHandler          /* 0x144 65 */
  .word LPTIM2_IRQHandler          /* 0x148 66 */
  .word OTG_FS_IRQHandler          /* 0x14C 67 */
  .word DMA2_Channel6_IRQHandler   /* 0x150 68 */
  .word DMA2_Channel7_IRQHandler   /* 0x154 69 */
  .word LPUART1_IRQHandler         /* 0x158 70 */
  .word QUADSPI_IRQHandler         /* 0x15C 71 */
  .word I2C3_EV_IRQHandler         /* 0x160 72 */
  .word I2C3_ER_IRQHandler         /* 0x164 73 */
  .word SAI1_IRQHandler            /* 0x168 74 */
  .word SAI2_IRQHandler            /* 0x16C 75 */
  .word SWPMI1_IRQHandler          /* 0x170 76 */
  .word TSC_IRQHandler             /* 0x174 77 */
  .word 0                          /* 0x178 78 reserved */
  .word 0                          /* 0x17C 79 reserved */
  .word RNG_IRQHandler             /* 0x180 80 */
  .word FPU_IRQHandler             /* 0x184 81 */
  .size g_pfnVectors, .-g_pfnVectors

  .section .text
  .align 2

/* Default handler: catch-all infinite loop so a stray interrupt is visible   */
  .thumb_func
  .weak   Default_Handler
  .type   Default_Handler, %function
Default_Handler:
  b Default_Handler
  .size Default_Handler, .-Default_Handler

/* Reset_Handler:
 *   1. set SP (vector[0] does this too, but do it explicitly)
 *   2. call SystemInit()         (weak, defined in main.c)
 *   3. copy .data   from flash to RAM
 *   4. zero-initialise .bss
 *   5. call main()               (should never return)
 */
  .thumb_func
  .globl  Reset_Handler
  .type   Reset_Handler, %function
Reset_Handler:
  ldr sp, =_estack
  bl  SystemInit

  ldr r0, =_sidata              /* source (flash)      */
  ldr r1, =_sdata               /* dest   (RAM)        */
  ldr r2, =_edata               /* end    (RAM)        */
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

/* Define every other handler as a weak alias to Default_Handler             */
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
