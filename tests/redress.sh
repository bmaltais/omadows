#!/bin/bash
# The opt-in extra "redress" (extras on redress, redress/omadows-redress) in scratch homes: the hook as Omarchy runs it
# (`bash HOOK THEME`), with stub `omarchy-theme-set` and `omarchy` that only log, and ./dress run for real on fixture themes.
# Nothing outside a temporary folder is read or written; Omarchy itself is never run. Prints a FAIL line per problem;
# exits 1 on any. scripts/check runs it.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

mkdir -p "$scratch/bin"
# The stubs log the call and, like Omarchy, record the theme and run the theme-set hooks (that is how a loop would show).
cat >"$scratch/bin/omarchy-theme-set" <<'STUB'
#!/bin/bash
echo "set $1 (OMADOWS_REDRESS=${OMADOWS_REDRESS:-})" >>"$HOME/calls"
echo "$1" >"$HOME/.local/state/omarchy/current/theme.name"
[[ -z ${NO_HOOK:-} ]] && bash "$HOME/.config/omarchy/hooks/theme-set.d/omadows-redress" "$1"
exit 0
STUB
cp "$scratch/bin/omarchy-theme-set" "$scratch/bin/omarchy"
# omarchy-notification-send: records one line per argument (argv, so no shell can have been involved), and fails when asked to
cat >"$scratch/bin/omarchy-notification-send" <<'STUB'
#!/bin/bash
printf '%s\n' "$@" >>"$HOME/notified"
[[ ! -e $HOME/notify-fail ]]
STUB
chmod +x "$scratch/bin"/*

new_home() {
  home=$scratch/$1
  themes=$home/.config/omarchy/themes
  hook=$home/.config/omarchy/hooks/theme-set.d/omadows-redress
  previous=$home/.local/state/omadows/redress-previous
  mkdir -p "$themes" "$home/.local/state/omarchy/current"
}
run() { env -i PATH="$scratch/bin:/usr/bin" HOME="$home" OMARCHY_PATH="$scratch/none" OMARCHY_PACKAGED_THEMES_PATH="$scratch/none" LANG=C.UTF-8 "$@"; }
# switch THEME: what omarchy-theme-set does at the end: record it, run the hooks (the stub does both)
switch() { run "$scratch/bin/omarchy-theme-set" "$1" >>"$scratch/out" 2>&1; }
calls() { cat "$home/calls" 2>/dev/null; }
mk() { # mk NAME: a plain theme
  mkdir -p "$themes/$1"
  printf 'background = "#1e222a"\nforeground = "#abb2bf"\naccent = "#61afef"\nred = "#e06c75"\nyellow = "#e5c07b"\ngreen = "#98c379"\ncyan = "#56b6c2"\nblue = "#61afef"\nmagenta = "#c678dd"\n' >"$themes/$1/colors.toml"
}

new_home a
: >"$scratch/out"
run "$root/install.sh" --files-only >/dev/null 2>&1 || fail "install --files-only failed"
mk dusk
mk nord
mk other
mkdir -p "$themes/glassy" && touch "$themes/glassy/.omatosh"

# off by default: install.sh and extras on all-but-redress do not install it; status says off
[[ ! -e $hook ]] || fail "the hook exists before the extra is on"
[[ $(run "$root/extras" status redress) == "redress off" ]] || fail "status: not off at first"
grep -q '"name": "redress"' "$root/omalook.json" && [[ $(jq -r '.extras.available[] | select(.name == "redress") | .default' "$root/omalook.json") == false ]] || fail "omalook.json: redress is not listed with default false"

# a hook that is not ours: refused, left alone
mkdir -p "$(dirname "$hook")" && echo "# somebody else's hook" >"$hook"
run "$root/extras" check redress >/dev/null 2>&1 && fail "check: accepted a foreign hook"
run "$root/extras" on redress >/dev/null 2>&1 && fail "on: overwrote a foreign hook"
[[ $(cat "$hook") == "# somebody else's hook" && $(run "$root/extras" status redress) == "redress off" ]] || fail "a foreign hook was touched or counted as ours"
run "$root/extras" off redress >/dev/null 2>&1
[[ $(cat "$hook") == "# somebody else's hook" ]] || fail "off removed a foreign hook"
rm "$hook"

# on: the hook is there, records the active theme, status says ours
echo omadows >"$home/.local/state/omarchy/current/theme.name"
run "$root/extras" on redress >"$scratch/out" 2>&1 || fail "extras on redress failed: $(cat "$scratch/out")"
{ [[ -x $hook || -f $hook ]] && [[ $(run "$root/extras" status redress) == "redress on ours" ]]; } || fail "on: no hook or not ours"
[[ $(cat "$previous") == omadows ]] || fail "on: the active theme was not recorded"
bash -n "$hook" || fail "the hook is not valid bash"

# 1. a plain theme picked while the look is on: dressed, windows-THEME set, and the switch back into the hook does nothing more
: >"$home/calls"
switch dusk
[[ -f $themes/windows-dusk/.dressed && -f $themes/windows-dusk/.omadows ]] || fail "dusk was not dressed: $(cat "$scratch/out")"
cmp -s "$root/themes/omadows/shell.notifications.toml" "$themes/windows-dusk/shell.notifications.toml" || fail "dusk: the dressed theme has no Windows toast card"
[[ $(calls) == $'set dusk (OMADOWS_REDRESS=)\nset windows-dusk (OMADOWS_REDRESS=1)' ]] || fail "dusk: unexpected switches: $(calls)"
[[ $(cat "$home/.local/state/omarchy/current/theme.name") == windows-dusk && $(cat "$previous") == windows-dusk ]] || fail "dusk: the end state is not windows-dusk"

# 2. picking a dressed theme or one of the look's own: nothing is dressed, nothing is switched
: >"$home/calls"
switch omadows-light
switch windows-dusk
[[ $(calls) == $'set omadows-light (OMADOWS_REDRESS=)\nset windows-dusk (OMADOWS_REDRESS=)' ]] || fail "ours: unexpected switches: $(calls)"
[[ ! -e $themes/windows-omadows-light && ! -e $themes/windows-windows-dusk ]] || fail "ours: something was dressed"

# 3. the loop guard also holds when the marker cannot save it: a nested run does nothing
: >"$home/calls"
echo windows-dusk >"$previous"
run env OMADOWS_REDRESS=1 bash "$hook" nord
[[ -z $(calls) && ! -e $themes/windows-nord ]] || fail "a nested run dressed something"

# 4. another look in between ends it: glassy has the other marker, so a plain theme after it is left alone
: >"$home/calls"
switch glassy
switch nord
[[ $(calls) == $'set glassy (OMADOWS_REDRESS=)\nset nord (OMADOWS_REDRESS=)' && ! -e $themes/windows-nord ]] || fail "after another look a plain theme was dressed: $(calls)"
[[ $(cat "$previous") == nord ]] || fail "the plain theme was not remembered"

# 5. the look was off (the last theme was plain): a plain theme is not dressed
: >"$home/calls"
switch other
[[ $(calls) == "set other (OMADOWS_REDRESS=)" && ! -e $themes/windows-other ]] || fail "the look was off but a theme was dressed: $(calls)"

# 6. a theme that cannot be dressed stays as it is; the look still counts as on, so the next one is dressed
echo windows-dusk >"$previous"
mkdir -p "$themes/broken" && echo 'accent = "#zzzzzz"' >"$themes/broken/colors.toml"
: >"$home/calls"
switch broken
[[ $(calls) == "set broken (OMADOWS_REDRESS=)" && ! -e $themes/windows-broken ]] || fail "a broken theme: unexpected switches: $(calls)"
grep -q 'could not dress broken' "$scratch/out" || fail "a broken theme: not said"
{ grep -q '^Could not dress broken$' "$home/notified" && grep -q '^dress: broken: .*accent' "$home/notified"; } || fail "a broken theme: no notification with dress's first error line: $(cat "$home/notified" 2>/dev/null)"
[[ $(grep -c '^dress: ' "$home/notified") == 1 ]] || fail "a broken theme: the notification holds more than the first line of the error"
[[ $(cat "$previous") == windows-dusk ]] || fail "a broken theme changed the remembered look"
: >"$home/calls"
switch nord
[[ -f $themes/windows-nord/.dressed ]] && [[ $(cat "$home/.local/state/omarchy/current/theme.name") == windows-nord ]] || fail "after a failure the next theme was not dressed"

# 6b. a failing notifier changes nothing: the hook still ends well and the next theme is dressed as before
touch "$home/notify-fail"
mkdir -p "$themes/broken2" && echo 'accent = "#zzzzzz"' >"$themes/broken2/colors.toml"
switch broken2; rc=$?
{ [[ $rc == 0 && ! -e $themes/windows-broken2 ]] && grep -q '^Could not dress broken2$' "$home/notified"; } || fail "a failing notifier broke the hook ($rc)"
rm "$home/notify-fail"

# 7. a windows-X of somebody else's blocks the dressing and is left alone
echo windows-nord >"$previous"
mkdir -p "$themes/windows-mine" && echo mine >"$themes/windows-mine/colors.toml"
mk mine
switch mine
[[ $(cat "$themes/windows-mine/colors.toml") == mine && ! -e $themes/windows-mine/.dressed ]] || fail "a foreign windows-mine was overwritten"
[[ $(cat "$home/.local/state/omarchy/current/theme.name") == mine ]] || fail "a refused dressing still switched"

# 8. the checkout is gone: the hook does nothing and does not fail
sed "s|^script=.*|script=$scratch/gone/omadows-redress|" "$hook" >"$scratch/hook-gone"
run bash "$scratch/hook-gone" dusk >/dev/null 2>&1; rc=$?
[[ $rc == 0 ]] || fail "a missing script made the hook fail ($rc)"

# off: the hook and the memory go, and the look's themes stay
run "$root/extras" off redress >/dev/null 2>&1 || fail "extras off redress failed"
{ [[ ! -e $hook && ! -e $previous && -d $themes/windows-dusk ]] && [[ $(run "$root/extras" status redress) == "redress off" ]]; } || fail "off: hook or memory left, or a theme removed"
run "$root/extras" off redress >/dev/null 2>&1 || fail "off twice failed"

((failed == 0)) && echo "redress: ok"
exit "$failed"
