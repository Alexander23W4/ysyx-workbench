
SOC_TOP = ../ysyxSoC/build/ysyxSoCFull.v
$(SOC_TOP):
	$(MAKE) -C ../ysyxSoC -B verilog

SOURCES = $(SOC_TOP)
SOURCES += $(filter-out ./vsrc/dpi-f.sv,$(shell find ./vsrc -type f \( -name "*.v" -o -name "*.sv" \) | sort))
SOURCES += $(shell find ../ysyxSoC/perip -name "*.v" -o -name "*.sv") 
CPP_SRC = $(shell find ./csrc -type f \( -name "*.c" -o -name "*.cpp" \) -print)
INC_DIRS   =-I./include -I./include/sub
INC_SOURCES=-CFLAGS "$(INC_DIRS)"
GDB_INC_SOURCES=-CFLAGS "-g $(INC_DIRS)"



SOURCES_M = $(SOC_TOP)
SOURCES_M += $(filter-out ./vsrc_m/dpi-f.sv,$(shell find ./vsrc_m -type f \( -name "*.v" -o -name "*.sv" \) | sort))
SOURCES_M += $(shell find ../ysyxSoC/perip -name "*.v" -o -name "*.sv") 
CPP_SRC_M = $(shell find ./csrc_m -type f \( -name "*.c" -o -name "*.cpp" \) -print)
INC_DIRS_M =-I./include_m -I./include_m/sub
INC_SOURCES_M=-CFLAGS "$(INC_DIRS_M)"
GDB_INC_SOURCES_M=-CFLAGS "-g $(INC_DIRS_M)"



SOURCES_S = $(SOC_TOP)
SOURCES_S += ./_syn_rtl/ysyx_26040135.v
SOURCES_S += ./vsrc/difftest_top.v
SOURCES_S += $(shell find ./vsrc/ref -type f \( -name "*.v" -o -name "*.sv" \) | sort)
SOURCES_S += $(shell find ../ysyxSoC/perip -name "*.v" -o -name "*.sv")


# 注意这里是不带-CFLAGS的-I, 应对的是rtl代码里面的`include, 而带-CFLAGS对应的是c文件的#include头文件
# 即便SOURCES用find递归搜索../ysyxSoC/perip路径已经包含了下面这些文件, 但是还是要显式包含
# 由于同样`include的dpi-f.sv是写的完整的相对路径`include "vsrc/dpi-f.sv", 所以不需要-I额外传递
PERIP_SRC = -I../ysyxSoC/perip/uart16550/rtl -I../ysyxSoC/perip/spi/rtl

USE_M=0

ifeq ($(USE_M),2)
MODE_SOURCES  = $(SOURCES_S)
MODE_CPP_SRC  = $(CPP_SRC)
MODE_INC      = $(INC_SOURCES)
MODE_INC_DIRS = $(INC_DIRS)
MODE_GDB_INC  = $(GDB_INC_SOURCES)
MODE_VSRC_DIR = ./_syn_rtl
TOP_MODULE   := difftest_top
else ifeq ($(USE_M),1)
MODE_SOURCES  = $(SOURCES_M)
MODE_CPP_SRC  = $(CPP_SRC_M)
MODE_INC      = $(INC_SOURCES_M)
MODE_INC_DIRS = $(INC_DIRS_M)
MODE_GDB_INC  = $(GDB_INC_SOURCES_M)
MODE_VSRC_DIR = ./vsrc_m
TOP_MODULE   := ysyxSoCFull
else
MODE_SOURCES  = $(SOURCES)
MODE_CPP_SRC  = $(CPP_SRC)
MODE_INC      = $(INC_SOURCES)
MODE_INC_DIRS = $(INC_DIRS)
MODE_GDB_INC  = $(GDB_INC_SOURCES)
MODE_VSRC_DIR = ./vsrc
TOP_MODULE   := difftest_top
endif


