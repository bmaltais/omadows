#!/bin/bash
# install.sh --taskview, extras on|off|status taskview and uninstall.sh against scratch homes, with stub `omarchy` and
# `omarchy-shell` that only record what they were asked (`plugin enable` adds the plugin's entry to shell.json, `plugin disable`
# takes it out), and omaview fetched from a local bare repository through OMADOWS_TASKVIEW_CONF: no network, nothing outside a
# temporary folder is read or written. Prints a FAIL line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

id=io.github.bmaltais.omaview
sb=io.github.bmaltais.startbar

# ---- the stand-in for github.com/bmaltais/omaview: a bare repo with two commits; the pin is the first
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
g() { git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
mkdir -p "$scratch/src"
g -C "$scratch/src" init -q -b main
echo '{"id": "io.github.bmaltais.omaview", "kinds": ["overlay"]}' >"$scratch/src/manifest.json"
echo 'Item {}' >"$scratch/src/TaskView.qml"
mkdir -p "$scratch/src/i18n" && echo '{}' >"$scratch/src/i18n/en.json"
g -C "$scratch/src" add -A && g -C "$scratch/src" commit -q -m one
pin=$(git -C "$scratch/src" rev-parse HEAD)
echo 'Item { /* newer */ }' >"$scratch/src/TaskView.qml"
g -C "$scratch/src" commit -q -a -m two
g clone -q --bare "$scratch/src" "$scratch/omaview.git"
echo "omaview $scratch/omaview.git $pin" >"$scratch/good.conf"
echo "omaview $scratch/omaview.git 1111111111111111111111111111111111111111" >"$scratch/nocommit.conf"
echo "omaview $scratch/nowhere.git $pin" >"$scratch/nowhere.conf"
echo "omaview $scratch/omaview.git main" >"$scratch/shortpin.conf"
echo "# nothing here" >"$scratch/empty.conf"

mkdir -p "$scratch/bin" "$scratch/gitbin"
cat >"$scratch/bin/omarchy" <<'STUB'
#!/bin/bash
# stub: records the call; `plugin enable ID` (fails when STUB_FAIL is set) adds ID to shell.json's plugins, `disable` removes it
echo "omarchy $*" >>"$HOME/calls"
cfg=$HOME/.config/omarchy/shell.json
case "$1 $2" in
  "plugin enable")
    [[ -z ${STUB_FAIL:-} ]] || exit 1
    [[ -f $cfg ]] || echo '{"plugins": []}' >"$cfg"
    jq --arg id "$3" '.plugins += [{id: $id}]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg" ;;
  "plugin disable") [[ -f $cfg ]] && { jq --arg id "$3" '.plugins |= map(select(.id != $id))' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"; } || true ;;
  *) exit 2 ;;
esac
STUB
cat >"$scratch/bin/omarchy-shell" <<'STUB'
#!/bin/bash
echo "omarchy-shell $*" >>"$HOME/calls"
STUB
# a git that reports another commit than the one it checked out: what a pin mismatch looks like
cat >"$scratch/gitbin/git" <<'STUB'
#!/bin/bash
for a in "$@"; do
  [[ $a == rev-parse ]] && { echo 2222222222222222222222222222222222222222; exit 0; }
done
exec /usr/bin/git "$@"
STUB
chmod +x "$scratch/bin/omarchy" "$scratch/bin/omarchy-shell" "$scratch/gitbin/git"

