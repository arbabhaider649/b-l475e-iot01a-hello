# Makefile - B-L475E-IOT01A (STM32L475VG) bare-metal example
# Toolchain: GNU Arm Embedded (arm-none-eabi-gcc). No IDE needed.
#
# Targets:
#   make            build .elf/.hex/.bin in build/
#   make flash      program via STM32CubeProgrammer on the on-board ST-Link
#   make clean
#
# Quick check of the firmware size:   make size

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

# Program the on-board ST-Link (needs STM32CubeProgrammer in PATH)
flash: $(BUILD_DIR)/$(TARGET).hex
	STM32_Programmer_CLI -c port=SWD reset=hwrst -w $< --go

# Boot the firmware in Renode and check the UART output (headless).
# Usage: make sim RENODE=/path/to/renode
sim: $(BUILD_DIR)/$(TARGET).elf
	./sim/test.sh $(RENODE)

# Regenerate the CCCC metrics report into docs/cccc/ (needs the 'cccc' tool).
# Usage: make cccc    (or: make cccc CCCC=/path/to/cccc)
CCCC ?= cccc
cccc:
	mkdir -p docs/cccc
	$(CCCC) src/main.c --outdir=docs/cccc

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all size flash sim cccc clean