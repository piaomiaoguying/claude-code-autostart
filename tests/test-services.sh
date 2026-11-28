#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
services=(claude claude-wechat claude-wechat-new trae trae-wechat trae-wechat-new)

for name in "${services[@]}"; do
  dir="$ROOT/services/$name.workflow"
  [[ -f "$dir/Contents/Info.plist" ]] || { echo "missing Info.plist: $name" >&2; exit 1; }
  [[ -f "$dir/Contents/Resources/document.wflow" ]] || { echo "missing document.wflow: $name" >&2; exit 1; }
  plutil -lint "$dir/Contents/Info.plist" >/dev/null
  plutil -lint "$dir/Contents/Resources/document.wflow" >/dev/null
  grep -q "com.claude-code-autostart." "$dir/Contents/Info.plist" || { echo "bad bundle id: $name" >&2; exit 1; }
done

for name in claude claude-wechat claude-wechat-new; do
  plutil -convert xml1 -o - "$ROOT/services/$name.workflow/Contents/Resources/document.wflow" \
    | grep -q "claude-session-launch" || { echo "launcher missing: $name" >&2; exit 1; }
done

for name in trae trae-wechat trae-wechat-new; do
  plutil -convert xml1 -o - "$ROOT/services/$name.workflow/Contents/Resources/document.wflow" \
    | grep -q "claude-autostart/flags" || { echo "flag dir missing: $name" >&2; exit 1; }
done

if grep -R -n -E '/Users/[^/]+/|wechat-claude-launch' "$ROOT/services" >/dev/null; then
  echo "personal path or old bundle id found in services" >&2
  exit 1
fi

bash -n "$ROOT/install.sh"
bash -n "$ROOT/uninstall.sh"
zsh -n "$ROOT/bin/claude-session-launch"
echo "service tests passed"
