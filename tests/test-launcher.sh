#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WRAPPER="$ROOT/bin/claude-session-launch"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
LOG="$TMP/invocations.log"
FLAGS="$TMP/flags"
mkdir -p "$FLAGS" "$TMP/project"

make_fake() {
  local target="$1" name="$2"
  cat > "$target" <<FAKE
#!/bin/sh
printf '%s' "$name" >> "$LOG"
for a in "\$@"; do printf ' %s' "\$a" >> "$LOG"; done
printf '\n' >> "$LOG"
FAKE
  chmod +x "$target"
}
make_fake "$TMP/claude" claude
make_fake "$TMP/wechat-claude" wechat-claude
make_fake "$TMP/node" node

export CLAUDE_BIN="$TMP/claude"
export WECHAT_CLAUDE_BIN="$TMP/wechat-claude"
export NODE_BIN="$TMP/node"
export CLAUDE_AUTOSTART_FLAG_DIR="$FLAGS"
export CLAUDE_AUTOSTART_FLAG_TTL=120

fail() { echo "FAIL: $*" >&2; exit 1; }
run() { (cd "$TMP/project" && "$WRAPPER" "$@"); }

: > "$LOG"
run plain || fail "plain exited non-zero"
[[ "$(cat "$LOG")" == "claude" ]] || fail "plain mode: $(cat "$LOG")"

: > "$LOG"
run latest || fail "latest exited non-zero"
[[ "$(cat "$LOG")" == "node $TMP/wechat-claude" ]] || fail "latest mode: $(cat "$LOG")"

: > "$LOG"
run new || fail "new exited non-zero"
[[ "$(cat "$LOG")" == "node $TMP/wechat-claude --session-start-mode new" ]] || fail "new mode: $(cat "$LOG")"

# One-shot flag: no arg, plain flag.
: > "$LOG"
key=$(printf '%s' "$(cd "$TMP/project" && pwd -P)" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')
printf 'plain' > "$FLAGS/$key"
run || fail "flag plain exited non-zero"
[[ "$(cat "$LOG")" == "claude" ]] || fail "flag plain: $(cat "$LOG")"
[[ ! -e "$FLAGS/$key" ]] || fail "plain flag was not consumed"

# One-shot flag: new.
: > "$LOG"
printf 'new' > "$FLAGS/$key"
run || fail "flag new exited non-zero"
[[ "$(cat "$LOG")" == "node $TMP/wechat-claude --session-start-mode new" ]] || fail "flag new: $(cat "$LOG")"

# No flag defaults to latest.
: > "$LOG"
run || fail "default exited non-zero"
[[ "$(cat "$LOG")" == "node $TMP/wechat-claude" ]] || fail "default: $(cat "$LOG")"

# Expired flag is ignored and removed.
: > "$LOG"
printf 'plain' > "$FLAGS/$key"
touch -t 202001010000 "$FLAGS/$key"
run || fail "expired flag exited non-zero"
[[ "$(cat "$LOG")" == "node $TMP/wechat-claude" ]] || fail "expired flag: $(cat "$LOG")"
[[ ! -e "$FLAGS/$key" ]] || fail "expired flag was not consumed"

# Missing bridge binary fails with a clear message.
if WECHAT_CLAUDE_BIN="$TMP/nope" run latest >/dev/null 2>"$TMP/err"; then
  fail "missing wechat-claude should fail"
fi
grep -q "CLI-WeChat-Bridge" "$TMP/err" || fail "missing bridge message: $(cat "$TMP/err")"

echo "launcher tests passed"
