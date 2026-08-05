/* =============================================================================
 * Linker script for the B-L475E-IOT01A discovery board.
 * MCU: STM32L475VGT6 (Cortex-M4F)
 *   Flash  : 1 MBytes  @ 0x0800_0000 .. 0x080F_FFFF
 *   SRAM1  : 96 KBytes @ 0x2000_0000 .. 0x2001_7FFF   (general purpose RAM)
 *   SRAM2  : 32 KBytes @ 0x1000_0000 .. 0x1000_7FFF   (kept for DMA/low-power use)
 * ===========================================================================*/

ENTRY(Reset_Handler)

/* Top of RAM == end of SRAM1 (stack grows down towards .data/.bss)            */
_estack = ORIGIN(RAM) + LENGTH(RAM);

/* Heap and stack sizes given to the linker for layout reservations           */
_Min_Heap_Size  = 0x200;
_Min_Stack_Size = 0x400;

MEMORY
{
  FLASH (rx)   : ORIGIN = 0x08000000, LENGTH = 1024K
  RAM   (xrw)  : ORIGIN = 0x20000000, LENGTH = 96K
  /* SRAM2 (xrw) : ORIGIN = 0x10000000, LENGTH = 32K */
}

SECTIONS
{
  /* Cortex-M vector table, must sit at the start of flash                    */
  .isr_vector :
  {
    . = ALIGN(4);
    KEEP(*(.isr_vector))
    . = ALIGN(4);
  } >FLASH

  /* Program code                                                             */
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

  /* Read-only data                                                           */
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

  /* Initial values for .data live in flash, .data itself lives in RAM        */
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

  /* Zero-initialised data                                                     */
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

  /* Heap grows up from here; end() is the classic sbrk() boundary            */
  . = ALIGN(8);
  PROVIDE (end = .);
  _sheap = .;

  /* Define sensible heap/stack symbols for the runtime                       */
  _eheap = _estack - _Min_Stack_Size;
  _sstack = _eheap;
}