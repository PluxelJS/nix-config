#!/bin/sh
set -eu

# Keep Mango's capture modes independent of Mark Shot's annotation tool names.

mode="${1:-region}" # region|screen
action="${2:-clip}" # clip|annotate

if ! command -v mark-shot >/dev/null 2>&1; then
  command -v notify-send >/dev/null 2>&1 && notify-send "Screenshot" "mark-shot 未安装，请先应用 Home Manager"
  echo "mark-shot 未安装" >&2
  exit 127
fi

tool="selection"
case "$action" in
  annotate) tool="pen" ;;
esac

case "$mode" in
  screen)
    exec mark-shot --fullscreen --fullscreen-default-tool "$tool"
    ;;
  region|*)
    exec mark-shot --default-tool "$tool"
    ;;
esac
