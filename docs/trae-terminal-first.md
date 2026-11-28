# Trae 终端优先：自动启动 + 自动关侧边栏

在 Trae 里，这两件事是配套的：

1. 打开项目时自动启动 Claude Code；
2. 同一个工作区第一次启动时，自动关掉右侧 AI 侧边栏。

目标场景是**以终端为主**：打开项目后，焦点和空间都给终端里的 Claude Code，而不是 AI 对话面板。侧边栏不是禁用，只是每个工作区第一次启动时收起；之后手动打开不会被反复关掉。

## 自动关侧边栏

`hooks/close-trae-auxiliary.py` 是一个 Claude Code `SessionStart` hook：

- 按工作目录记录状态，每个工作区只执行一次；
- 用 `osascript` 向 Trae CN 发送 `⌥⌘B`（关闭 auxiliary bar 的快捷键）；
- 状态文件默认在 `~/.local/state/claude-autostart/trae-auxiliary.json`；
- 状态在 `osascript` 成功后才写入，失败不会阻止下次重试；
- 任何异常都吞掉，不阻塞 Claude Code 会话。

安装：

```bash
./install.sh --with-trae-sidebar
```

安装脚本会：

- 复制 hook 到 `~/.claude/scripts/close-trae-auxiliary.py`；
- 把 `SessionStart` hook 合并进 `~/.claude/settings.json`，保留其他 hook 和顶层配置；
- 写入前备份，写入后校验，失败回滚。

也可以手动合并 [templates/claude-settings.json](../templates/claude-settings.json)。

## 前置条件

macOS 的「系统设置 → 隐私与安全性 → 辅助功能」需要授权 Terminal / Trae 使用的终端应用，否则 `osascript` 无法发送按键。首次运行若失败，脚本只打印原因并退出 0，不会影响 Claude Code。

## 为什么放在 auto-start 项目

自动打开 Claude Code 和自动关侧边栏服务于同一个场景：**Trae 里终端优先**。拆到两个仓库会让用户装一个启动器还得再找另一个 hook，所以侧边栏 hook 留在本项目；`trae-open-with` 只负责浏览器/WPS 文件打开和 macOS 默认应用，不处理侧边栏。

## 验证

```bash
TRAE_SIDEBAR_STATE=/tmp/trae-sidebar-test.json TRAE_SIDEBAR_DRY_RUN=1 \
  python3 hooks/close-trae-auxiliary.py /tmp/demo-project
```

第一次输出将关闭，第二次同一目录输出跳过；换成另一个目录会再次触发。真实运行时去掉 `TRAE_SIDEBAR_DRY_RUN`。
