#!/bin/bash
# install.sh --desktop (the desktop-icons plugin) and uninstall.sh against scratch homes, with stub `omarchy` and `omarchy-shell` that only record
# what they were asked: nothing outside a temporary folder is read or written. Prints a FAIL line per problem; exits 1
# on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

id=io.github.bmaltais.omadows-desktop

mkdir -p "$scratch/bin"
cat >"$scratch/bin/omarchy" <<'STUB'
#!/bin/bash
# stub: records the call; `plugin enable` fails when STUB_FAIL is set, `theme set` records the theme
echo "omarchy $*" >>"$HOME/calls"
case "$1 $2" in
  "plugin enable") [[ -z ${STUB_FAIL:-} ]] ;;
  "plugin disable") exit 0 ;;
  "theme set") echo "$3" >"$HOME/.local/state/omarchy/current/theme.name" ;;
  *) exit 2 ;;
esac
STUB
cat >"$scratch/bin/omarchy-shell" <<'STUB'
#!/bin/bash
echo "omarchy-shell $*" >>"$HOME/calls"
STUB
chmod +x "$scratch/bin/omarchy" "$scratch/bin/omarchy-shell"

new_home() {
  home=$scratch/$1
  plugin=$home/.config/omarchy/plugins/$id
  themes=$home/.config/omarchy/themes
  mkdir -p "$home/.local/state/omarchy/current"
}
run() { env -i PATH="$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 "$@"; }
called() { grep -qx "$1" "$home/calls" 2>/dev/null; }

# ---- without --desktop: no plugin, and a hint
new_home plain
run "$root/install.sh" >"$scratch/out" 2>&1 || fail "install failed"
[[ ! -e $plugin ]] || fail "install without --desktop: installed the plugin"
[[ ! -e $home/calls ]] || fail "install without --desktop: called omarchy"
grep -q -- '--desktop' "$scratch/out" || fail "install without --desktop: no hint"

# ---- --desktop: the folder, its marker, enabled once the shell knows it
run "$root/install.sh" --desktop >"$scratch/out" 2>&1 || fail "--desktop failed"
for f in manifest.json Service.qml DesktopIcon.qml ContextMenu.qml DesktopModel.js i18n/en.json .omadows; do
  [[ -f $plugin/$f ]] || fail "--desktop: $f missing"
done
diff -r -x .omadows "$root/plugin-desktop" "$plugin" >/dev/null || fail "--desktop: the installed plugin differs from plugin-desktop/"
[[ -z $(find "$home/.config/omarchy/plugins" -maxdepth 1 -name '.*' ! -name . 2>/dev/null) ]] || fail "--desktop: left a staging folder"
called "omarchy plugin enable $id" || fail "--desktop: did not enable the plugin"
called "omarchy-shell -q shell rescanPlugins" || fail "--desktop: did not ask the shell to rescan first"
[[ $(grep -n . "$home/calls" | grep -c .) -ge 2 ]] || fail "--desktop: calls missing"
grep -n . "$home/calls" | awk -F: '/rescanPlugins/ {r=$1} /plugin enable/ {e=$1} END {exit !(r && e && r < e)}' || fail "--desktop: enabled before rescanning"

# ---- again: replaces the folder, no duplicate state
echo stale >"$plugin/stale.txt"
run "$root/install.sh" --desktop >/dev/null 2>&1 || fail "--desktop twice failed"
[[ ! -e $plugin/stale.txt ]] || fail "--desktop twice: did not replace the folder"

# ---- enabling fails (no shell running): installed all the same, with the command to run
new_home noshell
run STUB_FAIL=1 "$root/install.sh" --desktop >"$scratch/out" 2>&1 || fail "--desktop with no shell: install failed"
[[ -f $plugin/manifest.json ]] || fail "--desktop with no shell: not installed"
grep -q "omarchy plugin enable $id" "$scratch/out" || fail "--desktop with no shell: no command to run later"

# ---- a foreign folder of that name: refuse, and change nothing (not the themes either)
new_home foreign
mkdir -p "$plugin" && echo mine >"$plugin/manifest.json"
run "$root/install.sh" --desktop >/dev/null 2>&1 && fail "--desktop overwrote a foreign folder"
[[ $(cat "$plugin/manifest.json") == mine ]] || fail "--desktop touched a foreign folder"
[[ ! -e $themes/omadows ]] || fail "--desktop installed the themes although it refused the plugin"
[[ ! -e $home/calls ]] || fail "--desktop called omarchy although it refused"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall with a foreign plugin folder failed"
[[ $(cat "$plugin/manifest.json") == mine ]] || fail "uninstall removed a foreign plugin folder"
! called "omarchy plugin disable $id" || fail "uninstall disabled a plugin that is not ours"

# ---- uninstall: disabled, removed, nothing else of the plugins folder
new_home gone
mkdir -p "$home/.config/omarchy/plugins/other.plugin" && echo keep >"$home/.config/omarchy/plugins/other.plugin/manifest.json"
run "$root/install.sh" --desktop >/dev/null 2>&1
# the icons' remembered places are the user's data: uninstall leaves them
mkdir -p "$home/.local/state/omadows" && echo '{"version":1,"autoArrange":false,"cells":{"files":[4,1]}}' >"$home/.local/state/omadows/desktop-icons.json"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "uninstall failed"
[[ $(cat "$home/.local/state/omadows/desktop-icons.json" 2>/dev/null) == *'"files":[4,1]'* ]] || fail "uninstall: touched the icons' state file"
run "$root/extras" off desktop >/dev/null 2>&1 || fail "extras off desktop failed"
[[ -f $home/.local/state/omadows/desktop-icons.json ]] || fail "extras off desktop: removed the icons' state file"
called "omarchy plugin disable $id" || fail "uninstall: did not disable the plugin"
[[ ! -e $plugin ]] || fail "uninstall: left the plugin"
[[ $(cat "$home/.config/omarchy/plugins/other.plugin/manifest.json") == keep ]] || fail "uninstall: touched another plugin"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall twice failed"

((failed == 0)) && echo "desktop install tests: ok"
exit "$failed"
