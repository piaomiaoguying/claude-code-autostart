#!/bin/bash
# Claude Code AutoStart installer.
# Installs the launcher and the six Finder services. It never edits editor
# tasks.json/settings.json automatically; merge the templates yourself.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0
NO_WRAPPER=0
NO_SERVICES=0
WITH_TRAE_SIDEBAR=0

usage() {
  cat <<'USAGE'
用法: ./install.sh [--dry-run] [--no-wrapper] [--no-services] [--with-trae-sidebar]

  --dry-run            只打印将要执行的操作
  --no-wrapper         不安装 ~/.local/bin/claude-session-launch
  --no-services        不安装 ~/Library/Services 下的六个访达服务
  --with-trae-sidebar  安装 Trae 侧边栏自动关闭 hook（SessionStart）

安装后还需要把 templates/tasks.json 和 templates/settings.json 合并到
Trae CN / VS Code 的用户配置中（安装脚本不会自动改它们）。
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --no-wrapper) NO_WRAPPER=1 ;;
    --no-services) NO_SERVICES=1 ;;
    --with-trae-sidebar) WITH_TRAE_SIDEBAR=1 ;;
    -h|--help|help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "只支持 macOS。" >&2
  exit 1
fi

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

timestamp=$(date +%Y%m%d%H%M%S)
backup_root="$HOME/.local/state/claude-code-autostart/backups"

install_wrapper() {
  local target="$HOME/.local/bin/claude-session-launch"
  run mkdir -p "$HOME/.local/bin"
  if [[ -e "$target" || -L "$target" ]]; then
    run mkdir -p "$backup_root"
    run cp -a "$target" "$backup_root/claude-session-launch.$timestamp"
    echo "已备份旧启动器: $backup_root/claude-session-launch.$timestamp"
  fi
  run install -m 755 "$ROOT/bin/claude-session-launch" "$target"
  echo "已安装: $target"
}

install_services() {
  local services_dir="$HOME/Library/Services"
  run mkdir -p "$services_dir"
  for src in "$ROOT"/services/*.workflow; do
    local name
    name=$(basename "$src")
    local target="$services_dir/$name"
    if [[ -e "$target" ]]; then
      run mkdir -p "$backup_root/services"
      run cp -R "$target" "$backup_root/services/$name.$timestamp"
      echo "已备份旧服务: $backup_root/services/$name.$timestamp"
      run rm -rf "$target"
    fi
    run cp -R "$src" "$target"
    run plutil -lint "$target/Contents/Info.plist" >/dev/null
    run plutil -lint "$target/Contents/Resources/document.wflow" >/dev/null
    echo "已安装: $name"
  done
  if [[ "$DRY_RUN" -eq 0 && -x /System/Library/CoreServices/pbs ]]; then
    /System/Library/CoreServices/pbs -flush 2>/dev/null || true
  fi
}


install_sidebar_hook() {
  local target="$HOME/.claude/scripts/close-trae-auxiliary.py"
  local settings="$HOME/.claude/settings.json"
  run mkdir -p "$HOME/.claude/scripts"
  if [[ -e "$target" ]]; then
    run mkdir -p "$backup_root"
    run cp -a "$target" "$backup_root/close-trae-auxiliary.py.$timestamp"
    echo "已备份旧 hook: $backup_root/close-trae-auxiliary.py.$timestamp"
  fi
  run install -m 755 "$ROOT/hooks/close-trae-auxiliary.py" "$target"
  echo "已安装: $target"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] 将把 SessionStart hook 合并到 $settings"
    return
  fi

  run mkdir -p "$HOME/.claude"
  local backup="$backup_root/settings.json.$timestamp"
  local created=0
  if [[ -f "$settings" ]]; then
    run mkdir -p "$backup_root"
    cp "$settings" "$backup"
  else
    printf '{}\n' > "$settings"
    created=1
  fi

  if ! python3 - "$settings" "$target" <<'PY'
import json, os, shlex, sys
settings_path, script_path = sys.argv[1], sys.argv[2]
marker = "close-trae-auxiliary.py"
cfg = {}
if os.path.exists(settings_path):
    with open(settings_path, encoding="utf-8") as f:
        cfg = json.load(f)
hooks = cfg.setdefault("hooks", {})
groups = hooks.get("SessionStart", [])
cleaned = []
removed = 0
for group in groups:
    inner = group.get("hooks", [])
    kept = [h for h in inner if marker not in h.get("command", "")]
    removed += len(inner) - len(kept)
    if kept:
        new_group = dict(group)
        new_group["hooks"] = kept
        cleaned.append(new_group)
command = f'python3 {shlex.quote(script_path)} "$PWD"'
cleaned.append({"hooks": [{"type": "command", "command": command, "async": True}]})
hooks["SessionStart"] = cleaned
with open(settings_path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(f"ADDED=1 REMOVED={removed}")
PY
  then
    if [[ "$created" -eq 1 ]]; then rm -f "$settings"; else cp "$backup" "$settings"; fi
    echo "写入 settings.json 失败，已回滚" >&2
    exit 1
  fi

  if ! python3 - "$settings" <<'PY'
import json, sys
settings = sys.argv[1]
marker = "close-trae-auxiliary.py"
cfg = json.load(open(settings, encoding="utf-8"))
for groups in (cfg.get("hooks") or {}).values():
    for group in groups if isinstance(groups, list) else []:
        for hook in group.get("hooks", []) if isinstance(group, dict) else []:
            if marker in hook.get("command", ""):
                sys.exit(0)
sys.exit(1)
PY
  then
    if [[ "$created" -eq 1 ]]; then rm -f "$settings"; else cp "$backup" "$settings"; fi
    echo "校验 settings.json 失败，已回滚" >&2
    exit 1
  fi
  echo "已合并 SessionStart hook: $settings"
  if [[ "$created" -eq 1 ]]; then
    echo "注意：新建了 ${settings}，请确认其中其他 Claude Code 配置是否需要补齐。"
  fi
}

if [[ "$NO_WRAPPER" -eq 0 ]]; then
  install_wrapper
fi
if [[ "$NO_SERVICES" -eq 0 ]]; then
  install_services
fi
if [[ "$WITH_TRAE_SIDEBAR" -eq 1 ]]; then
  install_sidebar_hook
fi

cat <<'NEXT'

下一步：把编辑器配置合并进去。

Trae CN:
  tasks:    ~/Library/Application Support/Trae CN/User/tasks.json
  settings: ~/Library/Application Support/Trae CN/User/settings.json
VS Code:
  tasks:    ~/Library/Application Support/Code/User/tasks.json
  settings: ~/Library/Application Support/Code/User/settings.json

模板在 templates/tasks.json 和 templates/settings.json。
tasks 里的 label 与 runOn 必须保留；settings 里的 task.allowAutomaticTasks
必须为 "on"，否则打开项目时不会自动执行。

访达服务安装后若没有立刻出现：重新登录 macOS，或执行
  /System/Library/CoreServices/pbs -flush
NEXT
