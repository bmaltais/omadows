# Cursors: how `Omadows-Cursors` was drawn

`Omadows-Cursors` is a cursor theme drawn for omadows, so that `install.sh --appearance` can give a Windows 11 look without
downloading anyone's artwork. It replaces the Fluent cursors (GPL-3.0) that earlier versions fetched (issue #8).

## Provenance

- Every shape is **original vector geometry, drawn by eye** (decided 2026-12-24) from a written description alone: a slim white
  arrow with a near-black outline, a thin I-beam, a white hand with the index finger out, a blue ring spinner, a circle with a
  bar, and so on. The description is the list in the table below.
- **No Microsoft cursor file, no pack derived from one, and no screenshot of a Windows cursor** was used, opened, traced,
  converted or copied. The drawing is not a trace of anything, and the set makes no claim to match the pixels of any other set.
- No other cursor theme was read for its artwork either. The only thing taken from other themes is the list of *names* a
  cursor theme is expected to answer to (the freedesktop / CSS cursor names and the old X11 ones, with the hashed names old
  Qt and Chromium builds ask for): names, not drawings.
- Colours are fixed (white, near-black `#141414`, one blue `#0f6fde`); nothing depends on the desktop theme.
- Licence: **MIT**, the same as the rest of this repo (`LICENSE`). `install.sh --appearance` copies `LICENSE` into the installed
  folder as `COPYING`.

## Files

| Path | What |
| --- | --- |
| `appearance/cursors/src/*.svg` | one source per cursor, a 24-unit `viewBox`; the busy spinners have one element with `id="spin"` |
| `appearance/cursors/cursors.json` | the hotspot of each cursor (in the 24 units), its other names, and for the animated ones the frame count and delay |
| `scripts/build-cursors` | renders the sources at 24, 32, 48, 64 and 96 px (rsvg-convert) and writes the Xcursor files, `index.theme` and the symlinks |
| `appearance/cursors/Omadows-Cursors/` | the built theme, committed (about 3 MB, 0.3 MB compressed) |
| `appearance/cursors/rsvg-convert-version` | the renderer that drew the committed pixels |
| `tests/cursors_test.py` | the theme is complete, well formed (also read back with libXcursor), and rebuilds to the same bytes |

To change a cursor: edit its SVG (or `cursors.json`), run `scripts/build-cursors`, look at the result with
`scripts/build-cursors --sheet cursors.png` (every cursor at 48 px on a dark and a light checker, hotspots marked in pink),
and commit the sources and the rebuilt theme together. `scripts/check` fails when they disagree. If your `rsvg-convert` is a
different version from the one in `rsvg-convert-version`, the test compares the layout (sizes, hotspots, frames) and not the
pixels, because another renderer anti-aliases a little differently.

An animated cursor is the same SVG drawn 12 times with its `id="spin"` element turned a twelfth of a turn more each time,
80 ms a frame.

## Names

Each cursor is a real file; the other names are relative symlinks to it. `n-resize`, `e-resize` and the other edge and corner
names share the double-headed arrows (as Windows does), `dnd-*` names point at the closest cursor.

| Cursor | Looks like | Hotspot (of 24) | Also answers to |
| --- | --- | --- | --- |
| `alias` | the arrow and a curved link arrow | 2, 2 | `dnd-link`, `link`, and 3 hashed names (the old Qt/Chromium X11 names) |
| `all-scroll` | four small arrowheads and a dot | 12, 12 | - |
| `cell` | fat white plus | 12, 12 | `plus` |
| `col-resize` | left-right arrows with a vertical bar | 12, 12 | `split_h` |
| `context-menu` | the arrow and a small menu box | 2, 2 | `dnd-ask` |
| `copy` | the arrow and a small box with a plus | 2, 2 | `dnd-copy`, and 3 hashed names (the old Qt/Chromium X11 names) |
| `crosshair` | thin cross with an open centre | 12, 12 | `color-picker`, `cross`, `cross_reverse`, `diamond_cross`, `draft`, `pencil`, `tcross` |
| `default` | the arrow: slim white pointer, dark outline | 2, 2 | `X_cursor`, `arrow`, `center_ptr`, `dnd-move`, `down-arrow`, `left-arrow`, `left_ptr`, `right-arrow`, `right_ptr`, `top_left_arrow`, `up-arrow`, `wayland-cursor`, `x-cursor` |
| `ew-resize` | double-headed arrow, left-right | 12, 12 | `e-resize`, `h_double_arrow`, `left_side`, `right_side`, `sb_h_double_arrow`, `size_hor`, `w-resize`, and 2 hashed names (the old Qt/Chromium X11 names) |
| `grab` | open hand | 12, 12 | `hand1`, `openhand` |
| `grabbing` | closed hand | 12, 12 | `closedhand`, and 1 hashed names (the old Qt/Chromium X11 names) |
| `help` | the arrow and a question mark | 2, 2 | `left_ptr_help`, `question_arrow`, `whats_this`, and 2 hashed names (the old Qt/Chromium X11 names) |
| `move` | four-way arrows | 12, 12 | `all-resize`, `fleur`, `size_all`, and 3 hashed names (the old Qt/Chromium X11 names) |
| `nesw-resize` | double-headed arrow, lower-left to upper-right | 12, 12 | `bottom_left_corner`, `fd_double_arrow`, `ll_angle`, `ne-resize`, `size_bdiag`, `sw-resize`, `top_right_corner`, `ur_angle`, and 1 hashed names (the old Qt/Chromium X11 names) |
| `no-drop` | the arrow and a small circle with a bar | 2, 2 | `dnd-no-drop`, `dnd-none` |
| `not-allowed` | circle with a bar | 12, 12 | `circle`, `crossed_circle`, `forbidden`, `pirate`, and 1 hashed names (the old Qt/Chromium X11 names) |
| `ns-resize` | double-headed arrow, up-down | 12, 12 | `bottom_side`, `n-resize`, `s-resize`, `sb_v_double_arrow`, `size_ver`, `top_side`, `v_double_arrow`, and 2 hashed names (the old Qt/Chromium X11 names) |
| `nwse-resize` | double-headed arrow, upper-left to lower-right | 12, 12 | `bd_double_arrow`, `bottom_right_corner`, `lr_angle`, `nw-resize`, `se-resize`, `size_fdiag`, `top_left_corner`, `ul_angle`, and 1 hashed names (the old Qt/Chromium X11 names) |
| `pointer` | white hand, index finger out | 9.3, 2.4 | `hand2`, `pointing_hand`, and 2 hashed names (the old Qt/Chromium X11 names) |
| `progress` (animated) | the arrow with a small spinner ring at its lower right (12 frames) | 2, 2 | `half-busy`, `left_ptr_watch`, and 3 hashed names (the old Qt/Chromium X11 names) |
| `row-resize` | up-down arrows with a horizontal bar | 12, 12 | `split_v` |
| `text` | thin I-beam with small serifs | 12, 12 | `ibeam`, `xterm` |
| `vertical-text` | the I-beam lying down | 12, 12 | - |
| `wait` (animated) | blue ring spinner (12 frames) | 12, 12 | `watch` |
| `zoom-in` | magnifier with a plus | 9.8, 9.8 | - |
| `zoom-out` | magnifier with a minus | 9.8, 9.8 | - |
