#!/bin/bash
# install.sh --appearance and uninstall.sh in scratch homes: fake pinned archives, a file-backed gsettings,
# stub curl and hyprctl. No network, nothing outside a temporary folder is read or written. Prints a FAIL
# line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }
expect() { # expect WHAT COMMAND...: shows the output when it fails
  local what=$1 out
  shift
  out=$("$@" 2>&1) || { fail "$what"; printf '    %s\n' "${out//$'\n'/$'\n    '}"; }
}

# ---- fixtures: the three archives (the cursors are not downloaded: they come from appearance/cursors), as small as the install steps allow
fx=$scratch/fixtures
mkdir -p "$fx"
python3 -I - "$fx" <<'PY'
import io, os, sys, tarfile, zipfile
out = sys.argv[1]
def tar(name, files):
    with tarfile.open(os.path.join(out, name), "w:gz") as t:
        for path, text, mode in files:
            data = text.encode()
            info = tarfile.TarInfo("top/" + path)
            info.size, info.mode = len(data), mode
            t.addfile(info, io.BytesIO(data))
gtk = [("COPYING", "gpl", 0o644), ("src/gtk/assets/a.png", "png", 0o644), ("src/gtk/scalable/s.svg", "svg", 0o644)]
for g in ("3.0", "4.0"):
    for v in ("Light", "Dark"):
        gtk.append((f"src/gtk/{g}/gtk-{v}.css", f"{v}-{g}", 0o644))
tar("gtk.tar.gz", gtk)
installer = """#!/bin/bash
# fake of the upstream icon installer: -d DIR -n NAME -t VARIANT
while (($#)); do case $1 in -d) d=$2; shift 2;; -n) n=$2; shift 2;; -t) shift 2;; *) exit 9;; esac; done
for v in "" -dark; do mkdir -p "$d/$n$v"; printf '[Icon Theme]\\nName=Win11\\nInherits=hicolor,breeze\\n' >"$d/$n$v/index.theme"; done
"""
tar("icons.tar.gz", [("install.sh", installer, 0o755)])
with zipfile.ZipFile(os.path.join(out, "font.zip"), "w") as z:
    z.writestr("selawk.ttf", "ttf")
    z.writestr("selawk.woff", "woff")
