#!/bin/bash
# The sounds extra in scratch homes: ./extras on|off|status sounds with a stub systemctl, then omadows-sounds itself on a PRIVATE
# session bus (dbus-run-session) with stub players and a stub omarchy-shell. Nothing outside a temporary folder is touched, no
# real bus is joined, no sound is played, no notification is shown. Prints a FAIL line per problem; exits 1 on any.
# scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

mkdir -p "$scratch/bin"
cat >"$scratch/bin/systemctl" <<'STUB'
#!/bin/bash
echo "systemctl $*" >>"$HOME/calls"
STUB
cat >"$scratch/bin/omarchy-shell" <<'STUB'
#!/bin/bash
[[ $* == "notifications isDnd" ]] && cat "$HOME/dnd" 2>/dev/null || echo off
STUB
cat >"$scratch/bin/pw-play" <<'STUB'
#!/bin/bash
echo "$1" >>"$HOME/played"
STUB
chmod +x "$scratch"/bin/*

home=$scratch/h
mkdir -p "$home"
run() { env -i PATH="$scratch/bin:/usr/bin:/usr/sbin" HOME="$home" LANG=C.UTF-8 "$@"; }
status() { run "$root/extras" status sounds; }
dest=$home/.local/share/omadows/sounds
unit=$home/.config/systemd/user/omadows-sounds.service

[[ $(status) == "sounds off" ]] || fail "status: not off in a fresh home: $(status)"
run "$root/extras" on sounds >/dev/null 2>&1 || fail "extras on sounds failed"
[[ -x $dest/omadows-sounds && -f $dest/notification.ogg && -f $dest/critical.ogg && -f $dest/.omadows ]] || fail "on: files missing in $dest"
grep -qx '# omadows-sounds' "$unit" || fail "on: unit has no marker"
grep -qx "ExecStart=$dest/omadows-sounds run" "$unit" || fail "on: unit does not run the installed copy"
grep -qx 'systemctl --user enable --now omadows-sounds.service' "$home/calls" || fail "on: service not enabled and started"
[[ $(status) == "sounds on ours" ]] || fail "status after on: $(status)"
run "$root/extras" on sounds >/dev/null 2>&1 || fail "extras on sounds twice failed"

# your own files are never touched, and win
mkdir -p "$home/.config/omadows/sounds" && echo mine >"$home/.config/omadows/sounds/notification.wav"
run "$root/extras" off sounds >/dev/null 2>&1 || fail "extras off sounds failed"
[[ ! -e $unit && ! -e $dest ]] || fail "off: left the unit or the folder"
grep -qx 'systemctl --user disable --now omadows-sounds.service' "$home/calls" || fail "off: service not stopped"
[[ $(cat "$home/.config/omadows/sounds/notification.wav") == mine ]] || fail "off: touched the owner's own sound"
[[ $(status) == "sounds off" ]] || fail "status after off: $(status)"
run "$root/extras" off sounds >/dev/null 2>&1 || fail "extras off sounds twice failed"

# refusals: a unit or a folder that is not ours
rm -f "$home/calls"
mkdir -p "$(dirname "$unit")" && echo mine >"$unit"
run "$root/extras" check sounds >/dev/null 2>&1 && fail "check: accepted a foreign unit"
run "$root/extras" on sounds >/dev/null 2>&1 && fail "on: overwrote a foreign unit"
run "$root/extras" off sounds >/dev/null 2>&1
[[ $(cat "$unit") == mine && ! -e $home/calls ]] || fail "off: touched a foreign unit"
rm -f "$unit"
mkdir -p "$dest" && echo mine >"$dest/notification.ogg"
run "$root/extras" on sounds >/dev/null 2>&1 && fail "on: overwrote a foreign folder"
run "$root/extras" off sounds >/dev/null 2>&1
[[ $(cat "$dest/notification.ogg") == mine ]] || fail "off: removed a foreign folder"
rm -rf "$home/.local"

# install.sh --sounds / uninstall.sh
run "$root/install.sh" --sounds >/dev/null 2>&1 || fail "install.sh --sounds failed"
[[ $(status) == "sounds on ours" ]] || fail "install.sh --sounds: not on"
run "$root/uninstall.sh" >/dev/null 2>&1 || fail "uninstall.sh failed"
[[ $(status) == "sounds off" && ! -e $dest ]] || fail "uninstall.sh: sounds left"
[[ -f $home/.config/omadows/sounds/notification.wav ]] || fail "uninstall.sh: removed the owner's sounds folder"

# the listener, on a private bus
if command -v dbus-run-session >/dev/null && command -v busctl >/dev/null && command -v jq >/dev/null; then
  run "$root/extras" on sounds >/dev/null 2>&1
  rm -f "$home/played" "$home/dnd"
  cat >"$scratch/inner.sh" <<'INNER'
#!/bin/bash
# $1 = the installed omadows-sounds. Runs on the private bus dbus-run-session made.
notify() { # notify APP REPLACES URGENCY [transient]
  local hints=(urgency y "$3") n=1
  [[ ${4:-} == transient ]] && { hints+=(transient b true); n=2; }
  busctl --user -- call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications Notify \
    susssasa{sv}i "$1" "$2" "" "Head" "Body" 0 "$n" "${hints[@]}" -1 >/dev/null 2>&1
  sleep 1.2
}
"$1" run &
listener=$!
sleep 1
notify app 0 1                  # 1 notification
notify app 0 2                  # 2 critical
notify omarchy-action 0 1       # none: Omarchy's own confirmation
notify app 7 1                  # none: replaces a card
notify app 0 1 transient        # none
echo on >"$HOME/dnd"
notify app 0 1                  # none: Do Not Disturb
echo off >"$HOME/dnd"
mkdir -p "$HOME/.config/omadows/sounds" && echo x >"$HOME/.config/omadows/sounds/notification.wav"
notify app 0 1                  # 3 your own file wins
notify app 0 1; notify app 0 1  # 4, 5 (each a second apart)
kill "$listener" 2>/dev/null
INNER
  chmod +x "$scratch/inner.sh"
  rm -f "$home/.config/omadows/sounds/notification.wav"
  run timeout 60 dbus-run-session -- "$scratch/inner.sh" "$dest/omadows-sounds" >/dev/null 2>&1 || fail "the private bus run failed"
  expected="$dest/notification.ogg
$dest/critical.ogg
$home/.config/omadows/sounds/notification.wav
$home/.config/omadows/sounds/notification.wav
$home/.config/omadows/sounds/notification.wav"
  [[ $(cat "$home/played" 2>/dev/null) == "$expected" ]] || fail "listener played: $(tr '\n' ' ' <"$home/played" 2>/dev/null), expected: $(tr '\n' ' ' <<<"$expected")"
  run "$root/extras" off sounds >/dev/null 2>&1
else
  echo "skip: dbus-run-session, busctl or jq not found, the listener is not tested"
fi

((failed == 0)) && echo "sounds tests: ok"
exit "$failed"
