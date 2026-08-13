# Makefile - Part 2: FreeRTOS on the B-L475E-IOT01A (STM32L475VG)
# Toolchain: GNU Arm Embedded (arm-none-eabi-gcc). No IDE needed.
#
# Targets:
#   make            build .elf/.hex/.bin in build/
#   make flash      program via STM32CubeProgrammer on the on-board ST-Link
#   make sim        headless Renode test (Linux/macOS)
#   make clean
#
# FreeRTOS V11.1.0 (MIT) is vendored in lib/freertos/ - kernel core
# (tasks/queue/list), the GCC/ARM_CM4F port and heap_4.
#
# Quick check of the firmware size:   make size

TOOLCHAIN  := arm-none-eabi
CC         := $(TOOLCHAIN)-gcc
OBJCOPY    := $(TOOLCHAIN)-objcopy
SIZE       := $(TOOLCHAIN)-size

TARGET    := freertos_hello
BUILD_DIR := build
SRC_DIR   := src
LINKER    := ld/STM32L475VGTx_FLASH.ld
FREERTOS  := lib/freertos

CFLAGS  := -mcpu=cortex-m4 -mthumb -mfloat-abi=softfp -mfpu=fpv4-sp-d16 \
           -Os -g3 -Wall -Wextra -ffunction-sections -fdata-sections \
           -I$(SRC_DIR) \
           -I$(FREERTOS)/include \
           -I$(FREERTOS)/portable/GCC/ARM_CM4F
ASFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=softfp -mfpu=fpv4-sp-d16
LDFLAGS := -mcpu=cortex-m4 -mthumb -mfloat-abi=softfp -mfpu=fpv4-sp-d16 \
           -T $(LINKER) -nostartfiles --specs=nano.specs \
           -Wl,--gc-sections -Wl,-Map=$(BUILD_DIR)/$(TARGET).map

# All basenames are unique (main, startup, tasks, queue, list, port, heap_4),
# so the flat $(BUILD_DIR)/%.o rule below works for every source.
SRCS_C := $(wildcard $(SRC_DIR)/*.c) \
          $(FREERTOS)/tasks.c \
          $(FREERTOS)/queue.c \
          $(FREERTOS)/list.c \
          $(FREERTOS)/portable/GCC/ARM_CM4F/port.c \
          $(FREERTOS)/portable/MemMang/heap_4.c
SRCS_S := $(wildcard $(SRC_DIR)/*.s)
OBJS   := $(addprefix $(BUILD_DIR)/,$(notdir $(SRCS_C:.c=.o))) \
          $(addprefix $(BUILD_DIR)/,$(notdir $(SRCS_S:.s=.o)))

all: $(BUILD_DIR)/$(TARGET).elf $(BUILD_DIR)/$(TARGET).hex $(BUILD_DIR)/$(TARGET).bin

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s
	@mkdir -p $(BUILD_DIR)
	$(CC) $(ASFLAGS) -c $< -o $@

# FreeRTOS kernel sources live outside $(SRC_DIR)
$(BUILD_DIR)/%.o: $(FREERTOS)/%.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: $(FREERTOS)/portable/GCC/ARM_CM4F/%.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: $(FREERTOS)/portable/MemMang/%.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/$(TARGET).elf: $(OBJS) $(LINKER)
	$(CC) $(LDFLAGS) -o $@ $(OBJS)

$(BUILD_DIR)/$(TARGET).hex: $(BUILD_DIR)/$(TARGET).elf
	$(OBJCOPY) -O ihex $< $@

$(BUILD_DIR)/$(TARGET).bin: $(BUILD_DIR)/$(TARGET).elf
	$(OBJCOPY) -O binary $< $@

size: $(BUILD_DIR)/$(TARGET).elf
	$(SIZE) $<

# Program the on-board ST-Link (needs STM32CubeProgrammer in PATH)
flash: $(BUILD_DIR)/$(TARGET).hex
	STM32_Programmer_CLI -c port=SWD reset=hwrst -w $< --go

# Boot the firmware in Renode and check the UART output (headless).
# Usage: make sim RENODE=/path/to/renode
sim: $(BUILD_DIR)/$(TARGET).elf
	./sim/test.sh $(RENODE)

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all size flash sim clean
