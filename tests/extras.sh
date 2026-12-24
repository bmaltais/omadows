#!/bin/bash
# ./extras on|off|status|check in scratch homes with stub `omarchy`, `omarchy-shell` and layout command: nothing
# outside a temporary folder is read or written. The appearance extra is covered by tests/appearance.sh; here it is
# only its status, refusal and the "assets stay" rule. Prints a FAIL line per problem; exits 1 on any.
# scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

id=io.github.bmaltais.omadows-switcher
mkdir -p "$scratch/bin"
cat >"$scratch/bin/omarchy" <<'STUB'
#!/bin/bash
echo "omarchy $*" >>"$HOME/calls"
STUB
cat >"$scratch/bin/omarchy-shell" <<'STUB'
#!/bin/bash
echo "omarchy-shell $*" >>"$HOME/calls"
STUB
cat >"$scratch/bin/omarchy-hyprland-workspace-layout-default" <<'STUB'
#!/bin/bash
f=$HOME/layout
if (($# == 0)); then cat "$f" 2>/dev/null || echo dwindle; else echo "$1" >"$f"; fi
STUB
cat >"$scratch/bin/systemctl" <<'STUB'
#!/bin/bash
echo "systemctl $*" >>"$HOME/calls"
STUB
chmod +x "$scratch"/bin/*

new_home() {
  home=$scratch/$1
  plugin=$home/.config/omarchy/plugins/$id
  themes=$home/.config/omarchy/themes
  mkdir -p "$home/.local/state/omarchy/current"
}
run() { env -i PATH="$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 "$@"; }
status() { run "$root/extras" status | tr '\n' ' '; }

new_home a
[[ $(status) == "appearance off floating off taskview off taskbar off topbar off switcher off desktop off sounds off redress off " ]] || fail "status: not all off in a fresh home: $(status)"
run "$root/install.sh" --files-only >"$scratch/out" 2>&1 || fail "install --files-only failed"
[[ -f $themes/omadows/.omadows && -f $themes/omadows-light/.omadows ]] || fail "--files-only: themes missing"
grep -q -- '--switcher\|--floating\|run:' "$scratch/out" && fail "--files-only: printed a hint"
[[ ! -e $home/calls && ! -e $home/layout && ! -e $plugin ]] || fail "--files-only: turned an extra on"

# on: each extra, by name; the themes are not touched
run "$root/extras" on floating switcher >/dev/null 2>&1 || fail "extras on floating switcher failed"
[[ $(cat "$home/layout") == floating ]] || fail "on floating: layout not floating"
[[ -f $plugin/manifest.json ]] || fail "on switcher: plugin missing"
grep -qx "omarchy plugin enable $id" "$home/calls" || fail "on switcher: did not enable"
[[ $(status) == "appearance off floating on ours taskview off taskbar off topbar off switcher on ours desktop off sounds off redress off " ]] || fail "status after on: $(status)"
run "$root/extras" on floating >/dev/null 2>&1
[[ $(cat "$home/.local/state/omadows/previous-layout") == dwindle ]] || fail "on floating twice: recorded floating as the original"

# off: the earlier layout is back, the plugin gone, the themes stay
run "$root/extras" off all >/dev/null 2>&1 || fail "extras off all failed"
[[ $(cat "$home/layout") == dwindle ]] || fail "off floating: layout not put back"
[[ ! -e $plugin ]] || fail "off switcher: plugin left"
grep -qx "omarchy plugin disable $id" "$home/calls" || fail "off switcher: did not disable"
[[ -f $themes/omadows/.omadows && -f $themes/omadows-light/.omadows ]] || fail "off: removed a theme"
[[ $(status) == "appearance off floating off taskview off taskbar off topbar off switcher off desktop off sounds off redress off " ]] || fail "status after off: $(status)"
run "$root/extras" off all >/dev/null 2>&1 || fail "extras off all twice failed"

# a floating layout with no record of ours is the owner's own: "on", not "on ours"; with our record it is ours
new_home fl
echo floating >"$home/layout"
[[ $(status) == "appearance off floating on taskview off taskbar off topbar off switcher off desktop off sounds off redress off " ]] || fail "status: the owner's own floating layout: $(status)"
run "$root/extras" on floating >/dev/null 2>&1
mkdir -p "$home/.local/state/omadows" && echo floating >"$home/.local/state/omadows/previous-layout"
[[ $(status) == "appearance off floating on ours taskview off taskbar off topbar off switcher off desktop off sounds off redress off " ]] || fail "status: floating with our record: $(status)"
run "$root/extras" off floating >/dev/null 2>&1
[[ $(cat "$home/layout") == floating && $(status) == "appearance off floating on taskview off taskbar off topbar off switcher off desktop off sounds off redress off " ]] || fail "off floating: the original floating layout is not back as the owner's own: $(status)"

# previous-theme: what install.sh recorded
new_home pt
[[ -z $(run "$root/extras" previous-theme) ]] || fail "previous-theme: not empty in a fresh home"
echo glassy >"$home/.local/state/omarchy/current/theme.name"
run "$root/install.sh" --files-only >/dev/null 2>&1
[[ $(run "$root/extras" previous-theme) == glassy ]] || fail "previous-theme: $(run "$root/extras" previous-theme), not glassy"

# refusals: a plugin folder or a hook that is not ours, and bad arguments
new_home b
mkdir -p "$plugin" && echo mine >"$plugin/manifest.json"
run "$root/extras" check switcher >/dev/null 2>&1 && fail "check: accepted a foreign plugin folder"
run "$root/extras" on floating switcher >/dev/null 2>&1 && fail "on: overwrote a foreign plugin folder"
[[ ! -e $home/layout ]] || fail "on: changed the layout although it refused the plugin"
run "$root/extras" off switcher >/dev/null 2>&1
[[ $(cat "$plugin/manifest.json") == mine ]] || fail "off: removed a foreign plugin folder"
hook=$home/.config/omarchy/hooks/theme-set.d/omadows-appearance
mkdir -p "$(dirname "$hook")" && echo "# somebody else's hook" >"$hook"
run "$root/extras" check appearance >/dev/null 2>&1 && fail "check: accepted a foreign hook"
[[ $(status) == *"appearance off"* ]] || fail "status: a foreign hook counts as on"
run "$root/extras" off appearance >/dev/null 2>&1
[[ $(cat "$hook") == "# somebody else's hook" ]] || fail "off: removed a foreign hook"
run "$root/extras" on bogus >/dev/null 2>&1 && fail "on: accepted an unknown extra"
run "$root/extras" on >/dev/null 2>&1 && fail "on: accepted no name"
run "$root/extras" >/dev/null 2>&1 && fail "accepted no action"

# appearance: off keeps the assets (and says on again needs no download), uninstall.sh removes them
new_home c
for d in .local/share/themes/Omadows-Light .local/share/themes/Omadows-Dark .local/share/icons/Omadows-Win11 .local/share/icons/Omadows-Win11-dark .local/share/icons/Omadows-Cursors .local/share/fonts/omadows; do
  mkdir -p "$home/$d" && echo x >"$home/$d/.omadows"
done
printf 'Installed by omadows (Omadows cursors, drawn for omadows, MIT). Removed by omadows uninstall.sh.\n' >"$home/.local/share/icons/Omadows-Cursors/.omadows"
run "$root/appearance/omadows-appearance" --assets-installed || fail "--assets-installed: false with every asset there"
run "$root/appearance/omadows-appearance" --cursor-file on >/dev/null 2>&1 || fail "--cursor-file on failed"
[[ $(cat "$home/.local/state/omadows/appearance/cursor") == Omadows-Cursors ]] || fail "--cursor-file on: wrong content"
run "$root/extras" off appearance >/dev/null 2>&1
[[ ! -e $home/.local/state/omadows/appearance/cursor ]] || fail "off appearance: cursor file left"
[[ -d $home/.local/share/icons/Omadows-Cursors ]] || fail "off appearance: removed the assets"
rm -rf "$home/.local/share/icons/Omadows-Cursors"
run "$root/appearance/omadows-appearance" --assets-installed && fail "--assets-installed: true with the cursor missing"
run "$root/appearance/omadows-appearance" --cursor-file on >/dev/null 2>&1 && fail "--cursor-file on: succeeded without assets"

((failed == 0)) && echo "extras tests: ok"
exit "$failed"
