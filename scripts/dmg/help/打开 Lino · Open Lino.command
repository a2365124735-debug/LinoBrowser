#!/bin/bash
# Clear the download quarantine flag and open Lino after it has been installed.

set -euo pipefail

candidates=(
  "/Applications/Lino.app"
  "/Applications/Vellum.app"
  "$HOME/Applications/Lino.app"
  "$HOME/Applications/Vellum.app"
)

app=""
for candidate in "${candidates[@]}"; do
  if [[ -d "$candidate" ]]; then
    app="$candidate"
    break
  fi
done

if [[ -z "$app" ]]; then
  osascript -e 'display alert "找不到 Lino / Lino not found" message "请先把 Lino 拖到「应用程序」文件夹，然后再运行此脚本。\n\nDrag Lino into Applications first, then run this script again." as warning'
  exit 1
fi

xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
open "$app"

osascript -e 'display notification "已尝试打开 Lino。 / Tried to open Lino." with title "Lino"'
