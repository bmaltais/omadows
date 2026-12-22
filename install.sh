#!/bin/bash
# Installs the Omadows themes into ~/.config/omarchy/themes. Safe to run again: that is also how you
# update. It does not switch theme; it prints the commands that do. Needs no root.
# --floating also makes new windows float (Windows-style: titlebars, drag, snap), the way Omarchy's
# Appearance > Workspace Layout does; uninstall.sh puts the earlier default back.
# --appearance also gives apps the look inside: a Fluent GTK theme, Win11 icons, a Fluent cursor and the Selawik
# font, fetched from GitHub at pinned, checksummed versions into ~/.local/share. It is applied while an Omadows
# theme is active, and your own values come back when you leave it or run uninstall.sh.
# --taskbar sets up StartBar like the Windows 11 taskbar (centred icons, clock, snap layouts, grouped windows,
# 85% opacity, bottom edge) by setting eight keys of its entry in ~/.config/omarchy/shell.json; it never
# creates the file or the entry. Each earlier value is recorded and uninstall.sh puts it back.
# --switcher installs the Alt+Tab window switcher (plugin-switcher/, a shell plugin) into ~/.config/omarchy/plugins and
# enables it. The themes take Alt+Tab for it only while it is installed and enabled; uninstall.sh disables and removes it.
# (OMADOWS_ASSETS_CONF points at another pins file; the tests use it.)
set -eu

floating=0
appearance=0
taskbar=0
switcher=0
for arg in "$@"; do
  case $arg in
    --floating) floating=1 ;;
    --appearance) appearance=1 ;;
    --taskbar) taskbar=1 ;;
    --switcher) switcher=1 ;;
    *) echo "usage: install.sh [--floating] [--appearance] [--taskbar] [--switcher]" >&2; exit 1 ;;
  esac
done

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dest=$HOME/.config/omarchy/themes
state=${XDG_STATE_HOME:-$HOME/.local/state}/omadows
marker=.omadows
switcher_id=io.github.bmaltais.omadows-switcher
switcher_dest=$HOME/.config/omarchy/plugins/$switcher_id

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

if ((switcher)) && [[ -e $switcher_dest && ! -f $switcher_dest/$marker ]]; then
  echo "install: $switcher_dest exists and is not an omadows plugin; not touching it." >&2
  echo "install: move or rename it, then run this again." >&2
  exit 1
fi

mkdir -p "$dest"
stage=
trap '[[ -z $stage ]] || rm -rf "$stage"' EXIT
for name in "${themes[@]}"; do
  stage=$(mktemp -d "$dest/.$name.XXXXXX")
  chmod 755 "$stage"
  cp -R "$here/themes/$name/." "$stage/"
  cp "$here/lua/omadows.lua" "$here/lua/omadows_keys.lua" "$here/lua/omadows_switcher.lua" "$stage/"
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

hook=$HOME/.config/omarchy/hooks/theme-set.d/omadows-appearance
if ((appearance)); then
  # The hook file is Omarchy's way to run something after a theme switch. One that is not ours stays.
  if [[ -e $hook ]] && ! grep -qx '# omadows-appearance' "$hook"; then
    echo "install: $hook exists and is not omadows'; not touching it." >&2
    exit 1
  fi
  "$here/appearance/omadows-appearance" --install-assets "${OMADOWS_ASSETS_CONF:-$here/appearance/assets.conf}"
  mkdir -p "$(dirname "$hook")"
  cp "$here/appearance/omadows-appearance" "$hook"
  bash "$hook" --record
  if [[ -n $active && -f $dest/$active/$marker ]]; then
    bash "$hook" "$active" && echo "applied the look for $active"
  else
    echo "The look is applied when you switch to an Omadows theme."
  fi
else
  echo
  echo "For the look inside apps (GTK theme, icons, cursor, font), run: ./install.sh --appearance"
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

if ((taskbar)); then
  "$here/taskbar/omadows-taskbar" apply
else
  echo
  echo "For StartBar set up like the Windows 11 taskbar, run: ./install.sh --taskbar"
fi

if ((switcher)); then
  # Copied through a staging folder, so a plugin being reloaded never sees half of it.
  mkdir -p "$(dirname "$switcher_dest")"
  stage=$(mktemp -d "$(dirname "$switcher_dest")/.$switcher_id.XXXXXX")
  chmod 755 "$stage"
  cp -R "$here/plugin-switcher/." "$stage/"
  echo "Installed by omadows install.sh --switcher. Reinstalling replaces this folder; uninstall.sh removes it." >"$stage/$marker"
  rm -rf "${switcher_dest:?}"
  mv "$stage" "$switcher_dest"
  stage=
  echo "installed the Alt+Tab plugin $switcher_id"
  # The running shell has to know the new folder before it can enable it. Both are best effort: with no shell running,
  # enable it later with: omarchy plugin enable $switcher_id
  omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
  if omarchy plugin enable "$switcher_id"; then
    echo "enabled it; the themes take Alt+Tab for it the next time one loads (omarchy theme set NAME)"
  else
    echo "install: could not enable it. Start the Omarchy shell, then run: omarchy plugin enable $switcher_id" >&2
  fi
else
  echo
  echo "For a Windows-style Alt+Tab window switcher, run: ./install.sh --switcher"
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
echo "The theme also takes Super+E, L, I, V, Shift+S, Ctrl+Shift+Esc, Alt+F4 and the arrows;"
echo "with StartBar also Super+D (show desktop) and a tap of Super (Start menu), and with --switcher Alt+Tab."
echo "To keep Omarchy's own keys: mkdir -p ~/.config/omadows && touch ~/.config/omadows/no-keys"
