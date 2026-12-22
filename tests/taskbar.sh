#!/bin/bash
# install.sh --taskbar and uninstall.sh against a scratch home with a fixture shell.json shaped like a real one
# (StartBar's pins, workspace sections, focus-follows-mouse, other plugins). Nothing outside a temporary
# folder is read or written. Prints a FAIL line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

id=io.github.bmaltais.startbar
keys='["alignment","position","autoHide","showClock","groupWindows","snapLayouts","startHoverOpen","opacity"]'

new_home() { # new_home NAME [FIXTURE-JSON]: sets home, cfg (shell.json), state
  home=$scratch/$1
  cfg=$home/.config/omarchy/shell.json
  state=$home/.local/state/omadows
  mkdir -p "$home/.config/omarchy" "$home/.local/state/omarchy/current"
  if [[ -n ${2:-} ]]; then jq . <<<"$2" >"$cfg"; chmod 600 "$cfg"; fi
}
run() { env -i PATH=/usr/bin HOME="$home" LANG=C.UTF-8 "$@"; }
entry() { jq -c --arg id "$id" '.plugins[] | select(.id == $id)' "$cfg"; }
entry_has() { jq -e --arg id "$id" --arg k "$1" '.plugins[] | select(.id == $id) | has($k)' "$cfg" >/dev/null; }
entry_get() { jq -c --arg id "$id" --arg k "$1" '.plugins[] | select(.id == $id) | .[$k]' "$cfg"; }
# The file without StartBar's preset keys: what --taskbar must leave exactly as it was.
rest() { jq -S --arg id "$id" --argjson k "$keys" '(.plugins[] | select(.id == $id)) |= del(.[$k[]])' "$cfg"; }

fixture='{
  "bar": {"background": "glassy", "layout": {"left": [{"id": "omarchy.menu"}, {"id": "omarchy.workspaces"}]}},
  "disabledPlugins": ["omarchy.dock"],
  "idle": {"lock": 300},
  "plugins": [
    {"id": "io.github.bmaltais.drift", "alignment": "right", "opacity": 0.3},
    {"id": "io.github.bmaltais.startbar", "pins": ["microsoft-edge"], "recentApps": ["folio", "gcr-viewer"],
     "workspaceSections": true, "workspacePins": {"1": ["com.mitchellh.ghostty"], "131": ["grok-bot"]},
     "showWorkspaceBadge": true, "alignment": "left", "previewWarpPointer": false, "focusFollowsMouse": true,
     "raiseOnFocus": false},
    {"id": "io.github.itsthecsguy.makase"}
  ],
  "version": 1
}'

# ---- no shell.json: nothing is created, the install goes on
new_home missing
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "no shell.json: install failed"
[[ ! -e $cfg ]] || fail "no shell.json: created the file"
grep -q 'does not exist' "$scratch/out" || fail "no shell.json: no message"
[[ ! -e $state/taskbar.json ]] || fail "no shell.json: recorded something"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "no shell.json: uninstall failed"

# ---- shell.json without StartBar's entry, and one that is not JSON: byte for byte as it was
new_home noentry "$(jq 'del(.plugins[1])' <<<"$fixture")"
cp "$cfg" "$scratch/before"
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "no entry: install failed"
cmp -s "$cfg" "$scratch/before" || fail "no entry: shell.json changed"
grep -q 'is not in' "$scratch/out" || fail "no entry: no message"
[[ ! -e $state/taskbar.json ]] || fail "no entry: recorded something"
echo 'not json {' >"$cfg"; cp "$cfg" "$scratch/before"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "bad json: install failed"
cmp -s "$cfg" "$scratch/before" || fail "bad json: shell.json changed"

# ---- the preset, once and twice
new_home a "$fixture"
cp "$cfg" "$scratch/original"
run "$root/install.sh" >/dev/null 2>&1 || fail "install without --taskbar failed"
cmp -s "$cfg" "$scratch/original" || fail "install without --taskbar: touched shell.json"
[[ ! -e $state/taskbar.json ]] || fail "install without --taskbar: recorded something"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "--taskbar failed"
want='{"alignment":"center","position":"bottom","autoHide":false,"showClock":true,"groupWindows":true,"snapLayouts":true,"startHoverOpen":false,"opacity":0.85}'
[[ $(entry | jq -cS --argjson want "$want" 'with_entries(select(.key as $k | $want | has($k)))') == $(jq -cS . <<<"$want") ]] ||
  fail "--taskbar: the preset keys do not have the preset values"
[[ $(entry_get opacity) == 0.85 && $(entry_get showClock) == true && $(entry_get alignment) == '"center"' ]] || fail "--taskbar: value or type wrong"
# nothing else changed: the file without the preset keys equals the original without them
diff <(jq -S --arg id "$id" --argjson k "$keys" '(.plugins[] | select(.id == $id)) |= del(.[$k[]])' "$scratch/original") <(rest) >/dev/null ||
  fail "--taskbar: changed something besides the preset keys"
