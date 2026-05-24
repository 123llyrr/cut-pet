#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
SHELL_PATH="${CUT_PET_SHELL_PATH:-$ROOT/cut-pet-ui/shell.qml}"

# 单实例：启动前清掉旧 cut-pet，避免透明层/重复宠物残留。
"$ROOT/stop.sh"

mkdir -p "$CONFIG_HOME/cut-pet/screenshots"
exec quickshell --path "$SHELL_PATH"
