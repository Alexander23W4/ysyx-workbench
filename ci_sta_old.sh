#!/usr/bin/env bash
# CI 旧版流程（revert 97fa7fcb 之后）
# 预算：AREA_OLD <= 25000
set -euo pipefail

ROOT="${HOME}/ysyx-workbench"
YST="${ROOT}/ci-yosys-sta"
DESIGN="ysyx_26040135"
FREQ="500"
VFILE="${ROOT}/npc/build/${DESIGN}.v"
RESULT="${YST}/result/${DESIGN}-${FREQ}MHz"
OLD_BUDGET=25000

export PATH="/home/wang/ysyx-workbench/tools/oss-cad-suite-20251124/bin:${PATH}"

parse_area() {
    local log="$1"
    grep -o "Chip area for module .*: .*" "$log" \
        | sed -e 's/.*: \([0-9]*\.[0-9]*\)$/\1/' \
        | tail -n 1
}

echo "== [1/4] 重新生成 NPC RTL: $VFILE"
make -C "${ROOT}/npc" verilog >/dev/null

cd "${YST}"
git fetch origin ci
git reset --hard origin/ci

echo "== [2/4] revert 97fa7fcb（旧版流程）"
git revert --no-edit 97fa7fcb80de4966c6f390af8df1b37d6d4c42c8

echo "== [3/4] 编译/STA"
make clean
make sta \
    DESIGN="${DESIGN}" \
    CLK_FREQ_MHZ="${FREQ}" \
    CLK_PORT_NAME=clock \
    RTL_FILES="${VFILE}"

AREA_OLD="$(parse_area "${RESULT}/yosys-fixed.log")"
echo "== [4/4] RESULT"
echo "AREA_OLD = ${AREA_OLD}  (budget ${OLD_BUDGET})"

if awk "BEGIN{exit !(${AREA_OLD} <= ${OLD_BUDGET})}"; then
    echo "CI PPA CHECK (old): PASS"
else
    echo "CI PPA CHECK (old): FAIL"
    exit 1
fi