# branschsim, cachesim, trace的文件都用多周期cpu的verilator环境生成
ifeq ($(USE_M),1)
TRACE_CFLAGS = -CFLAGS '-DPC_ITRACE_FILE=\"$(NPC_HOME)/build_rsrc/pc_itrace.txt\"' \
               -CFLAGS '-DBTRACE_FILE=\"$(NPC_HOME)/build_rsrc/btrace.txt\"' \
               -CFLAGS '-DI_RING_BUF_LOGFILE=\"$(NPC_HOME)/build_rsrc/i_ring_buf_log.txt\"'
else
TRACE_CFLAGS =
endif

# ------------------------------------------------------------------------------------------------------

# 需要Makefile传入RTL/仿真环境的参数
ICACHE_LINE_BYTES ?= 16
ICACHE_LINE_AMT   ?= 8
SIM = 1
DIFF_TEST_ENABLE=0

# ------------------------------------------------------------------------------------------------------

# Verilator basic setup
# for WARNING_IGNORE_FLAG : -Wno-xxx
# --cc	把 Verilog RTL 转换成 C++ 仿真模型。
# --exe	生成用于构建可执行程序的规则，把生成的模型和你提供的 C++ 源文件一起编译、链接. main.cpp 提供 main()
# --build	让 Verilator 自动调用 make，实际完成编译和链接
# Verilator 需要确定从哪个 RTL 模块开始搭建仿真模型. 如果输入里只有一个没被其他模块实例化的模块，它可以自动把那个模块当顶层
# --top-module 的作用是把这个选择显式写下来，尤其是输入里有多个候选顶层时
# --no-timing	关闭 Verilog 的延迟调度支持，比如 #5 这样的延迟
# --autoflush	RTL 每次执行 $display 或 $fdisplay 后立即刷新输出缓冲
# --prefix 是给rtl生成的 C++ 模型命名, 所有的仿真使用的C++模型类统一命名为Vtop
# --LDFLAGS 这里让链接器链接verilator仿真环境里面用到的系统仓库, Capstone, Readline

VERILATOR=verilator
CPP_FLAGS=--cc --exe --build
DEFAULT_FLAGS=-Wall -j --timescale "1ns/1ns" --no-timing --autoflush
TOP_SEL=--top-module $(TOP_MODULE)
TOP_PREFIX=--prefix Vtop
WARNING_IGNORE_FLAG=-Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -Wno-VARHIDDEN -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTITOP
LINK_FLAGS=--LDFLAGS "-lcapstone -lreadline"
STATIC_CHECK_FLAG=--lint-only

# Include search paths for verilator (vsrc and perip RTL includes)
INCLUDE_PATHS=-I./vsrc -I../ysyxSoC/perip/uart16550/rtl -I../ysyxSoC/perip/spi/rtl
OBJ_DIR=./obj_dir

DEFAULT_FLAGS += -DICACHE_LINE_BYTES=$(ICACHE_LINE_BYTES) -DICACHE_LINE_AMT=$(ICACHE_LINE_AMT)

ifneq ($(SIM),0)
DEFAULT_FLAGS += -DSIM
endif

DIFF_DEFINE = -DDIFFTEST=$(DIFF_TEST_ENABLE)

NPC_EXE=$(NPC_HOME)/obj_dir/Vtop
ARGS=$(IMAGE).bin
# 其他args, 这里给多周期cpu的verilator环境传-b
ARGS+=-b


fasts: $(SOC_TOP)
	@mkdir -p $(NPC_HOME)/build_rsrc
	$(VERILATOR) $(CPP_FLAGS) $(DEFAULT_FLAGS) $(TOP_SEL) $(TOP_PREFIX) $(WARNING_IGNORE_FLAG) \
	$(PERIP_SRC) $(MODE_SOURCES) $(MODE_CPP_SRC) $(MODE_INC) -CFLAGS "$(DIFF_DEFINE)" $(TRACE_CFLAGS) \
	$(LINK_FLAGS)

npc-gdb: $(SOC_TOP)
	@mkdir -p $(NPC_HOME)/build_rsrc
	$(VERILATOR) $(CPP_FLAGS) $(DEFAULT_FLAGS) $(TOP_SEL) $(TOP_PREFIX) $(WARNING_IGNORE_FLAG) \
	$(PERIP_SRC) $(MODE_SOURCES) $(MODE_CPP_SRC) $(MODE_GDB_INC) -CFLAGS "$(DIFF_DEFINE)" $(TRACE_CFLAGS) \
	$(LINK_FLAGS)

