#!/usr/bin/env bash
set -euo pipefail

signal=${1:-TERM}
root_pid=${2:-}

if [[ ! "$signal" =~ ^(TERM|KILL|INT|HUP|QUIT|[0-9]+)$ ]]; then
  echo "invalid signal: $signal" >&2
  exit 2
fi

if [[ ! "$root_pid" =~ ^[0-9]+$ ]] || (( root_pid <= 1 )); then
  echo "invalid pid: $root_pid" >&2
  exit 2
fi

collect_descendants() {
  local parent=$1
  local child

  while IFS= read -r child; do
    [[ -n "$child" ]] || continue
    collect_descendants "$child"
    printf '%s\n' "$child"
  done < <(pgrep -P "$parent" 2>/dev/null || true)
}

if ! kill -0 "$root_pid" 2>/dev/null; then
  exit 0
fi

mapfile -t descendants < <(collect_descendants "$root_pid")

for pid in "${descendants[@]}"; do
  kill -"$signal" "$pid" 2>/dev/null || true
done

kill -"$signal" "$root_pid" 2>/dev/null || true
