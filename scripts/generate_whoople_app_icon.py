#!/usr/bin/env python3
"""Regenerate Whoople AppIcon PNGs from WhoopleMark / WhoopleMarkShape (WhoopIOSDesign.swift).

Uses Cairo for one continuous stroked path with round caps and joins (matches SwiftUI StrokeStyle).
"""
from __future__ import annotations

from pathlib import Path

try:
    import cairo
except ImportError as e:  # pragma: no cover
    raise SystemExit("Install Cairo bindings (e.g. apt install python3-cairo)") from e

try:
    from PIL import Image
except ImportError as e:  # pragma: no cover
    raise SystemExit("Install Pillow: pip install pillow") from e

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "StrandiOS/Resources/Assets.xcassets/AppIcon.appiconset"

HERO_TOP = (0x33 / 255, 0x6D / 255, 0x6F / 255)
HERO_MID = (0x3D / 255, 0x9B / 255, 0x8F / 255)
HERO_BOTTOM = (0xE8 / 255, 0xB8 / 255, 0x6D / 255)

DUSK_TOP = (0x1E / 255, 0x18 / 255, 0x2C / 255)
DUSK_MID = (0x3D / 255, 0x2F / 255, 0x5A / 255)
DUSK_BOTTOM = (0x12 / 255, 0x10 / 255, 0x18 / 255)

SIZE = 1024
MARK_SCALE = 0.34
SS = 8  # supersample factor for antialiasing


def cairo_surface_to_pil(surface: cairo.ImageSurface) -> Image.Image:
    surface.flush()
    buf = surface.get_data()
    w, h = surface.get_width(), surface.get_height()
    img = Image.frombuffer("RGBA", (w, h), buf, "raw", "BGRA", 0, 1)
    return img.convert("RGB")


def paint_hero_gradient(ctx: cairo.Context, size: int, top, mid, bottom) -> None:
    g = cairo.LinearGradient(0, 0, 0, size)
    g.add_color_stop_rgb(0.0, *top)
    g.add_color_stop_rgb(0.55, *mid)
    g.add_color_stop_rgb(1.0, *bottom)
    ctx.set_source(g)
    ctx.paint()


def append_whoople_mark_path(ctx: cairo.Context, left: float, top: float, mark_w: float, mark_h: float) -> None:
    """Single continuous path — WhoopleMarkShape in rect (left, top, mark_w, mark_h)."""
    w, h = mark_w, mark_h
    ctx.new_path()
    ctx.move_to(left, top + h * 0.16)
    ctx.curve_to(
        left + w * 0.03,
        top + h * 0.42,
        left + w * 0.11,
        top + h * 0.94,
        left + w * 0.25,
        top + h * 0.94,
    )
    ctx.curve_to(
        left + w * 0.39,
        top + h * 0.94,
        left + w * 0.43,
        top + h * 0.58,
        left + w * 0.5,
        top + h * 0.5,
    )
    ctx.curve_to(
        left + w * 0.57,
        top + h * 0.58,
        left + w * 0.61,
        top + h * 0.94,
        left + w * 0.75,
        top + h * 0.94,
    )
    ctx.curve_to(
        left + w * 0.89,
        top + h * 0.94,
        left + w * 0.97,
        top + h * 0.42,
        left + w,
        top + h * 0.16,
    )


def draw_whoople_mark(
    ctx: cairo.Context,
    center_x: float,
    center_y: float,
    cap_size: float,
    color: tuple[float, float, float],
) -> None:
    mark_h = cap_size
    mark_w = mark_h * (22.5 / 15.5)
    stroke_w = max(1.25, mark_h * 0.115)
    dot = max(2.1, mark_h * 0.17)
    spacing = dot * 0.85

    left = center_x - mark_w / 2
    bottom = center_y + mark_h / 2
    top = bottom - mark_h

    append_whoople_mark_path(ctx, left, top, mark_w, mark_h)
    ctx.set_source_rgb(*color)
    ctx.set_line_width(stroke_w)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.stroke()

    dot_y_center = top - dot * 0.55 + dot / 2
    right_dot_x = left + mark_w + dot * 0.15 - dot / 2
    left_dot_x = right_dot_x - dot - spacing
    r = dot / 2
    for cx in (left_dot_x, right_dot_x):
        ctx.new_path()
        ctx.arc(cx, dot_y_center, r, 0, 2 * 3.141592653589793)
        ctx.fill()


def render_icon(bg_stops: tuple, mark_color: tuple[float, float, float]) -> Image.Image:
    px = SIZE * SS
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    ctx = cairo.Context(surface)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.scale(SS, SS)
    paint_hero_gradient(ctx, SIZE, *bg_stops)
    draw_whoople_mark(ctx, SIZE / 2, SIZE * 0.52, SIZE * MARK_SCALE, mark_color)
    img = cairo_surface_to_pil(surface)
    return img.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def tinted_icon() -> Image.Image:
    px = SIZE * SS
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    ctx = cairo.Context(surface)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.scale(SS, SS)
    ctx.set_source_rgb(0xF5 / 255, 0xF2 / 255, 0xEC / 255)
    ctx.paint()
    draw_whoople_mark(ctx, SIZE / 2, SIZE * 0.52, SIZE * MARK_SCALE, (0x1C / 255, 0x22 / 255, 0x24 / 255))
    img = cairo_surface_to_pil(surface)
    return img.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    variants = [
        ("icon_1024.png", (HERO_TOP, HERO_MID, HERO_BOTTOM), (1, 1, 1)),
        ("icon_1024_dark.png", (DUSK_TOP, DUSK_MID, DUSK_BOTTOM), (1, 1, 1)),
    ]
    for name, bg, mark in variants:
        render_icon(bg, mark).save(OUT / name, optimize=True)
    tinted_icon().save(OUT / "icon_1024_tinted.png", optimize=True)
    print(f"Wrote AppIcon set under {OUT} (Cairo SS={SS})")


if __name__ == "__main__":
    main()