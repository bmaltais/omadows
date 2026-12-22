#!/bin/bash
# ./accent in scratch homes, with a stub `omarchy-theme-refresh`: nothing outside a temporary folder is read or written, and
# Omarchy itself is never called. Prints a FAIL line per problem; exits 1 on any. scripts/check runs it.
# The colour logic itself is tested by tests/accent_test.py.
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "FAIL: $*"; failed=1; }

mkdir -p "$scratch/bin"
cat >"$scratch/bin/omarchy-theme-refresh" <<'STUB'
#!/bin/bash
echo "refresh" >>"$HOME/calls"
STUB
chmod +x "$scratch/bin/omarchy-theme-refresh"

new_home() {
  home=$scratch/$1
  themes=$home/.config/omarchy/themes
  state=$home/.local/state/omadows
  cur=$home/.local/state/omarchy/current
  mkdir -p "$cur"
  env -i PATH="/usr/bin" HOME="$home" LANG=C.UTF-8 "$root/install.sh" --files-only >/dev/null 2>&1 || fail "install --files-only failed in $1"
}
run() { env -i PATH="$scratch/bin:/usr/bin:/usr/sbin" HOME="$home" LANG=C.UTF-8 "$root/accent" "$@"; }
sums() { (cd "$themes" && find . -type f -print0 | sort -z | xargs -0 sha256sum); }
accent_of() { grep -oE '^accent = "#[0-9a-f]{6}"' "$themes/$1/colors.toml" | grep -oE '#[0-9a-f]{6}'; }
wallpaper() { # wallpaper NAME MAGICK-ARGS... : an image the current background link points to
  local name=$1
  shift
  magick "$@" "$home/$name" && ln -nsf "$home/$name" "$cur/background"
}

# ---- fresh install: nothing is overridden, and --status says so
new_home a
pristine=$(sums)
run --status | grep -q 'shipped blue' || fail "status: not the shipped blue in a fresh home"

# ---- a colour: both themes, all five places, nothing else, state recorded once
echo omadows >"$cur/theme.name"
run '#cc3311' >"$scratch/out" 2>&1 || fail "accent COLOR failed: $(cat "$scratch/out")"
grep -qx refresh "$home/calls" || fail "COLOR: Omarchy was not refreshed with an Omadows theme active"
for t in omadows omadows-light; do
  a=$(accent_of "$t")
  [[ $a != "#2b88d8" && $a != "#0067c0" ]] || fail "$t: accent not changed"
  grep -q "focus = \"rgba(${a#\#}ff)\"" "$themes/$t/hyprland.lua" || fail "$t: focus border is not the accent $a"
  s=$(grep -oE '^selection = "#[0-9a-f]{6}"' "$themes/$t/colors.toml" | grep -oE '#[0-9a-f]{6}')
  grep -qx "selection-background=${s#\#}" "$themes/$t/foot.ini" || fail "$t: foot.ini selection is not $s"
  grep -qx "selection-background = $s" "$themes/$t/ghostty.conf" || fail "$t: ghostty.conf selection is not $s"
  # only those lines differ from the shipped theme
  changed=$(diff -r "$root/themes/$t" "$themes/$t" | grep -c '^>' || true)
  [[ $changed == 5 ]] || fail "$t: $changed lines changed, expected 5 (accent and selection in colors.toml, the focus border, foot, ghostty)"
done
[[ -f $state/accent.json ]] || fail "COLOR: no accent.json"
first=$(sha256sum "$state/accent.json")
after=$(sums)
run '#cc3311' >/dev/null 2>&1
[[ $(sums) == "$after" ]] || fail "COLOR twice: files differ (not idempotent)"
[[ $(sha256sum "$state/accent.json") == "$first" ]] || fail "COLOR twice: the recorded originals changed"
run '#CC3311' >/dev/null 2>&1 && [[ $(sums) == "$after" ]] || fail "uppercase colour: different result"
run --status | grep -q 'following #cc3311' || fail "status: not following #cc3311"

# ---- reinstall keeps the accent; a fresh install with the old record still resets to the shipped files exactly
env -i PATH="/usr/bin" HOME="$home" LANG=C.UTF-8 "$root/install.sh" --files-only >/dev/null 2>&1
[[ $(sums) == "$after" ]] || fail "reinstall: the accent was lost"
run --reset --no-refresh >/dev/null 2>&1 || fail "reset failed"
[[ $(sums) == "$pristine" ]] || fail "reset: the themes are not byte-for-byte the shipped ones"
[[ ! -e $state/accent.json ]] || fail "reset: accent.json left"
run --reset 2>&1 | grep -q 'Nothing to reset' || fail "reset twice: no message"