for k in pins recentApps workspaceSections workspacePins showWorkspaceBadge previewWarpPointer focusFollowsMouse raiseOnFocus; do
  entry_has "$k" || fail "--taskbar: lost StartBar's $k"
done
entry_has startOnSuperTap && fail "--taskbar: set startOnSuperTap for a StartBar without SuperTap.lua (2.0.2)"
entry_has showQuickSettings && fail "--taskbar: set showQuickSettings for a StartBar without QuickSettingsView.qml"
entry_has showTray && fail "--taskbar: set showTray for a StartBar without TrayView.qml"
entry_has showTaskView && fail "--taskbar: set showTaskView for a StartBar without TaskViewButton.qml"
entry_has taskViewCommand && fail "--taskbar: set taskViewCommand for a StartBar without TaskViewButton.qml"
[[ $(stat -c %a "$cfg") == 600 ]] || fail "--taskbar: changed the file's mode"
[[ -z $(find "$home/.config/omarchy" -maxdepth 1 -name 'shell.json.*') ]] || fail "--taskbar: left a temporary file"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "--taskbar: earlier alignment not recorded"
[[ $(jq -c '.showClock' "$state/taskbar.json") == '{"present":false}' ]] || fail "--taskbar: an absent key not recorded as absent"
cp "$state/taskbar.json" "$scratch/record"; cp "$cfg" "$scratch/once"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "--taskbar again failed"
cmp -s "$state/taskbar.json" "$scratch/record" || fail "--taskbar twice: recorded the preset as the original"
cmp -s "$cfg" "$scratch/once" || fail "--taskbar twice: shell.json differs"

# ---- uninstall puts everything back, to the byte
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall after --taskbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "uninstall: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state ]] || fail "uninstall: left its state"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall twice failed"
cmp -s "$cfg" "$scratch/original" || fail "uninstall twice: shell.json changed"

# ---- a key the owner changed since goes back to its earlier value at a look switch and is remembered (see "Your tweaks are remembered" below); earlier values that are preset values too survive
new_home b "$(jq --arg id "$id" '(.plugins[] | select(.id == $id)) += {opacity: 0.9, showClock: false, snapLayouts: true}' <<<"$fixture")"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq --arg id "$id" '(.plugins[] | select(.id == $id)) |= (.opacity = 0.6 | .autoHide = true | .newKey = 1)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "uninstall (changed since) failed"
[[ $(entry_get opacity) == 0.9 ]] || fail "changed since: opacity not back to its earlier value"
entry_has autoHide && fail "changed since: autoHide should be absent again"
[[ $(entry_get showClock) == false ]] || fail "changed since: showClock not restored to its earlier false"
[[ $(entry_get newKey) == 1 ]] || fail "changed since: lost a key the owner added"
[[ $(entry_get alignment) == '"left"' ]] || fail "changed since: alignment not restored"
for k in position groupWindows startHoverOpen; do entry_has "$k" && fail "changed since: $k should be absent again"; done
[[ $(entry_get snapLayouts) == true ]] || fail "changed since: snapLayouts was true before and should be again"
grep -q 'remembered your .*opacity=0.6' "$scratch/out" || fail "changed since: opacity not reported as remembered"
grep -q 'autoHide=true' "$scratch/out" || fail "changed since: autoHide not reported as remembered"
[[ ! -e $state ]] || fail "changed since: left its state (uninstall forgets the memory)"

# ---- shell.json is a symlink: the link stays, its target is edited
new_home c
mkdir -p "$home/elsewhere"
jq . <<<"$fixture" >"$home/elsewhere/shell.json"
ln -s "$home/elsewhere/shell.json" "$cfg"
run "$root/install.sh" --taskbar >/dev/null 2>&1
[[ -L $cfg ]] || fail "symlink: replaced the link"
[[ $(jq -r --arg id "$id" '.plugins[] | select(.id == $id) | .alignment' "$home/elsewhere/shell.json") == center ]] || fail "symlink: target not edited"

# ---- StartBar's entry gone before uninstall: nothing to put back, state removed
new_home d "$fixture"
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq 'del(.plugins[1])' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
cp "$cfg" "$scratch/before"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "entry gone: uninstall failed"
cmp -s "$cfg" "$scratch/before" || fail "entry gone: shell.json changed"
[[ ! -e $state ]] || fail "entry gone: left its state"

