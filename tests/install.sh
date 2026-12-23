#!/bin/bash
# install.sh and uninstall.sh in scratch homes with a stub `omarchy`: nothing outside a temporary
# folder is read or written. Prints a FAIL line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }
expect() { local what=$1; shift; "$@" >/dev/null 2>&1 || fail "$what"; }

mkdir -p "$scratch/bin"
cat >"$scratch/bin/omarchy" <<'STUB'
#!/bin/bash
# stub: `omarchy theme set NAME` records NAME as the active theme, unless STUB_FAIL is set
[[ ${STUB_FAIL:-} ]] && exit 1
[[ $1 == theme && $2 == set ]] || exit 2
echo "$3" >"$HOME/.local/state/omarchy/current/theme.name"
echo "$3" >>"$HOME/omarchy-calls"
STUB
chmod +x "$scratch/bin/omarchy"

new_home() { # new_home NAME [ACTIVE-THEME]
  home=$scratch/$1
  themes=$home/.config/omarchy/themes
  mkdir -p "$home/.local/state/omarchy/current"
  [[ -z ${2:-} ]] || echo "$2" >"$home/.local/state/omarchy/current/theme.name"
}
run() { env -i PATH="$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 "$@"; }

new_home a tokyo-night
mkdir -p "$themes/mine" && echo keep >"$themes/mine/colors.toml"
expect "install" run "$root/install.sh"
for t in omadows omadows-light; do
  for f in colors.toml hyprland.lua omadows.lua omadows_keys.lua omadows_switcher.lua ghostty.conf foot.ini .omadows; do
    [[ -f $themes/$t/$f ]] || fail "install: $t/$f missing"
  done
  [[ ! -e $themes/$t/backgrounds ]] || fail "install: $t has a backgrounds folder (the look ships no wallpapers)"
  cmp -s "$root/lua/omadows.lua" "$themes/$t/omadows.lua" || fail "install: $t/omadows.lua is not the shared file"
  cmp -s "$root/lua/omadows_keys.lua" "$themes/$t/omadows_keys.lua" || fail "install: $t/omadows_keys.lua is not the shared file"
  cmp -s "$root/lua/omadows_switcher.lua" "$themes/$t/omadows_switcher.lua" || fail "install: $t/omadows_switcher.lua is not the shared file"
done
[[ $(cat "$home/.local/state/omadows/previous-theme" 2>/dev/null) == tokyo-night ]] || fail "install: previous theme not recorded"
[[ ! -e $home/.config/omadows ]] || fail "install: made a config folder the user did not ask for"
[[ -z $(find "$themes" -maxdepth 1 -name '.*' ! -name . 2>/dev/null) ]] || fail "install: left a staging folder"

echo stale >"$themes/omadows/stale.txt"
expect "reinstall" run "$root/install.sh"
[[ ! -e $themes/omadows/stale.txt ]] || fail "reinstall: did not replace the folder"
echo omadows >"$home/.local/state/omarchy/current/theme.name"
expect "reinstall while active" run "$root/install.sh"
[[ $(cat "$home/.local/state/omadows/previous-theme") == tokyo-night ]] || fail "reinstall: previous theme overwritten by an Omadows one"

# an earlier install left wallpapers in the look's own theme folders: a reinstall removes them there, and only there
for t in omadows omadows-light; do mkdir -p "$themes/$t/backgrounds" && echo old >"$themes/$t/backgrounds/1-old.jpg"; done
mkdir -p "$themes/mine/backgrounds" "$home/.config/omarchy/backgrounds/omadows"
echo mine >"$themes/mine/backgrounds/1.jpg"; echo mine >"$home/.config/omarchy/backgrounds/omadows/user.jpg"
echo omadows >"$home/.local/state/omarchy/current/theme.name"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1 || fail "reinstall over old wallpapers: failed"
for t in omadows omadows-light; do [[ ! -e $themes/$t/backgrounds ]] || fail "reinstall: the old wallpapers of $t linger"; done
[[ $(cat "$themes/mine/backgrounds/1.jpg") == mine && $(cat "$home/.config/omarchy/backgrounds/omadows/user.jpg") == mine ]] || fail "reinstall: touched a wallpaper that is not the look's own"
grep -q 'Run: omarchy theme set omadows' "$scratch/out" || fail "reinstall: the active theme lost its wallpapers and no reload hint was given"
echo omadows >"$home/.local/state/omarchy/current/theme.name"

# uninstall with an Omadows theme active: switches back first, removes only its own
run STUB_FAIL=1 "$root/uninstall.sh" >/dev/null 2>&1 && fail "uninstall: succeeded although the switch failed"
[[ -d $themes/omadows ]] || fail "uninstall: removed files although the switch failed"
mkdir -p "$home/.config/omadows" && touch "$home/.config/omadows/no-keys"
expect "uninstall" run "$root/uninstall.sh"
[[ $(cat "$home/omarchy-calls") == tokyo-night ]] || fail "uninstall: did not switch back to tokyo-night"
[[ ! -e $themes/omadows && ! -e $themes/omadows-light ]] || fail "uninstall: left an Omadows folder"
[[ $(cat "$themes/mine/colors.toml") == keep ]] || fail "uninstall: touched a foreign theme"
[[ ! -e $home/.local/state/omadows ]] || fail "uninstall: left its state"
[[ -f $home/.config/omadows/no-keys ]] || fail "uninstall: removed the user's no-keys file"
expect "uninstall twice" run "$root/uninstall.sh"

# no earlier theme recorded and an Omadows theme active: say so, remove nothing
new_home c
run "$root/install.sh" >/dev/null 2>&1
echo omadows >"$home/.local/state/omarchy/current/theme.name"
rm -rf "$home/.local/state/omadows"
run "$root/uninstall.sh" >/dev/null 2>&1 && fail "uninstall: went ahead with no theme to go back to"
[[ -d $themes/omadows ]] || fail "uninstall: removed files with no theme to go back to"

# a folder of our name that is not ours: refuse, touch nothing
new_home b
mkdir -p "$themes/omadows-light" && echo mine >"$themes/omadows-light/colors.toml"
run "$root/install.sh" >/dev/null 2>&1 && fail "install: overwrote a foreign folder"
[[ $(cat "$themes/omadows-light/colors.toml") == mine ]] || fail "install: touched a foreign folder"
[[ ! -e $themes/omadows ]] || fail "install: installed one theme and refused the other"

# an Omadows theme that is not active: uninstall removes it without switching
new_home d glassy
run "$root/install.sh" >/dev/null 2>&1
expect "uninstall, other theme active" run "$root/uninstall.sh"
[[ ! -e $home/omarchy-calls ]] || fail "uninstall: switched theme although no Omadows theme was active"
[[ ! -e $themes/omadows ]] || fail "uninstall: left a folder"


# the reload hint: only when the active theme is an Omadows one and its files changed
new_home h tokyo-night
run "$root/install.sh" --files-only >"$scratch/out" 2>&1
grep -q 'Run: omarchy theme set' "$scratch/out" && fail "hint: printed with another theme active"
echo omadows >"$home/.local/state/omarchy/current/theme.name"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1
grep -q 'Run: omarchy theme set' "$scratch/out" && fail "hint: printed although nothing changed"
echo stale >"$themes/omadows/stale.txt"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1
grep -qx 'omadows is active and changed: Run: omarchy theme set omadows' "$scratch/out" || fail "hint: not printed for a changed active theme: $(cat "$scratch/out")"
grep -q 'Run: omarchy theme set omadows-light' "$scratch/out" && fail "hint: named the theme that is not active"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1
grep -q 'Run: omarchy theme set' "$scratch/out" && fail "hint: printed on a second install"
echo omadows-light >"$home/.local/state/omarchy/current/theme.name"
echo stale >"$themes/omadows-light/stale.txt"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1
grep -qx 'omadows-light is active and changed: Run: omarchy theme set omadows-light' "$scratch/out" || fail "hint: wrong name for the light theme"
[[ $(cat "$home/.local/state/omarchy/current/theme.name") == omadows-light && ! -e $home/omarchy-calls ]] || fail "hint: ran omarchy for the user"
echo stale >"$themes/omadows-light/stale.txt"
run "$root/install.sh" >"$scratch/out" 2>&1
[[ $(grep -c 'Run: omarchy theme set' "$scratch/out") == 1 ]] || fail "hint: not exactly once in a full install"

# --floating: records the earlier layout once, sets floating, and uninstall puts it back
cat >"$scratch/bin/omarchy-hyprland-workspace-layout-default" <<'STUB'
#!/bin/bash
f=$HOME/layout
if (($# == 0)); then cat "$f" 2>/dev/null || echo dwindle; else echo "$1" >"$f"; fi
STUB
chmod +x "$scratch/bin/omarchy-hyprland-workspace-layout-default"
new_home floating tokyo-night
expect "install --floating" run "$root/install.sh" --floating
[[ $(cat "$home/layout") == floating ]] || fail "--floating: layout not set to floating"
[[ $(cat "$home/.local/state/omadows/previous-layout") == dwindle ]] || fail "--floating: earlier layout not recorded"
expect "install --floating again" run "$root/install.sh" --floating
[[ $(cat "$home/.local/state/omadows/previous-layout") == dwindle ]] || fail "--floating twice: recorded floating as the original"
expect "uninstall after --floating" run "$root/uninstall.sh"
[[ $(cat "$home/layout") == dwindle ]] || fail "uninstall: layout not put back"
[[ ! -e $home/.local/state/omadows/previous-layout ]] || fail "uninstall: left previous-layout"
run "$root/install.sh" --bogus >/dev/null 2>&1 && fail "install: accepted an unknown flag"
((failed == 0)) && echo "install tests: ok"
exit "$failed"
