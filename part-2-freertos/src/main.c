/* main.c - FreeRTOS on the B-L475E-IOT01A (STM32L475VGT6), no HAL/CMSIS.
 *
 * Builds directly on Part 1: same startup file, same register-level USART2
 * driver. On top of that it adds FreeRTOS V11.1.0 (ARM_CM4F port):
 *
 *   - SysTick is the RTOS tick (16 MHz HSI16, 1000 Hz)
 *   - two application tasks print on USART2 via vTaskDelay()
 *   - heap_4 provides malloc/free-backed xTaskCreate()
 *
 * Wiring: USART2_TX -> PA2, USART2_RX -> PA3 (AF7) -> ST-Link VCP, 115200 8N1.
 */

#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"

/* ---------------------------------------------------------------------------
 * Register map (same as Part 1, stm32l475xx.h verified)
 * ------------------------------------------------------------------------ */
#define PERIPH_BASE       0x40000000UL
#define AHB2PERIPH_BASE   (PERIPH_BASE + 0x08000000UL)

#define RCC_BASE          (PERIPH_BASE + 0x00021000UL)
#define RCC_CR            (*(volatile uint32_t *)(RCC_BASE + 0x0000UL))
#define RCC_CFGR          (*(volatile uint32_t *)(RCC_BASE + 0x0008UL))
#define RCC_AHB2ENR       (*(volatile uint32_t *)(RCC_BASE + 0x004CUL))
#define RCC_APB1ENR1      (*(volatile uint32_t *)(RCC_BASE + 0x0058UL))

#define RCC_CR_HSION        (1UL <<  8)   /* HSI16 enable  */
#define RCC_CR_HSIRDY       (1UL << 10)   /* HSI16 ready   */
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

/* ---------------------------------------------------------------------------
 * SystemInit: called from Reset_Handler, moves system clock on to HSI16.
 * ------------------------------------------------------------------------ */
void SystemInit(void)
{
    RCC_CR |= RCC_CR_HSION;
    while (!(RCC_CR & RCC_CR_HSIRDY)) { }

    RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI;

    while ((RCC_CFGR & RCC_CFGR_SWS_Msk) != (RCC_CFGR_SW_HSI << 2)) { }
}

/* ---------------------------------------------------------------------------
 * USART2 -> ST-Link VCP: 115200 8N1 on PA2/PA3 (AF7)
 * ------------------------------------------------------------------------ */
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

/* ---------------------------------------------------------------------------
 * Tasks. Both block in vTaskDelay(), so the scheduler switches between them.
 * The counters prove each task keeps its own stack/context across switches.
 * ------------------------------------------------------------------------ */
static void vTaskOne(void *pvParameters)
{
    uint32_t count = 0;
    (void)pvParameters;

    for (;;) {
        uart_puts("Task1: running #");
        uart_put_u32(count++);
        uart_puts("\r\n");
        vTaskDelay(pdMS_TO_TICKS(1000));
    }
}

static void vTaskTwo(void *pvParameters)
{
    uint32_t count = 0;
    (void)pvParameters;

    for (;;) {
        uart_puts("Task2: running #");
        uart_put_u32(count++);
        uart_puts("\r\n");
        vTaskDelay(pdMS_TO_TICKS(2000));
    }
}

/* ---------------------------------------------------------------------------
 * Hooks (configCHECK_FOR_STACK_OVERFLOW = 2) - called by the kernel on
 * stack corruption; printing here reuses the working UART.
 * ------------------------------------------------------------------------ */
void vApplicationStackOverflowHook(TaskHandle_t xTask, char *pcTaskName)
{
    (void)xTask;
    uart_puts("STACK OVERFLOW: ");
    uart_puts(pcTaskName);
    uart_puts("\r\n");
    for (;;) { }
}

/* ---------------------------------------------------------------------------
 * main: bring up UART, create the tasks, start the scheduler.
 * vTaskStartScheduler() never returns.
 * ------------------------------------------------------------------------ */
int main(void)
{
    usart2_init();

    uart_puts("\r\nFreeRTOS ");
    uart_puts(tskKERNEL_VERSION_NUMBER);
    uart_puts(" on B-L475E-IOT01A\r\n");
    uart_puts("Scheduler starting...\r\n");

    xTaskCreate(vTaskOne, "Task1", configMINIMAL_STACK_SIZE, NULL, 1, NULL);
    xTaskCreate(vTaskTwo, "Task2", configMINIMAL_STACK_SIZE, NULL, 1, NULL);

    vTaskStartScheduler();

    /* Should never reach here */
    for (;;) { }
}
