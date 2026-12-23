#!/bin/bash
# Removes the Omadows themes, and nothing else. If an Omadows theme is active, switches back first to
# the theme that was active when you installed; if that fails, nothing is removed.
set -eu

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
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
rm -f "$state/previous-theme" "$state/accent.json"   # the themes, with the accent written in them, are gone

# The extras (install.sh --floating, --taskview, --taskbar, --switcher, --desktop, --appearance, --sounds, --redress), each back to what it was: see ./extras.
"$here/extras" off all
rm -f "$state/taskbar-memory.json"   # the memory of tweaks omadows kept before omalook took it over (omadows#16)
# What --appearance fetched (extras off leaves it, so that turning it on again needs no download), and the state.
"$here/appearance/omadows-appearance" --remove-assets
rmdir "$state" 2>/dev/null || true

# The keys lived in the theme folders. Your no-keys and appearance-skip files and sounds folder, if you made them, are yours: they stay.
for kept in no-keys appearance-skip sounds; do
  if [[ -e ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/$kept ]]; then
    echo "kept ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/$kept (delete it to forget it)"
  fi
done
