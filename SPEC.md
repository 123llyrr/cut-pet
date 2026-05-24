# cut-pet SPEC

## Product

cut-pet 是 Hyprland/Wayland 下的桌面 AI 宠物。它不是传统窗口，不带标题栏、不带边框、不进入普通任务流；它像一个桌面生物一样在屏幕上活动，并在需要时提供 AI 交互。

## Phase 1 Scope

- 透明 Quickshell layer-shell 窗口
- 单个无边框 pet
- idle / walking / happy 三种视觉状态
- 鼠标 hover 反馈
- 拖拽移动
- 自动随机游走
- 点击打开聊天占位浮层

## Non-goals for Phase 1

- 不实现完整 AI 聊天
- 不做系统托盘
- 不做截图、语音、文件拖喂
- 不做打包

## UI Rules

- pet 本体没有窗口边框、标题栏、阴影边框
- 背景透明
- 所有交互以 pet 本体为命中区
- ChatOverlay 是辅助浮层，不是主窗口
