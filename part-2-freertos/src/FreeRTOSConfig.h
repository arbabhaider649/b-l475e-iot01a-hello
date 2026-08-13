/*
 * FreeRTOSConfig.h - FreeRTOS V11.1.0 kernel config for the STM32L475VGT6.
 *
 * Board: B-L475E-IOT01A, HSI16 = 16 MHz system clock (see main.c),
 * 4-bit NVIC priority implementation (STM32L4).
 */

#ifndef FREERTOS_CONFIG_H
#define FREERTOS_CONFIG_H

/* ---------------------------------------------------------------------------
 * Kernel behaviour
 * ------------------------------------------------------------------------ */
#define configUSE_PREEMPTION                    1
#define configUSE_PORT_OPTIMISED_TASK_SELECTION 1   /* CLZ-based ready-list lookup */
#define configUSE_TICKLESS_IDLE                 0
#define configUSE_TIME_SLICING                  1
#define configIDLE_SHOULD_YIELD                 1
#define configUSE_16_BIT_TICKS                  0
#define configUSE_CO_ROUTINES                   0
#define configUSE_TICK_HOOK                     0

/* ---------------------------------------------------------------------------
 * Timing - HSI16 is the clock source, tick rate 1000 Hz
 * ------------------------------------------------------------------------ */
#define configCPU_CLOCK_HZ                      ( ( unsigned long ) 16000000 )
#define configTICK_RATE_HZ                      ( ( TickType_t ) 1000 )

/* ---------------------------------------------------------------------------
 * Tasks, stacks and heap
 * ------------------------------------------------------------------------ */
#define configMAX_PRIORITIES                    5
#define configMINIMAL_STACK_SIZE                ( ( unsigned short ) 128 )
#define configMAX_TASK_NAME_LEN                 12
#define configTOTAL_HEAP_SIZE                   ( ( size_t ) 8192 )
#define configCHECK_FOR_STACK_OVERFLOW          2
#define configUSE_MALLOC_FAILED_HOOK            0
#define configUSE_IDLE_HOOK                     0
#define configUSE_DAEMON_TASK_STARTUP_HOOK      0

/* ---------------------------------------------------------------------------
 * Kernel objects used by this project
 * ------------------------------------------------------------------------ */
#define configUSE_MUTEXES                       0
#define configUSE_RECURSIVE_MUTEXES             0
#define configUSE_COUNTING_SEMAPHORES           0
#define configUSE_TIMERS                        0
#define configUSE_QUEUE_SETS                    0
#define configUSE_TASK_NOTIFICATIONS            1

/* API functions this project uses */
#define INCLUDE_vTaskDelay                      1

/* ---------------------------------------------------------------------------
 * Memory allocation
 * ------------------------------------------------------------------------ */
#define configSUPPORT_DYNAMIC_ALLOCATION        1
#define configSUPPORT_STATIC_ALLOCATION         0
#define configUSE_NEWLIB_REENTRANT              0

/* ---------------------------------------------------------------------------
 * Cortex-M specifics - STM32L4 implements 4 priority bits in NVIC
 * ------------------------------------------------------------------------ */
#define configPRIO_BITS                         4
#define configLIBRARY_LOWEST_INTERRUPT_PRIORITY 15
#define configKERNEL_INTERRUPT_PRIORITY         ( configLIBRARY_LOWEST_INTERRUPT_PRIORITY << ( 8 - configPRIO_BITS ) )
#define configLIBRARY_MAX_SYSCALL_INTERRUPT_PRIORITY 5
#define configMAX_SYSCALL_INTERRUPT_PRIORITY    ( configLIBRARY_MAX_SYSCALL_INTERRUPT_PRIORITY << ( 8 - configPRIO_BITS ) )

/* Direct routing: the vector table in startup_stm32l475vg.s installs the
 * port's handlers (vPortSVCHandler / xPortPendSVHandler) by name, which the
 * port validates at scheduler start. */
#define configCHECK_HANDLER_INSTALLATION        1

/* ---------------------------------------------------------------------------
 * Assertions - a simple trap so misconfiguration stops visibly.
 * ------------------------------------------------------------------------ */
#define configASSERT( x )                       if ( ( x ) == 0 ) { for ( ;; ); }

#endif /* FREERTOS_CONFIG_H */
