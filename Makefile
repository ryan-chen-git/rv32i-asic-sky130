#########################################################################################
# vlsi makefile
#########################################################################################

#########################################################################################
# general path variables
#########################################################################################
base_dir=$(abspath ..)
vlsi_dir=$(abspath .)
sim_dir=$(abspath .)

#########################################################################################
# vlsi types and rules
#########################################################################################
sim_name            ?= vcs # needed for GenerateSimFiles, but is unused
tech_name           ?= sky130
tech_dir            ?= $(if $(filter $(tech_name), asap7 saed32), $(hammer_dir)/src/hammer-vlsi/technology/$(tech_name))

SMEMS_COMP         ?= $(tech_dir)/sram-compiler.json
SMEMS_CACHE        ?= $(tech_dir)/sram-cache.json
SMEMS_HAMMER       ?= $(hammer_dir)/src/hammer-vlsi/technology/$(tech_name)sram-cache.json
ifeq ($(tech_name),asap7)
	MACROCOMPILER_MODE ?= --mode synflops
else
	MACROCOMPILER_MODE ?= -l $(SMEMS_CACHE) -hir $(SMEMS_HAMMER)
endif

#########################################################################################
# Physical design top: chip_top (padframe + riscv_top), built in build/
#########################################################################################
ENV_YML             ?= $(vlsi_dir)/inst-env.yml
TECH_CONF           ?= $(vlsi_dir)/sky130.yml
DESIGN_SIM_RTL_CONF ?= $(vlsi_dir)/sim-rtl.yml

OBJ_DIR                ?= $(vlsi_dir)/build
HAMMER_EXEC            ?= $(vlsi_dir)/project-vlsi
DESIGN_SYN_CONF        ?= $(vlsi_dir)/syn.yml $(vlsi_dir)/padframe.yml
DESIGN_PAR_CONF        ?= $(vlsi_dir)/par.yml
DESIGN_SIM_GL_SYN_CONF ?= $(vlsi_dir)/sim-gl-syn.yml
DESIGN_SIM_GL_PAR_CONF ?= $(vlsi_dir)/sim-gl-par.yml
DESIGN_LVS_CONF        ?= $(vlsi_dir)/lvs.yml
DESIGN_TOP_MODULE      ?= chip_top
power_tb_dut           ?= chipTestHarness/dut

p_args = $(addprefix -p ,$(1))

SRAM_CONF           ?= $(OBJ_DIR)/sram_generator-output.json
OUTPUT_SYN_DB       ?= $(OBJ_DIR)/syn-rundir/syn-output-full.json
INPUT_PAR_DB        ?= $(OBJ_DIR)/par-input.json
OUTPUT_PAR_DB       ?= $(OBJ_DIR)/par-rundir/par-output-full.json
INPUT_DRC_DB        ?= $(OBJ_DIR)/drc-input.json
INPUT_LVS_DB        ?= $(OBJ_DIR)/lvs-input.json
INPUT_SIM_GL_SYN_DB ?= $(OBJ_DIR)/syn-to-sim_input.json
INPUT_SIM_GL_PAR_DB ?= $(OBJ_DIR)/par-to-sim_input.json
OUTPUT_SIM_DB		?= $(OBJ_DIR)/sim-rundir/sim-output-full.json
INPUT_PWR_SIM_GL_DB ?= $(OBJ_DIR)/sim-to-power_input.json
INPUT_PWR_PAR_DB    ?= $(OBJ_DIR)/par-to-power_input.json

#########################################################################################
# RISC-V Tests
#########################################################################################
sim_dir          = $(OBJ_DIR)/sim-rundir
asm_output_dir   = $(vlsi_dir)/asm_output
bmark_output_dir = $(vlsi_dir)/bmark_output
bmark_short_output_dir = $(vlsi_dir)/bmark_short_output
asm_timeout_cycles   = 50000
bmark_timeout_cycles = 500000000
bmark_short_timeout_cycles = 50000000
simv             = $(sim_dir)/simv

tests_asm_dir   = $(vlsi_dir)/tests/asm
tests_bmark_dir = $(vlsi_dir)/tests/bmark

#--------------------------------------------------------------------
# ASM Tests
#--------------------------------------------------------------------
asm_tests = \
	addi   \
	add    \
	andi   \
	and    \
	auipc  \
	beq    \
	bge    \
	bgeu   \
	blt    \
	bltu   \
	bne    \
	jal    \
	jalr   \
	lb     \
	lbu    \
	ld_st  \
	lh     \
	lhu    \
	lui    \
	lw     \
	ori    \
	or     \
	sb     \
	sh     \
	simple \
	slli   \
	sll    \
	slti   \
	sltiu  \
	slt    \
	sltu   \
	srai   \
	sra    \
	srli   \
	srl    \
	st_ld  \
	sub    \
	sw     \
	xori   \
	xor    \

