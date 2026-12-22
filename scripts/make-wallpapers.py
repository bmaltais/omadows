#!/usr/bin/env python3
"""Draws the four Omadows "bloom" wallpapers: abstract blue blooms made of soft, overlapping petals.

This makes ONLY the files named in WALLPAPERS below (the 1-bloom-* and 2-bloom-* ones). The other wallpapers in
themes/*/backgrounds/ (3-* and up) are AI-generated, not drawn here, and this script neither writes nor deletes them;
see docs/wallpapers-provenance.md for how those were made.

Original art, drawn from nothing but the numbers below (a fixed seed, so the same files come out each
time). Needs python3, numpy and ImageMagick (`magick`); writes 3840x2160 JPEGs into themes/*/backgrounds/.

    scripts/make-wallpapers.py
"""
import subprocess
from pathlib import Path

import numpy as np

W, H = 3840, 2160
ROOT = Path(__file__).resolve().parent.parent


def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32) / 255


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


# name: where, the backdrop (centre colour, edge colour), the petal colours (inner to outer), the layout
WALLPAPERS = {
    "omadows/backgrounds/1-bloom-night.jpg": dict(
        centre=(0.5, 0.5), back=("#0b2a55", "#050b18"), petals=("#0078d4", "#3aa0ff", "#8fd3ff"),
        count=9, spread=0.20, size=(0.30, 0.095), turn=0.0, alpha=0.50, seed=1),
    "omadows/backgrounds/2-bloom-azure.jpg": dict(
        centre=(0.68, 0.46), back=("#0a3d7a", "#030812"), petals=("#005a9e", "#2b88d8", "#a9e0ff"),
        count=7, spread=0.17, size=(0.36, 0.12), turn=0.3, alpha=0.46, seed=2),
    "omadows-light/backgrounds/1-bloom-day.jpg": dict(
        centre=(0.5, 0.5), back=("#ffffff", "#cfe3f8"), petals=("#4a9be8", "#7fbcf5", "#c3e1fb"),
        count=9, spread=0.20, size=(0.30, 0.095), turn=0.0, alpha=0.42, seed=3),
    "omadows-light/backgrounds/2-bloom-sky.jpg": dict(
        centre=(0.32, 0.54), back=("#f4faff", "#bcd9f4"), petals=("#2f86df", "#68aef0", "#b4daf9"),
        count=7, spread=0.17, size=(0.36, 0.12), turn=0.3, alpha=0.40, seed=4),
}


def render(p):
    rng = np.random.default_rng(p["seed"])
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    # Work in units of the screen height, with the origin at the bloom's centre.
    cx, cy = p["centre"][0] * W, p["centre"][1] * H
    x, y = (xs - cx) / H, (ys - cy) / H

    # Backdrop: a radial blend from the centre colour to the edge colour.
    radius = np.sqrt(((xs - W / 2) / H) ** 2 + ((ys - H / 2) / H) ** 2) / 1.1
    mix = smoothstep(0.0, 1.0, radius)[..., None]
    img = hexrgb(p["back"][0]) * (1 - mix) + hexrgb(p["back"][1]) * mix

    colours = [hexrgb(c) for c in p["petals"]]
    for i in range(p["count"]):
        angle = p["turn"] + 2 * np.pi * i / p["count"] + rng.normal(0, 0.03)
        a, b = p["size"][0] * (1 + rng.normal(0, 0.05)), p["size"][1] * (1 + rng.normal(0, 0.06))
        px, py = p["spread"] * np.cos(angle), p["spread"] * np.sin(angle)
        # An ellipse lying along the petal's direction, centred a little way out from the bloom's centre.
        u = (x - px) * np.cos(angle) + (y - py) * np.sin(angle)
        v = -(x - px) * np.sin(angle) + (y - py) * np.cos(angle)
        d = np.sqrt((u / a) ** 2 + (v / b) ** 2)
        # Brighter towards the tip of the petal, soft at the rim.
        tip = np.clip((u / a + 1) / 2, 0, 1)
        t = (i % 2) * 0.35 + tip * 0.65
        pos = t * (len(colours) - 1)
        # Blend between neighbouring petal colours: each stop weighs 1 at its place and 0 a step away.
        colour = sum(c * np.clip(1 - np.abs(pos - k), 0, 1)[..., None] for k, c in enumerate(colours))
        alpha = (p["alpha"] * (1 - smoothstep(0.55, 1.0, d)))[..., None]
        colour = colour * (0.75 + 0.25 * tip[..., None])
        img = img * (1 - alpha) + colour * alpha

    # A soft glow in the middle, then a hair of noise so the gradients do not band.
    glow = np.exp(-(x ** 2 + y ** 2) / 0.012)[..., None]
    img = img + glow * hexrgb(p["petals"][-1]) * 0.22
    img = img + rng.normal(0, 1.2 / 255, img.shape).astype(np.float32)
    return np.clip(img * 255 + 0.5, 0, 255).astype(np.uint8)


def main():
    for name, params in WALLPAPERS.items():
        out = ROOT / "themes" / name
        out.parent.mkdir(parents=True, exist_ok=True)
        pixels = render(params)
        ppm = b"P6\n%d %d\n255\n" % (W, H) + pixels.tobytes()
        subprocess.run(["magick", "ppm:-", "-quality", "80", "-sampling-factor", "4:2:0", "-strip", str(out)],
                       input=ppm, check=True)
        print(f"{out.relative_to(ROOT)}  {out.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
