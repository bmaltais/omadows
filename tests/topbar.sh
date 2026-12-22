#!/bin/bash
# install.sh --topbar and ./extras on|off|status topbar against a scratch home with a fixture shell.json shaped like a
# real one (bar.layout sections, entries with options). Nothing outside a temporary folder is read or written. Prints a
# FAIL line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

id=io.github.bmaltais.startbar

new_home() { # new_home NAME FIXTURE-JSON: sets home, cfg (shell.json), state
  home=$scratch/$1
  cfg=$home/.config/omarchy/shell.json
  state=$home/.local/state/omadows
  mkdir -p "$home/.config/omarchy" "$home/.local/state/omarchy/current"
  jq . <<<"$2" >"$cfg"
  chmod 600 "$cfg"
}
run() { env -i PATH=/usr/bin HOME="$home" LANG=C.UTF-8 "$@"; }
ids() { jq -c --arg s "$1" '[.bar.layout[$s][] | if type == "object" then .id else . end]' "$cfg"; }
# The fixture with showQuickSettings $1 (true, false or "unset") in StartBar's entry.
fixture() {
  jq --arg v "$1" '(.plugins[] | select(.id == "io.github.bmaltais.startbar"))
    |= (if $v == "unset" then del(.showQuickSettings) else .showQuickSettings = ($v == "true") end)' <<<"$base"
}

# The fixture with showQuickSettings $1 and showTray $2 (each true, false or "unset").
fixture2() {
  jq --arg q "$1" --arg t "$2" '(.plugins[] | select(.id == "io.github.bmaltais.startbar"))
    |= ((if $q == "unset" then del(.showQuickSettings) else .showQuickSettings = ($q == "true") end)
      | (if $t == "unset" then del(.showTray) else .showTray = ($t == "true") end))' <<<"$base"
}

base='{
  "bar": {"background": "glassy", "layout": {
    "left": [{"id": "omarchy.menu"}, {"id": "omarchy.workspaces"}],
    "center": [{"id": "omarchy.clock", "format": "HH:mm"}],
    "right": [{"id": "omarchy.tray"}, {"id": "omarchy.tailscale"}, {"id": "omarchy.agents"},
              {"id": "omarchy.bluetooth", "icon": "small"}, {"id": "omarchy.network"}, {"id": "omarchy.mv7plus"},
              "omarchy.audio", {"id": "omarchy.monitor"}, {"id": "omarchy.power"}],
    "tray": []}, "position": "top"},
  "idle": {"lock": 300},
  "plugins": [
    {"id": "io.github.bmaltais.startbar", "alignment": "center", "showQuickSettings": true},
    {"id": "io.github.itsthecsguy.makase"}
  ],
  "version": 1
}'

# ---- Quick Settings on: the three leave, with their place and whole entry recorded; everything else stays, in order
new_home a "$(fixture true)"
cp "$cfg" "$scratch/original"
run "$root/install.sh" >/dev/null 2>&1 || fail "install without --topbar failed"
cmp -s "$cfg" "$scratch/original" || fail "install without --topbar: touched shell.json"
[[ ! -e $state/topbar.json ]] || fail "install without --topbar: recorded something"
run "$root/install.sh" --topbar >"$scratch/out" 2>&1 || fail "--topbar failed"
[[ $(ids right) == '["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.monitor","omarchy.power"]' ]] ||
  fail "--topbar: right is $(ids right)"
diff <(jq -S 'del(.bar.layout.right)' "$scratch/original") <(jq -S 'del(.bar.layout.right)' "$cfg") >/dev/null || fail "--topbar: changed something besides bar.layout.right"
[[ $(jq -c '[keys_unsorted, (.bar | keys_unsorted)]' "$cfg") == "$(jq -c '[keys_unsorted, (.bar | keys_unsorted)]' "$scratch/original")" ]] || fail "--topbar: key order changed"
[[ $(jq -c '[.removed[] | [.id, .section, .index]]' "$state/topbar.json") == '[["omarchy.bluetooth","right",3],["omarchy.network","right",4],["omarchy.audio","right",6]]' ]] ||
  fail "--topbar: record is $(jq -c . "$state/topbar.json")"