#--------------------------------------------------------------------
# Benchmark Tests
#--------------------------------------------------------------------
bmark_tests = \
	cachetest \
	final     \
	fib       \
	sum       \
	replace   \
	median    \
	qsort     \
	rsort     \
	towers    \
	vvadd     \
	memcpy    \
	multiply  \

#--------------------------------------------------------------------
# Run
#--------------------------------------------------------------------

seed = $(shell date +%s)
exec_simv ?= $(simv) -q +ntb_random_seed_automatic
# Record code coverage for each test under its own name in simv.vdb
cov_flags = -cm line+cond+fsm+tgl+branch -cm_name $(basename $(notdir $@))

#--------------------------------------------------------------------
# Run
#--------------------------------------------------------------------
asm_tests_out   = $(foreach test, $(asm_tests),   $(asm_output_dir)/$(test).out)
bmark_tests_out = $(foreach test, $(bmark_tests), $(bmark_output_dir)/$(test).out)
bmark_short_tests_out = $(foreach test, $(bmark_tests), $(bmark_short_output_dir)/$(test).out)

$(asm_output_dir)/%.out: $(tests_asm_dir)/%.hex $(simv)
	mkdir -p $(asm_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +max-cycles=$(asm_timeout_cycles) +loadmem=$< 2> $@ && [ $$PIPESTATUS -eq 0 ]

$(asm_output_dir)/%.fsdb: $(tests_asm_dir)/%.hex  $(simv)
	mkdir -p $(asm_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +fsdbfile=$@ +max-cycles=$(asm_timeout_cycles) +loadmem=$< 2> $(patsubst %.fsdb,%.out,$@) && [ $$PIPESTATUS -eq 0 ]

$(bmark_output_dir)/%.out: $(tests_bmark_dir)/%.hex $(simv)
	mkdir -p $(bmark_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +max-cycles=$(bmark_timeout_cycles) +loadmem=$< 2> $@ && [ $$PIPESTATUS -eq 0 ]

$(bmark_output_dir)/%.fsdb: $(tests_bmark_dir)/%.hex  $(simv)
	mkdir -p $(bmark_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +fsdbfile=$@ +max-cycles=$(bmark_timeout_cycles) +loadmem=$< 2> $(patsubst %.fsdb,%.out,$@) && [ $$PIPESTATUS -eq 0 ]

$(bmark_short_output_dir)/%.out: $(tests_bmark_dir)/%.hex $(simv)
	mkdir -p $(bmark_short_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +max-cycles=$(bmark_short_timeout_cycles) +loadmem=$< 2> $@ && [ $$PIPESTATUS -eq 0 ]

$(bmark_short_output_dir)/%.fsdb: $(tests_bmark_dir)/%.hex  $(simv)
	mkdir -p $(bmark_short_output_dir)
	cd $(sim_dir) && $(exec_simv) $(cov_flags)  +verbose +fsdbfile=$@ +max-cycles=$(bmark_short_timeout_cycles) +loadmem=$< 2> $(patsubst %.fsdb,%.out,$@) && [ $$PIPESTATUS -eq 0 ]

TEST_ASM=$(test_asm)
TEST_BMARK=$(test_bmark)
TEST_BMARK_SHORT=$(test_bmark_short)

ifeq ($(TEST_ASM), all)
runtest: asm_compile $(asm_tests_out)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(asm_tests_out); echo;
else ifneq ($(TEST_ASM), )
runtest: asm_compile $(asm_output_dir)/$(TEST_ASM)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(asm_output_dir)/$(basename $(TEST_ASM)).out; echo;
endif

ifeq ($(TEST_BMARK), all)
TEST_SIZE := LONG
runtest: bmark_compile $(bmark_tests_out)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(bmark_tests_out); echo;
else ifneq ($(TEST_BMARK), )
TEST_SIZE := LONG
runtest: bmark_compile $(bmark_output_dir)/$(TEST_BMARK)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(bmark_output_dir)/$(basename $(TEST_BMARK)).out; echo;
endif

ifeq ($(TEST_BMARK_SHORT), all)
TEST_SIZE := SHORT
runtest: bmark_compile $(bmark_short_tests_out)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(bmark_short_tests_out); echo;
else ifneq ($(TEST_BMARK_SHORT), )
TEST_SIZE := SHORT
runtest: bmark_compile $(bmark_short_output_dir)/$(TEST_BMARK_SHORT)
	@echo; perl -ne 'print "  [$$1] $$ARGV\t$$2\n" if /\*{3}(.{8})\*{3}(.*)/' \
	       $(bmark_short_output_dir)/$(basename $(TEST_BMARK_SHORT)).out; echo;
endif

asm_compile:
	cd $(tests_asm_dir) && make -f $(tests_asm_dir)/Makefile

bmark_compile:
	cd $(tests_bmark_dir) && make -f $(tests_bmark_dir)/Makefile clean && make -f $(tests_bmark_dir)/Makefile TEST_SIZE=$(TEST_SIZE) > /dev/null

TEST_ASM_ORDER=$(asm_test)
TEST_BMARK_ORDER=$(bmark_test)

ifeq ($(TEST_ASM), )
ifeq ($(TEST_BMARK), )
ifeq ($(TEST_BMARK_SHORT), )
runtest:
	cd $(sim_dir) && $(exec_simv) +max-cycles=1000
ifneq ($(TEST_ASM_ORDER), )
runtest:
	@echo "it's test_asm, not asm_test :)"
endif
ifneq ($(TEST_BMARK_ORDER), )
runtest:
	@echo "it's test_bmark, not bmark_test :)"
endif
endif
endif
endif

.PHONY: runtest

#########################################################################################
# general rules
#########################################################################################
.PHONY: default
default: all

all: drc lvs

#########################################################################################
# AUTO BUILD FLOW
#########################################################################################

HAMMER_D_MK = $(OBJ_DIR)/hammer.d

.PHONY: buildfile
buildfile: $(HAMMER_D_MK)

$(HAMMER_D_MK): $(SRAM_CONF)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) $(call p_args,$(DESIGN_SYN_CONF)) $(call p_args,$(DESIGN_PAR_CONF)) $(call p_args,$(DESIGN_SIM_RTL_CONF)) $(call p_args,$(DESIGN_SIM_GL_SYN_CONF)) $(call p_args,$(DESIGN_SIM_GL_PAR_CONF)) --obj_dir $(OBJ_DIR) build

MAKE = make

#########################################################################################
# Padframe collateral
#########################################################################################
COLLATERAL_DIR = $(vlsi_dir)/build/padframe-reference/pdk
COLLATERAL     = $(COLLATERAL_DIR)/CARAVEL/simple_por/simple_por.v

.PHONY: setup
setup: $(COLLATERAL)
$(COLLATERAL):
	mkdir -p $(COLLATERAL_DIR)
	curl -L --fail https://api.github.com/repos/jimfangx/cadence-skywater-130-pdk/tarball/4bace8ca4eb2792fe35def4e20a55605f909eebf -o $(COLLATERAL_DIR)/../pdk.tar.gz
	tar -xzf $(COLLATERAL_DIR)/../pdk.tar.gz -C $(COLLATERAL_DIR) --strip-components=1
	test -f $@

CHIP_SETUP = setup

io/chip.io: io/pin-map.yaml io/gen-io-file.py
	python3 io/gen-io-file.py io/pin-map.yaml --output $@

#########################################################################################
# RTL Sim
#########################################################################################

.PHONY: sim-rtl
sim-rtl: $(HAMMER_D_MK)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) $(call p_args,$(DESIGN_SIM_RTL_CONF)) --obj_dir $(OBJ_DIR) sim
	make runtest

#########################################################################################
# Post-Synthesis Gate Level Sim
#########################################################################################

.PHONY: sim-gl-syn
sim-gl-syn: $(HAMMER_D_MK) $(INPUT_SIM_GL_SYN_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) $(call p_args,$(DESIGN_SIM_GL_SYN_CONF)) -p $(INPUT_SIM_GL_SYN_DB) --obj_dir $(OBJ_DIR) sim
	make runtest
#########################################################################################
# Post-PAR Gate Level Sim
#########################################################################################

.PHONY: sim-gl-par
sim-gl-par: $(HAMMER_D_MK) $(INPUT_SIM_GL_PAR_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) $(call p_args,$(DESIGN_SIM_GL_PAR_CONF)) -p $(INPUT_SIM_GL_PAR_DB) --obj_dir $(OBJ_DIR) sim
	make runtest

#########################################################################################
# Compute cost of power runs
#########################################################################################
POWER_RUNS_CSV   ?= $(vlsi_dir)/power-runs.csv
power_threads     = $(shell awk '/^vlsi.core.max_threads/ {print $$2}' $(TECH_CONF))
POWER_RUNS_HEADER = start,target,top,waveform,wall_s,user_s,sys_s,cpu_pct,max_rss_kb,host,load1,threads
define power_runs_header
	@test -s $(POWER_RUNS_CSV) || echo "$(POWER_RUNS_HEADER)" > $(POWER_RUNS_CSV)
endef
TIME_POWER = /usr/bin/time -a -o $(POWER_RUNS_CSV) -f "$$(date +%FT%T),$@,$(DESIGN_TOP_MODULE),$(power_waveform),%e,%U,%S,%P,%M,$$(hostname -s),$$(cut -d' ' -f1 /proc/loadavg),$(power_threads)"

#########################################################################################
# Joules power estimation: RTL and post-synthesis
#########################################################################################
power_waveform ?= bmark_output/fib.fsdb

POWER_RTL_CONF      ?= $(vlsi_dir)/power-rtl.yml
POWER_SYN_CONF      ?= $(vlsi_dir)/power-syn.yml
POWER_WAVEFORM_CONF  = $(OBJ_DIR)/power-waveform.json
INPUT_PWR_SYN_DB    ?= $(OBJ_DIR)/syn-to-power_input.json

.PHONY: FORCE
$(POWER_WAVEFORM_CONF): FORCE
	@mkdir -p $(OBJ_DIR)
	@test -e $(power_waveform) || (echo "Waveform $(power_waveform) not found; set power_waveform=<path>" && false)
	echo '{"power.inputs.waveforms": ["$(power_waveform)"]}' > $@

check_joules_report = @test -n "$$(ls $(1)/reports/*.power.rpt 2>/dev/null)" || \
	(echo "Joules did not produce a power report; see $(1)/joules_work/joules.log" && false)

POWER_TB_CONF = $(OBJ_DIR)/power-tb.json
$(POWER_TB_CONF): FORCE
	@mkdir -p $(OBJ_DIR)
	echo '{"power.inputs.tb_name": "$(firstword $(subst /, ,$(power_tb_dut)))", "power.inputs.tb_dut": "$(lastword $(subst /, ,$(power_tb_dut)))"}' > $@

.PHONY: power-rtl
ifeq ($(test),)
power-rtl: $(HAMMER_D_MK) $(POWER_WAVEFORM_CONF)
	rm -rf $(OBJ_DIR)/power-rtl-rundir/reports
	$(power_runs_header)
	$(TIME_POWER) $(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) -p $(vlsi_dir)/syn.yml -p $(POWER_RTL_CONF) -p $(POWER_WAVEFORM_CONF) --obj_dir $(OBJ_DIR) --power_rundir $(OBJ_DIR)/power-rtl-rundir power
	$(call check_joules_report,$(OBJ_DIR)/power-rtl-rundir)
endif

.PHONY: syn-to-power
$(INPUT_PWR_SYN_DB) syn-to-power: $(HAMMER_D_MK) $(OUTPUT_SYN_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_SYN_DB) -o $(INPUT_PWR_SYN_DB) --obj_dir $(OBJ_DIR) syn_to_power

.PHONY: power-syn
ifeq ($(test),)
power-syn: $(HAMMER_D_MK) $(INPUT_PWR_SYN_DB) $(POWER_WAVEFORM_CONF) $(POWER_TB_CONF)
	rm -rf $(OBJ_DIR)/power-syn-rundir/reports
	$(power_runs_header)
	$(TIME_POWER) $(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) -p $(INPUT_PWR_SYN_DB) -p $(POWER_SYN_CONF) -p $(POWER_WAVEFORM_CONF) -p $(POWER_TB_CONF) --obj_dir $(OBJ_DIR) --power_rundir $(OBJ_DIR)/power-syn-rundir power
	$(call check_joules_report,$(OBJ_DIR)/power-syn-rundir)
endif

#########################################################################################
# Voltus power estimation: post-PAR
#########################################################################################
power_clock_period ?= 20
power_start ?= 0ns
power_end   ?= $(shell awk '/simulation cycles/ {for (i=1;i<NF;i++) if ($$i=="after") print $$(i+1)*$(power_clock_period) "ns"}' $(basename $(power_waveform)).out 2>/dev/null)

POWER_PAR_CONF          ?= $(vlsi_dir)/power-par.yml
POWER_PAR_WAVEFORM_CONF  = $(OBJ_DIR)/power-par-waveform.json

# Voltus/Innovus 23.1 can't read the FSDB 6.4 that VCS writes, so convert to VCD
power_activity = $(if $(filter %.fsdb,$(power_waveform)),$(OBJ_DIR)/power-activity/$(notdir $(basename $(power_waveform))).vcd,$(power_waveform))
define convert_power_waveform
	@test -e $(power_waveform) || (echo "Waveform $(power_waveform) not found; set power_waveform=<path>" && false)
	$(if $(filter %.fsdb,$(power_waveform)),mkdir -p $(OBJ_DIR)/power-activity && fsdb2vcd $(power_waveform) -o $(power_activity).raw -s /$(power_tb_dut) -level 0 > $(OBJ_DIR)/power-activity/fsdb2vcd.log 2>&1 && python3 $(vlsi_dir)/scripts/vcd-fix-ids.py $(power_activity).raw $(power_activity) && rm -f $(power_activity).raw)
endef

$(POWER_PAR_WAVEFORM_CONF): FORCE
	@mkdir -p $(OBJ_DIR)
	@test -n "$(power_end)" || (echo "Could not determine power_end from $(basename $(power_waveform)).out; set power_end=<time>ns" && false)
	$(convert_power_waveform)
	echo '{"power.inputs.database": "$(OBJ_DIR)/par-rundir/$(DESIGN_TOP_MODULE)_FINAL", "power.inputs.waveforms": ["$(power_activity)"], "power.inputs.start_times": ["$(power_start)"], "power.inputs.end_times": ["$(power_end)"]}' > $@

.PHONY: power-par power
ifeq ($(test),)
power-par: $(HAMMER_D_MK) $(INPUT_PWR_PAR_DB) $(POWER_PAR_WAVEFORM_CONF) $(POWER_TB_CONF)
	$(power_runs_header)
	$(TIME_POWER) $(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) -p $(INPUT_PWR_PAR_DB) -p $(POWER_PAR_CONF) -p $(POWER_PAR_WAVEFORM_CONF) -p $(POWER_TB_CONF) --obj_dir $(OBJ_DIR) power
endif

power: power-par

#########################################################################################
# Innovus power report (for comparison with Joules/Voltus)
#########################################################################################
innovus_bin        ?= /share/instsww/cadence/INNOVUS231/bin/innovus
INNOVUS_POWER_TCL  ?= $(vlsi_dir)/innovus-power.tcl
INNOVUS_POWER_DIR   = $(OBJ_DIR)/power-innovus-rundir

.PHONY: power-innovus
power-innovus: $(OUTPUT_PAR_DB)
	$(power_runs_header)
	rm -rf $(INNOVUS_POWER_DIR) && mkdir -p $(INNOVUS_POWER_DIR)
	$(if $(power_waveform),$(convert_power_waveform))
	cd $(INNOVUS_POWER_DIR) && \
	PAR_RUNDIR=$(OBJ_DIR)/par-rundir TOP=$(DESIGN_TOP_MODULE) TB_DUT=$(power_tb_dut) \
	POWER_WAVEFORM=$(if $(power_waveform),$(abspath $(power_activity))) \
	POWER_START=$(power_start) POWER_END=$(power_end) \
	$(TIME_POWER) $(innovus_bin) -stylus -no_gui -batch -files $(INNOVUS_POWER_TCL) > innovus-power.log 2>&1
	@test -n "$$(ls $(INNOVUS_POWER_DIR)/default_activity.*.rpt 2>/dev/null)" || \
	(echo "Innovus did not produce power reports; see $(INNOVUS_POWER_DIR)/innovus-power.log" && false)
	@grep -H '^Total Power:' $(INNOVUS_POWER_DIR)/*.rpt

#########################################################################################
# Benchmark power: make power-rtl|power-syn|power-par test=<name>|all
#########################################################################################
POWER_TESTS_DIR       = $(OBJ_DIR)/power-tests
power_timeout_cycles ?= 5000000
voltus_bin           ?= /share/instsww/cadence/SSV231/bin/voltus
VOLTUS_STATIC_TCL    ?= $(vlsi_dir)/voltus-static.tcl
POWER_PAR_CHECKPOINT ?= $(OBJ_DIR)/par-rundir/$(DESIGN_TOP_MODULE)_FINAL
# The project benchmarks build in short mode. fib and final use the same
# workload in either mode. The imported RISC-V benchmarks build normally.
power_short_tests    := cachetest final fib sum replace
power_size            = $(if $(filter $(1),$(power_short_tests)),short,full)
power_test_list       = $(if $(filter all,$(test)),$(bmark_tests),$(basename $(notdir $(test))))
power_time            = /usr/bin/time -a -o $(POWER_RUNS_CSV) -f "$$(date +%FT%T),$(1),$(DESIGN_TOP_MODULE),$(2),%e,%U,%S,%P,%M,$$(hostname -s),$$(cut -d' ' -f1 /proc/loadavg),$(power_threads)"
power_sim_dir         = $(POWER_TESTS_DIR)/sim-$(1)

ifneq ($(filter power-rtl power-syn power-par,$(MAKECMDGOALS)),)
ifneq ($(filter-out $(bmark_tests),$(power_test_list)),)
$(error Unknown test '$(filter-out $(bmark_tests),$(power_test_list))'; use test=all or one of: $(bmark_tests))
endif
endif

ifneq ($(test),)
.NOTPARALLEL:
power-rtl power-syn power-par: power-%: power-sim-%
	$(power_runs_header)
	@for t in $(power_test_list); do $(MAKE) --no-print-directory power-test-$* power_test=$$t test= || exit 1; done
	@awk -F, -v t="$(power_test_list)" 'BEGIN {n = split(t, a, " "); for (i = 1; i <= n; i++) want[a[i]] = 1} NR > 1 && ($$1 in want) {printf "  %-10s %-5s %9s cycles  %-30s %8.3f mW\n", $$1, $$2, $$3, $$4, $$5; s[$$4] += log($$5); c[$$4]++} END {for (v in s) printf "  geomean of %d tests, %s: %.3f mW\n", c[v], v, exp(s[v] / c[v])}' $(POWER_TESTS_DIR)/$*/summary.csv
endif

.PHONY: power-sim-rtl power-sim-syn power-sim-par power-test-rtl power-test-syn power-test-par
power-sim-rtl: $(HAMMER_D_MK)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) $(call p_args,$(DESIGN_SIM_RTL_CONF)) --obj_dir $(OBJ_DIR) --sim_rundir $(call power_sim_dir,rtl) sim
power-sim-syn: $(HAMMER_D_MK) $(INPUT_SIM_GL_SYN_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) $(call p_args,$(DESIGN_SIM_GL_SYN_CONF)) -p $(INPUT_SIM_GL_SYN_DB) --obj_dir $(OBJ_DIR) --sim_rundir $(call power_sim_dir,syn) sim
POWER_SIM_CLOCK_CONF = $(OBJ_DIR)/power-sim-clock.json
power-sim-par: $(HAMMER_D_MK) $(INPUT_SIM_GL_PAR_DB)
	$(if $(power_sim_clock_period),echo '{"project.sim_clock_period": "$(power_sim_clock_period)"}' > $(POWER_SIM_CLOCK_CONF))
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) $(call p_args,$(DESIGN_SIM_GL_PAR_CONF)) -p $(INPUT_SIM_GL_PAR_DB) $(if $(power_sim_clock_period),-p $(POWER_SIM_CLOCK_CONF)) --obj_dir $(OBJ_DIR) --sim_rundir $(call power_sim_dir,par) sim

pt_dir  = $(POWER_TESTS_DIR)/$*
pt_size = $(call power_size,$(power_test))
pt_hex  = $(tests_bmark_dir)/$(pt_size)/$(power_test).hex
pt_wave = $(pt_dir)/$(power_test).fsdb
pt_out  = $(pt_dir)/$(power_test).out

define power_test_sim
	@mkdir -p $(pt_dir)
	$(MAKE) --no-print-directory -C $(tests_bmark_dir) $(patsubst $(tests_bmark_dir)/%,%,$(pt_hex)) > /dev/null
	@for p in $(pt_hex) $(pt_wave); do [ $${#p} -le 128 ] || { echo "$$p: the test harness truncates paths over 128 characters"; exit 1; }; done
	rm -f $(pt_wave) $(pt_out)
	cd $(call power_sim_dir,$*) && $(call power_time,power-$*:sim,$(pt_wave)) ./simv -q +ntb_random_seed_automatic $(if $(pt_wave),+fsdbfile=$(pt_wave)) +max-cycles=$(power_timeout_cycles) +loadmem=$(pt_hex) 2> $(pt_out) > $(pt_dir)/$(power_test).sim.log
	@grep -Eq '^\*\*\* PASSED \*\*\* .* after [1-9][0-9]* simulation cycles$$' $(pt_out) && ! grep -q '^\*\*\* FAILED \*\*\*' $(pt_out) || { echo "$(power_test) did not pass; see $(pt_out)"; exit 1; }
endef

power_record = f=$(pt_dir)/summary.csv; c=$$(grep -o 'after [0-9]* simulation cycles' $(pt_out) | awk '{print $$2}'); \
	{ echo test,size,cycles,view,total_mw; grep -sv -e '^test,' -e '^$(power_test),' $$f; for r in $$rows; do echo "$(power_test),$(pt_size),$$c,$$r"; done; } > $$f.tmp && mv $$f.tmp $$f

power-test-rtl power-test-syn: power-test-%:
	$(power_test_sim)
	$(MAKE) --no-print-directory power-$* test= power_waveform=$(pt_wave)
	cp $(OBJ_DIR)/power-$*-rundir/reports/$(power_test).power.rpt $(pt_dir)/
	@rows="joules,$$(awk '/Subtotal/ {print $$5}' $(pt_dir)/$(power_test).power.rpt)"; $(power_record)

power-test-par: power-test-%:
	$(power_test_sim)
	cd $(pt_dir) && $(call power_time,power-par:fsdb2saif,$(pt_wave)) fsdb2saif $(pt_wave) -s /$(power_tb_dut) -o $(power_test).raw.saif > $(power_test).fsdb2saif.log 2>&1
	python3 $(vlsi_dir)/scripts/saif-fold-ig.py $(pt_dir)/$(power_test).raw.saif $(pt_dir)/$(power_test).saif && rm $(pt_dir)/$(power_test).raw.saif
	rm -rf $(pt_dir)/$(power_test).voltus && mkdir -p $(pt_dir)/$(power_test).voltus
	cd $(pt_dir)/$(power_test).voltus && PAR_RUNDIR=$(OBJ_DIR)/par-rundir TOP=$(DESIGN_TOP_MODULE) POST_ROUTE_DB=$(POWER_PAR_CHECKPOINT) TB_DUT=$(power_tb_dut) SAIF=$(pt_dir)/$(power_test).saif THREADS=$(power_threads) \
	  $(call power_time,power-par:voltus-static,$(pt_wave)) $(voltus_bin) -stylus -no_gui -batch -files $(VOLTUS_STATIC_TCL) > voltus.stdout 2>&1
	@ls -d $(pt_dir)/$(power_test).voltus/static.* > /dev/null 2>&1 || { echo "Voltus did not produce power reports; see $(pt_dir)/$(power_test).voltus/voltus.stdout"; exit 1; }
	@grep -m1 'Total annotation coverage' $(pt_dir)/$(power_test).voltus/voltus.stdout
	@rows=$$(for d in $(pt_dir)/$(power_test).voltus/static.*; do echo "$${d##*/static.},$$(grep -h 'Total Power:' $$d/*.rpt | awk '{print $$3}')"; done); $(power_record)

# FOM cycles come from riscv_top RTL on the core. Power uses the post-route simulator.
.PHONY: fom-benchmarks fom-sim-rtl fom-cycles fom-cycles-rtl
fom-benchmarks:
	@echo $(foreach benchmark,$(bmark_tests),$(benchmark):$(call power_size,$(benchmark)))

fom-sim-rtl: $(HAMMER_D_MK)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) $(call p_args,$(DESIGN_SIM_RTL_CONF)) --obj_dir $(OBJ_DIR) --sim_rundir $(call power_sim_dir,rtl) sim

fom-cycles: fom-sim-rtl
	$(power_runs_header)
	@for t in $(bmark_tests); do $(MAKE) --no-print-directory fom-cycles-rtl power_test=$$t test= || exit 1; done

fom-cycles-rtl: pt_dir = $(POWER_TESTS_DIR)/rtl-full
fom-cycles-rtl: pt_size = full
fom-cycles-rtl: pt_wave =
fom-cycles-rtl: power_timeout_cycles = $(bmark_timeout_cycles)
fom-cycles-rtl: fom-cycles-%:
	$(power_test_sim)

#########################################################################################
# Synthesis
#########################################################################################

.PHONY: syn
$(OUTPUT_SYN_DB) syn: $(HAMMER_D_MK) $(DESIGN_SYN_CONF) | $(CHIP_SETUP)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) $(call p_args,$(DESIGN_SYN_CONF)) --obj_dir $(OBJ_DIR) syn

#########################################################################################
# Synthesis to PAR
#########################################################################################

.PHONY: syn-to-par
$(INPUT_PAR_DB) syn-to-par: $(HAMMER_D_MK) $(OUTPUT_SYN_DB) $(DESIGN_PAR_CONF)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_SYN_DB) $(call p_args,$(DESIGN_SYN_CONF)) $(call p_args,$(DESIGN_PAR_CONF)) -o $(INPUT_PAR_DB) --obj_dir $(OBJ_DIR) syn_to_par

