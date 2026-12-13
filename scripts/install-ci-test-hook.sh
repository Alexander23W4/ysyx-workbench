#!/usr/bin/env bash
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"
HOOK="$ROOT/.git/hooks/post-commit"
cat > "$HOOK" <<'HOOK_EOF'
#!/bin/sh
branch="$(git symbolic-ref --short HEAD 2>/dev/null || true)"
[ "$branch" = "master" ] || exit 0
exec "$(git rev-parse --show-toplevel)/scripts/sync-ci-test.sh" --push
HOOK_EOF
chmod +x "$HOOK"
echo "installed $HOOK"