PY
conf=$scratch/assets.conf
{
  echo "# fixtures"
  for pair in "fluent-gtk:gtk.tar.gz" "win11-icons:icons.tar.gz" "selawik:font.zip"; do
    echo "${pair%%:*} https://example.invalid/${pair#*:} $(sha256sum "$fx/${pair#*:}" | cut -d' ' -f1)"
  done
} >"$conf"
sed 's/^\(selawik .* \)[0-9a-f]\{64\}$/\10000000000000000000000000000000000000000000000000000000000000000/' "$conf" >"$scratch/bad.conf"

mkdir -p "$scratch/bin"
cat >"$scratch/bin/curl" <<STUB
#!/bin/bash
# stub: copies the fixture named by the URL's last part to the -o file
while (( \$# )); do case \$1 in -o) out=\$2; shift 2;; -*) shift;; *) url=\$1; shift;; esac; done
[[ \$url == https://example.invalid/* ]] || exit 22
cp "$fx/\${url##*/}" "\$out"
STUB
cat >"$scratch/bin/gsettings" <<'STUB'
#!/bin/bash
# stub: org.gnome.desktop.interface kept as one file per key under $HOME/gs; values are stored as given
f=$HOME/gs/$3
case $1 in
  get) cat "$f" ;;
  set) echo "$4" >"$f" ;;
  *) exit 2 ;;
esac
STUB
cat >"$scratch/bin/hyprctl" <<'STUB'
#!/bin/bash
echo "$*" >>"$HOME/hyprctl-calls"
STUB
cat >"$scratch/bin/omarchy" <<'STUB'
#!/bin/bash
[[ $1 == theme && $2 == set ]] || exit 2
echo "$3" >"$HOME/.local/state/omarchy/current/theme.name"
STUB
chmod +x "$scratch"/bin/*

new_home() { # new_home NAME ACTIVE-THEME: the user's settings are the stock ones
  home=$scratch/$1
  hook=$home/.config/omarchy/hooks/theme-set.d/omadows-appearance
  mkdir -p "$home/.local/state/omarchy/current" "$home/gs" "$home/.config/qtengine"
  echo "$2" >"$home/.local/state/omarchy/current/theme.name"
  # as if installed from another theme earlier, so uninstall has a theme to go back to
  mkdir -p "$home/.local/state/omadows" && echo tokyo-night >"$home/.local/state/omadows/previous-theme"
  printf "'Adwaita'\n" >"$home/gs/gtk-theme"
  printf "'Adwaita'\n" >"$home/gs/icon-theme"
  printf "'default'\n" >"$home/gs/cursor-theme"
  printf "'Adwaita Sans 11'\n" >"$home/gs/font-name"
  printf "24\n" >"$home/gs/cursor-size"
  echo '{"theme":{"iconTheme":"Adwaita","style":"Fusion","font":{"family":"Adwaita Sans","size":11}},"misc":{"x":1}}' >"$home/.config/qtengine/config.json"
}
run() { env -i PATH="$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 DBUS_SESSION_BUS_ADDRESS=stub HYPRLAND_INSTANCE_SIGNATURE=stub OMADOWS_ASSETS_CONF="${assets_conf:-$conf}" "$@"; }
gs() { tr -d "'" <"$home/gs/$1"; }
qt() { jq -r "$1" "$home/.config/qtengine/config.json"; }
snapshot() { # everything the user could notice, in one string
  echo "$(gs gtk-theme)|$(gs icon-theme)|$(gs cursor-theme)|$(gs font-name)|$(qt .theme.iconTheme)|$(qt .theme.font.family)"
}
stock='Adwaita|Adwaita|default|Adwaita Sans 11|Adwaita|Adwaita Sans'

# ---- without --appearance: nothing of it
new_home plain omadows-light
before=$(snapshot)
expect "install without --appearance" run "$root/install.sh"
[[ $(snapshot) == "$before" ]] || fail "plain install: changed a setting"
[[ ! -e $hook && ! -e $home/.local/share/icons && ! -e $home/.local/share/themes ]] || fail "plain install: installed appearance files"
expect "uninstall of a plain install" run "$root/uninstall.sh"

# ---- --appearance with an Omadows theme active: assets, hook and settings
new_home a omadows-light
mkdir -p "$home/.local/share/icons/Fluent-cursors" "$home/.local/share/themes/Fluent-Dark"
echo mine >"$home/.local/share/icons/Fluent-cursors/keep"
echo mine >"$home/.local/share/themes/Fluent-Dark/keep"
expect "install --appearance" run "$root/install.sh" --appearance
share=$home/.local/share
for d in themes/Omadows-Light themes/Omadows-Dark icons/Omadows-Win11 icons/Omadows-Win11-dark icons/Omadows-Cursors fonts/omadows; do
  [[ -f $share/$d/.omadows ]] || fail "appearance: $d missing or unmarked"
done
[[ $(cat "$share/themes/Omadows-Light/gtk-3.0/gtk.css") == Light-3.0 ]] || fail "appearance: Light gtk.css is not the Light file"
[[ $(cat "$share/themes/Omadows-Light/gtk-4.0/gtk-dark.css") == Dark-4.0 ]] || fail "appearance: gtk-dark.css is not the Dark file"
[[ $(cat "$share/themes/Omadows-Dark/gtk-3.0/gtk.css") == Dark-3.0 ]] || fail "appearance: Dark gtk.css is not the Dark file"
[[ -f $share/themes/Omadows-Light/gtk-4.0/assets/scalable/s.svg ]] || fail "appearance: scalable assets missing"
cur=$share/icons/Omadows-Cursors
[[ $(head -c4 "$cur/cursors/default") == Xcur && -L $cur/cursors/left_ptr && $(readlink "$cur/cursors/left_ptr") == default ]] || fail "appearance: cursor is not this repo's theme"
diff -r "$root/appearance/cursors/Omadows-Cursors" "$cur" -x COPYING -x .omadows >/dev/null || fail "appearance: installed cursors differ from appearance/cursors/Omadows-Cursors"
cmp -s "$root/LICENSE" "$cur/COPYING" || fail "appearance: cursor licence not installed"
grep -qx 'Name=Omadows-Cursors' "$cur/index.theme" || fail "appearance: cursor theme not named Omadows-Cursors"
run "$root/appearance/omadows-appearance" --assets-installed || fail "appearance: assets not reported as installed"
grep -qx 'Inherits=hicolor,breeze,Adwaita' "$share/icons/Omadows-Win11/index.theme" || fail "appearance: icons do not fall back to Adwaita"
grep -qx 'Name=Omadows-Win11-dark' "$share/icons/Omadows-Win11-dark/index.theme" || fail "appearance: icon theme not renamed"
[[ -f $share/fonts/omadows/selawk.ttf && ! -e $share/fonts/omadows/selawk.woff ]] || fail "appearance: font files wrong"
cmp -s "$root/appearance/omadows-appearance" "$hook" || fail "appearance: hook is not the shared script"
[[ $(cat "$home/.local/state/omadows/appearance/cursor") == Omadows-Cursors ]] || fail "appearance: cursor name not left for the Lua"
[[ $(snapshot) == 'Omadows-Light|Omadows-Win11|Omadows-Cursors|Selawik 11|Omadows-Win11|Selawik' ]] || fail "appearance: not applied for the active theme: $(snapshot)"
grep -qx 'setcursor Omadows-Cursors 24' "$home/hyprctl-calls" || fail "appearance: the live cursor was not switched"
grep -qxF 'eval hl.env("XCURSOR_THEME", "Omadows-Cursors")' "$home/hyprctl-calls" || fail "appearance: the session's XCURSOR_THEME was not set"
[[ $(qt .theme.style) == Fusion && $(qt .misc.x) == 1 && $(qt .theme.font.size) == 11 ]] || fail "appearance: other qtengine keys changed"
[[ $(cat "$home/.local/state/omadows/appearance/prev-font-name") == "Adwaita Sans 11" ]] || fail "appearance: font not recorded"
[[ $(cat "$home/.local/state/omadows/appearance/prev-cursor-theme") == default ]] || fail "appearance: cursor not recorded"

# the hook, the way omarchy-hook runs it
expect "hook: omadows (dark)" run bash "$hook" omadows
[[ $(snapshot) == 'Omadows-Dark|Omadows-Win11-dark|Omadows-Cursors|Selawik 11|Omadows-Win11-dark|Selawik' ]] || fail "hook: dark theme not applied: $(snapshot)"
# a switch to another theme: Omarchy first puts Adwaita(-dark) back, then the hook runs
echo "'Adwaita-dark'" >"$home/gs/gtk-theme"; echo "'Adwaita'" >"$home/gs/icon-theme"
jq '.theme.iconTheme = "Adwaita"' "$home/.config/qtengine/config.json" >"$home/q" && mv "$home/q" "$home/.config/qtengine/config.json"
: >"$home/hyprctl-calls"
expect "hook: tokyo-night" run bash "$hook" tokyo-night
[[ $(snapshot) == 'Adwaita-dark|Adwaita|default|Adwaita Sans 11|Adwaita|Adwaita Sans' ]] || fail "hook: leaving did not put the user's cursor and font back: $(snapshot)"
grep -qx 'setcursor default 24' "$home/hyprctl-calls" || fail "hook: the live cursor was not put back"
grep -qxF 'eval hl.env("XCURSOR_THEME", "default")' "$home/hyprctl-calls" || fail "hook: XCURSOR_THEME still names our cursor after leaving"
# back again, then leave with a value the user changed since: it stays
expect "hook: omadows again" run bash "$hook" omadows-light
[[ $(gs cursor-theme) == Omadows-Cursors && $(cat "$home/.local/state/omadows/appearance/prev-cursor-theme") == default ]] || fail "hook: second apply recorded one of ours"
echo "'Bibata'" >"$home/gs/cursor-theme"
expect "hook: leave with a changed cursor" run bash "$hook" tokyo-night
[[ $(gs cursor-theme) == Bibata ]] || fail "hook: overwrote a cursor the user changed"
echo "'Omadows-Cursors'" >"$home/gs/cursor-theme"

# install again: the earlier values stay the "previous" ones
expect "reinstall --appearance" run "$root/install.sh" --appearance
[[ $(cat "$home/.local/state/omadows/appearance/prev-font-name") == "Adwaita Sans 11" ]] || fail "reinstall: recorded Selawik as the original font"

# uninstall: exact values back, only ours removed
expect "uninstall after --appearance" run "$root/uninstall.sh"
[[ $(snapshot) == "$stock" ]] || fail "uninstall: settings not back to the original: $(snapshot)"
[[ ! -e $hook ]] || fail "uninstall: left the hook"
for d in themes/Omadows-Light themes/Omadows-Dark icons/Omadows-Win11 icons/Omadows-Win11-dark icons/Omadows-Cursors fonts/omadows; do
  [[ ! -e $share/$d ]] || fail "uninstall: left $d"
done
[[ $(cat "$share/icons/Fluent-cursors/keep") == mine && $(cat "$share/themes/Fluent-Dark/keep") == mine ]] || fail "uninstall: touched a folder of the user's"
[[ ! -e $home/.local/state/omadows ]] || fail "uninstall: left its state"
[[ $(qt .misc.x) == 1 && $(qt .theme.style) == Fusion ]] || fail "uninstall: qtengine config damaged"
expect "uninstall twice" run "$root/uninstall.sh"

# ---- a non-Omadows theme active at install: assets and hook, nothing set until an Omadows theme is chosen
new_home b tokyo-night
rm -rf "$home/.local/state/omadows"
expect "install --appearance, other theme active" run "$root/install.sh" --appearance
[[ $(snapshot) == "$stock" ]] || fail "other theme: changed a setting at install"
[[ $(cat "$home/.local/state/omadows/appearance/prev-cursor-theme") == default ]] || fail "other theme: values not recorded at install"
expect "hook: first Omadows switch" run bash "$hook" omadows
[[ $(snapshot) == 'Omadows-Dark|Omadows-Win11-dark|Omadows-Cursors|Selawik 11|Omadows-Win11-dark|Selawik' ]] || fail "other theme: not applied at the switch: $(snapshot)"
echo omadows >"$home/.local/state/omarchy/current/theme.name"
expect "uninstall with an Omadows theme active" run "$root/uninstall.sh"
[[ $(snapshot) == "$stock" ]] || fail "uninstall (active): settings not back: $(snapshot)"

# ---- appearance-skip: the owner leaves parts out (gtk icons cursor font); the rest is applied as before
new_home s omadows-light
mkdir -p "$home/.config/omadows"
printf '# keep my icons and cursor\nicons, cursor\n' >"$home/.config/omadows/appearance-skip"
expect "install --appearance with a skip file" run "$root/install.sh" --appearance
[[ $(snapshot) == 'Omadows-Light|Adwaita|default|Selawik 11|Adwaita|Selawik' ]] || fail "skip icons,cursor: wrong result: $(snapshot)"
[[ ! -e $home/.local/state/omadows/appearance/cursor ]] || fail "skip cursor: left the file that puts our cursor in the session environment"
[[ ! -e $home/.local/state/omadows/appearance/prev-icon-theme && ! -e $home/.local/state/omadows/appearance/prev-cursor-theme ]] || fail "skip: recorded a setting it does not touch"
[[ -f $home/.local/state/omadows/appearance/prev-gtk-theme ]] || fail "skip: did not record the gtk theme it sets"
[[ ! -e $home/hyprctl-calls ]] || fail "skip cursor: still switched the live cursor: $(cat "$home/hyprctl-calls")"
[[ -f $home/.local/share/icons/Omadows-Win11/.omadows ]] || fail "skip: the icon theme should stay installed for when the file is removed"
# take icons out of the skip list: the next switch applies them, and the cursor file comes back
printf 'font\n' >"$home/.config/omadows/appearance-skip"
expect "hook with a changed skip file" run bash "$hook" omadows-light
[[ $(snapshot) == 'Omadows-Light|Omadows-Win11|Omadows-Cursors|Adwaita Sans 11|Omadows-Win11|Adwaita Sans' ]] || fail "skip font: wrong result: $(snapshot)"
[[ $(cat "$home/.local/state/omadows/appearance/cursor") == Omadows-Cursors ]] || fail "skip: cursor file not back once the cursor is no longer skipped"
# a part skipped after it was applied goes back to the owner's value at the next switch
printf 'gtk icons\n' >"$home/.config/omadows/appearance-skip"
expect "hook, skipping what was applied" run bash "$hook" omadows-light
[[ $(snapshot) == 'Adwaita|Adwaita|Omadows-Cursors|Selawik 11|Adwaita|Selawik' ]] || fail "skip gtk,icons after applying: wrong result: $(snapshot)"
expect "uninstall with a skip file" run "$root/uninstall.sh"
[[ $(snapshot) == "$stock" ]] || fail "skip: uninstall did not leave the stock values: $(snapshot)"
[[ -f $home/.config/omadows/appearance-skip ]] || fail "uninstall: removed the owner's appearance-skip"

# ---- an earlier install: the downloaded Fluent cursors (marked as ours) are replaced by the repo's, whatever else is there
new_home g omadows-light
old=$home/.local/share/icons/Omadows-Cursors
mkdir -p "$old/cursors" && echo old >"$old/cursors/left_ptr" && echo old >"$old/cursors/pointer" && echo old >"$old/cursors/fluent-only"
printf 'Installed by omadows (Fluent cursors, GPL-3.0). Removed by omadows uninstall.sh.\n' >"$old/.omadows"
printf 'GPL' >"$old/COPYING"
expect "install --appearance over the old cursors" run "$root/install.sh" --appearance
[[ ! -e $old/cursors/fluent-only && $(head -c4 "$old/cursors/default") == Xcur && -L $old/cursors/left_ptr && $(head -c4 "$old/cursors/pointer") == Xcur ]] ||
  fail "old cursors: not replaced by the repo's theme"
grep -q 'MIT' "$old/.omadows" || fail "old cursors: marker not renewed"
! grep -q Fluent "$old/.omadows" || fail "old cursors: marker still names Fluent"
cmp -s "$root/LICENSE" "$old/COPYING" || fail "old cursors: GPL notice left in the folder"
printf 'Installed by omadows (Fluent cursors, GPL-3.0). Removed by omadows uninstall.sh.\n' >"$old/.omadows"
run "$root/appearance/omadows-appearance" --assets-installed && fail "old cursors: reported as up to date"
expect "uninstall after the upgrade" run "$root/uninstall.sh"
[[ ! -e $old ]] || fail "old cursors: uninstall left the folder"

# ---- no desktop session (no D-Bus): files only, no error, nothing set
new_home c omadows-light
expect "install --appearance without a session" env -i PATH="$scratch/bin:/usr/bin" HOME="$home" OMADOWS_ASSETS_CONF="$conf" "$root/install.sh" --appearance
[[ $(snapshot) == "$stock" ]] || fail "no session: changed a setting"
[[ -f $hook ]] || fail "no session: hook not installed"
expect "uninstall without a session" env -i PATH="$scratch/bin:/usr/bin" HOME="$home" "$root/uninstall.sh"

# ---- refusals: a foreign folder, a foreign hook, a wrong checksum
new_home d omadows-light
mkdir -p "$home/.local/share/icons/Omadows-Cursors" && echo mine >"$home/.local/share/icons/Omadows-Cursors/keep"
run "$root/install.sh" --appearance >/dev/null 2>&1 && fail "refusal: installed over a foreign cursor folder"
[[ $(cat "$home/.local/share/icons/Omadows-Cursors/keep") == mine && ! -e $home/.local/share/themes/Omadows-Light && ! -e $hook ]] || fail "refusal: touched something"
run "$root/uninstall.sh" >/dev/null 2>&1
[[ $(cat "$home/.local/share/icons/Omadows-Cursors/keep") == mine ]] || fail "uninstall: removed a foreign Omadows-Cursors"

new_home e omadows-light
mkdir -p "${hook%/*}" && echo "# somebody else's hook" >"$hook"
run "$root/install.sh" --appearance >/dev/null 2>&1 && fail "refusal: replaced a foreign hook"
[[ $(cat "$hook") == "# somebody else's hook" ]] || fail "refusal: touched a foreign hook"
run "$root/uninstall.sh" >/dev/null 2>&1
[[ $(cat "$hook") == "# somebody else's hook" ]] || fail "uninstall: removed a foreign hook"

new_home f omadows-light
assets_conf=$scratch/bad.conf run "$root/install.sh" --appearance >/dev/null 2>&1 && fail "checksum: installed a file with the wrong sha256"
[[ ! -e $home/.local/share/themes/Omadows-Light && ! -e $home/.local/share/icons/Omadows-Cursors && ! -e $hook ]] || fail "checksum: installed something from a refused download"
[[ $(snapshot) == "$stock" ]] || fail "checksum: changed a setting"

run "$root/install.sh" --appearance --bogus >/dev/null 2>&1 && fail "install: accepted an unknown flag next to --appearance"
((failed == 0)) && echo "appearance tests: ok"
exit "$failed"