#########################################################################################
# Synthesis to Sim
#########################################################################################

.PHONY: syn-to-sim
$(INPUT_SIM_GL_SYN_DB) syn-to-sim: $(HAMMER_D_MK) $(OUTPUT_SYN_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_SYN_DB) -o $(INPUT_SIM_GL_SYN_DB) --obj_dir $(OBJ_DIR) syn_to_sim

#########################################################################################
# PAR
#########################################################################################

.PHONY: par par-ready
par_inputs = $(HAMMER_D_MK) $(INPUT_PAR_DB) $(if $(CHIP_SETUP),io/chip.io)

ifeq ($(PAR_LOCK_HELD),1)
$(OUTPUT_PAR_DB) par: $(par_inputs) | $(CHIP_SETUP)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(SRAM_CONF) -p $(INPUT_PAR_DB) --obj_dir $(OBJ_DIR) par
	@f=$(OBJ_DIR)/par-rundir/routing-drc.rpt; [ ! -f $$f ] || echo "Innovus DRC: $$(grep -hoE 'Total Violations : [0-9]+|No DRC violations' $$f) ($$f)"

par-ready:
	@if [ ! -f "$(OUTPUT_PAR_DB)" ]; then $(MAKE) --no-print-directory "$(OUTPUT_PAR_DB)"; fi
