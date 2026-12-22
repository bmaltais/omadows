#!/bin/bash
# Removes the Omadows themes, and nothing else. If an Omadows theme is active, switches back first to
# the theme that was active when you installed; if that fails, nothing is removed.
set -eu

dest=$HOME/.config/omarchy/themes
state=${XDG_STATE_HOME:-$HOME/.local/state}/omadows
marker=.omadows

ours=()
for dir in "$dest"/*/; do
  [[ -f $dir$marker ]] && ours+=("$(basename "$dir")")
done
active=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
for name in "${ours[@]}"; do
  [[ $name == "$active" ]] || continue
  previous=$(cat "$state/previous-theme" 2>/dev/null || true)
  if [[ -z $previous ]]; then
    echo "uninstall: $active is active and no earlier theme is recorded." >&2
    echo "uninstall: pick another theme with 'omarchy theme set', then run this again. Nothing removed." >&2
    exit 1
  fi
  if ! omarchy theme set "$previous"; then
    echo "uninstall: could not switch back to $previous. Nothing removed." >&2
    echo "uninstall: switch to another theme yourself, then run this again." >&2
    exit 1
  fi
  echo "switched back to $previous"
done

for name in "${ours[@]}"; do
  rm -rf "${dest:?}/$name"
  echo "removed $name"
done
((${#ours[@]} > 0)) || echo "uninstall: no omadows themes in $dest"
rm -f "$state/previous-theme"

# The workspace layout install.sh --floating replaced.
if [[ -f $state/previous-layout ]]; then
  previous_layout=$(cat "$state/previous-layout")
  if omarchy-hyprland-workspace-layout-default "$previous_layout"; then
    echo "workspace layout back to $previous_layout"
    rm -f "$state/previous-layout"
  else
    echo "uninstall: could not set the layout back to $previous_layout; run: omarchy hyprland workspace layout default $previous_layout" >&2
  fi
fi
rmdir "$state" 2>/dev/null || true

# The keys lived in the theme folders. Your no-keys file, if you made one, is yours: it stays.
if [[ -e ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/no-keys ]]; then
  echo "kept ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/no-keys (delete it to forget it)"
fi