# ---- a StartBar with SuperTap.lua also gets startOnSuperTap=true (omadows' own Super tap then stands down); put back like the rest
with_supertap() { mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/SuperTap.lua"; }
new_home e "$fixture"
with_supertap
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "supertap: --taskbar failed"
[[ $(entry_get startOnSuperTap) == true ]] || fail "supertap: startOnSuperTap not true"
[[ $(entry_get opacity) == 0.85 ]] || fail "supertap: the other preset keys are not set"
[[ $(jq -c '.startOnSuperTap' "$state/taskbar.json") == '{"present":false}' ]] || fail "supertap: an absent startOnSuperTap not recorded as absent"
grep -q 'startOnSuperTap=true' "$scratch/out" || fail "supertap: the message does not name startOnSuperTap"
cp "$state/taskbar.json" "$scratch/record"; cp "$cfg" "$scratch/once"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "supertap: --taskbar again failed"
cmp -s "$state/taskbar.json" "$scratch/record" || fail "supertap twice: recorded the preset as the original"
cmp -s "$cfg" "$scratch/once" || fail "supertap twice: shell.json differs"
run "$root/extras" status taskbar | grep -q 'taskbar on ours' || fail "supertap: extras status does not say ours"
run "$root/extras" off taskbar >/dev/null 2>&1 || fail "supertap: extras off taskbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "supertap: extras off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state/taskbar.json ]] || fail "supertap: extras off: left its record"

# an earlier value comes back: false stays false, true stays true
for before in false true; do
  new_home "f$before" "$(jq --arg id "$id" --argjson v "$before" '(.plugins[] | select(.id == $id)) += {startOnSuperTap: $v}' <<<"$fixture")"
  with_supertap
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "supertap $before: --taskbar failed"
  [[ $(entry_get startOnSuperTap) == true ]] || fail "supertap $before: not set to true"
  run "$root/uninstall.sh" >/dev/null 2>&1 || fail "supertap $before: uninstall failed"
  [[ $(entry_get startOnSuperTap) == "$before" ]] || fail "supertap $before: not put back"
  cmp -s "$cfg" "$scratch/original" || fail "supertap $before: shell.json is not as it was"
done

# the owner turned it off since: remembered, and the earlier state comes back
new_home g "$fixture"
with_supertap
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq --arg id "$id" '(.plugins[] | select(.id == $id)) |= (.startOnSuperTap = false)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "supertap changed since: uninstall failed"
entry_has startOnSuperTap && fail "supertap changed since: startOnSuperTap should be absent again (its earlier state)"
grep -q 'remembered your startOnSuperTap=false' "$scratch/out" || fail "supertap changed since: not reported as remembered"

# StartBar updated between two runs: the key is recorded when it is first set, and still comes back
new_home h "$fixture"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has startOnSuperTap && fail "supertap update: set before StartBar had it"
with_supertap
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "supertap update: second --taskbar failed"
[[ $(entry_get startOnSuperTap) == true ]] || fail "supertap update: not set after the update"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "supertap update: lost the first record"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "supertap update: uninstall failed"
cmp -s "$cfg" "$scratch/original" || { fail "supertap update: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

# StartBar downgraded after the preset: the recorded key still comes back
new_home i "$fixture"
with_supertap
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
rm -f "$home/.config/omarchy/plugins/$id/SuperTap.lua"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "supertap downgrade: uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "supertap downgrade: shell.json is not as it was"

# ---- a StartBar with QuickSettingsView.qml also gets showQuickSettings=true (the Status button and flyout); put back like the rest
with_quick() { mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"; }
new_home q "$fixture"
with_quick
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "quick: --taskbar failed"
[[ $(entry_get showQuickSettings) == true ]] || fail "quick: showQuickSettings not true"
entry_has startOnSuperTap && fail "quick: set startOnSuperTap for a StartBar without SuperTap.lua"
[[ $(entry_get opacity) == 0.85 ]] || fail "quick: the other preset keys are not set"
[[ $(jq -c '.showQuickSettings' "$state/taskbar.json") == '{"present":false}' ]] || fail "quick: an absent showQuickSettings not recorded as absent"
grep -q 'showQuickSettings=true' "$scratch/out" || fail "quick: the message does not name showQuickSettings"
cp "$state/taskbar.json" "$scratch/record"; cp "$cfg" "$scratch/once"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "quick: --taskbar again failed"
cmp -s "$state/taskbar.json" "$scratch/record" || fail "quick twice: recorded the preset as the original"
cmp -s "$cfg" "$scratch/once" || fail "quick twice: shell.json differs"
run "$root/extras" off taskbar >/dev/null 2>&1 || fail "quick: extras off taskbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "quick: extras off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state/taskbar.json ]] || fail "quick: extras off: left its record"

# a StartBar with both features gets both keys, and both come back
new_home qb "$fixture"
with_quick; with_supertap
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "quick both: --taskbar failed"
[[ $(entry_get showQuickSettings) == true && $(entry_get startOnSuperTap) == true ]] || fail "quick both: not both set"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "quick both: uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "quick both: shell.json is not as it was"