else
# Lock before building prerequisites for explicit PAR and FOM requests.
par par-ready:
	@mkdir -p "$(OBJ_DIR)"
	flock "$(OBJ_DIR)/.par.lock" $(MAKE) --no-print-directory PAR_LOCK_HELD=1 $@

$(OUTPUT_PAR_DB): $(par_inputs) | $(CHIP_SETUP)
	flock "$(OBJ_DIR)/.par.lock" $(MAKE) --no-print-directory PAR_LOCK_HELD=1 "$@"
endif

#########################################################################################
# PAR to DRC
#########################################################################################

.PHONY: par-to-drc
$(INPUT_DRC_DB) par-to-drc: $(HAMMER_D_MK) $(OUTPUT_PAR_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_PAR_DB) -o $(INPUT_DRC_DB) --obj_dir $(OBJ_DIR) par_to_drc

#########################################################################################
# PAR to LVS
#########################################################################################

.PHONY: par-to-lvs
$(INPUT_LVS_DB) par-to-lvs: $(HAMMER_D_MK) $(OUTPUT_PAR_DB) $(DESIGN_LVS_CONF)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_PAR_DB) $(call p_args,$(DESIGN_LVS_CONF)) -o $(INPUT_LVS_DB) --obj_dir $(OBJ_DIR) par_to_lvs

