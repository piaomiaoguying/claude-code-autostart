# Claude Code AutoStart

[![tests](https://github.com/piaomiaoguying/claude-code-autostart/actions/workflows/test.yml/badge.svg)](https://github.com/piaomiaoguying/claude-code-autostart/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

在 macOS 上打开项目文件夹时自动启动 Claude Code，并在访达右键菜单里提供六个入口：原生 Claude Code、微信桥接会话、空白会话，以及对应的 Trae 打开方式。

不依赖扩展或后台服务，只用 VS Code / Trae 原生 Tasks 和 macOS 的 Finder Services。

## 亮点

- **打开即启动**：利用 VS Code Tasks 的 `runOn: "folderOpen"`，打开项目文件夹时自动在当前工作区启动 Claude Code。
- **六个访达右键入口**：原生 / 微信桥接、最近会话 / 空白会话，Terminal 和 Trae 各三种。
- **原生与微信桥接分离**：`plain` 走原生 `claude`，不接微信；`latest` / `new` 走 CLI-WeChat-Bridge 的 `wechat-claude`。
- **一次性启动标记**：访达服务无法直接给 folderOpen 任务传参，用小标记文件把 `plain` / `new` 传给任务，2 分钟过期并自动删除。
- **强制正确的 cwd**：任务命令先 `cd "${workspaceFolder}"`，避免 Trae 恢复旧终端后 Claude Code 在错误目录启动。
- **不依赖 node 在 PATH 里**：启动器自己解析 `node`、`claude`、`wechat-claude`，并支持环境变量覆盖。
- **Trae 终端优先**：自动启动 Claude Code，并在每个工作区第一次启动时自动收起 AI 侧边栏；两者配套，适合以终端为主的工作流。
- **安全安装**：默认只安装启动器和六个 `~/Library/Services` 工作流；不会自动改编辑器的 `tasks.json` / `settings.json`。可选的 Trae 侧边栏 hook 会先备份，再合并 `~/.claude/settings.json`。

## 六个访达菜单

右键点击文件夹 →「服务」：

| 菜单 | 打开方式 | 启动模式 | 是否接微信 | 依赖 |
|---|---|---|---|---|
| `claude` | Terminal 新窗口 | `plain`：原生 `claude` | 否 | Claude Code |
| `claude-wechat` | Terminal 新窗口 | `latest`：`wechat-claude` 最近会话 | 是 | CLI-WeChat-Bridge |
| `claude-wechat-new` | Terminal 新窗口 | `new`：`wechat-claude` 空白会话 | 是 | CLI-WeChat-Bridge |
| `trae` | Trae 新窗口 | 写 `plain` 标记，folderOpen 任务启动原生 `claude` | 否 | Trae CN + Claude Code |
| `trae-wechat` | Trae 窗口 | 清除标记，folderOpen 任务启动 `wechat-claude` 最近会话 | 是 | Trae CN + CLI-WeChat-Bridge |
| `trae-wechat-new` | Trae 新窗口 | 写 `new` 标记，folderOpen 任务启动空白会话 | 是 | Trae CN + CLI-WeChat-Bridge |

Trae 三个入口都要求先在 Trae 用户目录里配置好 `tasks.json` 的 folderOpen 任务；具体见下方「配置编辑器」。

## 和 WeChat / CLI 项目的关系

```
访达右键
├── claude / claude-wechat / claude-wechat-new ──► Terminal
└── trae / trae-wechat / trae-wechat-new ───────► Trae 新窗口
                                                        │
                                                        ▼
                                   ~/.local/bin/claude-session-launch
                                      [plain | latest | new]
                                                        │
                         ┌──────────────────────────────┴────────────────────────────┐
                         ▼                                                           ▼
                  claude（原生 Claude Code）                         wechat-claude（CLI-WeChat-Bridge）
                  不接微信，纯本地终端                              输入镜像到微信，最终回复推送微信
```

- `claude` / `trae` 使用原生 `claude`，不会创建微信桥接会话，也不会向微信推送。
- `claude-wechat` / `trae-wechat` 使用 [CLI-WeChat-Bridge](https://github.com/piaomiaoguying/claude-code-wechat-bridge) 的 `wechat-claude`，恢复该目录最近一次会话。
- `claude-wechat-new` / `trae-wechat-new` 同样走桥接，但强制新开空白会话。
- 桥接项目负责微信登录、会话镜像、审批/提问和最终回复；本项目只负责“从哪里、以哪种模式启动”。
- 没安装 CLI-WeChat-Bridge 时，`plain` 菜单照常可用；三个 `wechat` 菜单会提示安装桥接，不会静默降级。

详细说明见 [docs/bridge-integration.md](docs/bridge-integration.md)。

## 快速开始

### 1. 环境

- macOS
- [Claude Code](https://code.claude.com/docs/en/overview)
- 可选：[CLI-WeChat-Bridge](https://github.com/piaomiaoguying/claude-code-wechat-bridge)（只有 `wechat` 菜单需要）
- 可选：Trae CN（只有三个 `trae` 菜单需要）；VS Code 也可以用同一套 tasks 模板

### 2. 安装启动器和访达服务

```bash
git clone https://github.com/piaomiaoguying/claude-code-autostart.git
cd claude-code-autostart
./install.sh
```

安装内容：

- `~/.local/bin/claude-session-launch`
- `~/Library/Services/{claude,claude-wechat,claude-wechat-new,trae,trae-wechat,trae-wechat-new}.workflow`

安装脚本不会修改 `tasks.json` / `settings.json`，也不会删除已有的同名服务；覆盖前会备份到 `~/.local/state/claude-code-autostart/backups/`。

访达服务装完后如果没出现，重新登录 macOS，或执行：

```bash
/System/Library/CoreServices/pbs -flush
```

### 3. 配置编辑器

把 [templates/settings.json](templates/settings.json) 合并到 Trae CN / VS Code 的用户 `settings.json`：

```json
{
  "task.allowAutomaticTasks": "on",
  "terminal.integrated.hideOnStartup": false,
  "terminal.integrated.scrollback": 100000
}
```

把 [templates/tasks.json](templates/tasks.json) 合并到用户 `tasks.json`：

- Trae CN：`~/Library/Application Support/Trae CN/User/tasks.json`
- VS Code：`~/Library/Application Support/Code/User/tasks.json`

`task.allowAutomaticTasks` 必须为 `"on"`，否则打开文件夹时不会自动执行任务。

任务命令是：

```bash
cd "${workspaceFolder}" && "${env:HOME}/.local/bin/claude-session-launch"
```

显式 `cd` 是必要的：Trae 可能恢复上次的持久终端，如果那个终端上次在别的目录，Claude Code 会在错误目录启动。任务会先进入当前工作区。

### 4. 使用

- Terminal：访达右键文件夹 → 服务 → `claude` / `claude-wechat` / `claude-wechat-new`。
- Trae：访达右键文件夹 → 服务 → `trae` / `trae-wechat` / `trae-wechat-new`；Trae 打开后 folderOpen 任务读取一次性标记并启动对应模式。
- 直接打开项目文件夹（不经过访达服务）时，folderOpen 任务默认走 `latest`；没有安装桥接时会提示错误。

## Trae 终端优先：自动关侧边栏（可选）

自动启动 Claude Code 和自动关侧边栏在 Trae 里是配套的：打开项目后，空间和焦点都给终端，而不是 AI 面板。

```bash
./install.sh --with-trae-sidebar
```

它会：

- 安装 `~/.claude/scripts/close-trae-auxiliary.py`；
- 把 `SessionStart` hook 合并进 `~/.claude/settings.json`，保留其他 hook 和顶层配置，写入前备份、失败回滚；
- 每个工作目录只关一次侧边栏，之后手动打开不会被反复关闭。

前置条件：macOS「系统设置 → 隐私与安全性 → 辅助功能」需要授权 Terminal / Trae 使用的终端应用，否则 `osascript` 无法发送快捷键。

手动配置可用 [templates/claude-settings.json](templates/claude-settings.json)；详细说明见 [docs/trae-terminal-first.md](docs/trae-terminal-first.md)。

## 配置

启动器支持环境变量：

| 变量 | 作用 |
|---|---|
| `CLAUDE_BIN` | 覆盖原生 `claude` 路径 |
| `WECHAT_CLAUDE_BIN` | 覆盖 `wechat-claude` 路径 |
| `NODE_BIN` | 覆盖 `node` 路径 |
| `CLAUDE_AUTOSTART_FLAG_DIR` | 覆盖一次性标记目录，默认 `~/.cache/claude-autostart/flags` |
| `CLAUDE_AUTOSTART_FLAG_TTL` | 标记有效期，默认 `120` 秒 |

Trae 不在 `/Applications/Trae CN.app` 时，编辑对应 `.workflow` 里的 `TRAE_CLI`，或设置同名环境变量；默认会回退到 `open -n -b "cn.trae.app"`。

## 排查

### 打开项目没有自动启动

- 确认 `task.allowAutomaticTasks` 为 `"on"`。
- 确认 `tasks.json` 里有 `runOn: "folderOpen"` 的任务。
- Trae 已打开同一个文件夹时，folderOpen 不会重复执行；用 `trae` / `trae-wechat-new` 菜单会强制新窗口。

### 提示找不到 claude / wechat-claude / node

- `plain` 模式需要 `claude`；`latest` / `new` 需要 `wechat-claude` 和 `node`。
- 先确认命令在 Terminal 里可直接执行；或用 `CLAUDE_BIN` / `WECHAT_CLAUDE_BIN` / `NODE_BIN` 显式指定路径。
- `wechat-claude` 由 CLI-WeChat-Bridge 安装；只安装 Claude Code 不会提供它。

### 访达服务不显示

- 确认 `~/Library/Services/*.workflow` 已存在。
- 重新登录 macOS，或执行 `/System/Library/CoreServices/pbs -flush`。
- 只对文件夹生效（`public.folder`）。

### 启动到了错误的目录

- 确认任务命令包含 `cd "${workspaceFolder}"`。
- Trae 的持久终端会恢复上次目录，显式 `cd` 是必要的。

### 微信会话没有新开 / 没有恢复最近会话

- `new` 模式必须让启动器收到 `new`；检查一次性标记目录和 workflow 脚本。
- `latest` 依赖桥接的默认会话策略；桥接文档见 [CLI-WeChat-Bridge](https://github.com/piaomiaoguying/claude-code-wechat-bridge)。

## 已知限制

- 仅支持 macOS；访达服务和 Terminal 调用都是 macOS 专有。
- Trae 相关服务默认面向 Trae CN（`cn.trae.app`）；其他 Trae 发行版需要调整 bundle id 或 `TRAE_CLI`。
- 访达服务只对文件夹生效。
- 本项目不负责微信登录和桥接运行；这些由 CLI-WeChat-Bridge 负责。
- 没有后台进程；folderOpen 任务依赖编辑器本身运行。

## 开发与测试

```bash
zsh tests/test-launcher.sh     # 启动器模式、一次性标记、缺依赖路径
zsh tests/test-sidebar-hook.sh # 侧边栏 hook 的状态去重与 dry-run
bash tests/test-services.sh    # 六个 workflow 的 plist/脚本/路径检查
```

## License

MIT。见 [LICENSE](LICENSE)。
