#!/bin/bash
# Claude Code AutoStart uninstaller: removes the launcher and the six services
# installed by install.sh. It does not touch editor tasks.json/settings.json.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0
timestamp=$(date +%Y%m%d%H%M%S)
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help|help)
      echo "用法: ./uninstall.sh [--dry-run]"
      exit 0
      ;;
    *) echo "未知参数: $arg" >&2; exit 2 ;;
  esac
done

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}


remove_sidebar_hook() {
  local target="$HOME/.claude/scripts/close-trae-auxiliary.py"
  local settings="$HOME/.claude/settings.json"
  local marker="close-trae-auxiliary.py"

  if [[ -f "$target" ]] && grep -q "close-trae-auxiliary" "$target"; then
    local backup="$HOME/.local/state/claude-code-autostart/backups/close-trae-auxiliary.py.$timestamp"
    run mkdir -p "$(dirname "$backup")"
    run cp -a "$target" "$backup"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "将删除: $target"
    else
      rm -f "$target"
      echo "已删除: $target"
    fi
  fi

  if [[ ! -f "$settings" ]]; then
    return
  fi
  if ! python3 -c "import json;json.load(open('$settings'))" 2>/dev/null; then
    echo "跳过（settings.json 不是合法 JSON）: $settings" >&2
    return
  fi

  local backup="$HOME/.local/state/claude-code-autostart/backups/settings.json.$timestamp"
  run mkdir -p "$(dirname "$backup")"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "将移除 $settings 中的 SessionStart close-trae-auxiliary hook"
    return
  fi
  cp "$settings" "$backup"
  if ! python3 - "$settings" "$marker" <<'PY'
import json, sys
settings, marker = sys.argv[1], sys.argv[2]
cfg = json.load(open(settings, encoding="utf-8"))
hooks = cfg.get("hooks") or {}
removed = 0
for event, groups in list(hooks.items()):
    if not isinstance(groups, list):
        continue
    kept_groups = []
    for group in groups:
        if not isinstance(group, dict):
            kept_groups.append(group)
            continue
        inner = group.get("hooks", [])
        kept = [h for h in inner if marker not in h.get("command", "")]
        removed += len(inner) - len(kept)
        if kept:
            new_group = dict(group)
            new_group["hooks"] = kept
            kept_groups.append(new_group)
        elif not inner:
            kept_groups.append(group)
    if kept_groups:
        hooks[event] = kept_groups
    else:
        del hooks[event]
with open(settings, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(removed)
PY
  then
    cp "$backup" "$settings"
    echo "移除侧边栏 hook 失败，已回滚: $settings" >&2
    return
  fi
  echo "已移除侧边栏 hook: ${settings}（备份 ${backup}）"
}

remove_sidebar_hook

target="$HOME/.local/bin/claude-session-launch"
if [[ -f "$target" ]] && grep -q "Claude Code AutoStart launcher" "$target"; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "将删除: $target"
  else
    rm -f "$target"
    echo "已删除: $target"
  fi
else
  echo "跳过（不是本项目的启动器）: $target"
fi

services_dir="$HOME/Library/Services"
for src in "$ROOT"/services/*.workflow; do
  name=$(basename "$src")
  target="$services_dir/$name"
  if [[ -f "$target/Contents/Info.plist" ]] && grep -q "com.claude-code-autostart." "$target/Contents/Info.plist"; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "将删除: $name"
    else
      rm -rf "$target"
      echo "已删除: $name"
    fi
  else
    echo "跳过（不是本项目的服务）: $name"
  fi
done

if [[ "$DRY_RUN" -eq 0 && -x /System/Library/CoreServices/pbs ]]; then
  /System/Library/CoreServices/pbs -flush 2>/dev/null || true
fi

cat <<'NEXT'
任务/设置在编辑器的 tasks.json 与 settings.json 中，卸载脚本不会自动修改；
需要时手动删除 label 为 "Claude Code AutoStart" 的任务及对应设置。
NEXT
