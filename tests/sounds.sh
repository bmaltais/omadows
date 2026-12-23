#!/bin/bash
# The sounds extra in scratch homes: ./extras on|off|status sounds with a stub systemctl (and the unit it writes, checked with
# `systemd-analyze --user verify`), then omadows-sounds itself: fed lines by a stub busctl (every rule, the malformed payloads, no
# waiting on a clock: the debounce window and the like are set by environment variables), and once on a PRIVATE session bus
# (dbus-run-session). Stub players and a stub omarchy-shell. Nothing outside a temporary folder is touched, no real bus is
# joined, no sound is played, no notification is shown. Prints a FAIL line per problem; exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

mkdir -p "$scratch/bin" "$scratch/sb" "$scratch/failbin"
cat >"$scratch/bin/systemctl" <<'STUB'
#!/bin/bash
echo "systemctl $*" >>"$HOME/calls"
STUB
# The shell: logs each Do Not Disturb question. With $HOME/sentinel (a number N), the Nth question is answered "on" and opens the gate
# of the players (a deterministic end for a run that must keep players busy while the lines are read).
cat >"$scratch/bin/omarchy-shell" <<'STUB'
#!/bin/bash
[[ $* == "notifications isDnd" ]] || exit 0
echo x >>"$HOME/shell-calls"
n=$(wc -l <"$HOME/shell-calls")
if [[ -f $HOME/sentinel ]] && ((n >= $(cat "$HOME/sentinel"))); then touch "$HOME/release"; echo on; exit 0; fi
cat "$HOME/dnd" 2>/dev/null || echo off
STUB
# The player: logs the file it was given. $HOME/hang: it never ends by itself (and records its pid). $HOME/gate: it ends when
# $HOME/release exists.
cat >"$scratch/bin/pw-play" <<'STUB'
#!/bin/bash
echo "$1" >>"$HOME/played"
if [[ -f $HOME/hang ]]; then echo $$ >>"$HOME/pids"; exec sleep 30; fi
if [[ -f $HOME/gate ]]; then while [[ ! -e $HOME/release ]]; do sleep 0.05; done; fi
STUB
# busctl for the listener tests: prints the lines of $HOME/lines, then ends (the bus "went away")
cat >"$scratch/sb/busctl" <<'STUB'
#!/bin/bash
cat "$HOME/lines"
STUB
# cp that fails, for the staging folder test
cat >"$scratch/failbin/cp" <<'STUB'
#!/bin/bash
exit 1
STUB
chmod +x "$scratch"/bin/* "$scratch"/sb/* "$scratch"/failbin/*

home=$scratch/h
mkdir -p "$home" && mkdir -m 700 "$scratch/run"
run() { env -i PATH="$scratch/bin:/usr/bin:/usr/sbin" HOME="$home" LANG=C.UTF-8 "$@"; }
status() { run "$root/extras" status sounds; }
dest=$home/.local/share/omadows/sounds
unit=$home/.config/systemd/user/omadows-sounds.service

[[ $(status) == "sounds off" ]] || fail "status: not off in a fresh home: $(status)"
run "$root/extras" on sounds >/dev/null 2>&1 || fail "extras on sounds failed"
[[ -x $dest/omadows-sounds && -f $dest/notification.ogg && -f $dest/critical.ogg && -f $dest/.omadows ]] || fail "on: files missing in $dest"
grep -qx '# omadows-sounds' "$unit" || fail "on: unit has no marker"
grep -qx "ExecStart=\"$dest/omadows-sounds\" run" "$unit" || fail "on: unit does not run the installed copy, quoted"
for setting in NoNewPrivileges=yes ProtectSystem=strict ProtectHome=read-only ReadWritePaths=%t PrivateTmp=yes RestrictAddressFamilies=AF_UNIX \
  LockPersonality=yes RestrictNamespaces=yes ProtectKernelTunables=yes ProtectKernelModules=yes ProtectControlGroups=yes; do
  grep -qx "$setting" "$unit" || fail "on: unit lacks $setting"
done
grep -qx 'systemctl --user enable --now omadows-sounds.service' "$home/calls" || fail "on: service not enabled and started"
[[ $(status) == "sounds on ours" ]] || fail "status after on: $(status)"
run "$root/extras" on sounds >/dev/null 2>&1 || fail "extras on sounds twice failed"
verify() { # verify UNITFILE: systemd's own parser (nothing is started and the real manager is not asked)
  local out
  out=$(run env XDG_RUNTIME_DIR="$scratch/run" systemd-analyze --user verify "$1" 2>&1) || { echo "$out"; return 1; }
  [[ $out != *Unknown* && $out != *specifier* ]] || { echo "$out"; return 1; }
}
if command -v systemd-analyze >/dev/null; then
  out=$(verify "$unit") || fail "systemd-analyze verify: $out"
  # a path with a space, a % and a $: quoted and escaped, and still one program; with a quote or a backslash (which systemd cannot run): refused
  weird="$scratch/d w%x \$y"
  run env XDG_DATA_HOME="$weird" "$root/extras" on sounds >/dev/null 2>&1 || fail "extras on sounds with an odd path failed"
  grep -qxF "ExecStart=\"$scratch/d w%%x \$y/omadows/sounds/omadows-sounds\" run" "$unit" || fail "odd path: ExecStart is not quoted and escaped: $(grep ExecStart "$unit")"
  out=$(verify "$unit") || fail "odd path: systemd-analyze verify: $out"
  run env XDG_DATA_HOME="$weird" "$root/extras" off sounds >/dev/null 2>&1
  [[ ! -e $unit ]] || fail "odd path: off left the unit"
  rm -rf "$weird"
  run env XDG_DATA_HOME="$scratch/q\"x" "$root/extras" on sounds >/dev/null 2>&1 && fail "a quote in the path was accepted"
  run "$root/extras" on sounds >/dev/null 2>&1
else
  echo "skip: systemd-analyze not found, the unit is not verified"
fi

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


# a failed copy leaves no staging folder (and no half installed folder or unit)
rm -rf "$home/.local" "$home/.config/systemd"
run env PATH="$scratch/failbin:$scratch/bin:/usr/bin:/usr/sbin" "$root/extras" on sounds >/dev/null 2>&1 && fail "on: a failed copy was not reported"
[[ -z $(find "$home/.local" "$home/.config/systemd" -type f 2>/dev/null | head -3) && ! -d $home/.local/share/omadows/sounds ]] ||
  fail "on: a failed copy left files: $(find "$home/.local" "$home/.config/systemd" 2>/dev/null | tr '\n' ' ')"
[[ -z $(find "$home/.local/share/omadows" -maxdepth 1 -name '.sounds.*' 2>/dev/null) ]] || fail "on: a failed copy left its staging folder"
[[ $(status) == "sounds off" ]] || fail "status after a failed copy: $(status)"

# the listener, fed lines by a stub busctl: no bus, no clock. The debounce window, the Do Not Disturb memory and the player limits are
# set by environment variables (the defaults are 1000 ms, 3000 ms, 5 s, 4 players).
if command -v jq >/dev/null; then
  run "$root/extras" on sounds >/dev/null 2>&1
  player=$dest/omadows-sounds
  note=$dest/notification.ogg crit=$dest/critical.ogg mine=$home/.config/omadows/sounds
  transient_hint=',"transient":{"type":"b","data":true}'
  jline() { # jline APP REPLACES URGENCY [transient]: a Notify call as busctl monitor --json=short prints it
    printf '{"type":"method_call","payload":{"type":"susssasa{sv}i","data":["%s",%s,"","Head","Body",[],{"urgency":{"type":"y","data":%s}%s},-1]}}\n' \
      "$1" "$2" "$3" "${4:+$transient_hint}"
  }
  listen() { # listen VAR=VALUE...: the listener on $home/lines; sets rc (1 is right: busctl ended)
    rm -f "$home/played" "$home/shell-calls" "$home/release" "$home/pids"
    run env PATH="$scratch/sb:$scratch/bin:/usr/bin:/usr/sbin" "$@" timeout 30 "$player" run >/dev/null 2>&1
    rc=$?
  }
  played() { sort "$home/played" 2>/dev/null | tr '\n' ' '; }
  expect() { # expect WHAT FILE...: what was played, in any order
    local what=$1 want
    shift
    want=
    (($#)) && want=$(printf '%s\n' "$@" | sort | tr '\n' ' ')
    [[ $(played) == "$want" ]] || fail "listener, $what: played [$(played)], expected [$want]"
  }
  rm -rf "$home/dnd" "$home/sentinel" "$home/hang" "$home/gate" "$home/.config/omadows"

  # the window is per class: a critical one always plays, a normal one only against normal ones
  { jline app 0 1; jline app 0 1; jline app 0 2; jline app 0 1; jline app 0 2; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=600000
  [[ $rc == 1 ]] || fail "listener: ended with $rc, expected 1 (the service starts it again)"
  expect "a critical within the window of a normal one" "$note" "$crit" "$crit"
  { jline app 0 1; jline app 0 1; jline app 0 1; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  expect "a window of 0" "$note" "$note" "$note"
  listen OMADOWS_SOUNDS_WINDOW_MS=junk OMADOWS_SOUNDS_MAX_PLAYERS=
  expect "a window that is not a number: the default (1000 ms), three cards at once" "$note"

  # what is never played
  { jline omarchy-action 0 1; jline app 7 1; jline app 0 1 transient; jline app 7 2; jline omarchy-action 0 2; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  expect "Omarchy's own, replacing and transient cards"
  [[ ! -e $home/shell-calls ]] || fail "listener: the shell was asked about a card that is silent anyway"

  # your own file wins, and an event without one falls back
  mkdir -p "$mine" && echo x >"$mine/notification.wav"
  { jline app 0 1; jline app 0 2; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  expect "your own file, and the shipped critical one" "$mine/notification.wav" "$crit"
  echo x >"$mine/critical.flac"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  expect "your own files" "$mine/notification.wav" "$mine/critical.flac"
  rm -rf "$mine"

  # Do Not Disturb: nothing plays, and the shell is asked once per memory, not once per notification
  echo on >"$home/dnd"
  { for _ in 1 2 3 4 5; do jline app 0 1; jline app 0 2; done; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0 OMADOWS_SOUNDS_DND_TTL_MS=600000
  expect "Do Not Disturb"
  [[ $(wc -l <"$home/shell-calls") == 1 ]] || fail "Do Not Disturb: the shell was asked $(wc -l <"$home/shell-calls") times for 10 notifications, expected 1"
  listen OMADOWS_SOUNDS_WINDOW_MS=0 OMADOWS_SOUNDS_DND_TTL_MS=0
  [[ $(wc -l <"$home/shell-calls") == 10 && -z $(played) ]] || fail "Do Not Disturb with no memory: asked $(wc -l <"$home/shell-calls") times, expected 10"
  echo off >"$home/dnd"
  { jline app 0 1; jline app 0 2; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  expect "Do Not Disturb off" "$note" "$crit"

  # malformed lines are skipped, and the listener goes on with the next good one
  {
    echo 'not json'; echo ''; echo '{}'; echo '{"payload":{"data":[]}}'; echo '{"payload":{"data":["x"]}}'
    echo '{"payload":{"data":"text"}}'; echo '[1,2]'; echo 'null'; echo '{"payload":{"data":["a",0,"","H","B",[],"hints",-1]}}'
    echo '{"payload":{"data":["a","x","","H","B",[],{},-1]}}'
    echo '{"payload":{"data":["app",0,"","H","B",[],{'; printf '\000\377\376\n'
    jline app 0 1
  } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0
  [[ $rc == 1 ]] || fail "malformed lines: the listener ended with $rc, expected 1"
  expect "malformed lines, then a good one" "$note"

  # a player that hangs is killed, and the players running at once are capped
  touch "$home/hang"
  { jline app 0 1; jline app 0 2; jline app 0 1; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0 OMADOWS_SOUNDS_PLAYER_TIMEOUT=0.2
  [[ $rc == 1 ]] || fail "hung players: the listener ended with $rc (124 is the test's own limit)"
  alive=0
  while read -r pid; do kill -0 "$pid" 2>/dev/null && alive=$((alive + 1)); done <"$home/pids"
  [[ $(wc -l <"$home/pids") == 3 && $alive == 0 ]] || fail "hung players: $(wc -l <"$home/pids") started, $alive still alive"
  rm -f "$home/hang"
  touch "$home/gate"
  echo 5 >"$home/sentinel" # the fifth question is answered "on" and opens the gate of the players: four cards, a cap of 2
  { for _ in 1 2 3 4 5; do jline app 0 1; done; } >"$home/lines"
  listen OMADOWS_SOUNDS_WINDOW_MS=0 OMADOWS_SOUNDS_MAX_PLAYERS=2
  [[ $(wc -l <"$home/played") == 2 ]] || fail "player cap: $(wc -l <"$home/played") players started with a cap of 2: [$(played)]"
  rm -f "$home/gate" "$home/sentinel"

  # the play command
  rm -f "$home/played"
  run "$player" play critical >/dev/null 2>&1 && expect "play critical" "$crit"
  run "$player" play bogus >/dev/null 2>&1 && fail "play bogus: accepted"
  run "$player" >/dev/null 2>&1 && fail "no argument: accepted"
  run "$root/extras" off sounds >/dev/null 2>&1
else
  echo "skip: jq not found, the listener is not tested"
fi

# the listener on a private bus: the match rule and the JSON are the real ones
if command -v dbus-run-session >/dev/null && command -v busctl >/dev/null && command -v jq >/dev/null; then
  run "$root/extras" on sounds >/dev/null 2>&1
  rm -f "$home/played" "$home/dnd" "$home/sentinel" "$home/gate" "$home/hang"
  cat >"$scratch/inner.sh" <<'INNER'
#!/bin/bash
# $1 = the installed omadows-sounds. Runs on the private bus dbus-run-session made.
notify() { # notify URGENCY
  busctl --user -- call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications Notify \
    susssasa{sv}i app 0 "" "Head" "Body" 0 1 urgency y "$1" -1 >/dev/null 2>&1
}
count() { wc -l <"$HOME/played" 2>/dev/null || echo 0; }
waitfor() { local i; for i in $(seq 100); do (($(count) >= $1)) && return 0; sleep 0.05; done; return 1; }
export OMADOWS_SOUNDS_WINDOW_MS=600000
"$1" run &
listener=$!
# the monitor attaches a moment after the start: a normal card is sent until the first sound plays (the rest are in the window)
for _ in $(seq 100); do notify 1; (($(count) >= 1)) && break; sleep 0.05; done
notify 2; waitfor 2 || echo "no critical sound" >"$HOME/inner-failed"
notify 1; notify 2; waitfor 3 || echo "no second critical sound" >"$HOME/inner-failed"
kill "$listener" 2>/dev/null
INNER
  chmod +x "$scratch/inner.sh"
  run timeout 60 dbus-run-session -- "$scratch/inner.sh" "$dest/omadows-sounds" >/dev/null 2>&1 || fail "the private bus run failed"
  [[ ! -e $home/inner-failed ]] || fail "the private bus run: $(cat "$home/inner-failed")"
  [[ $(tr '\n' ' ' <"$home/played" 2>/dev/null) == "$dest/notification.ogg $dest/critical.ogg $dest/critical.ogg " ]] ||
    fail "private bus: played: $(tr '\n' ' ' <"$home/played" 2>/dev/null)"
  run "$root/extras" off sounds >/dev/null 2>&1
else
  echo "skip: dbus-run-session, busctl or jq not found, the private bus is not tested"
fi

((failed == 0)) && echo "sounds tests: ok"
exit "$failed"
