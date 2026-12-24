#!/usr/bin/env python3
"""The Omadows-Cursors theme (appearance/cursors/Omadows-Cursors), built by scripts/build-cursors from appearance/cursors/src.
Checks the committed theme (complete, well-formed Xcursor files, hotspots inside the image, animations) and that rebuilding the
sources gives the same bytes. Nothing outside a temporary folder is written."""
import ctypes
import ctypes.util
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CURSORS = ROOT / "appearance" / "cursors"
THEME = CURSORS / "Omadows-Cursors"
BUILD = ROOT / "scripts" / "build-cursors"

# The names a cursor theme is asked for: the CSS / freedesktop cursor names, the drag-and-drop ones of Qt and GTK, and the
# X11 core names that older toolkits still use.
REQUIRED = """default context-menu help pointer progress wait cell crosshair text vertical-text alias copy move no-drop not-allowed
grab grabbing all-scroll col-resize row-resize n-resize e-resize s-resize w-resize ne-resize nw-resize se-resize sw-resize
ew-resize ns-resize nesw-resize nwse-resize zoom-in zoom-out dnd-ask dnd-copy dnd-link dnd-move dnd-none dnd-no-drop
left_ptr arrow top_left_arrow xterm ibeam hand1 hand2 watch left_ptr_watch half-busy question_arrow whats_this cross tcross fleur
size_all sb_h_double_arrow sb_v_double_arrow h_double_arrow v_double_arrow split_h split_v top_side bottom_side left_side right_side
top_left_corner top_right_corner bottom_left_corner bottom_right_corner fd_double_arrow bd_double_arrow openhand closedhand
pointing_hand crossed_circle forbidden link plus color-picker""".split()
ANIMATED = {"wait", "progress"}
IMAGE_CHUNK = 0xFFFD0002


def read_xcursor(path):
    """[(nominal size, width, height, xhot, yhot, delay, pixels)] in file order; written here, apart from the builder's own code."""
    data = Path(path).read_bytes()
    magic, header, version, ntoc = struct.unpack_from("<4s3I", data, 0)
    assert magic == b"Xcur" and header == 16 and version == 0x10000, path
    images = []
    for i in range(ntoc):
        kind, subtype, pos = struct.unpack_from("<3I", data, 16 + 12 * i)
        assert kind == IMAGE_CHUNK, f"{path}: chunk type {kind:#x}"
        chead, ckind, csub, cver, w, h, xhot, yhot, delay = struct.unpack_from("<9I", data, pos)
        assert (chead, ckind, csub, cver) == (36, IMAGE_CHUNK, subtype, 1), path
        pixels = data[pos + 36:pos + 36 + 4 * w * h]
        assert len(pixels) == 4 * w * h, f"{path}: truncated image"
        images.append((subtype, w, h, xhot, yhot, delay, pixels))
    return images


def tree(root):
    """{relative path: bytes of a file, or ('link', target)}"""
    out = {}
    for dirpath, dirs, files in os.walk(root):
        for name in dirs + files:
            p = Path(dirpath) / name
            if p.is_symlink():
                out[str(p.relative_to(root))] = ("link", os.readlink(p))
            elif p.is_file():
                out[str(p.relative_to(root))] = p.read_bytes()
    return out


def layout(path):
    return [img[:6] for img in read_xcursor(path)]


