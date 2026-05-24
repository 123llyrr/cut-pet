#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SHELL_PATH="${CUT_PET_SHELL_PATH:-$ROOT/cut-pet-ui/shell.qml}"

is_running() {
  quickshell list --all 2>/dev/null | grep -F "Config path: $SHELL_PATH" >/dev/null
}

wait_for_stop() {
  local deadline=$((SECONDS + 5))
  while is_running; do
    if (( SECONDS >= deadline )); then
      kill_by_shell_path KILL
      break
    fi
    sleep 0.1
  done
}

kill_by_shell_path() {
  local signal=${1:-TERM}
  local cmdline pid has_path arg
  local -a args

  for cmdline in /proc/[0-9]*/cmdline; do
    [[ -r "$cmdline" ]] || continue
    pid=${cmdline#/proc/}
    pid=${pid%/cmdline}
    [[ "$pid" != "$$" ]] || continue

    args=()
    mapfile -d '' -t args < "$cmdline" 2>/dev/null || continue
    [[ ${#args[@]} -gt 0 ]] || continue
    [[ "${args[0]##*/}" == "quickshell" ]] || continue

    has_path=0
    for arg in "${args[@]}"; do
      if [[ "$arg" == "$SHELL_PATH" ]]; then
        has_path=1
        break
      fi
    done

    if (( has_path )); then
      kill -"$signal" "$pid" 2>/dev/null || true
    fi
  done
}

quickshell kill --path "$SHELL_PATH" --any-display >/dev/null 2>&1 || true
kill_by_shell_path TERM
wait_for_stop
