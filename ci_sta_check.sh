#!/usr/bin/env bash
# 按 ysyx-submit-test 的 yosys-sta 检查流程，串行跑 CI 的两次 STA：
#   1) 当前 ci 分支（含 97fa7fcb "generate better netlist"） -> AREA,   budget 16500
#   2) revert 掉 97fa7fcb 的旧流程                           -> AREA_OLD, budget 25000
# 判定：AREA <= 16500 或 AREA_OLD <= 25000 即通过。
set -euo pipefail

ROOT="${HOME}/ysyx-workbench"
YST="${ROOT}/ci-yosys-sta"
DESIGN="ysyx_26040135"
FREQ="500"
VFILE="${ROOT}/npc/build/${DESIGN}.v"
RESULT="${YST}/result/${DESIGN}-${FREQ}MHz"
AREA_BUDGET=16500
AREA_OLD_BUDGET=25000

export PATH="/home/wang/ysyx-workbench/tools/oss-cad-suite-20251124/bin:${PATH}"

parse_area() {
    local log="$1"
    grep -o "Chip area for module .*: .*" "$log" \
        | sed -e 's/.*: \([0-9]*\.[0-9]*\)$/\1/' \
        | tail -n 1
}

echo "== [0/3] 重新生成 NPC RTL: $VFILE"
make -C "${ROOT}/npc" verilog >/dev/null

cd "${YST}"
git fetch origin ci
git reset --hard origin/ci

echo "== [1/3] CI 主流程（origin/ci，含 97fa7fcb）"
make clean
make sta \
    DESIGN="${DESIGN}" \
    CLK_FREQ_MHZ="${FREQ}" \
    CLK_PORT_NAME=clock \
    RTL_FILES="${VFILE}"
AREA="$(parse_area "${RESULT}/yosys-fixed.log")"
echo "AREA     = ${AREA}  (budget ${AREA_BUDGET})"

echo "== [2/3] CI 旧流程（revert 97fa7fcb）"
git revert --no-edit 97fa7fcb80de4966c6f390af8df1b37d6d4c42c8
make clean
make sta \
    DESIGN="${DESIGN}" \
    CLK_FREQ_MHZ="${FREQ}" \
    CLK_PORT_NAME=clock \
    RTL_FILES="${VFILE}"
AREA_OLD="$(parse_area "${RESULT}/yosys-fixed.log")"
echo "AREA_OLD = ${AREA_OLD}  (budget ${AREA_OLD_BUDGET})"

echo "== [3/3] CI 判定"
if awk "BEGIN{exit !(${AREA} > ${AREA_BUDGET})}"; then
    if awk "BEGIN{exit !(${AREA_OLD} > ${AREA_OLD_BUDGET})}"; then
        echo "CI PPA CHECK: FAIL"
        exit 1
    fi
fi
echo "CI PPA CHECK: PASS"
