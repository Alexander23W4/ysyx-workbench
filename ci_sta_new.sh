#!/usr/bin/env bash
# CI 新版流程（origin/ci，含 97fa7fcb "generate better netlist"）
# 预算：AREA <= 16500
set -euo pipefail

ROOT="${HOME}/ysyx-workbench"
YST="${ROOT}/ci-yosys-sta"
DESIGN="ysyx_26040135"
FREQ="500"
VFILE="${ROOT}/npc/build/${DESIGN}.v"
RESULT="${YST}/result/${DESIGN}-${FREQ}MHz"
BUDGET=16500

export PATH="/home/wang/ysyx-workbench/tools/oss-cad-suite-20251124/bin:${PATH}"

parse_area() {
    local log="$1"
    grep -o "Chip area for module .*: .*" "$log" \
        | sed -e 's/.*: \([0-9]*\.[0-9]*\)$/\1/' \
        | tail -n 1
}

echo "== [1/3] 重新生成 NPC RTL: $VFILE"
make -C "${ROOT}/npc" verilog >/dev/null

cd "${YST}"
git fetch origin ci
git reset --hard origin/ci

echo "== [2/3] CI 新版流程（origin/ci，含 97fa7fcb）"
make clean
make sta \
    DESIGN="${DESIGN}" \
    CLK_FREQ_MHZ="${FREQ}" \
    CLK_PORT_NAME=clock \
    RTL_FILES="${VFILE}"

AREA="$(parse_area "${RESULT}/yosys-fixed.log")"
echo "== [3/3] RESULT"
echo "AREA = ${AREA}  (budget ${BUDGET})"

if awk "BEGIN{exit !(${AREA} <= ${BUDGET})}"; then
    echo "CI PPA CHECK (new): PASS"
else
    echo "CI PPA CHECK (new): FAIL"
    exit 1
fi