[[ $(jq -c '.removed[0].entry' "$state/topbar.json") == '{"id":"omarchy.bluetooth","icon":"small"}' ]] || fail "--topbar: the entry's options not recorded"
[[ $(jq -c '.removed[2].entry' "$state/topbar.json") == '"omarchy.audio"' ]] || fail "--topbar: a bare-id entry not recorded whole"
[[ $(stat -c %a "$cfg") == 600 ]] || fail "--topbar: changed the file's mode"
[[ -z $(find "$home/.config/omarchy" -maxdepth 1 -name 'shell.json.*') ]] || fail "--topbar: left a temporary file"
grep -q 'removed from the top bar' "$scratch/out" || fail "--topbar: no message"
[[ $(run "$root/extras" status topbar) == "topbar on ours" ]] || fail "status: $(run "$root/extras" status topbar)"

# idempotent: a second run changes neither the file nor the record
cp "$cfg" "$scratch/once"; cp "$state/topbar.json" "$scratch/record"
run "$root/extras" on topbar >"$scratch/out" 2>&1 || fail "--topbar again failed"
cmp -s "$cfg" "$scratch/once" || fail "twice: shell.json differs"
cmp -s "$state/topbar.json" "$scratch/record" || fail "twice: the record changed"

# off: each entry back at its place, the file as it was to the byte
run "$root/extras" off topbar >/dev/null 2>&1 || fail "extras off topbar failed"
cmp -s "$cfg" "$scratch/original" || { fail "off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
[[ ! -e $state/topbar.json ]] || fail "off: left its record"
[[ $(run "$root/extras" status topbar) == "topbar off" ]] || fail "status after off: $(run "$root/extras" status topbar)"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "off twice failed"
cmp -s "$cfg" "$scratch/original" || fail "off twice: shell.json changed"

# ---- Quick Settings off or absent: nothing to do, and it says so
for q in false unset; do
  new_home "q$q" "$(fixture "$q")"
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --topbar >"$scratch/out" 2>&1 || fail "quick $q: --topbar failed"
  cmp -s "$cfg" "$scratch/original" || fail "quick $q: shell.json changed"
  [[ ! -e $state/topbar.json ]] || fail "quick $q: recorded something"
  grep -q 'showQuickSettings and showTray are not on' "$scratch/out" || fail "quick $q: no message"
  [[ $(run "$root/extras" status topbar) == "topbar off" ]] || fail "quick $q: status says on"
done
new_home noentry "$(jq 'del(.plugins[0])' <<<"$base")"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >/dev/null 2>&1 || fail "no StartBar entry: failed"
cmp -s "$cfg" "$scratch/original" || fail "no StartBar entry: shell.json changed"
new_home missing "{}"; rm "$cfg"
run "$root/extras" on topbar >"$scratch/out" 2>&1 || fail "no shell.json: failed"
[[ ! -e $cfg ]] || fail "no shell.json: created the file"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "no shell.json: off failed"

# ---- none of the three on the bar: nothing recorded
new_home none "$(fixture true | jq 'del(.bar.layout.right[] | select(type == "object" and (.id | IN("omarchy.network","omarchy.bluetooth"))))' | jq 'del(.bar.layout.right[] | select(. == "omarchy.audio"))')"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >"$scratch/out" 2>&1 || fail "none on the bar: failed"
cmp -s "$cfg" "$scratch/original" || fail "none on the bar: shell.json changed"
[[ ! -e $state/topbar.json ]] || fail "none on the bar: recorded something"
grep -q 'nothing to do' "$scratch/out" || fail "none on the bar: no message"

# ---- the three in different sections: each back in its own
new_home sec "$(fixture true | jq '.bar.layout.centerEnd = [{"id": "omarchy.weather"}, {"id": "omarchy.network", "x": 1}]
  | .bar.layout.left += [{"id": "omarchy.audio"}]')"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >/dev/null 2>&1 || fail "sections: on failed"
[[ $(ids centerEnd) == '["omarchy.weather"]' && $(ids left) == '["omarchy.menu","omarchy.workspaces"]' ]] || fail "sections: not removed from every section"
[[ $(ids right) == '["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.monitor","omarchy.power"]' ]] || fail "sections: right is $(ids right)"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "sections: off failed"
# the right section still held bluetooth, network and audio once each: the earlier ones come back where they were
diff <(jq -S . "$scratch/original") <(jq -S . "$cfg") >/dev/null || fail "sections: layout not as it was after off"

# ---- the owner changed the layout in between: inserted at the recorded index, clamped to the length
new_home chg "$(fixture true)"
run "$root/extras" on topbar >/dev/null 2>&1
jq '.bar.layout.right = [{"id": "omarchy.tray"}, {"id": "omarchy.power"}]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "changed layout: off failed"
[[ $(ids right) == '["omarchy.tray","omarchy.power","omarchy.bluetooth","omarchy.network","omarchy.audio"]' ]] || fail "changed layout: right is $(ids right)"
new_home chg2 "$(fixture true)"
run "$root/extras" on topbar >/dev/null 2>&1
jq '.bar.layout.right = [{"id": "omarchy.new"}] + .bar.layout.right | .bar.layout.extra = [1]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "changed layout 2: off failed"
[[ $(ids right) == '["omarchy.new","omarchy.tray","omarchy.tailscale","omarchy.bluetooth","omarchy.network","omarchy.agents","omarchy.audio","omarchy.mv7plus","omarchy.monitor","omarchy.power"]' ]] ||
  fail "changed layout 2: right is $(ids right)"
[[ $(jq -c '.bar.layout.extra' "$cfg") == '[1]' ]] || fail "changed layout 2: lost the owner's section"
new_home chg3 "$(fixture true)"
run "$root/extras" on topbar >/dev/null 2>&1
jq 'del(.bar.layout.right)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "section gone: off failed"
[[ $(ids right) == '["omarchy.bluetooth","omarchy.network","omarchy.audio"]' ]] || fail "section gone: right is $(ids right)"

# ---- the owner put one back themselves: it stays where they put it, the others come back, and entries we did not remove are not touched
new_home re "$(fixture true)"
run "$root/extras" on topbar >/dev/null 2>&1
jq '.bar.layout.left += [{"id": "omarchy.network", "mine": true}]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" off topbar >"$scratch/out" 2>&1 || fail "re-added: off failed"
[[ $(ids left) == '["omarchy.menu","omarchy.workspaces","omarchy.network"]' ]] || fail "re-added: left is $(ids left)"
[[ $(ids right) == '["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.bluetooth","omarchy.mv7plus","omarchy.monitor","omarchy.audio","omarchy.power"]' ]] ||
  fail "re-added: right is $(ids right)"
[[ $(jq -c '.bar.layout.left[2]' "$cfg") == '{"id":"omarchy.network","mine":true}' ]] || fail "re-added: changed the owner's entry"
grep -q 'left omarchy.network alone' "$scratch/out" || fail "re-added: not reported"
[[ ! -e $state/topbar.json ]] || fail "re-added: left its record"

# ---- Quick Settings turned off since: still removed, status says so, off brings them back
new_home off "$(fixture true)"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >/dev/null 2>&1
jq '(.plugins[] | select(.id == "io.github.bmaltais.startbar")).showQuickSettings = false' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
cp "$cfg" "$scratch/before"
[[ $(run "$root/extras" status topbar 2>"$scratch/err") == "topbar on ours" ]] || fail "qs off since: status"
grep -q 'still removed' "$scratch/err" || fail "qs off since: status does not say the entries are still removed"
[[ $(ids right | grep -c network) == 0 ]] || fail "qs off since: restored by itself"
run "$root/extras" on topbar >"$scratch/out" 2>&1 || fail "qs off since: on again failed"
cmp -s "$cfg" "$scratch/before" || fail "qs off since: on again changed shell.json"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "qs off since: off failed"
[[ $(ids right) == '["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.bluetooth","omarchy.network","omarchy.mv7plus","omarchy.audio","omarchy.monitor","omarchy.power"]' ]] || fail "qs off since: right is $(ids right)"
[[ $(jq -c '.plugins[0].showQuickSettings' "$cfg") == false ]] || fail "qs off since: touched showQuickSettings"

# ---- the tray: showTray removes omarchy.tray, Quick Settings the other three, each independent of the other
all_right='["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.bluetooth","omarchy.network","omarchy.mv7plus","omarchy.audio","omarchy.monitor","omarchy.power"]'
qs_gone='["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.monitor","omarchy.power"]'
tray_gone='["omarchy.tailscale","omarchy.agents","omarchy.bluetooth","omarchy.network","omarchy.mv7plus","omarchy.audio","omarchy.monitor","omarchy.power"]'
both_gone='["omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.monitor","omarchy.power"]'
for combo in "true true $both_gone" "true false $qs_gone" "false true $tray_gone" "true unset $qs_gone" "unset true $tray_gone"; do
  read -r q t want <<<"$combo"
  new_home "c$q$t" "$(fixture2 "$q" "$t")"
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --topbar >"$scratch/out" 2>&1 || fail "qs=$q tray=$t: --topbar failed"
  [[ $(ids right) == "$want" ]] || fail "qs=$q tray=$t: right is $(ids right)"
  diff <(jq -S 'del(.bar.layout.right)' "$scratch/original") <(jq -S 'del(.bar.layout.right)' "$cfg") >/dev/null || fail "qs=$q tray=$t: changed something besides bar.layout.right"
  cp "$cfg" "$scratch/once"
  run "$root/extras" on topbar >/dev/null 2>&1 || fail "qs=$q tray=$t: on again failed"
  cmp -s "$cfg" "$scratch/once" || fail "qs=$q tray=$t: second run changed shell.json"
  run "$root/extras" off topbar >/dev/null 2>&1 || fail "qs=$q tray=$t: off failed"
  cmp -s "$cfg" "$scratch/original" || { fail "qs=$q tray=$t: off: shell.json is not as it was"; diff "$scratch/original" "$cfg"; }
  [[ ! -e $state/topbar.json ]] || fail "qs=$q tray=$t: off left its record"
done
new_home tnone "$(fixture2 false false)"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --topbar >"$scratch/out" 2>&1 || fail "neither: --topbar failed"
cmp -s "$cfg" "$scratch/original" || fail "neither: shell.json changed"
[[ ! -e $state/topbar.json ]] || fail "neither: recorded something"
grep -q 'showQuickSettings and showTray are not on' "$scratch/out" || fail "neither: no message"
# the tray's whole entry (with options) and place are recorded
new_home tent "$(fixture2 false true | jq '.bar.layout.right[0] = {"id": "omarchy.tray", "iconSize": 14}')"
run "$root/extras" on topbar >/dev/null 2>&1
[[ $(jq -c '[.removed[] | [.id, .section, .index, .entry]]' "$state/topbar.json") == '[["omarchy.tray","right",0,{"id":"omarchy.tray","iconSize":14}]]' ]] || fail "tray: record is $(jq -c .removed "$state/topbar.json")"
run "$root/extras" off topbar >/dev/null 2>&1
[[ $(jq -c '.bar.layout.right[0]' "$cfg") == '{"id":"omarchy.tray","iconSize":14}' ]] || fail "tray: entry not put back whole"
# the tray gone from the bar already: nothing to do, nothing recorded
new_home tgone "$(fixture2 false true | jq 'del(.bar.layout.right[0])')"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >"$scratch/out" 2>&1 || fail "tray already gone: failed"
cmp -s "$cfg" "$scratch/original" || fail "tray already gone: shell.json changed"
[[ ! -e $state/topbar.json ]] || fail "tray already gone: recorded something"
grep -q 'nothing to do' "$scratch/out" || fail "tray already gone: no message"
# the owner re-added the tray on another section: it stays there, the Quick Settings three come back
new_home tre "$(fixture2 true true)"
run "$root/extras" on topbar >/dev/null 2>&1
jq '.bar.layout.left += [{"id": "omarchy.tray", "mine": true}]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" off topbar >"$scratch/out" 2>&1 || fail "tray re-added: off failed"
[[ $(ids left) == '["omarchy.menu","omarchy.workspaces","omarchy.tray"]' ]] || fail "tray re-added: left is $(ids left)"
[[ $(ids right) == '["omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.bluetooth","omarchy.network","omarchy.monitor","omarchy.audio","omarchy.power"]' ]] || fail "tray re-added: right is $(ids right)"
grep -q 'left omarchy.tray alone' "$scratch/out" || fail "tray re-added: not reported"
# one feature turned on after the other: two batches, put back in the reverse order, each at its place
for order in "showQuickSettings showTray" "showTray showQuickSettings"; do
  read -r first second <<<"$order"
  new_home "seq${first:4:3}" "$(fixture2 false false)"
  cp "$cfg" "$scratch/original"
  for k in "$first" "$second"; do
    jq --arg k "$k" '(.plugins[] | select(.id == "io.github.bmaltais.startbar"))[$k] = true' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
    run "$root/extras" on topbar >/dev/null 2>&1 || fail "sequence $first,$second: on failed"
  done
  [[ $(ids right) == "$both_gone" ]] || fail "sequence $first,$second: right is $(ids right)"
  run "$root/extras" off topbar >/dev/null 2>&1 || fail "sequence $first,$second: off failed"
  jq '(.plugins[] | select(.id == "io.github.bmaltais.startbar")) |= (.showQuickSettings = false | .showTray = false)' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
  cmp -s "$cfg" "$scratch/original" || { fail "sequence $first,$second: not as it was"; diff "$scratch/original" "$cfg"; }
done
# one feature turned off since: the entries stay removed until off; with both off, status says so; off restores any subset
new_home toff "$(fixture2 true true)"
cp "$cfg" "$scratch/original"
run "$root/extras" on topbar >/dev/null 2>&1
jq '(.plugins[] | select(.id == "io.github.bmaltais.startbar")).showTray = false' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" status topbar 2>"$scratch/err" >/dev/null
[[ ! -s $scratch/err ]] || fail "tray off since (Quick Settings still on): status complained: $(cat "$scratch/err")"
jq '(.plugins[] | select(.id == "io.github.bmaltais.startbar")).showQuickSettings = false' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
run "$root/extras" status topbar 2>"$scratch/err" >/dev/null
grep -q 'still removed' "$scratch/err" || fail "both off since: status does not say the entries are still removed"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "both off since: off failed"
[[ $(ids right) == "$all_right" ]] || fail "both off since: right is $(ids right)"
# a record written before batches existed (no batch key) still restores
new_home oldrec "$(fixture2 true false)"
run "$root/extras" on topbar >/dev/null 2>&1
jq '.removed |= map(del(.batch))' "$state/topbar.json" >"$scratch/rec" && cp "$scratch/rec" "$state/topbar.json"
run "$root/extras" off topbar >/dev/null 2>&1 || fail "record without batch: off failed"
[[ $(ids right) == "$all_right" ]] || fail "record without batch: right is $(ids right)"
# with the taskbar extra: a StartBar that has both views gets both keys; off in either order brings everything back
for first in taskbar topbar; do
  new_home "tord$first" "$(fixture2 unset unset)"
  mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"; : >"$home/.config/omarchy/plugins/$id/TrayView.qml"
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --taskbar --topbar >"$scratch/out" 2>&1 || fail "tray order $first: install failed"
  [[ $(ids right) == "$both_gone" ]] || fail "tray order $first: right is $(ids right)"
  if [[ $first == taskbar ]]; then run "$root/extras" off taskbar topbar >/dev/null 2>&1; else run "$root/extras" off topbar taskbar >/dev/null 2>&1; fi
  diff <(jq -S . "$scratch/original") <(jq -S . "$cfg") >/dev/null || { fail "tray order $first: shell.json is not as it was"; diff <(jq -S . "$scratch/original") <(jq -S . "$cfg"); }
  [[ ! -e $state/topbar.json && ! -e $state/taskbar.json ]] || fail "tray order $first: left a record"
done
# a StartBar with Quick Settings but no tray view: the tray stays on the top bar
new_home tnotray "$(fixture2 unset unset)"
mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"
run "$root/install.sh" --taskbar --topbar >/dev/null 2>&1 || fail "no TrayView: install failed"
[[ $(ids right) == "$qs_gone" ]] || fail "no TrayView: right is $(ids right)"

# ---- order with the taskbar extra, off in either order (a StartBar with Quick Settings)
for first in taskbar topbar; do
  new_home "ord$first" "$(fixture unset)"
  mkdir -p "$home/.config/omarchy/plugins/$id"; : >"$home/.config/omarchy/plugins/$id/QuickSettingsView.qml"
  cp "$cfg" "$scratch/original"
  run "$root/install.sh" --taskbar --topbar >"$scratch/out" 2>&1 || fail "order $first: install failed"
  [[ $(run "$root/extras" status taskbar topbar | tr '\n' ' ') == "taskbar on ours topbar on ours " ]] || fail "order $first: status $(run "$root/extras" status taskbar topbar | tr '\n' ' ')"
  [[ $(ids right) == '["omarchy.tray","omarchy.tailscale","omarchy.agents","omarchy.mv7plus","omarchy.monitor","omarchy.power"]' ]] || fail "order $first: not removed"
  if [[ $first == taskbar ]]; then run "$root/extras" off taskbar topbar >/dev/null 2>&1; else run "$root/extras" off topbar taskbar >/dev/null 2>&1; fi
  jq -S . "$cfg" >"$scratch/after.json"
  # StartBar's entry had no showQuickSettings, and the original has the keys the preset does not set
  diff <(jq -S . "$scratch/original") "$scratch/after.json" >/dev/null || { fail "order $first: shell.json is not as it was"; diff <(jq -S . "$scratch/original") "$scratch/after.json"; }
  [[ ! -e $state/topbar.json && ! -e $state/taskbar.json ]] || fail "order $first: left a record"
done
# the uninstaller does the same, whatever order it uses
new_home unin "$(fixture true)"
cp "$cfg" "$scratch/original"
run "$root/install.sh" --topbar >/dev/null 2>&1
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall failed"
cmp -s "$cfg" "$scratch/original" || fail "uninstall: shell.json is not as it was"

# ---- shell.json is a symlink: the link stays, its target is edited
new_home lnk "$(fixture true)"
mkdir -p "$home/elsewhere"; mv "$cfg" "$home/elsewhere/shell.json"; ln -s "$home/elsewhere/shell.json" "$cfg"
run "$root/extras" on topbar >/dev/null 2>&1
[[ -L $cfg ]] || fail "symlink: replaced the link"
[[ $(jq -c '.bar.layout.right | length' "$home/elsewhere/shell.json") == 6 ]] || fail "symlink: target not edited"
run "$root/extras" off topbar >/dev/null 2>&1
[[ $(jq -c '.bar.layout.right | length' "$home/elsewhere/shell.json") == 9 ]] || fail "symlink: target not restored"

# ---- shell.json that is not JSON is refused, byte for byte as it was, on and off
new_home bad "$(fixture true)"
run "$root/extras" on topbar >/dev/null 2>&1
echo 'not json {' >"$cfg"; cp "$cfg" "$scratch/before"; cp "$state/topbar.json" "$scratch/record"
run "$root/extras" off topbar >"$scratch/out" 2>&1
cmp -s "$cfg" "$scratch/before" || fail "bad json: off changed the file"
cmp -s "$state/topbar.json" "$scratch/record" || fail "bad json: off lost the record"
grep -q 'not valid JSON' "$scratch/out" || fail "bad json: no message"
rm "$state/topbar.json"
if run "$root/extras" on topbar >"$scratch/out" 2>&1; then fail "bad json: on did not refuse"; fi
cmp -s "$cfg" "$scratch/before" || fail "bad json: on changed the file"
[[ ! -e $state/topbar.json ]] || fail "bad json: on recorded something"

((failed == 0)) && echo "topbar tests: ok"
exit "$failed"
