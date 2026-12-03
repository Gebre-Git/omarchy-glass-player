#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
stock=$(mktemp)
trap 'unlink "$stock"' EXIT
config="$HOME/.config/hypr"
popup="$HOME/.config/omarchy/plugins/io.github.gebre-git.glass-player/PlayerPopup.qml"
native=/tmp/omarchy-glass-stage1/hyprglass/hyprglass.so

git -C "$repo" show 27da18e:PlayerPopup.qml > "$stock"
install -m644 "$stock" "$popup"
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
