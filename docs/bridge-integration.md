# 与 CLI-WeChat-Bridge 的关系

本项目只负责“在 macOS 上从哪里、以哪种模式启动 Claude Code”。微信登录、消息镜像、审批/提问、最终回复推送，全部由 [CLI-WeChat-Bridge](https://github.com/piaomiaoguying/claude-code-wechat-bridge) 负责。

## 两层职责

| 层 | 项目 | 负责 |
|---|---|---|
| 启动层 | 本项目 | 访达菜单、Trae/VS Code folderOpen 任务、启动模式选择、一次性标记 |
| 桥接层 | CLI-WeChat-Bridge | `wechat-claude` 启动器、微信/企业微信/Telegram 连接、会话镜像、审批、提问、最终回复 |

`claude-session-launch` 是两层的交界：

```text
访达 / Trae folderOpen
        │
        ▼
claude-session-launch  [plain | latest | new]
        │
        ├── plain  → exec claude
        └── latest/new → exec node wechat-claude [--session-start-mode new]
```

## 三种模式

| 模式 | 启动命令 | 是否进入桥接 | 会话 |
|---|---|---|---|
| `plain` | `claude` | 否 | Claude Code 自己的默认行为（通常是新会话或它自己的 last） |
| `latest` | `wechat-claude` | 是 | 该目录最近一次桥接会话 |
| `new` | `wechat-claude --session-start-mode new` | 是 | 空白会话 |

只有 `latest` / `new` 会出现在微信侧；`plain` 完全在本地终端里运行，不会向微信推送。

## 六个菜单怎么落到这三种模式

### Terminal 三个

访达服务直接打开 Terminal，并执行启动器：

```text
claude            → claude-session-launch plain
claude-wechat     → claude-session-launch latest
claude-wechat-new → claude-session-launch new
```

### Trae 三个

访达服务不能直接给 folderOpen 任务传参，所以先写一次性标记，再打开 Trae：

```text
trae            → 写 plain 标记 → 打开 Trae 新窗口
trae-wechat     → 清除标记     → 打开 Trae 窗口（默认 latest）
trae-wechat-new → 写 new 标记   → 打开 Trae 新窗口
```

Trae 的 folderOpen 任务执行 `claude-session-launch`（无参数）。启动器读取当前工作目录对应的标记：

- `plain` → `plain`
- `new` → `new`
- 无标记 / 过期 / 空内容 → `latest`

标记目录默认是 `~/.cache/claude-autostart/flags`，文件名为工作目录绝对路径的 SHA-256；读取后立即删除，超过 120 秒视为过期。这样不会在项目目录里留下状态文件。

## 为什么需要标记文件

Trae 的 folderOpen 任务只有一条固定命令，不能由访达 Services 直接传参；同时 Trae 恢复旧窗口时 folderOpen 不会重跑。标记文件是两层之间最小的通信方式：

- 访达服务知道用户点的是哪个菜单；
- folderOpen 任务只知道“当前工作目录”；
- 标记按工作目录哈希，避免不同项目串味；
- 2 分钟过期，避免旧标记影响下一次打开。

## 安装桥接后要验证什么

1. Terminal 里能直接执行 `wechat-claude`（不需要绝对路径）。
2. `claude-session-launch latest` 能启动桥接会话，微信侧能看到这个窗口。
3. `claude-session-launch new` 能新开空白会话，而不是恢复最近的。
4. `claude-session-launch plain` 不产生微信消息。

如果第 2/3 步失败，先看 `wechat-claude` 是否安装、node 是否可执行，再看桥接自身的日志；本项目不会替你启动桥接 daemon。

## 不装桥接时

- `claude` / `trae` 正常使用原生 Claude Code。
- `claude-wechat` / `trae-wechat` / `claude-wechat-new` / `trae-wechat-new` 会提示找不到 `wechat-claude`，并以非零退出码结束；不会静默降级成原生 Claude Code，避免你以为已经接入微信。
