#!/usr/bin/env python3
"""Close the Trae CN auxiliary sidebar once per workspace.

Claude Code SessionStart hook. Auto-opening Claude Code and closing the
AI sidebar are a pair for terminal-first Trae workflows: a new project opens
with the terminal front and the sidebar out of the way. The state file keeps
this from toggling the sidebar on later sessions of the same workspace.
"""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
STATE_FILE = Path(
    os.environ.get("TRAE_SIDEBAR_STATE")
    or (HOME / ".local/state/claude-autostart/trae-auxiliary.json")
).expanduser()
PROCESS_NAME = os.environ.get("TRAE_PROCESS_NAME", "Trae CN")
DRY_RUN = os.environ.get("TRAE_SIDEBAR_DRY_RUN") == "1"
MAX_ENTRIES = 500


def load_state() -> dict:
    try:
        data = json.loads(STATE_FILE.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def save_state(state: dict) -> None:
    if len(state) > MAX_ENTRIES:
        items = sorted(state.items(), key=lambda item: item[1])[-MAX_ENTRIES:]
        state = dict(items)
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def close_sidebar() -> bool:
    script = (
        'tell application "System Events" '
        f'to tell process "{PROCESS_NAME}" '
        'to keystroke "b" using {command down, option down}'
    )
    try:
        subprocess.run(
            ["osascript", "-e", script],
            capture_output=True,
            timeout=5,
            check=True,
        )
        return True
    except Exception as error:
        print(f"无法关闭 Trae 侧边栏: {error}", file=sys.stderr)
        return False


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help"):
        print("用法: close-trae-auxiliary.py [workspace-cwd]")
        print("环境变量: TRAE_SIDEBAR_STATE, TRAE_PROCESS_NAME, TRAE_SIDEBAR_DRY_RUN=1")
        return 0

    raw_cwd = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()
    try:
        cwd = str(Path(raw_cwd).resolve())
    except Exception:
        cwd = raw_cwd
    state = load_state()
    if state.get(cwd):
        print("Trae 侧边栏此前已关闭，跳过")
        return 0

    if DRY_RUN:
        print(f"[dry-run] 将关闭 {PROCESS_NAME} 的侧边栏: {cwd}")
        state[cwd] = time.time()
        save_state(state)
        return 0

    if not close_sidebar():
        return 0
    state[cwd] = time.time()
    save_state(state)
    print("Trae 侧边栏已关闭")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(f"close-trae-auxiliary: {error}", file=sys.stderr)
        sys.exit(0)