class Committed(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = json.loads((CURSORS / "cursors.json").read_text())

    def test_theme_has_only_the_index_and_the_cursors(self):
        self.assertEqual(sorted(p.name for p in THEME.iterdir()), ["cursors", "index.theme"])
        self.assertIn("Name=Omadows-Cursors", (THEME / "index.theme").read_text().splitlines())

    def test_every_required_name_is_there_and_resolves(self):
        for name in REQUIRED:
            path = THEME / "cursors" / name
            self.assertTrue(path.exists(), f"missing or dangling: {name}")
            self.assertTrue(path.resolve().is_file() and not path.resolve().is_symlink(), name)

    def test_no_dangling_or_nested_links(self):
        for p in (THEME / "cursors").iterdir():
            if p.is_symlink():
                target = os.readlink(p)
                self.assertNotIn("/", target, p.name)
                self.assertTrue((THEME / "cursors" / target).is_file() and not (THEME / "cursors" / target).is_symlink(), p.name)

    def test_manifest_and_sources_agree(self):
        sources = {p.stem for p in (CURSORS / "src").glob("*.svg")}
        self.assertEqual(sources, set(self.manifest["cursors"]))
        names = list(self.manifest["cursors"]) + [n for v in self.manifest["cursors"].values() for n in v.get("links", [])]
        self.assertEqual(len(names), len(set(names)), "a name is used twice")
        self.assertEqual(set(names), {p.name for p in (THEME / "cursors").iterdir()})
        self.assertEqual({n for n, v in self.manifest["cursors"].items() if "frames" in v}, ANIMATED)

    def test_files_are_well_formed(self):
        sizes = self.manifest["sizes"]
        for name, spec in self.manifest["cursors"].items():
            images = read_xcursor(THEME / "cursors" / name)
            frames = spec.get("frames", 1)
            self.assertEqual([s for s, *_ in images], sorted(s for s, *_ in images), f"{name}: sizes not in order")
            self.assertEqual(sorted(set(s for s, *_ in images)), sizes, name)
            for size, w, h, xhot, yhot, delay, pixels in images:
                self.assertEqual((w, h), (size, size), name)
                self.assertTrue(0 <= xhot < w and 0 <= yhot < h, f"{name} {size}: hotspot {xhot},{yhot} outside the image")
                self.assertEqual(delay, spec.get("delay", 0), name)
                alphas = pixels[3::4]
                self.assertGreater(sum(1 for a in alphas if a), w * h // 20, f"{name} {size}: nearly empty")
                # premultiplied: no colour channel above its alpha
                self.assertFalse(any(max(pixels[i:i + 3]) > pixels[i + 3] for i in range(0, len(pixels), 4)),
                                 f"{name} {size}: not premultiplied")
            for size in sizes:
                self.assertEqual(sum(1 for s, *_ in images if s == size), frames, f"{name} {size}: frame count")

    def test_animated_have_several_frames_that_differ_and_static_have_one(self):
        for name in self.manifest["cursors"]:
            images = [i for i in read_xcursor(THEME / "cursors" / name) if i[0] == 48]
            if name in ANIMATED:
                self.assertGreater(len(images), 1, name)
                self.assertEqual(len({i[6] for i in images}), len(images), f"{name}: two frames are the same")
            else:
                self.assertEqual(len(images), 1, name)

    def test_hotspot_is_where_the_manifest_says(self):
        for name, spec in self.manifest["cursors"].items():
            for size, w, h, xhot, yhot, *_ in read_xcursor(THEME / "cursors" / name):
                self.assertEqual((xhot, yhot), tuple(int(v * size / 24 + 1e-6) for v in spec["hotspot"]), f"{name} {size}")

    @unittest.skipUnless(ctypes.util.find_library("Xcursor"), "libXcursor not found")
    def test_libxcursor_reads_every_file(self):
        lib = ctypes.CDLL(ctypes.util.find_library("Xcursor"))

        class Img(ctypes.Structure):
            _fields_ = [(n, ctypes.c_uint32) for n in ("version", "size", "width", "height", "xhot", "yhot", "delay")] + \
                       [("pixels", ctypes.POINTER(ctypes.c_uint32))]

        class Imgs(ctypes.Structure):
            _fields_ = [("nimage", ctypes.c_int), ("images", ctypes.POINTER(ctypes.POINTER(Img))), ("name", ctypes.c_char_p)]

        lib.XcursorFilenameLoadImages.restype = ctypes.POINTER(Imgs)
        lib.XcursorFilenameLoadImages.argtypes = [ctypes.c_char_p, ctypes.c_int]
        lib.XcursorImagesDestroy.argtypes = [ctypes.POINTER(Imgs)]
        for name, spec in self.manifest["cursors"].items():
            for size in self.manifest["sizes"]:
                got = lib.XcursorFilenameLoadImages(str(THEME / "cursors" / name).encode(), size)
                self.assertTrue(got, f"libXcursor could not read {name} at {size}")
                ours = [i for i in read_xcursor(THEME / "cursors" / name) if i[0] == size]
                self.assertEqual(got.contents.nimage, len(ours), name)
                for k, mine in enumerate(ours):
                    img = got.contents.images[k].contents
                    self.assertEqual((img.width, img.height, img.xhot, img.yhot, img.delay), mine[1:6], f"{name} {size} frame {k}")
                    self.assertEqual(bytes(ctypes.string_at(img.pixels, len(mine[6]))), mine[6], f"{name} {size} frame {k}")
                lib.XcursorImagesDestroy(got)


@unittest.skipUnless(shutil.which("rsvg-convert"), "rsvg-convert not found")
class Rebuilt(unittest.TestCase):
    def test_rebuilding_the_sources_gives_the_committed_theme(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "Omadows-Cursors"
            subprocess.run([sys.executable, "-I", str(BUILD), "--out", str(out)], check=True, capture_output=True)
            new, old = tree(out), tree(THEME)
            self.assertEqual(sorted(new), sorted(old))
            version = subprocess.run(["rsvg-convert", "--version"], capture_output=True, text=True).stdout.splitlines()[0].strip()
            stamp = (CURSORS / "rsvg-convert-version").read_text().strip()
            for rel in sorted(new):
                if isinstance(new[rel], tuple):
                    self.assertEqual(new[rel], old[rel], rel)
                elif version == stamp:
                    self.assertEqual(new[rel], old[rel], f"{rel}: the committed file is not what the sources build; run scripts/build-cursors")
                else:  # another renderer anti-aliases a little differently: the layout must still be the same
                    if rel != "index.theme":
                        self.assertEqual(layout(out / rel), layout(THEME / rel), rel)
            if version != stamp:
                print(f"note: {version} here, the theme was drawn with {stamp}: compared the layout, not the pixels", file=sys.stderr)


if __name__ == "__main__":
    unittest.main()
