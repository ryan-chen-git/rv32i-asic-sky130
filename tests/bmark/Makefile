TESTS := $(notdir $(shell find . -type f -name "*.c"))
TESTS_HEX := $(subst .c,.hex,$(TESTS))

ifeq ($(TEST_SIZE), SHORT)
GCC_OPTS  := -march=rv32i -mabi=ilp32 -static -mcmodel=medany -fvisibility=hidden -nostdlib -nostartfiles -Wl,--build-id=none -DSHORT
else
GCC_OPTS  := -march=rv32i -mabi=ilp32 -static -mcmodel=medany -fvisibility=hidden -nostdlib -nostartfiles -Wl,--build-id=none
endif

RISCV_PACKAGE := riscv64-linux-gnu
RISCV_DEFAULT := riscv64-unknown-elf
RISCV_DEFAULT_PRESENT := $(shell command -v $(RISCV_DEFAULT)-gcc 2> /dev/null)

ifdef RISCV_DEFAULT_PRESENT
    RISCV := $(RISCV_DEFAULT)
else
    RISCV := $(RISCV_PACKAGE)
endif

# Benchmarks built directly from riscv-tests, using env_151 in place of
# benchmarks/common (which needs CSRs we don't implement)
RV_BMARKS     := median qsort rsort towers vvadd memcpy multiply
RV_BMARKS_HEX := $(addsuffix .hex,$(RV_BMARKS))
RV_BMARK_DIR  := ../asm/riscv-tests/benchmarks
RV_ENV_DIR    := ../asm/env_151
RV_GCC_OPTS   := -O2 -std=gnu99 -fno-common -fno-builtin-printf -fno-tree-loop-distribute-patterns \
                 -Wno-implicit-int -Wno-implicit-function-declaration -DPREALLOCATE=1 \
                 -I$(RV_ENV_DIR) -I$(RV_BMARK_DIR)/common -I$(RV_BMARK_DIR)/../env \
                 -T $(RV_ENV_DIR)/link.ld

all: $(TESTS_HEX) $(RV_BMARKS_HEX)

%.hex: %.c
	$(RISCV)-gcc $(GCC_OPTS) -T $(basename $(notdir $^)).ld $^ -o $(basename $(notdir $^)).elf
	$(RISCV)-objdump -D -Mnumeric $(basename $(notdir $^)).elf > $(basename $@).dump
	$(RISCV)-objcopy $(basename $@).elf -O binary $(basename $@).bin
	$(RISCV)-bin2hex -w 128 $(basename $@).bin $(basename $@).hex
	../init.sh $(basename $@).hex

$(RV_BMARKS_HEX): %.hex:
	$(RISCV)-gcc $(GCC_OPTS) $(RV_GCC_OPTS) -I$(RV_BMARK_DIR)/$* $(RV_ENV_DIR)/crt.S $(RV_ENV_DIR)/syscalls.c $(wildcard $(RV_BMARK_DIR)/$*/*.c) -o $*.elf
	$(RISCV)-objdump -D -Mnumeric $*.elf > $*.dump
	$(RISCV)-objcopy $*.elf -O binary $*.bin
	$(RISCV)-bin2hex -w 128 $*.bin $@
	../init.sh $@

clean:
	rm -f *.elf *.bin *.hex *.dump
