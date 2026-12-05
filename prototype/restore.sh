#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
stock=$(mktemp)
trap 'unlink "$stock"' EXIT
config="$HOME/.config/hypr"
plugin_dir="$HOME/.config/omarchy/plugins/io.github.gebre-git.glass-player"
stage=/tmp/omarchy-glass-stage1
native="$stage/hyprglass/hyprglass.so"

for file in BarWidget.qml PlayerPopup.qml PlayerSessions.qml NowPlaying.qml SeekTimeline.qml i18n/en.json; do
  git -C "$repo" show "27da18e:$file" > "$stock"
  install -m644 "$stock" "$plugin_dir/$file"
done
sed -i '/ -- omarchy-glass-player-stage1$/d' "$config/hyprland.lua"
if [[ -f "$config/omarchy-glass-player-stage1.lua" ]]; then
  unlink "$config/omarchy-glass-player-stage1.lua"
fi
loaded_plugins=$(hyprctl plugin list)
if [[ $loaded_plugins == *'Plugin hyprglass by'* ]]; then
  if [[ $loaded_plugins == *'Version: 0.11.0-glass-player'* ]]; then
    native="$stage/hyprglass-liquidness/hyprglass.so"
  fi
  hyprctl plugin unload "$native"
fi
hyprctl reload
hyprctl configerrors
omarchy restart shell
