#!/bin/bash
# Installs the Windows look (Omadows): its two Omarchy themes, omadows and omadows-light, into ~/.config/omarchy/themes.
# Safe to run again: that is also how you update. It does not switch theme; it prints the commands that do. Needs no root.
# Any other Omarchy theme can wear the look too: ./dress THEME makes windows-THEME (a dressed theme).
# --floating also makes new windows float (Windows-style: titlebars, drag, snap), the way Omarchy's
# Appearance > Workspace Layout does; uninstall.sh puts the earlier default back.
# --appearance also gives apps the look inside: a Fluent GTK theme, Win11 icons, omadows' own cursors and the Selawik
# font. The cursors ship in this repo (appearance/cursors, MIT); the rest is fetched from GitHub at pinned, checksummed versions
# into ~/.local/share. It is applied while the look is on (the
# active theme is an Omadows one or a dressed one), and your own values come back when you leave it or run uninstall.sh.
# --taskbar sets up StartBar like the Windows 11 taskbar (centred icons, clock, snap layouts, grouped windows,
# 85% opacity, bottom edge) by setting eight keys (up to thirteen with a StartBar that has the Super tap, the Quick Settings flyout, the tray overflow and the Task View button, the last one only with --taskview) of its entry in ~/.config/omarchy/shell.json; it never
# creates the file or the entry. Each earlier value is recorded and uninstall.sh puts it back.
# --topbar takes Omarchy's network, bluetooth, audio and tray widgets off the top bar while StartBar's Quick Settings and
# tray overflow (set by --taskbar) show the same icons; each one's place is recorded and uninstall.sh puts it back (taskbar/omadows-topbar).
# --switcher installs the Alt+Tab window switcher (plugin-switcher/, a shell plugin) into ~/.config/omarchy/plugins and
# enables it. The look takes Alt+Tab for it only while it is installed and enabled; uninstall.sh disables and removes it.
# --taskview installs the Win+Tab Task View: omaview, a shell plugin from its own repo (github.com/bmaltais/omaview, MIT, public), fetched at the
# commit pinned in taskview/omaview.conf and enabled. The look takes Super+Tab for it only while
# it is installed and enabled (Omarchy's next/previous workspace move to Super+Ctrl+Right/Left); with --taskbar, StartBar's Task
# View button too. uninstall.sh disables and removes it.
# --desktop puts icons on the desktop (Files, Trash and the files of the desktop folder) and a right-click desktop menu, Windows
# style: plugin-desktop/, a shell plugin installed into ~/.config/omarchy/plugins and enabled. uninstall.sh disables and removes it.
# --sounds gives each notification a short CC0 sound (Omarchy plays none): a user service, omadows-sounds, that watches the session bus.
# Your own files in ~/.config/omadows/sounds win over the shipped ones; uninstall.sh stops and removes the service.
# --redress (opt-in) keeps the look when you pick a plain theme in Omarchy's picker: that theme is dressed and windows-THEME is set.
# ./accent (not an install flag) makes the accent follow the wallpaper, in the look's own themes and in dressed ones; a reinstall puts
# the colour you set back into the new theme files, and brings the Lua modules of the dressed themes up to date (./dress --refresh-modules).
# --files-only installs the theme folders and nothing else: no extras, no hints, except one: when a theme of the look is
# the active one and its files changed, it says "Run: omarchy theme set NAME", because Omarchy takes backgrounds and
# colours from a rendered copy of the active theme, which only `omarchy theme set` refreshes (it never runs that for you).
# The extras are turned on and off one by one with ./extras (these flags call it); omalook uses both.
# (OMADOWS_ASSETS_CONF and OMADOWS_TASKVIEW_CONF point at other pins files; the tests use them.)
set -eu

floating=0
appearance=0
taskbar=0
topbar=0
switcher=0
taskview=0
desktop=0
sounds=0
redress=0
files_only=0
for arg in "$@"; do
  case $arg in
    --floating) floating=1 ;;
    --appearance) appearance=1 ;;
    --taskbar) taskbar=1 ;;
    --topbar) topbar=1 ;;
    --switcher) switcher=1 ;;
    --taskview) taskview=1 ;;
    --desktop) desktop=1 ;;
    --sounds) sounds=1 ;;
    --redress) redress=1 ;;
    --files-only) files_only=1 ;;
    *) echo "usage: install.sh [--floating] [--appearance] [--taskbar] [--topbar] [--switcher] [--desktop] [--taskview] [--sounds] [--redress] | --files-only" >&2; exit 1 ;;
  esac
done

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dest=$HOME/.config/omarchy/themes
state=${XDG_STATE_HOME:-$HOME/.local/state}/omadows
marker=.omadows

# A fingerprint of a folder's files, to tell whether an install changed the active theme.
tree_sum() {
  if [[ -d $1 ]]; then (cd "$1" && find . -type f -print0 | sort -z | xargs -0 -r sha256sum | sha256sum); else echo none; fi
}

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

