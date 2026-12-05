#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
stock=$(mktemp)
trap 'unlink "$stock"' EXIT
config="$HOME/.config/hypr"
plugin_dir="$HOME/.config/omarchy/plugins/io.github.gebre-git.glass-player"
native=/tmp/omarchy-glass-stage1/hyprglass/hyprglass.so

for file in BarWidget.qml PlayerPopup.qml PlayerSessions.qml NowPlaying.qml SeekTimeline.qml i18n/en.json; do
  git -C "$repo" show "27da18e:$file" > "$stock"
  install -m644 "$stock" "$plugin_dir/$file"
done
sed -i '/ -- omarchy-glass-player-stage1$/d' "$config/hyprland.lua"
if [[ -f "$config/omarchy-glass-player-stage1.lua" ]]; then
  unlink "$config/omarchy-glass-player-stage1.lua"
fi
if hyprctl plugin list | grep 'Plugin hyprglass by' >/dev/null; then
  hyprctl plugin unload "$native"
fi
hyprctl reload
hyprctl configerrors
omarchy restart shell
