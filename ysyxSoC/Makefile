.DEFAULT_GOAL := verilog

V_FILE_GEN   = build/ysyxSoCTop.sv
V_FILE_FINAL = build/ysyxSoCFull.v
SCALA_FILES = $(shell find src/ -name "*.scala")
NPC_MODULE := ysyx_26040135

# Firtool version
FIRTOOL_VERSION = 1.105.0
FIRTOOL_PATCH_DIR = $(shell pwd)/patch/firtool

$(V_FILE_FINAL): $(SCALA_FILES)
# Replace firtool with a newer version
# TODO: This can be removed after chisel publishes a new version
	@./patch/update-firtool.sh $(FIRTOOL_VERSION) $(FIRTOOL_PATCH_DIR)
	CHISEL_FIRTOOL_PATH=$(FIRTOOL_PATCH_DIR)/firtool-$(FIRTOOL_VERSION)/bin \
	mill -i ysyxsoc.runMain ysyx.Elaborate --target-dir $(@D)
	mv $(V_FILE_GEN) $@
	sed -i -e 's/_\(aw\|ar\|w\|r\|b\)_\(\|bits_\)/_\1/g' $@
	sed -i '/firrtl_black_box_resource_files.f/, $$d' $@

# SDRAM 位扩展
	sed -i -e 's|^                sdram_bundle_dqm,|  output [3:0]  sdram_bundle_dqm,|' \
	       -e 's|inout  \[15:0\] sdram_bundle_dq|inout  [31:0] sdram_bundle_dq|' \
	       -e 's|^                sdram_dqm,|  output [3:0]  sdram_dqm,|' \
	       -e 's|inout  \[15:0\] sdram_dq|inout  [31:0] sdram_dq|' \
	       -e 's|wire \[1:0\]  _asic_sdram_dqm;|wire [3:0] _asic_sdram_dqm;|' \
	       -e 's|wire \[15:0\] _dq_wire;|wire [31:0] _dq_wire;|' $@

# SDRAM 字扩展
	@grep -q 'sdram_sel' $@ || sed -i \
	    -e 's|^\(  inout  \[31:0\] sdram_bundle_dq\)\([[:space:]].*\)$$|\1,\2\n  output        sdram_bundle_sel|' \
	    -e 's|^\(    \.sdram_dq[[:space:]]*(sdram_bundle_dq)\)$$|\1,\n    .sdram_sel        (sdram_bundle_sel)|' \
	    -e 's|^\(  output \[3:0\]  sdram_dqm,\)\([[:space:]].*\)$$|\1\2\n  output        sdram_sel,|' \
	    -e 's|^\(    \.sdram_bundle_dq[[:space:]]*(sdram_dq)\)$$|\1,\n    .sdram_bundle_sel      (sdram_sel)|' \
	    -e 's|^\(  wire \[3:0\] _asic_sdram_dqm;.*\)$$|\1\n  wire        _asic_sdram_sel;|' \
	    -e 's|^\(    \.sdram_dq   (_dq_wire),\)$$|\1\n    .sdram_sel  (_asic_sdram_sel),|' \
	    -e 's|^\(    \.dq  (_dq_wire)\)$$|\1,\n    .sel (_asic_sdram_sel)|' $@

verilog: $(V_FILE_FINAL)
# Limit the generated AXI SDRAM decode to the two 64 MiB ranks.
# Run on cached RTL as well as newly generated RTL.
	@if grep -q '^[[:space:]]*sdram_top_axi[[:space:]]' "$<"; then \
	    if grep -Eq 'request(AR|AW)IO_0_1 = [{]_request(AR|AW)IO_T_11' "$<"; then \
	        sed -i -E \
	            -e "/^module AXI4Xbar[(]/,/^endmodule/ s|^([[:blank:]]*wire[[:blank:]]+requestARIO_0_1 = )[{]_requestARIO_T_11[^;]*;|\1auto_anon_in_araddr[31:27] == 5'h14;|" \
	            -e "/^module AXI4Xbar[(]/,/^endmodule/ s|^([[:blank:]]*wire[[:blank:]]+requestAWIO_0_1 = )[{]_requestAWIO_T_11[^;]*;|\1auto_anon_in_awaddr[31:27] == 5'h14;|" "$<" || exit 1; \
	    fi; \
	    grep -Fq "requestARIO_0_1 = auto_anon_in_araddr[31:27] == 5'h14;" "$<" && \
	    grep -Fq "requestAWIO_0_1 = auto_anon_in_awaddr[31:27] == 5'h14;" "$<" || { \
	        echo "Cannot locate the generated AXI SDRAM address decode" >&2; exit 1; \
	    }; \
	fi

# 每次 make verilog 都检查 CPU 实例，包括复用已生成的 Verilog 时。
# 只替换 cpu 实例的模块类型，保留实例名 cpu。
	@if ! grep -Eq '^[[:blank:]]*$(NPC_MODULE)[[:blank:]]+cpu[[:blank:]]*[(]' "$<"; then \
	    sed -i -E 's/^([[:blank:]]*)ysyx_[[:digit:]]{8}([[:blank:]]+cpu[[:blank:]]*[(])/\1$(NPC_MODULE)\2/' "$<" || exit 1; \
	fi
	@grep -Eq '^[[:blank:]]*$(NPC_MODULE)[[:blank:]]+cpu[[:blank:]]*[(]' "$<" || { \
	    echo "Cannot locate NPC instance $(NPC_MODULE) cpu in $<" >&2; \
	    exit 1; \
	}

clean:
	-rm -rf build/

dev-init:
	git submodule update --init --recursive
	cd rocket-chip && git apply ../patch/rocket-chip.patch

.PHONY: verilog clean dev-init