#########################################################################################
# PAR to Sim
#########################################################################################

.PHONY: par-to-sim
$(INPUT_SIM_GL_PAR_DB) par-to-sim: $(HAMMER_D_MK) $(OUTPUT_PAR_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_PAR_DB) -o $(INPUT_SIM_GL_PAR_DB) --obj_dir $(OBJ_DIR) par_to_sim

#########################################################################################
# Sim to Power
#########################################################################################

.PHONY: sim-to-power
$(INPUT_PWR_SIM_GL_DB) sim-to-power: $(HAMMER_D_MK)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_SIM_DB) -o $(INPUT_PWR_SIM_GL_DB) --obj_dir $(OBJ_DIR) sim_to_power

#########################################################################################
# PAR to Power
#########################################################################################

.PHONY: par-to-power
$(INPUT_PWR_PAR_DB) par-to-power: $(HAMMER_D_MK) $(OUTPUT_PAR_DB)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(OUTPUT_PAR_DB) -o $(INPUT_PWR_PAR_DB) --obj_dir $(OBJ_DIR) par_to_power

#########################################################################################
# DRC
#########################################################################################

.PHONY: drc
drc: $(INPUT_DRC_DB) $(CHIP_SETUP)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(INPUT_DRC_DB) --obj_dir $(OBJ_DIR) drc

