#!/usr/bin/env bash
# 把 master 的内容同步到 CI-test 分支。
# 本地工作区不删除任何东西；CI-test 的提交树里不包含下列目录。
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

MASTER="${MASTER_BRANCH:-master}"
CI="${CI_BRANCH:-CI-test}"
REMOTE="${CI_REMOTE:-origin}"
PUSH=0
for arg in "$@"; do
    [ "$arg" = "--push" ] && PUSH=1
done
[ "${CI_PUSH:-0}" = "1" ] && PUSH=1

git rev-parse --verify "refs/heads/$MASTER" >/dev/null
git rev-parse --verify "refs/heads/$CI" >/dev/null

IGNORED=(
    scripts
    ci-yosys-sta
    out
    pretrain
    rt-thread-am
    am-kernels
    notes
    nvboard
    tools
    ysyxSoC
)

master_sha="$(git rev-parse "$MASTER")"
ci_sha="$(git rev-parse "$CI")"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
export GIT_INDEX_FILE="$tmpdir/index"

# 用临时 index 从 master 构造 CI-test 的树，不动当前工作区
git read-tree "$MASTER"
git rm -r --cached --ignore-unmatch -- "${IGNORED[@]}" >/dev/null

# CI-test 的 .gitignore = master 的 .gitignore + 这些目录
{
    git show "$MASTER:.gitignore" 2>/dev/null || true
    printf '\n# CI-test only\n'
    for p in "${IGNORED[@]}"; do printf '/%s\n' "$p"; done
} > "$tmpdir/gitignore"

gitignore_blob="$(git hash-object -w "$tmpdir/gitignore")"
git update-index --add --cacheinfo 100644,"$gitignore_blob",.gitignore

tree="$(git write-tree)"
if [ "$tree" = "$(git rev-parse "$CI^{tree}")" ]; then
    echo "CI-test already up to date"
    exit 0
fi

msg="CI-test: sync $MASTER $(git rev-parse --short "$master_sha")"
commit="$(git commit-tree "$tree" -p "$ci_sha" -m "$msg")"
git update-ref "refs/heads/$CI" "$commit"
echo "CI-test: $ci_sha -> $commit"

if [ "$PUSH" = "1" ]; then
    git push "$REMOTE" "$CI"
fi
