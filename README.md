# cut-pet

Hyprland / Wayland 下的无边框桌面 AI 宠物。

## 运行

```bash
cd ~/桌面/cut-pet
./run.sh
```

## 管理

```bash
./stop.sh      # 停止 cut-pet
./restart.sh   # 重启 cut-pet
```

`run.sh` 会先清理旧实例，避免重复透明层/重复宠物残留。

## 测试

```bash
./scripts/test-ui.sh
```

## 当前功能

- Quickshell layer-shell 透明层，已用 `mask` 限制命中区，避免全屏透明层卡住桌面
- 无边框、无装饰 pet
- 12 种内置 QML 像素风宠物：bunny、cat、chick、ghost、dog、fox、frog、panda、robot、slime、crab、demon
- 4 种随包 Codex spritesheet 宠物：orapebble、jige-kunkun、hornet、shiliu
- pet 可拖拽，位置、宠物类型会保存到 `${XDG_CONFIG_HOME:-~/.config}/cut-pet/state.json`
- pet 会随机闲逛，眼睛会跟随鼠标，支持眨眼、脚步、呼吸、思考脉冲、吃文件反馈动画
- 鼠标跟随使用常驻 Hyprland IPC helper，避免高频启动 `hyprctl`
- 点击 pet 弹出轻量聊天面板
- 聊天面板支持多会话：可以新建干净上下文，也可以切回历史会话
- 会话按 AI 后端隔离：切到 Codex / OpenCode 会进入该后端自己的会话，不会混用 Super Claude 的上下文
- 聊天面板默认调用 PATH 中的 `super-claude-code -p` 获取 AI 回复，可用设置面板切换 Super Claude、Codex、OpenCode 后端 profile
- 后端命令和工作目录会随选择自动配置；设置面板提供“保存设置”按钮持久化当前后端、权限模式、记忆数、字体和面板几何
- Super Claude、Codex、OpenCode 都使用真流式事件；Codex 走 `app-server`，OpenCode 走 `serve` SSE
- 会话记忆默认保留 80 条消息，设置面板可调到 200 条
- AI 回复使用 `--output-format stream-json --include-partial-messages` 获取流，聊天框用打字机逐字显示，生成中发送按钮变停止按钮
- 拖文件到 pet 身上会“吃掉”文件，并把文件路径追加到下一次 AI prompt
- 截图按钮会把宠物临时收成右下角小蛋蛋；全屏选区层负责框选，松开后隐藏宠物 UI 再用 `grim` 保存图片，最后立即把图片路径发给 AI 分析

## 依赖

- Hyprland / wlroots Wayland compositor（鼠标跟随依赖 Hyprland IPC）
- Quickshell
- Qt 6 QML / Wayland
- Python 3
- grim
- wl-clipboard（复制代码块/文本到剪贴板）
- procps-ng（停止进程树时使用 `pgrep`）

可选：

- slurp（手动运行截图脚本且未传入选区时作为 fallback）
- Codex CLI、OpenCode CLI、Super Claude CLI（对应 AI 后端）

Arch Linux：

```bash
sudo pacman -S quickshell qt6-declarative qt6-wayland python grim wl-clipboard procps-ng
```

## 打包提示

AUR/FHS 安装时可以用环境变量覆盖路径：

- `CUT_PET_SHELL_PATH`：安装后的 `shell.qml` 绝对路径
- `CUT_PET_ROOT`：资源根目录，例如 `/usr/share/cut-pet`
- `CUT_PET_HELPER_DIR`：脚本目录，例如 `/usr/lib/cut-pet`

## 后续

- Rust/Tauri 后端
- OpenAI 兼容流式聊天
- 语音
