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

# StartBar's settings (install.sh --taskbar): each key back to what it was, where it is still the preset's.
"$here/taskbar/omadows-taskbar" restore || echo "uninstall: could not put StartBar's settings back; see above." >&2

# The Alt+Tab plugin (install.sh --switcher): off, then gone. The shell may not be running; the plugin is removed either
# way. A folder of that name without our marker is somebody's own and stays.
switcher_id=io.github.bmaltais.omadows-switcher
switcher_dest=$HOME/.config/omarchy/plugins/$switcher_id
if [[ -f $switcher_dest/$marker ]]; then
  omarchy plugin disable "$switcher_id" >/dev/null 2>&1 || true
  rm -rf "${switcher_dest:?}"
  echo "removed the Alt+Tab plugin $switcher_id"
fi

# The look inside apps (install.sh --appearance): your values back where they are still ours, then the
# hook, the GTK theme, icons, cursor and font go. A hook that is not ours stays.
hook=$HOME/.config/omarchy/hooks/theme-set.d/omadows-appearance
"$here/appearance/omadows-appearance" --restore
if [[ -f $hook ]] && grep -qx '# omadows-appearance' "$hook"; then
  rm -f "$hook"
  echo "removed $hook"
fi
"$here/appearance/omadows-appearance" --remove-assets
rmdir "$state" 2>/dev/null || true

# The keys lived in the theme folders. Your no-keys file, if you made one, is yours: it stays.
if [[ -e ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/no-keys ]]; then
  echo "kept ${XDG_CONFIG_HOME:-$HOME/.config}/omadows/no-keys (delete it to forget it)"
fi
