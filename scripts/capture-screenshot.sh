#!/usr/bin/env bash
set -u

output_path=${1:-}
if [[ -z "$output_path" ]]; then
  echo "missing output path" >&2
  exit 2
fi

output_dir=$(dirname "$output_path")
if ! mkdir -p "$output_dir"; then
  echo "无法创建截图目录。" >&2
  exit 1
fi

if [[ -n "${CUT_PET_SCREENSHOT_REGION:-}" ]]; then
  region=$CUT_PET_SCREENSHOT_REGION
else
  if ! region=$(slurp -d -b 0b1020aa -c ff2d75ff -s ff2d7555 -w 5); then
    echo "截图已取消。" >&2
    exit 130
  fi
fi

if [[ -z "${region//[[:space:]]/}" ]]; then
  echo "没有选择截图区域。" >&2
  exit 130
fi

tmp_path="${output_path}.tmp"
rm -f "$tmp_path"

if grim -g "$region" "$tmp_path"; then
  :
else
  status=$?
  rm -f "$tmp_path"
  echo "截图保存失败。" >&2
  exit "$status"
fi

if [[ ! -s "$tmp_path" ]]; then
  rm -f "$tmp_path"
  echo "截图文件为空。" >&2
  exit 1
fi

mv "$tmp_path" "$output_path"
printf '%s\n' "$output_path"
