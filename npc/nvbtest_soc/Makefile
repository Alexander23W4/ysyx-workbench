# ysyxSoC + NVBoard

# 顶层用的是 ysyxSoC/build/ysyxSoCFull.v 里的 ysyxSoCFull,
# CPU 是 NPC 的 ysyx_26040135, 外设(UART16550/PS2/VGA/GPIO/SPI flash/PSRAM/SDRAM)
# 都在 ysyxSoC/perip 下面。源文件用相对路径引用。

#   make            # 编译
#   make run        # 跑 [IMAGE=...]


TOPNAME = ysyxSoCFull
NXDC_FILES = constr/top.nxdc

YSYXSOC = ../../ysyxSoC


VERILATOR = verilator
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--timescale "1ns/1ns" --no-timing --autoflush \
				-Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -Wno-VARHIDDEN \
				-Wno-TIMESCALEMOD -Wno-MULTITOP -Wno-fatal

VERILATOR_CFLAGS += -DSIM

# CI测试的时候, 开启下面这一行, 避免uart的tx(tfifo)里面的$write()也向stdout输出造成和CI的nvboard环境重复输出
VERILATOR_CFLAGS += -DNVBOARD_UART_STDIO


BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

default: $(BIN)

$(shell mkdir -p $(BUILD_DIR))


# ---- 约束文件 constr/top.nxdc -> auto_bind.cpp ----
SRC_AUTO_BIND = $(abspath $(BUILD_DIR)/auto_bind.cpp)
$(SRC_AUTO_BIND): $(NXDC_FILES)
	python3 $(NVBOARD_HOME)/scripts/auto_pin_bind.py $^ $@


# ---- RTL: ysyxSoCFull(顶层) + NPC CPU + ysyxSoC 的各个外设 ----
SOC_TOP=$(YSYXSOC)/build/ysyxSoCFull.v
$(SOC_TOP):
	$(MAKE) -C $(YSYXSOC) verilog

CPU_RTL := $(NPC_HOME)/build/ysyx_26040135.v

VSRCS  = $(SOC_TOP)
VSRCS += $(CPU_RTL)
VSRCS += $(shell find $(YSYXSOC)/perip -type f \( -name "*.v" -o -name "*.sv" \))


# ---- C++: 自己的仿真主程序 + auto_bind (+ NVBoard 的静态库  nvboard archive .a) ----
CSRCS  = $(abspath ./csrc/main.cpp)
CSRCS += $(abspath ./csrc/mem.cpp)
CSRCS += $(SRC_AUTO_BIND)


# NVBoard 的编译规则 / 链接参数
include $(NVBOARD_HOME)/scripts/nvboard.mk

# verilator 的 include 路径:
INCFLAGS = $(addprefix -I, $(INC_PATH)) \
           -I$(NPC_HOME) \
           -I$(YSYXSOC)/perip/uart16550/rtl \
           -I$(YSYXSOC)/perip/spi/rtl

CXXFLAGS += $(INCFLAGS) -DTOP_NAME="\"V$(TOPNAME)\""

# 因为要用npc/build的整合版本cpu, 所以要重新跑 npc 的 make verilog 构建
CPU_RTL_INPUTS := $(shell find "$(NPC_HOME)/vsrc" -type f \
    \( -name '*.v' -o -name '*.sv' -o -name '*.vh' -o -name '*.svh' \))

$(CPU_RTL): $(NPC_HOME)/Makefile $(CPU_RTL_INPUTS)
	$(MAKE) -C "$(NPC_HOME)" verilog
	@test -s "$@"

$(BIN): $(VSRCS) $(CSRCS) $(NVBOARD_ARCHIVE) Makefile
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(INCFLAGS) \
		$(VSRCS) $(CSRCS) $(NVBOARD_ARCHIVE) \
		$(addprefix -CFLAGS , $(CXXFLAGS)) $(addprefix -LDFLAGS , $(LDFLAGS)) \
		--Mdir $(OBJ_DIR) --exe -o $(abspath $(BIN))

all: default

run: $(BIN)
	$^ $(IMAGE)

clean:
	rm -rf $(BUILD_DIR)

.PHONY: default all clean run
