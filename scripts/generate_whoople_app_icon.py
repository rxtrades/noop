#!/usr/bin/env python3
"""Regenerate Whoople AppIcon PNGs from the in-app WhoopleMark geometry (WhoopIOSDesign.swift)."""
from __future__ import annotations

from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError as e:  # pragma: no cover
    raise SystemExit("Install Pillow: pip install pillow") from e

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "StrandiOS/Resources/Assets.xcassets/AppIcon.appiconset"

HERO_TOP = (0x33, 0x6D, 0x6F)
HERO_MID = (0x3D, 0x9B, 0x8F)
HERO_BOTTOM = (0xE8, 0xB8, 0x6D)

DUSK_TOP = (0x1E, 0x18, 0x2C)
DUSK_MID = (0x3D, 0x2F, 0x5A)
DUSK_BOTTOM = (0x12, 0x10, 0x18)

SIZE = 1024
MARK_SCALE = 0.34  # cap height relative to icon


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


def whoople_mark_shape_points(mark_w: float, mark_h: float, samples: int = 80) -> list[tuple[float, float]]:
    """WhoopleMarkShape paths in a (0,0)-(mark_w, mark_h) rect."""
    segments = [
        ((0, mark_h * 0.16), (mark_w * 0.03, mark_h * 0.42), (mark_w * 0.11, mark_h * 0.94), (mark_w * 0.25, mark_h * 0.94)),
        ((mark_w * 0.25, mark_h * 0.94), (mark_w * 0.39, mark_h * 0.94), (mark_w * 0.43, mark_h * 0.58), (mark_w * 0.5, mark_h * 0.5)),
        ((mark_w * 0.5, mark_h * 0.5), (mark_w * 0.57, mark_h * 0.58), (mark_w * 0.61, mark_h * 0.94), (mark_w * 0.75, mark_h * 0.94)),
        ((mark_w * 0.75, mark_h * 0.94), (mark_w * 0.89, mark_h * 0.94), (mark_w * 0.97, mark_h * 0.42), (mark_w, mark_h * 0.16)),
    ]
    pts: list[tuple[float, float]] = []
    per = max(12, samples // len(segments))
    for seg in segments:
        for i in range(per):
            pts.append(cubic(*seg, i / per))
    pts.append(seg[3])
    return pts


def draw_whoople_mark(
    draw: ImageDraw.ImageDraw,
    center_x: float,
    center_y: float,
    cap_size: float,
    color: tuple[int, int, int],
) -> None:
    """Matches WhoopleMark: cap height = cap_size, width = cap_size * (22.5/15.5)."""
    mark_h = cap_size
    mark_w = mark_h * (22.5 / 15.5)
    stroke_w = max(1.25, mark_h * 0.115)
    dot = max(2.1, mark_h * 0.17)
    spacing = dot * 0.85

    # Frame matches Swift: mark in mark_w x mark_h, bottomLeading in outer ZStack topTrailing.
    left = center_x - mark_w / 2
    bottom = center_y + mark_h / 2
    top = bottom - mark_h

    path_pts = [(left + x, top + y) for x, y in whoople_mark_shape_points(mark_w, mark_h)]
    draw.line(path_pts, fill=color, width=int(round(stroke_w)), joint="curve")

    # Two dots: HStack in top-trailing with offset(x: dot*0.15, y: -dot*0.55)
    dot_y_center = top - dot * 0.55 + dot / 2
    right_dot_x = left + mark_w + dot * 0.15 - dot / 2
    left_dot_x = right_dot_x - dot - spacing
    for cx in (left_dot_x, right_dot_x):
        r = dot / 2
        draw.ellipse((cx - r, dot_y_center - r, cx + r, dot_y_center + r), fill=color)


def compose_icon(bg: Image.Image, mark_color: tuple[int, int, int]) -> Image.Image:
    img = bg.copy()
    draw = ImageDraw.Draw(img)
    cap = SIZE * MARK_SCALE
    draw_whoople_mark(draw, SIZE / 2, SIZE * 0.52, cap, mark_color)
    return img


def tinted_icon() -> Image.Image:
    img = Image.new("RGB", (SIZE, SIZE), (0xF5, 0xF2, 0xEC))
    draw = ImageDraw.Draw(img)
    draw_whoople_mark(draw, SIZE / 2, SIZE * 0.52, SIZE * MARK_SCALE, (0x1C, 0x22, 0x24))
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