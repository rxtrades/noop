#!/usr/bin/env python3
"""Regenerate Whoople AppIcon PNGs from the in-app Whoople mark on hero gradient."""
from __future__ import annotations

import math
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError as e:  # pragma: no cover
    raise SystemExit("Install Pillow: pip install pillow") from e

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "StrandiOS/Resources/Assets.xcassets/AppIcon.appiconset"

# WhoopleRestylePalette hero stops (light appearance).
HERO_TOP = (0x33, 0x6D, 0x6F)
HERO_MID = (0x3D, 0x9B, 0x8F)
HERO_BOTTOM = (0xE8, 0xB8, 0x6D)

# Dusk hero for dark appearance icon.
DUSK_TOP = (0x1E, 0x18, 0x2C)
DUSK_MID = (0x3D, 0x2F, 0x5A)
DUSK_BOTTOM = (0x12, 0x10, 0x18)

SIZE = 1024


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        int(lerp(c0[0], c1[0], t)),
        int(lerp(c0[1], c1[1], t)),
        int(lerp(c0[2], c1[2], t)),
    )


def hero_gradient(size: int, top: tuple[int, int, int], mid: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        t = y / (size - 1)
        if t < 0.55:
            c = lerp_rgb(top, mid, t / 0.55)
        else:
            c = lerp_rgb(mid, bottom, (t - 0.55) / 0.45)
        for x in range(size):
            px[x, y] = c
    return img


def cubic(p0, p1, p2, p3, t: float) -> tuple[float, float]:
    u = 1 - t
    x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
    y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
    return x, y


def mark_points(mark_w: float, mark_h: float, samples: int = 64) -> list[tuple[float, float]]:
    segments = [
        ((0, mark_h * 0.16), (mark_w * 0.03, mark_h * 0.42), (mark_w * 0.11, mark_h * 0.94), (mark_w * 0.25, mark_h * 0.94)),
        ((mark_w * 0.25, mark_h * 0.94), (mark_w * 0.39, mark_h * 0.94), (mark_w * 0.43, mark_h * 0.58), (mark_w * 0.5, mark_h * 0.5)),
        ((mark_w * 0.5, mark_h * 0.5), (mark_w * 0.57, mark_h * 0.58), (mark_w * 0.61, mark_h * 0.94), (mark_w * 0.75, mark_h * 0.94)),
        ((mark_w * 0.75, mark_h * 0.94), (mark_w * 0.89, mark_h * 0.94), (mark_w * 0.97, mark_h * 0.42), (mark_w, mark_h * 0.16)),
    ]
    pts: list[tuple[float, float]] = []
    per = max(8, samples // len(segments))
    for seg in segments:
        for i in range(per):
            t = i / per
            pts.append(cubic(*seg, t))
    pts.append(seg[3])
    return pts


def draw_mark(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    mark_h: float,
    stroke: float,
    color: tuple[int, int, int],
) -> None:
    mark_w = mark_h * (22.5 / 15.5)
    left = cx - mark_w / 2
    top = cy - mark_h / 2
    pts = [(left + x, top + y) for x, y in mark_points(mark_w, mark_h)]
    draw.line(pts, fill=color, width=int(stroke), joint="curve")

    dot = max(6, mark_h * 0.17)
    dot_y = top - dot * 0.35
    dot_x = left + mark_w - dot * 0.2
    draw.ellipse((dot_x - dot, dot_y - dot, dot_x + dot, dot_y + dot), fill=color)
    draw.ellipse(
        (dot_x - dot * 2.1, dot_y - dot, dot_x - dot * 0.2, dot_y + dot),
        fill=color,
    )


def compose_icon(bg: Image.Image, mark_color: tuple[int, int, int]) -> Image.Image:
    img = bg.copy()
    draw = ImageDraw.Draw(img)
    draw_mark(draw, SIZE / 2, SIZE * 0.54, mark_h=SIZE * 0.34, stroke=SIZE * 0.038, color=mark_color)
    return img


def tinted_icon() -> Image.Image:
    """Monochrome base for iOS tinted appearance (single layer, no alpha)."""
    img = Image.new("RGB", (SIZE, SIZE), (0xF5, 0xF2, 0xEC))
    draw = ImageDraw.Draw(img)
    draw_mark(draw, SIZE / 2, SIZE * 0.54, mark_h=SIZE * 0.34, stroke=SIZE * 0.038, color=(0x1C, 0x22, 0x24))
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    light_bg = hero_gradient(SIZE, HERO_TOP, HERO_MID, HERO_BOTTOM)
    dark_bg = hero_gradient(SIZE, DUSK_TOP, DUSK_MID, DUSK_BOTTOM)
    compose_icon(light_bg, (255, 255, 255)).save(OUT / "icon_1024.png", optimize=True)
    compose_icon(dark_bg, (255, 255, 255)).save(OUT / "icon_1024_dark.png", optimize=True)
    tinted_icon().save(OUT / "icon_1024_tinted.png", optimize=True)
    print(f"Wrote AppIcon set under {OUT}")


if __name__ == "__main__":
    main()