static: $(SOC_TOP)
	$(VERILATOR) $(STATIC_CHECK_FLAG) $(DEFAULT_FLAGS) $(WARNING_IGNORE_FLAG) $(INCLUDE_PATHS) \
		$(filter-out $(MODE_VSRC_DIR)/dpi-f.sv,$(MODE_SOURCES)) 


clean_npc:
	rm -rf $(OBJ_DIR) 
	rm -rf $(NPC_HOME)/build_rsrc/*

clean_obj:
	rm -rf $(OBJ_DIR)



# debug波形
WAVE_GEN_FLAG=--trace
WAVE_GEN=gtkwave

WAVE_FILE  ?= wave.vcd
WAVE_START ?= 1664000
WAVE_END   ?= 1665000
WAVE_HALF_PERIOD ?= 1

GTKW_FILE  ?= wave.gtkw
RC_FILE=./trace.rc

ifeq ($(origin AM_SRCS), undefined)
trace: clean_obj $(SOC_TOP)
	@echo "================================= TRACE (NPC) ====================================="
	@echo "[TRACE] IMAGE = $(IMAGE)"
	@mkdir -p $(NPC_HOME)/build_rsrc
	$(VERILATOR) $(CPP_FLAGS) $(DEFAULT_FLAGS) $(TOP_SEL) $(TOP_PREFIX) $(WARNING_IGNORE_FLAG) $(WAVE_GEN_FLAG) \
	$(PERIP_SRC) $(MODE_SOURCES) $(MODE_CPP_SRC) \
	-CFLAGS "-DWAVE_TRACE=1 $(DIFF_DEFINE) $(MODE_INC_DIRS)" \
	$(TRACE_CFLAGS) \
	--LDFLAGS "-lcapstone -lreadline -lSDL2"
	WAVE_FILE=$(WAVE_FILE) WAVE_START=$(WAVE_START) WAVE_END=$(WAVE_END) WAVE_HALF_PERIOD=$(WAVE_HALF_PERIOD) \
	$(OBJ_DIR)/Vtop $(ARGS)
	@python3 ./scripts/gtkw_persist.py $(WAVE_FILE) $(GTKW_FILE)
	$(WAVE_GEN) $(WAVE_FILE) $(GTKW_FILE) $(RC_FILE) -7
endif


# perf, 仅用于多周期cpu
# make perf 要自己去编 AM 那边的 benchmark, 需要一个交叉编译器前缀
CROSS_COMPILE ?= riscv64-linux-gnu-
PERF_BENCH    ?= ../am-kernels/benchmarks/microbench
PERF_MAINARGS ?= test
PERF_NAME     ?= $(notdir $(PERF_BENCH))
PERF_IMAGE    ?= $(PERF_BENCH)/build/$(PERF_NAME)-riscv32e-ysyxsoc
PERF_DESC     ?= $(PERF_NAME)(mainargs=$(if $(PERF_MAINARGS),$(PERF_MAINARGS),空))

ifeq ($(origin AM_SRCS), undefined)
perf: clean_obj
	@echo "==================== NPC PERF ===================="
	$(MAKE) -C $(PERF_BENCH) ARCH=riscv32e-ysyxsoc CROSS_COMPILE=$(CROSS_COMPILE) \
		mainargs=$(PERF_MAINARGS) insert-arg
	$(MAKE) fasts -B
	./obj_dir/Vtop $(PERF_IMAGE).bin -b > $(OBJ_DIR)/perf.log 2>&1 || true
	@python3 scripts/perf-report.py $(OBJ_DIR)/perf.log \
		"$$(git -C .. rev-parse --short HEAD)$$(test -n "$$(git -C .. status --porcelain -uno)" && echo '+dirty')" \
		"$(PERF_DESC)"
endif


# 整合cpu, 并且同步到几个地方.  供综合, iverilog仿真和CI测试使用
SYN_SRCS = vsrc/ysyx_26040135.v \
           vsrc/pipeline/_IFU.v \
           vsrc/pipeline/_IDU.v \
           vsrc/pipeline/_EXU.v \
           vsrc/pipeline/_LSU.v \
           vsrc/pipeline/_WBU.v \
           vsrc/dbg_register.v \
           vsrc/compo/icache.v \
           vsrc/compo/clint.v \
           vsrc/compo/xbar.v

ssyn:
	@mkdir -p _syn_rtl
	@: > _syn_rtl/ysyx_26040135.v
	@for f in $(SYN_SRCS); do \
	    echo "/* ==================== $$f ==================== */" >> _syn_rtl/ysyx_26040135.v; \
	    cat $$f >> _syn_rtl/ysyx_26040135.v; \
	    echo "" >> _syn_rtl/ysyx_26040135.v; \
	done
	@cp _syn_rtl/ysyx_26040135.v ../yosys-sta1/example3/ysyx_26040135.v
	@cp -f _syn_rtl/ysyx_26040135.v ../yosys-sta1/_iverilog_sim/ysyx_26040135.v