# an earlier value comes back: false stays false, true stays true
for before in false true; do
  new_home "qf$before" "$(jq --arg id "$id" --argjson v "$before" '(.plugins[] | select(.id == $id)) += {showQuickSettings: $v}' <<<"$fixture")"
  with_quick
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "quick $before: --taskbar failed"
  [[ $(entry_get showQuickSettings) == true ]] || fail "quick $before: not set to true"
  run "$root/uninstall.sh" >/dev/null 2>&1 || fail "quick $before: uninstall failed"
  [[ $(entry_get showQuickSettings) == "$before" ]] || fail "quick $before: not put back"
  cmp -s "$cfg" "$scratch/original" || fail "quick $before: shell.json is not as it was"
done

# an older StartBar leaves the owner's showQuickSettings alone
new_home qold "$(jq --arg id "$id" '(.plugins[] | select(.id == $id)) += {showQuickSettings: true}' <<<"$fixture")"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "quick old: --taskbar failed"
[[ $(entry_get showQuickSettings) == true ]] || fail "quick old: changed showQuickSettings"
[[ $(jq -c 'has("showQuickSettings")' "$state/taskbar.json") == false ]] || fail "quick old: recorded showQuickSettings"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "quick old: uninstall failed"
[[ $(entry_get showQuickSettings) == true ]] || fail "quick old: uninstall changed showQuickSettings"

# the owner turned it off since: remembered, and the earlier state comes back
new_home qg "$fixture"
with_quick
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq --arg id "$id" '(.plugins[] | select(.id == $id)) |= (.showQuickSettings = false)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "quick changed since: uninstall failed"
entry_has showQuickSettings && fail "quick changed since: showQuickSettings should be absent again (its earlier state)"
grep -q 'remembered your showQuickSettings=false' "$scratch/out" || fail "quick changed since: not reported as remembered"

# StartBar updated between two runs: the key is recorded when it is first set, and still comes back
new_home qh "$fixture"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showQuickSettings && fail "quick update: set before StartBar had it"
with_quick
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "quick update: second --taskbar failed"
[[ $(entry_get showQuickSettings) == true ]] || fail "quick update: not set after the update"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "quick update: lost the first record"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "quick update: uninstall failed"
cmp -s "$cfg" "$scratch/original" || { fail "quick update: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

# StartBar downgraded after the preset: the recorded key still comes back
new_home qi "$fixture"
with_quick
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
rm -f "$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "quick downgrade: uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "quick downgrade: shell.json is not as it was"

# ---- a StartBar with TrayView.qml also gets showTray=true (the ^ overflow); recorded and put back like the rest
with_tray() { mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/TrayView.qml"; }
new_home t "$fixture"
with_tray
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "tray: --taskbar failed"
[[ $(entry_get showTray) == true ]] || fail "tray: showTray not true"
entry_has showQuickSettings && fail "tray: set showQuickSettings for a StartBar without QuickSettingsView.qml"
entry_has startOnSuperTap && fail "tray: set startOnSuperTap for a StartBar without SuperTap.lua"
[[ $(entry_get opacity) == 0.85 ]] || fail "tray: the other preset keys are not set"
[[ $(jq -c '.showTray' "$state/taskbar.json") == '{"present":false}' ]] || fail "tray: an absent showTray not recorded as absent"
grep -q 'showTray=true' "$scratch/out" || fail "tray: the message does not name showTray"
cp "$state/taskbar.json" "$scratch/record"; cp "$cfg" "$scratch/once"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "tray: --taskbar again failed"
cmp -s "$state/taskbar.json" "$scratch/record" || fail "tray twice: recorded the preset as the original"
cmp -s "$cfg" "$scratch/once" || fail "tray twice: shell.json differs"
run "$root/extras" off taskbar >/dev/null 2>&1 || fail "tray: extras off taskbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "tray: extras off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state/taskbar.json ]] || fail "tray: extras off: left its record"

# all three features: all three keys, and they come back
new_home tall "$fixture"
with_quick; with_supertap; with_tray
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "tray all: --taskbar failed"
[[ $(entry_get showTray) == true && $(entry_get showQuickSettings) == true && $(entry_get startOnSuperTap) == true ]] || fail "tray all: not all three set"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "tray all: uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "tray all: shell.json is not as it was"

# an earlier value comes back: false stays false, true stays true
for before in false true; do
  new_home "tf$before" "$(jq --arg id "$id" --argjson v "$before" '(.plugins[] | select(.id == $id)) += {showTray: $v}' <<<"$fixture")"
  with_tray
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "tray $before: --taskbar failed"
  [[ $(entry_get showTray) == true ]] || fail "tray $before: not set to true"
  run "$root/uninstall.sh" >/dev/null 2>&1 || fail "tray $before: uninstall failed"
  [[ $(entry_get showTray) == "$before" ]] || fail "tray $before: not put back"
  cmp -s "$cfg" "$scratch/original" || fail "tray $before: shell.json is not as it was"
