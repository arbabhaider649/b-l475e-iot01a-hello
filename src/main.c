/* main.c - Hello world for the B-L475E-IOT01A (STM32L475VGT6)
 *
 * Bare metal, no HAL, no CMSIS, no IDE. Plain GCC + a text editor.
 *
 * Board wiring used:
 *   USART2_TX -> PA2   (AF7)
 *   USART2_RX -> PA3   (AF7)
 *   USART2 goes to the on-board ST-Link virtual COM port (VCP),
 *   so open a terminal on that serial port at 115200 8N1.
 *
 * Clock: system clock switched from MSI (4 MHz) to HSI16 (16 MHz).
 *   APB1 stays 1:1 -> USART2 clock = 16 MHz.
 *   Baud 115200    -> BRR = round(16e6 / 115200) = 139.
 */

#include <stdint.h>

/* ---------------------------------------------------------------------------
 * Register map, values verified against stm32l475xx.h (cmsis_device_l4)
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
#define RCC_CFGR_SW_HSI     (1UL <<  0)   /* select HSI16 as SYSCLK */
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

/* BRR for oversampling x16: baud = PCLK / (16 * (BRR>>4 | (BRR&0xF)/16))
 * rounded to nearest: BRR = (PCLK + BAUD/2) / BAUD
 */
#define UART_BRR(pclk, baud) (((pclk) + ((baud) / 2U)) / (baud))

/* ---------------------------------------------------------------------------
 * SystemInit: called from Reset_Handler, moves system clock on to HSI16.
 * Kept separate so the startup file can call it by name.
 * ------------------------------------------------------------------------ */
void SystemInit(void)
{
    RCC_CR |= RCC_CR_HSION;                      /* turn HSI16 on      */
    while (!(RCC_CR & RCC_CR_HSIRDY)) { }        /* wait until stable  */

    /* select HSI16; SWS (bits 3:2) is a read-only status, do not touch it */
    RCC_CFGR = (RCC_CFGR & ~RCC_CFGR_SW_Msk) | RCC_CFGR_SW_HSI;

    while ((RCC_CFGR & RCC_CFGR_SWS_Msk) != (RCC_CFGR_SW_HSI << 2)) { }
}

/* ---------------------------------------------------------------------------
 * USART2 -> ST-Link VCP: 115200 8N1 on PA2/PA3 (AF7)
 * ------------------------------------------------------------------------ */
void usart2_init(void)
{
    /* Enable peripheral clocks: GPIOA (AHB2), USART2 (APB1) */
    RCC_AHB2ENR  |= RCC_AHB2ENR_GPIOAEN;
    RCC_APB1ENR1 |= RCC_APB1ENR1_USART2EN;

    /* PA2 -> USART2_TX, PA3 -> USART2_RX, both AF7 */
    GPIOA_MODER   = (GPIOA_MODER  & ~((3UL <<  4) | (3UL <<  6))) | ((2UL <<  4) | (2UL <<  6));
    GPIOA_OSPEEDR = (GPIOA_OSPEEDR & ~((3UL <<  4) | (3UL <<  6))) | ((3UL <<  4) | (3UL <<  6));
    GPIOA_PUPDR   = (GPIOA_PUPDR  & ~((3UL <<  4) | (3UL <<  6))) | (2UL << 6); /* pull-up on RX only */
    GPIOA_AFRL    = (GPIOA_AFRL   & ~((0xFUL << 8) | (0xFUL << 12))) | ((7UL << 8) | (7UL << 12));

    /* Configure USART2: 115200, 8N1, TX + RX on */
    USART2_BRR = UART_BRR(SYSCLK_HZ, BAUD_RATE);
    USART2_CR1 = USART_CR1_UE | USART_CR1_RE | USART_CR1_TE;
}

/* ---------------------------------------------------------------------------
 * Blocking character/string output
 * ------------------------------------------------------------------------ */
void uart_putc(char c)
{
    while (!(USART2_ISR & USART_ISR_TXE)) { }   /* wait TX register empty */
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

/* ---------------------------------------------------------------------------
 * main: the "Hello World" prints over USART2
 * ------------------------------------------------------------------------ */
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