#########################################################################################
# LVS
#########################################################################################

.PHONY: lvs
lvs: $(INPUT_LVS_DB) $(CHIP_SETUP)
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) -p $(INPUT_LVS_DB) $(call p_args,$(DESIGN_LVS_CONF)) --obj_dir $(OBJ_DIR) lvs

#########################################################################################
# Redo Synthesis
#########################################################################################

redo-syn: $(HAMMER_D_MK)
	$(MAKE) -f $(HAMMER_D_MK) redo-syn

#########################################################################################
# Redo PAR
#########################################################################################

redo-par: $(HAMMER_D_MK)
	$(MAKE) -f $(HAMMER_D_MK) redo-par

#########################################################################################
# SRAM Compiler
#########################################################################################

.PHONY: srams
$(SRAM_CONF) srams:
	$(HAMMER_EXEC) -e $(ENV_YML) -p $(TECH_CONF) $(call p_args,$(DESIGN_SYN_CONF)) $(call p_args,$(DESIGN_PAR_CONF)) --obj_dir $(OBJ_DIR) sram_generator
	cp output.json $(SRAM_CONF)

#########################################################################################
# general cleanup rule
#########################################################################################
# Don't remove the extracted PDK dir, otherwise we have to build it again
.PHONY: clean
clean:
	rm -rf $(HAMMER_D_MK) $(OBJ_DIR)/*rundir $(OBJ_DIR)/*.json hammer-vlsi*.log __pycache__ output.json *_output