done

# an older StartBar leaves the owner's showTray alone
new_home told "$(jq --arg id "$id" '(.plugins[] | select(.id == $id)) += {showTray: true}' <<<"$fixture")"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "tray old: --taskbar failed"
[[ $(entry_get showTray) == true ]] || fail "tray old: changed showTray"
[[ $(jq -c 'has("showTray")' "$state/taskbar.json") == false ]] || fail "tray old: recorded showTray"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "tray old: uninstall failed"
[[ $(entry_get showTray) == true ]] || fail "tray old: uninstall changed showTray"

# the owner turned it off since: remembered, and the earlier state comes back
new_home tg "$fixture"
with_tray
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq --arg id "$id" '(.plugins[] | select(.id == $id)) |= (.showTray = false)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "tray changed since: uninstall failed"
entry_has showTray && fail "tray changed since: showTray should be absent again (its earlier state)"
grep -q 'remembered your showTray=false' "$scratch/out" || fail "tray changed since: not reported as remembered"

# StartBar updated between two runs: recorded when first set, and still comes back
new_home th "$fixture"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTray && fail "tray update: set before StartBar had it"
with_tray
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "tray update: second --taskbar failed"
[[ $(entry_get showTray) == true ]] || fail "tray update: not set after the update"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "tray update: lost the first record"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "tray update: uninstall failed"
cmp -s "$cfg" "$scratch/original" || { fail "tray update: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

# StartBar downgraded after the preset: the recorded key still comes back
new_home ti "$fixture"
with_tray
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
rm -f "$home/.config/omarchy/plugins/$id/TrayView.qml"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "tray downgrade: uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "tray downgrade: shell.json is not as it was"

# ---- a StartBar with TaskViewButton.qml gets showTaskView=true and taskViewCommand, but only once omaview is installed AND enabled
view=io.github.bmaltais.omaview
cmd="omarchy-shell shell toggle $view"
with_button() { mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/TaskViewButton.qml"; }
with_view() { mkdir -p "$home/.config/omarchy/plugins/$view"; echo '{}' >"$home/.config/omarchy/plugins/$view/manifest.json"; }
view_enabled() { jq --arg v "$view" '.plugins += [{id: $v}]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"; }
new_home v "$fixture"
with_button; with_view; view_enabled
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >"$scratch/out" 2>&1 || fail "taskview: --taskbar failed"
[[ $(entry_get showTaskView) == true && $(entry_get taskViewCommand) == "\"$cmd\"" ]] || fail "taskview: the two keys are not set: $(entry_get showTaskView) $(entry_get taskViewCommand)"
entry_has showTray && fail "taskview: set showTray for a StartBar without TrayView.qml"
[[ $(jq -c '.showTaskView' "$state/taskbar.json") == '{"present":false}' && $(jq -c '.taskViewCommand' "$state/taskbar.json") == '{"present":false}' ]] || fail "taskview: absent keys not recorded as absent"
grep -q 'showTaskView=true' "$scratch/out" || fail "taskview: the message does not name showTaskView"
grep -q 'taskViewCommand=omarchy-shell shell toggle' "$scratch/out" || fail "taskview: the message does not name taskViewCommand"
cp "$state/taskbar.json" "$scratch/record"; cp "$cfg" "$scratch/once"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "taskview: --taskbar again failed"
cmp -s "$state/taskbar.json" "$scratch/record" || fail "taskview twice: recorded the preset as the original"
cmp -s "$cfg" "$scratch/once" || fail "taskview twice: changed the file"
run "$root/extras" off taskbar >/dev/null 2>&1 || fail "taskview: extras off taskbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "taskview: extras off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state/taskbar.json ]] || fail "taskview: extras off: left its record"

# each of the three missing is no button: the file, the plugin folder, the plugin's entry in shell.json
new_home vnofile "$fixture"; with_view; view_enabled
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTaskView && fail "taskview: set it for a StartBar without TaskViewButton.qml"
new_home vnoplugin "$fixture"; with_button
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTaskView || entry_has taskViewCommand && fail "taskview: set it with no omaview plugin"
new_home vnotenabled "$fixture"; with_button; with_view
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTaskView || entry_has taskViewCommand && fail "taskview: set it with omaview installed but not enabled"
new_home vnotinstalled "$fixture"; with_button; view_enabled
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTaskView || entry_has taskViewCommand && fail "taskview: set it with omaview enabled but not installed"

# an earlier value comes back: the owner's own false and their own command
new_home vprev "$(jq --arg id "$id" '(.plugins[] | select(.id == $id)) += {showTaskView: false, taskViewCommand: "hyprctl dispatch overview"}' <<<"$fixture")"
with_button; with_view; view_enabled
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "taskview prev: --taskbar failed"
[[ $(entry_get showTaskView) == true && $(entry_get taskViewCommand) == "\"$cmd\"" ]] || fail "taskview prev: not set"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "taskview prev: uninstall failed"
cmp -s "$cfg" "$scratch/original" || { fail "taskview prev: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }

# an older StartBar leaves the owner's own two keys alone
new_home vold "$(jq --arg id "$id" '(.plugins[] | select(.id == $id)) += {showTaskView: true, taskViewCommand: "mine"}' <<<"$fixture")"
with_view; view_enabled
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "taskview old: --taskbar failed"
[[ $(entry_get showTaskView) == true && $(entry_get taskViewCommand) == '"mine"' ]] || fail "taskview old: changed the owner's keys"
[[ $(jq -c 'has("showTaskView") or has("taskViewCommand")' "$state/taskbar.json") == false ]] || fail "taskview old: recorded the owner's keys"
run "$root/uninstall.sh" >/dev/null 2>&1
[[ $(entry_get showTaskView) == true && $(entry_get taskViewCommand) == '"mine"' ]] || fail "taskview old: uninstall changed the owner's keys"

# the owner changed one since: remembered, and the earlier state comes back
new_home vchanged "$fixture"
with_button; with_view; view_enabled
run "$root/install.sh" --taskbar >/dev/null 2>&1
jq --arg id "$id" '(.plugins[] | select(.id == $id)) |= (.taskViewCommand = "my-overview")' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/uninstall.sh" >"$scratch/out" 2>&1 || fail "taskview changed since: uninstall failed"
entry_has taskViewCommand && fail "taskview changed since: taskViewCommand not put back"
grep -q 'remembered your taskViewCommand=my-overview' "$scratch/out" || fail "taskview changed since: not reported as remembered"
entry_has showTaskView && fail "taskview changed since: showTaskView was not put back"

# StartBar (the file) and omaview arrive between two runs: recorded when first set, and still comes back
new_home vupdate "$fixture"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --taskbar >/dev/null 2>&1
entry_has showTaskView && fail "taskview update: set before the button existed"
with_button; with_view; view_enabled
run "$root/install.sh" --taskbar >/dev/null 2>&1 || fail "taskview update: second --taskbar failed"
[[ $(entry_get showTaskView) == true ]] || fail "taskview update: not set after the update"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "taskview update: lost the first record"
rm -f "$home/.config/omarchy/plugins/$id/TaskViewButton.qml"  # and StartBar downgraded after the preset: still comes back
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "taskview update: uninstall failed"
diff <(jq -S . "$scratch/original") <(jq -S --arg v "$view" 'del(.plugins[] | select(.id == $v))' "$cfg") >/dev/null || fail "taskview update: shell.json is not as it was (omaview's own entry aside)"

# restore with key names: those two come back, the record keeps the rest, and a second call has nothing to do
new_home vpart "$fixture"
with_button; with_view; view_enabled; with_tray
run "$root/install.sh" --taskbar >/dev/null 2>&1
run "$root/taskbar/omadows-taskbar" restore showTaskView taskViewCommand >"$scratch/out" 2>&1 || fail "restore KEY: failed"
entry_has showTaskView || entry_has taskViewCommand && fail "restore KEY: did not put the two keys back"
[[ $(entry_get showTray) == true && $(entry_get opacity) == 0.85 ]] || fail "restore KEY: put back more than asked"
[[ $(jq -c 'has("showTaskView") or has("taskViewCommand")' "$state/taskbar.json") == false && $(jq -c 'has("showTray")' "$state/taskbar.json") == true ]] || fail "restore KEY: the record is wrong"
run "$root/taskbar/omadows-taskbar" restore showTaskView taskViewCommand >"$scratch/out" 2>&1 || fail "restore KEY twice: failed"
[[ ! -s $scratch/out ]] || fail "restore KEY twice: said something about keys it has nothing for: $(cat "$scratch/out")"
run "$root/uninstall.sh" >/dev/null 2>&1
[[ ! -e $state/taskbar.json ]] || fail "restore KEY: the full restore left the record"

# ---- your tweaks are remembered: off (a look switch) saves what you changed in the preset keys and puts the earlier values
# back; on writes the preset and then your values over it
setk() { jq --arg id "$id" --arg k "$1" --argjson v "$2" '(.plugins[] | select(.id == $id))[$k] = $v' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"; }
delk() { jq --arg id "$id" --arg k "$1" '(.plugins[] | select(.id == $id)) |= del(.[$k])' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"; }
status() { run "$root/extras" status taskbar; }

new_home m1 "$fixture"
cp "$cfg" "$scratch/original"
run "$root/extras" on taskbar >/dev/null 2>&1 || fail "memory: on failed"
[[ ! -e $state/taskbar-memory.json ]] || fail "memory: a memory before any tweak"
setk alignment '"right"'; setk opacity 0.6
run "$root/extras" off taskbar >"$scratch/out" 2>&1 || fail "memory: off failed"
grep -q 'remembered your .*alignment=right.*opacity=0.6' "$scratch/out" || fail "memory: off did not say what it remembered: $(cat "$scratch/out")"
[[ $(wc -l <"$scratch/out") == 2 ]] || fail "memory: off said more than the remembered line and the put-back line: $(cat "$scratch/out")"
cmp -s "$cfg" "$scratch/original" || { fail "memory: the earlier StartBar is not back (stock and macOS get the original)"; diff "$scratch/original" "$cfg"; }
[[ $(jq -cS . "$state/taskbar-memory.json") == '{"alignment":{"present":true,"value":"right"},"opacity":{"present":true,"value":0.6}}' ]] || fail "memory: wrong content: $(cat "$state/taskbar-memory.json")"
[[ $(status) == "taskbar off" ]] || fail "memory: status changed its format: $(status)"
[[ -z $(find "$state" "$home/.config/omarchy" -name '*.tmp' -o -name 'shell.json.*') ]] || fail "memory: left a temporary file"
run "$root/extras" off taskbar >"$scratch/out" 2>&1 # a second off: no record, nothing said, the memory stays
[[ ! -s $scratch/out && $(jq -c 'keys' "$state/taskbar-memory.json") == '["alignment","opacity"]' ]] || fail "memory: a second off lost the memory or spoke: $(cat "$scratch/out")"
run "$root/extras" on taskbar >"$scratch/out" 2>&1 || fail "memory: second on failed"
[[ $(entry_get alignment) == '"right"' && $(entry_get opacity) == 0.6 ]] || fail "memory: the tweaks did not come back"
[[ $(entry_get position) == '"bottom"' && $(entry_get showClock) == true ]] || fail "memory: the rest of the preset is not set"
grep -q 'kept your earlier .*alignment=right' "$scratch/out" || fail "memory: on did not say what it kept: $(cat "$scratch/out")"
[[ $(jq -c '.alignment' "$state/taskbar.json") == '{"present":true,"value":"left"}' ]] || fail "memory: the earlier alignment was not recorded again"
[[ $(status) == "taskbar on ours" ]] || fail "memory: status changed its format when on: $(status)"
run "$root/extras" memory taskbar >"$scratch/out" 2>&1
grep -q 'alignment=right, opacity=0.6' "$scratch/out" || fail "memory: 'extras memory taskbar' does not list them: $(cat "$scratch/out")"
# two tweaks, one reverted to the preset's value before leaving: only the other is remembered; a non-preset key is never touched or remembered
setk opacity 0.85; setk pins '["x"]'; setk newKey 7
run "$root/extras" off taskbar >/dev/null 2>&1
[[ $(jq -c 'keys' "$state/taskbar-memory.json") == '["alignment"]' ]] || fail "memory: a key back at the preset's value stayed in it: $(cat "$state/taskbar-memory.json")"
[[ $(entry_get pins) == '["x"]' && $(entry_get newKey) == 7 ]] || fail "memory: touched a key outside the preset"
# on and off with no change keeps it
run "$root/extras" on taskbar >/dev/null 2>&1; run "$root/extras" off taskbar >/dev/null 2>&1
[[ $(jq -c 'keys' "$state/taskbar-memory.json") == '["alignment"]' ]] || fail "memory: an on/off with no change lost it"
# forget
run "$root/extras" forget taskbar >"$scratch/out" 2>&1
[[ ! -e $state/taskbar-memory.json ]] || fail "memory: forget left the file"
run "$root/extras" on taskbar >/dev/null 2>&1
[[ $(entry_get alignment) == '"center"' ]] || fail "memory: forgotten, but the tweak came back"
run "$root/extras" forget taskbar >/dev/null 2>&1 || fail "memory: forget with nothing to forget failed"
run "$root/extras" memory taskbar 2>&1 | grep -q 'nothing remembered' || fail "memory: nothing remembered not said"
run "$root/extras" forget floating 2>&1 | grep -q 'remembers nothing' || fail "memory: forget of an extra with no memory not said"
run "$root/extras" off taskbar >/dev/null 2>&1

# a key deleted from the entry is a tweak too ("unset" comes back on the next on)
new_home m2 "$fixture"
run "$root/extras" on taskbar >/dev/null 2>&1
delk showClock; setk autoHide true
run "$root/extras" off taskbar >"$scratch/out" 2>&1
grep -q 'showClock=unset' "$scratch/out" || fail "memory: a deleted key not remembered as unset: $(cat "$scratch/out")"
run "$root/extras" on taskbar >/dev/null 2>&1
entry_has showClock && fail "memory: the deleted showClock came back"
[[ $(entry_get autoHide) == true ]] || fail "memory: autoHide tweak did not come back"

# a memory that cannot be used: ignored with a message, never fatal; a key the preset does not set, or of another type, is ignored
new_home m3 "$fixture"
mkdir -p "$state"; echo 'not json {' >"$state/taskbar-memory.json"; cp "$state/taskbar-memory.json" "$scratch/corrupt"
run "$root/extras" on taskbar >"$scratch/out" 2>&1 || fail "corrupt memory: on failed"
grep -q 'cannot be read' "$scratch/out" || fail "corrupt memory: no message"
[[ $(entry_get alignment) == '"center"' ]] || fail "corrupt memory: the preset was not applied"
run "$root/extras" off taskbar >/dev/null 2>&1 || fail "corrupt memory: off failed"
cmp -s "$state/taskbar-memory.json" "$scratch/corrupt" || fail "corrupt memory: replaced by nothing"
run "$root/extras" on taskbar >/dev/null 2>&1
setk opacity 0.5
run "$root/extras" off taskbar >/dev/null 2>&1
[[ $(jq -c . "$state/taskbar-memory.json") == '{"opacity":{"present":true,"value":0.5}}' ]] || fail "corrupt memory: a tweak did not replace it: $(cat "$state/taskbar-memory.json")"
echo '{"alignment":{"present":true,"value":5},"bogus":{"present":true,"value":1},"showClock":"yes","opacity":{"present":true,"value":0.7},"autoHide":{"present":false}}' >"$state/taskbar-memory.json"
run "$root/extras" on taskbar >"$scratch/out" 2>&1 || fail "odd memory: on failed"
[[ $(entry_get alignment) == '"center"' ]] || fail "odd memory: a number went over alignment"
entry_has bogus && fail "odd memory: set a key outside the preset"
[[ $(entry_get showClock) == true && $(entry_get opacity) == 0.7 ]] || fail "odd memory: showClock or opacity wrong"
entry_has autoHide && fail "odd memory: an unset autoHide was not applied"
run "$root/extras" off taskbar >/dev/null 2>&1
[[ $(jq -c 'keys' "$state/taskbar-memory.json") == '["autoHide","bogus","opacity"]' ]] || fail "odd memory: wrong content after off: $(cat "$state/taskbar-memory.json")"

# StartBar loses the support of a key between two uses: that key is neither set nor overlaid, and its memory waits
new_home m4 "$fixture"
with_quick; with_supertap
cp "$cfg" "$scratch/original"
run "$root/extras" on taskbar >/dev/null 2>&1
setk showQuickSettings false; setk startOnSuperTap false; setk alignment '"right"'
run "$root/extras" off taskbar >/dev/null 2>&1
cmp -s "$cfg" "$scratch/original" || fail "support: the earlier StartBar is not back"
rm -f "$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"
run "$root/extras" on taskbar >/dev/null 2>&1
entry_has showQuickSettings && fail "support: showQuickSettings set or overlaid without QuickSettingsView.qml"
[[ $(entry_get alignment) == '"right"' && $(entry_get startOnSuperTap) == false ]] || fail "support: the other tweaks did not come back"
run "$root/extras" off taskbar >/dev/null 2>&1
[[ $(jq -c 'has("showQuickSettings")' "$state/taskbar-memory.json") == true ]] || fail "support: the memory of showQuickSettings was lost while it was unsupported"
with_quick
run "$root/extras" on taskbar >/dev/null 2>&1
[[ $(entry_get showQuickSettings) == false ]] || fail "support: the tweak did not come back once the support did"
run "$root/extras" off taskbar >/dev/null 2>&1
cmp -s "$cfg" "$scratch/original" || fail "support: the earlier StartBar is not back at the end"

# restore with key names (extras off taskview) still leaves a changed key alone, reports it, and remembers nothing
new_home m5 "$fixture"
with_tray
run "$root/extras" on taskbar >/dev/null 2>&1
setk showTray false
run "$root/taskbar/omadows-taskbar" restore showTray >"$scratch/out" 2>&1
grep -q 'left showTray alone' "$scratch/out" || fail "restore KEY: a changed key not reported"
[[ $(entry_get showTray) == false && ! -e $state/taskbar-memory.json ]] || fail "restore KEY: touched or remembered a changed key"

# uninstall forgets the memory (and leaves no state)
new_home m6 "$fixture"
run "$root/extras" on taskbar >/dev/null 2>&1
setk alignment '"right"'
run "$root/extras" off taskbar >/dev/null 2>&1
[[ -f $state/taskbar-memory.json ]] || fail "uninstall forgets: no memory to forget"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall forgets: uninstall failed"
[[ ! -e $state/taskbar-memory.json && ! -e $state ]] || fail "uninstall forgets: the memory is still there"

((failed == 0)) && echo "taskbar tests: ok"
exit "$failed"