new_home() {
  home=$scratch/$1
  plugin=$home/.config/omarchy/plugins/$id
  themes=$home/.config/omarchy/themes
  cfg=$home/.config/omarchy/shell.json
  state=$home/.local/state/omadows
  mkdir -p "$home/.local/state/omarchy/current" "$home/.config/omarchy"
}
conf=$scratch/good.conf
run() { env -i PATH="${EXTRA_PATH:+$EXTRA_PATH:}$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 OMADOWS_TASKVIEW_CONF="$conf" "$@"; }
called() { grep -qx "$1" "$home/calls" 2>/dev/null; }
status() { run "$root/extras" status taskview; }
no_staging() { [[ -z $(find "$home/.config/omarchy/plugins" -maxdepth 1 -name '.*' ! -name . 2>/dev/null) ]]; }

# ---- without --taskview: no plugin, and a hint
new_home plain
run "$root/install.sh" >"$scratch/out" 2>&1 || fail "install failed"
[[ ! -e $plugin && ! -e $home/calls ]] || fail "install without --taskview: installed or called something"
grep -q -- '--taskview' "$scratch/out" || fail "install without --taskview: no hint"
[[ $(status) == "taskview off" ]] || fail "status in a fresh home: $(status)"

# ---- --taskview: the pinned commit's files, our marker (with the commit), enabled once the shell knows the folder
run "$root/install.sh" --taskview >"$scratch/out" 2>&1 || fail "--taskview failed"
for f in manifest.json TaskView.qml i18n/en.json .omadows; do
  [[ -f $plugin/$f ]] || fail "--taskview: $f missing"
done
[[ $(cat "$plugin/TaskView.qml") == 'Item {}' ]] || fail "--taskview: not the pinned commit's files: $(cat "$plugin/TaskView.qml")"
[[ ! -e $plugin/.git ]] || fail "--taskview: left a .git folder in the plugin"
grep -q "$pin" "$plugin/.omadows" || fail "--taskview: the marker does not record the commit"
no_staging || fail "--taskview: left a staging folder"
called "omarchy plugin enable $id" || fail "--taskview: did not enable the plugin"
grep -n . "$home/calls" | awk -F: '/rescanPlugins/ {r=$1} /plugin enable/ {e=$1} END {exit !(r && e && r < e)}' || fail "--taskview: enabled before rescanning"
[[ $(status) == "taskview on ours" ]] || fail "status after --taskview: $(status)"
[[ -f $themes/omadows/omadows_keys.lua ]] || fail "--taskview: the themes are not installed"

# ---- again: replaces the folder
echo stale >"$plugin/stale.txt"
run "$root/extras" on taskview >/dev/null 2>&1 || fail "extras on taskview twice failed"
[[ ! -e $plugin/stale.txt && -f $plugin/.omadows ]] || fail "twice: did not replace the folder"

# ---- off: disabled and removed, nothing else of the plugins folder
mkdir -p "$home/.config/omarchy/plugins/other.plugin" && echo keep >"$home/.config/omarchy/plugins/other.plugin/manifest.json"
run "$root/extras" off taskview >/dev/null 2>&1 || fail "extras off taskview failed"
called "omarchy plugin disable $id" || fail "off: did not disable the plugin"
[[ ! -e $plugin && $(status) == "taskview off" ]] || fail "off: left the plugin"
[[ $(cat "$home/.config/omarchy/plugins/other.plugin/manifest.json") == keep ]] || fail "off: touched another plugin"
[[ -f $themes/omadows/.omadows ]] || fail "off: removed a theme"
run "$root/extras" off taskview >/dev/null 2>&1 || fail "off twice failed"

# ---- uninstall.sh removes it with the rest
run "$root/extras" on taskview >/dev/null 2>&1
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall failed"
[[ ! -e $plugin ]] || fail "uninstall: left the plugin"

# ---- enabling fails (no shell running): installed all the same, with the command to run
new_home noshell
run STUB_FAIL=1 "$root/install.sh" --taskview >"$scratch/out" 2>&1 || fail "--taskview with no shell: install failed"
[[ -f $plugin/manifest.json ]] || fail "--taskview with no shell: not installed"
grep -q "omarchy plugin enable $id" "$scratch/out" || fail "--taskview with no shell: no command to run later"

# ---- a pin that does not match what was checked out is refused; nothing is installed
new_home mismatch
EXTRA_PATH=$scratch/gitbin run "$root/extras" on taskview >"$scratch/out" 2>&1
[[ ! -e $plugin && ! -e $home/calls ]] || fail "pin mismatch: installed or called something"
no_staging || fail "pin mismatch: left a staging folder"
grep -q 'not the pinned' "$scratch/out" || fail "pin mismatch: no message: $(cat "$scratch/out")"
[[ $(status) == "taskview off" ]] || fail "pin mismatch: status $(status)"

# ---- the fetch fails: private repo or no network, a pinned commit the repo lacks, a pin that is not a full commit, no pin
new_home nofetch
for c in nowhere nocommit shortpin empty; do
  conf=$scratch/$c.conf
  run "$root/extras" on taskview >"$scratch/out" 2>&1 || fail "fetch $c: extras on exited with an error (the other extras must go on)"
  [[ ! -e $plugin && ! -e $home/calls ]] || fail "fetch $c: installed or called something"
  no_staging || fail "fetch $c: left a staging folder"
  grep -q 'not installed; nothing was changed' "$scratch/out" || fail "fetch $c: does not say it changed nothing: $(cat "$scratch/out")"
done
conf=$scratch/nowhere.conf
run "$root/extras" on taskview >"$scratch/out" 2>&1
grep -q 'private until the owner releases it' "$scratch/out" || fail "fetch failure: does not say the repo may be private"
# a failed update leaves the earlier install as it was
conf=$scratch/good.conf
run "$root/extras" on taskview >/dev/null 2>&1
echo mark >"$plugin/mark.txt"; : >"$home/calls"
conf=$scratch/nowhere.conf
run "$root/extras" on taskview >/dev/null 2>&1
[[ -f $plugin/mark.txt && -f $plugin/.omadows && ! -s $home/calls ]] || fail "failed update: changed the earlier install"
# the other extras still run when taskview cannot be fetched
new_home others
echo '{"plugins": [{"id": "io.github.bmaltais.startbar"}]}' | jq . >"$cfg"
run "$root/extras" on taskview taskbar >/dev/null 2>&1 || fail "others: extras on taskview taskbar failed"
[[ $(jq -c '.plugins[0].opacity' "$cfg") == 0.85 && ! -e $plugin ]] || fail "others: the taskbar was not set up, or omaview was installed"
conf=$scratch/good.conf

# ---- a foreign folder of that name: refuse, and change nothing (not the themes either)
new_home foreign
mkdir -p "$plugin" && echo mine >"$plugin/manifest.json"
run "$root/install.sh" --taskview >/dev/null 2>&1 && fail "--taskview overwrote a foreign folder"
[[ $(cat "$plugin/manifest.json") == mine ]] || fail "--taskview touched a foreign folder"
[[ ! -e $themes/omadows && ! -e $home/calls ]] || fail "--taskview installed the themes or called omarchy although it refused"
run "$root/extras" check taskview >/dev/null 2>&1 && fail "check accepted a foreign folder"
run "$root/extras" off taskview >/dev/null 2>&1
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall with a foreign plugin folder failed"
[[ $(cat "$plugin/manifest.json") == mine ]] || fail "off / uninstall removed a foreign plugin folder"
! called "omarchy plugin disable $id" || fail "off / uninstall disabled a plugin that is not ours"
[[ $(status) == "taskview off" ]] || fail "a foreign folder counts as ours: $(status)"

# ---- with StartBar's button: --taskbar sets the two keys once omaview is enabled, extras off taskview puts back those two only
sb_fixture='{"plugins": [{"id": "io.github.bmaltais.startbar", "pins": ["edge"], "taskViewCommand": "mine"}]}'
new_home button
echo "$sb_fixture" | jq . >"$cfg"
mkdir -p "$home/.config/omarchy/plugins/$sb" && : >"$home/.config/omarchy/plugins/$sb/TaskViewButton.qml"
cp "$cfg" "$scratch/original"
get() { jq -c --arg k "$1" '.plugins[] | select(.id == "io.github.bmaltais.startbar") | .[$k]' "$cfg"; }
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "button: --taskbar failed"
[[ $(get showTaskView) == null ]] || fail "button: --taskbar set showTaskView before omaview was there"
run "$root/extras" on taskview >"$scratch/out" 2>&1 || fail "button: extras on taskview failed"
grep -q 'extras on taskbar' "$scratch/out" || fail "button: does not say to run extras on taskbar again"
run "$root/extras" on taskbar >/dev/null 2>&1 || fail "button: extras on taskbar failed"
[[ $(get showTaskView) == true && $(get taskViewCommand) == "\"omarchy-shell shell toggle $id\"" ]] || fail "button: not set: $(get showTaskView) $(get taskViewCommand)"
[[ $(jq -c '.taskViewCommand' "$state/taskbar.json") == '{"present":true,"value":"mine"}' ]] || fail "button: the earlier command not recorded"
run "$root/extras" off taskview >/dev/null 2>&1 || fail "button: extras off taskview failed"
[[ $(get showTaskView) == null && $(get taskViewCommand) == '"mine"' ]] || fail "button: off taskview did not put back the two keys: $(get showTaskView) $(get taskViewCommand)"
[[ $(get opacity) == 0.85 && -f $state/taskbar.json ]] || fail "button: off taskview undid more than the button"
jq -e 'has("showTaskView") or has("taskViewCommand")' "$state/taskbar.json" >/dev/null && fail "button: off taskview left the two keys in the record"
run "$root/extras" off taskbar >/dev/null 2>&1
cmp -s "$cfg" "$scratch/original" || { fail "button: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

# ---- all the extras together: taskview goes before taskbar, so one run sets the button
new_home all
echo "$sb_fixture" | jq . >"$cfg"
mkdir -p "$home/.config/omarchy/plugins/$sb" && : >"$home/.config/omarchy/plugins/$sb/TaskViewButton.qml"
cp "$cfg" "$scratch/original"
run "$root/extras" on taskview taskbar >/dev/null 2>&1 || fail "all: extras on failed"
[[ $(get showTaskView) == true ]] || fail "all: taskview then taskbar did not set the button"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "all: uninstall failed"
[[ ! -e $plugin ]] || fail "all: uninstall left the plugin"
cmp -s "$cfg" "$scratch/original" || { fail "all: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

((failed == 0)) && echo "taskview install tests: ok"
exit "$failed"
