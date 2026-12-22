#!/bin/bash
# Installs the Omadows themes into ~/.config/omarchy/themes. Safe to run again: that is also how you
# update. It does not switch theme; it prints the commands that do. Needs no root.
# --floating also makes new windows float (Windows-style: titlebars, drag, snap), the way Omarchy's
# Appearance > Workspace Layout does; uninstall.sh puts the earlier default back.
set -eu

floating=0
case ${1:-} in
  "") ;;
  --floating) floating=1 ;;
  *) echo "usage: install.sh [--floating]" >&2; exit 1 ;;
esac

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dest=$HOME/.config/omarchy/themes
state=${XDG_STATE_HOME:-$HOME/.local/state}/omadows
marker=.omadows

themes=()
for dir in "$here"/themes/*/; do
  themes+=("$(basename "$dir")")
done

# A folder with one of our names that is not ours is somebody's own theme: touch nothing.
for name in "${themes[@]}"; do
  if [[ -e $dest/$name && ! -f $dest/$name/$marker ]]; then
    echo "install: $dest/$name exists and is not an omadows theme; not touching it." >&2
    echo "install: move or rename it, then run this again." >&2
    exit 1
  fi
done

mkdir -p "$dest"
stage=
trap '[[ -z $stage ]] || rm -rf "$stage"' EXIT
for name in "${themes[@]}"; do
  stage=$(mktemp -d "$dest/.$name.XXXXXX")
  chmod 755 "$stage"
  cp -R "$here/themes/$name/." "$stage/"
  cp "$here/lua/omadows.lua" "$here/lua/omadows_keys.lua" "$stage/"
  echo "Installed by omadows install.sh. Reinstalling replaces this folder; uninstall.sh removes it." >"$stage/$marker"
  rm -rf "${dest:?}/$name"
  mv "$stage" "$dest/$name"
  stage=
  echo "installed $name"
done

# Remember the theme to go back to: the active one, unless it is an Omadows theme.
active=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
if [[ -n $active && ! -f $dest/$active/$marker ]]; then
  mkdir -p "$state"
  echo "$active" >"$state/previous-theme"
fi

if ((floating)); then
  previous_layout=$(omarchy-hyprland-workspace-layout-default 2>/dev/null || true)
  if [[ -z $previous_layout ]]; then
    echo "install: could not read the workspace layout; leaving it alone." >&2
  else
    mkdir -p "$state"
    # Keep the first recorded layout: running this twice must not record "floating" as the original.
    [[ -f $state/previous-layout ]] || echo "$previous_layout" >"$state/previous-layout"
    omarchy-hyprland-workspace-layout-default floating || echo "install: could not set the floating layout." >&2
  fi
else
  echo
  echo "For Windows-style floating windows, run: ./install.sh --floating"
fi

echo
echo "Switch with one of:"
for name in "${themes[@]}"; do
  echo "  omarchy theme set $name"
done
if [[ -n $active && -f $dest/$active/$marker ]]; then
  echo "$active is active: run 'omarchy theme set $active' again to load this update."
fi
echo
echo "The theme also takes Super+E, D, L, I, V, Shift+S, Ctrl+Shift+Esc, Alt+F4 and the arrows."
echo "To keep Omarchy's own keys: mkdir -p ~/.config/omadows && touch ~/.config/omadows/no-keys"