((switcher)) && "$here/extras" check switcher
((taskview)) && "$here/extras" check taskview
((desktop)) && "$here/extras" check desktop
((sounds)) && "$here/extras" check sounds
((redress)) && "$here/extras" check redress

# The active theme, when it belongs to the look (an Omadows one or a dressed one): its files before the install, to compare after (the accent put back included).
active=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
before=
[[ -n $active && -f $dest/$active/$marker ]] && before=$(tree_sum "$dest/$active")

mkdir -p "$dest"
stage=
trap '[[ -z $stage ]] || rm -rf "$stage"' EXIT
for name in "${themes[@]}"; do
  stage=$(mktemp -d "$dest/.$name.XXXXXX")
  chmod 755 "$stage"
  cp -R "$here/themes/$name/." "$stage/"
  cp "$here/lua/omadows.lua" "$here/lua/omadows_keys.lua" "$here/lua/omadows_switcher.lua" "$stage/"
  echo "Installed by omadows install.sh. Reinstalling replaces this folder; uninstall.sh removes it." >"$stage/$marker"
  # The look ships no wallpapers (no backgrounds/ folder). An earlier version did: replacing the look's own folder whole also
  # removes the wallpapers it installed there, and nothing outside this folder.
  rm -rf "${dest:?}/$name"
  mv "$stage" "$dest/$name"
  stage=
  echo "installed $name"
done

# Remember the theme to go back to: the active one, unless it belongs to the look.
if [[ -n $active && ! -f $dest/$active/$marker ]]; then
  mkdir -p "$state"
  echo "$active" >"$state/previous-theme"
fi

# An accent colour you set with ./accent survives the reinstall: it is written into the fresh theme files again.
if [[ -f $state/accent.json ]]; then
  "$here/accent" --reapply || echo "install: could not put your accent colour back; run ./accent --status, or ./accent --reset." >&2
fi

# The dressed themes carry their own copy of the look's Lua modules: bring them up to date with this checkout.
"$here/dress" --refresh-modules >/dev/null || echo "install: could not refresh the modules of the dressed themes; run ./dress --refresh-modules" >&2

# Omarchy reads backgrounds and colours from a rendered copy of the active theme: only `omarchy theme set` renders it again.
reload_hint=0
[[ -n $before && $(tree_sum "$dest/$active") != "$before" ]] && reload_hint=1

if ((files_only)); then
  ((reload_hint)) && echo "$active is active and changed: Run: omarchy theme set $active"
  exit 0
fi

# The extras, one script each (extras): on when asked for, otherwise a hint.
if ((appearance)); then
  "$here/extras" on --refresh appearance
else
  echo
  echo "For the look inside apps (GTK theme, icons, cursor, font), run: ./install.sh --appearance"
fi

if ((floating)); then
  "$here/extras" on floating
else
  echo
  echo "For Windows-style floating windows, run: ./install.sh --floating"
fi

if ((taskview)); then
  "$here/extras" on taskview
else
  echo
  echo "For a Windows-style Win+Tab Task View (the omaview plugin, fetched from its own repo), run: ./install.sh --taskview"
fi

if ((taskbar)); then
  "$here/extras" on taskbar
else
  echo
  echo "For StartBar set up like the Windows 11 taskbar, run: ./install.sh --taskbar"
fi

if ((topbar)); then
  "$here/extras" on topbar
else
  echo
  echo "For the top bar without the icons StartBar's Quick Settings already shows, run: ./install.sh --taskbar --topbar"
fi

if ((switcher)); then
  "$here/extras" on switcher
else
  echo
  echo "For a Windows-style Alt+Tab window switcher, run: ./install.sh --switcher"
fi

if ((desktop)); then
  "$here/extras" on desktop
else
  echo
  echo "For desktop icons and a right-click desktop menu, run: ./install.sh --desktop"
fi

if ((sounds)); then
  "$here/extras" on sounds
else
  echo
  echo "For a short (CC0, not Windows) sound on each notification, run: ./install.sh --sounds"
fi

if ((redress)); then
  "$here/extras" on redress
else
  echo
  echo "To keep the look when you pick a plain theme in Omarchy's picker (it is dressed, then windows-THEME is set), run: ./install.sh --redress"
fi

echo
echo "Switch with one of:"
for name in "${themes[@]}"; do
  echo "  omarchy theme set $name"
done
# A theme of the look in use also has to load again for an extra just turned on (its keys, Alt+Tab, Win+Tab).
if [[ -n $before ]] && ((reload_hint || appearance || floating || taskbar || topbar || switcher || taskview)); then
  echo "$active is active: Run: omarchy theme set $active"
fi
echo
echo "The look also takes Super+E, L, I, V, Shift+S, Ctrl+Shift+Esc, Alt+F4 and the arrows;"
echo "with StartBar also Super+D (show desktop) and a tap of Super (Start menu), with --switcher Alt+Tab and with --taskview Win+Tab (Omarchy's next/previous workspace move to Super+Ctrl+Right/Left)."
echo "To keep Omarchy's own keys: mkdir -p ~/.config/omadows && touch ~/.config/omadows/no-keys"