# ---- refresh only when an Omadows theme is active; --no-refresh never
: >"$home/calls"
echo tokyo-night >"$cur/theme.name"
run '#3366cc' >"$scratch/out" 2>&1
[[ ! -s $home/calls ]] || fail "refreshed with another theme active"
grep -q 'omarchy theme set' "$scratch/out" || fail "no hint when the active theme is another"
echo omadows >"$cur/theme.name"
run '#3366cc' --no-refresh >/dev/null 2>&1
[[ ! -s $home/calls ]] || fail "--no-refresh refreshed"
run --reset >/dev/null 2>&1
[[ $(wc -l <"$home/calls") == 1 ]] || fail "reset did not refresh once"
[[ $(sums) == "$pristine" ]] || fail "reset 2: not the shipped themes"

# ---- from the wallpaper; the wallpaper link is not changed by the (stub) refresh
wallpaper red.png -size 300x200 xc:#d01a1a
link_before=$(readlink "$cur/background")
run --from-wallpaper >"$scratch/out" 2>&1 || fail "--from-wallpaper failed: $(cat "$scratch/out")"
[[ $(readlink "$cur/background") == "$link_before" ]] || fail "wallpaper link changed"
a=$(accent_of omadows)
(( 16#${a:1:2} > 16#${a:3:2} + 60 && 16#${a:1:2} > 16#${a:5:2} + 60 )) || fail "wallpaper red: accent is not red ($a)"
grep -q 'dominant colour' "$scratch/out" || fail "no dominant colour line"
# an explicit file wins over the link
wallpaper grey.png -size 300x200 xc:#808080
run --from-wallpaper "$home/red.png" --no-refresh >/dev/null 2>&1 || fail "--from-wallpaper FILE failed"
[[ $(accent_of omadows) == "$a" ]] || fail "--from-wallpaper FILE: not the same result as the link to the same picture"
# a grey wallpaper falls back to the shipped accent and says so
run --from-wallpaper >"$scratch/out" 2>&1 || fail "grey wallpaper: failed"
grep -q 'no vibrant colour' "$scratch/out" || fail "grey wallpaper: no message"
[[ $(sums) == "$pristine" ]] || fail "grey wallpaper: not back to the shipped accent"

# ---- a video, a missing file, an unreadable file: said, and nothing changed
run '#cc3311' --no-refresh >/dev/null 2>&1
changed=$(sums)
touch "$home/clip.mp4" && ln -nsf "$home/clip.mp4" "$cur/background"
run --from-wallpaper >"$scratch/out" 2>&1 && fail "video: exit 0"
grep -q 'video' "$scratch/out" || fail "video: not said"
echo junk >"$home/junk.png"
run --from-wallpaper "$home/junk.png" >"$scratch/out" 2>&1 && fail "unreadable: exit 0"
run --from-wallpaper "$home/none.png" >"$scratch/out" 2>&1 && fail "missing: exit 0"
run notacolour >/dev/null 2>&1 && fail "bad colour accepted"
[[ $(sums) == "$changed" ]] || fail "a refused request changed files"
run --reset --no-refresh >/dev/null 2>&1

# ---- a folder without the marker is never touched; the other theme still is
rm "$themes/omadows-light/.omadows"
before_light=$(cd "$themes/omadows-light" && find . -type f -print0 | sort -z | xargs -0 sha256sum)
run '#cc3311' --no-refresh >/dev/null 2>&1
[[ $(cd "$themes/omadows-light" && find . -type f -print0 | sort -z | xargs -0 sha256sum) == "$before_light" ]] || fail "touched a theme without the marker"
[[ $(accent_of omadows) != "#2b88d8" ]] || fail "marked theme not changed"
run --reset --no-refresh >/dev/null 2>&1

# ---- a theme file that was edited after we wrote it is left alone by reset, and the edit becomes the new original on apply
new_home b
run '#cc3311' --no-refresh >/dev/null 2>&1
sed -i 's/^muted = .*/muted = "#999999"/' "$themes/omadows/colors.toml"   # an edit elsewhere in the file: not ours, kept
run --reset --no-refresh >/dev/null 2>&1
grep -q '^muted = "#999999"' "$themes/omadows/colors.toml" || fail "reset lost an edit of another line"
[[ $(accent_of omadows) == "#2b88d8" ]] || fail "reset: accent not back with another line edited"

# ---- a theme with an unexpected file layout is refused whole, nothing written
new_home c
sed -i 's/^selection-background=.*//' "$themes/omadows/foot.ini"
before=$(sums)
run '#cc3311' --no-refresh >"$scratch/out" 2>&1 && fail "layout change: exit 0"
[[ $(sums) == "$before" ]] || fail "layout change: files written"
grep -q 'not touching' "$scratch/out" || fail "layout change: no message"

# ---- uninstall forgets the record
new_home d
run '#cc3311' --no-refresh >/dev/null 2>&1
env -i PATH="$scratch/bin:/usr/bin" HOME="$home" LANG=C.UTF-8 "$root/uninstall.sh" >/dev/null 2>&1
[[ ! -e $state/accent.json ]] || fail "uninstall: accent.json left"

((failed == 0)) || echo "accent.sh: FAILED"
exit "$failed"