# =====================================================================================================
# CI支持:

ci_clean:
	rm -rf ./build

verilog: ci_clean ssyn
	@mkdir -p ./build
	@cp _syn_rtl/ysyx_26040135.v ./build/ysyx_26040135.v


IVERILOG        ?= iverilog
VVP             ?= vvp

# iverilog用riscv32e-npc的am环境编译的代码, 全部不集成soc, 所以这里传入 NPC-SIM, 让cpu从复位到0x80000000
# 这里也不会传SIM, 所以不会verilator仿真相关的rtl代码(性能计数器等)不会触发
IVERILOG_FLAGS  ?= -g2012 -Wall -DNPC_SIM

TOP             ?= top
HEX             ?= ./build/ram_init.hex

IVERILOG_SRCS   ?= ./build/top.v ./build/ram.v
IVERILOG_NETLIST_SRCS= ./build/top_netlist.v ./build/ram.v

YOSYS_HOME=../yosys-sta1

NETLIST ?= $(YOSYS_HOME)/result/ysyx_26040135-500MHz/ysyx_26040135.netlist.v
CELLS ?= $(YOSYS_HOME)/pdk/nangate45/sim/cells.v

iverilog: verilog
	@cp -f ../yosys-sta1/_iverilog_sim/top.v ../yosys-sta1/_iverilog_sim_net/top_netlist.v \
			../yosys-sta1/_iverilog_sim/ram.v build/  
	@mkdir -p build/result
	@python3 scripts/bin2hex.py $(IMG) $(HEX)

# make -C npc sim-iverilog IMG=xxx   这里输入的IMG是用riscv32e-npc的am环境生成的, 程序起始地址是0x80000000, 
sim-iverilog: iverilog
	$(IVERILOG) $(IVERILOG_FLAGS) -Ptop.MEM_FILE='"$(HEX)"' -o ./build/result/npc.vvp -s $(TOP) $(IVERILOG_SRCS) ./build/ysyx_26040135.v
	$(VVP) ./build/result/npc.vvp

# 在执行网表仿真之前, 先更新网表
netlist: iverilog
	@cp -f build/ysyx_26040135.v $(YOSYS_HOME)/example3/ysyx_26040135.v
	@$(MAKE) -C $(YOSYS_HOME) syn IVERILOG_SYN=3

# 如果用户使用sim-iverilog-netlist的时候没给NETLIST, 则调用构建目标"netlist"来生成
ifeq ($(origin NETLIST),command line)
NETLIST_DEP := iverilog
else
NETLIST_DEP := netlist
endif

# make -C npc sim-iverilog-netlist IMG=xxx [NETLIST=yyy] [CELLS=zzz]
sim-iverilog-netlist: $(NETLIST_DEP)
	$(IVERILOG) $(IVERILOG_FLAGS) -Ptop.MEM_FILE='"$(HEX)"' -o ./build/result/npc.vvp -s $(TOP) $(IVERILOG_NETLIST_SRCS) $(NETLIST) $(CELLS)
	$(VVP) ./build/result/npc.vvp


.PHONY: all binary trace perf fast clean run top clean_obj ssyn verilog


# ⭐: find ./vsrc -type f \( -name "*.v" -o -name "*.sv" \) -print







