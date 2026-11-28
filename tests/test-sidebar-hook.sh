#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/hooks/close-trae-auxiliary.py"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export TRAE_SIDEBAR_STATE="$TMP/state.json"
export TRAE_SIDEBAR_DRY_RUN=1

out=$(python3 "$HOOK" "$TMP/project-a")
[[ "$out" == *"dry-run"* ]] || { echo "FAIL first run: $out" >&2; exit 1; }
out=$(python3 "$HOOK" "$TMP/project-a")
[[ "$out" == *"跳过"* ]] || { echo "FAIL second run: $out" >&2; exit 1; }
out=$(python3 "$HOOK" "$TMP/project-b")
[[ "$out" == *"dry-run"* ]] || { echo "FAIL different workspace: $out" >&2; exit 1; }
python3 "$HOOK" --help >/dev/null
echo "sidebar hook tests passed"
