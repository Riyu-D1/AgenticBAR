#!/usr/bin/env python3
"""Render the AgenticBAR app icon and menu-bar template.

The mark is an original five-node constellation. It is not the Devin logo.
macOS asset-catalog icons in this repo are pre-masked squircles, so each size
is drawn with transparent corners. Run from the repository root.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ICONSET = ROOT / "Resources" / "AppIcon.xcassets" / "AppIcon.appiconset"
DOCS = ROOT / "docs" / "images"

# Shared with TrayButtonFactory: hub, then left, right, upper, lower.
MARK_NODES = (
    (0.00, 0.02, 1.00),
    (-0.62, 0.02, 0.72),
    (0.64, 0.10, 0.72),
    (-0.22, -0.58, 0.62),
    (0.24, 0.62, 0.62),
)
MARK_LINKS = ((0, 1), (0, 2), (0, 3), (0, 4), (1, 3))

SIZES = {
    "icon_16_16_1x.png": 16,
    "icon_16_16_2x.png": 32,
    "icon_32_32_1x.png": 32,
    "icon_32_32_2x.png": 64,
    "icon_128_128_1x.png": 128,
    "icon_128_128_2x.png": 256,
    "icon_256_256_1x.png": 256,
    "icon_256_256_2x.png": 512,
    "icon_512_512_1x.png": 512,
    "icon_512_512_2x.png": 1024,
}


def squircle_mask(size: int) -> Image.Image:
    """Big Sur-style superellipse, supersampled so the edge stays smooth."""
    sample = 4 if size <= 64 else 2
    big = size * sample
    mask = Image.new("L", (big, big), 0)
    pixels = mask.load()
    exponent = 5.0
    radius = big * 0.5
    center = (big - 1) / 2.0
    for y in range(big):
        for x in range(big):
            nx = (x - center) / radius
            ny = (y - center) / radius
            field = abs(nx) ** exponent + abs(ny) ** exponent
            coverage = (1.0 - field) * radius * 0.22
            pixels[x, y] = 255 if coverage >= 1 else (0 if coverage <= 0 else int(max(0, min(255, coverage * 255))))
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def vertical_gradient(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGB", (size, size))
    pixels = image.load()
    for y in range(size):
        t = y / max(1, size - 1)
        # Ease so the lighter shoulder sits in the upper third.
        t = t ** 0.85
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(size):
            pixels[x, y] = color
    return image


def draw_mark(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    scale: float,
    line: tuple[int, int, int, int],
    node: tuple[int, int, int, int],
    hub: tuple[int, int, int, int],
    line_width: float,
) -> None:
    points = []
    for x, y, radius in MARK_NODES:
        points.append((cx + x * scale, cy + y * scale, radius))
    for a, b in MARK_LINKS:
        draw.line((points[a][0], points[a][1], points[b][0], points[b][1]), fill=line, width=max(1, round(line_width)))
    for index, (x, y, radius) in enumerate(points):
        r = max(1.4, radius * scale * 0.2)
        fill = hub if index == 0 else node
        draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def render_icon(size: int) -> Image.Image:
    base = vertical_gradient(size, (28, 92, 176), (10, 36, 82))
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_radius = size * 0.42
    glow_draw.ellipse(
        (
            size * 0.5 - glow_radius,
            size * 0.42 - glow_radius,
            size * 0.5 + glow_radius,
            size * 0.42 + glow_radius,
        ),
        fill=(92, 176, 255, 70 if size >= 32 else 90),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(1, size * 0.06)))
    image = base.convert("RGBA")
    image.alpha_composite(glow)

    sheen = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sheen_draw = ImageDraw.Draw(sheen)
    sheen_draw.ellipse(
        (-size * 0.1, -size * 0.42, size * 1.1, size * 0.48),
        fill=(255, 255, 255, 28 if size >= 32 else 18),
    )
    sheen = sheen.filter(ImageFilter.GaussianBlur(radius=max(0.6, size * 0.03)))
    image.alpha_composite(sheen)

    draw = ImageDraw.Draw(image)
    # Sit the mark slightly above center so the icon's optical weight matches
    # other macOS glyphs, and keep it inside the squircle's safe area.
    scale = size * (0.36 if size <= 32 else 0.42)
    line_width = max(1.6, size * (0.05 if size <= 32 else 0.026))
    draw_mark(
        draw,
        size * 0.50,
        size * 0.50,
        scale,
        (186, 224, 255, 230),
        (244, 250, 255, 255),
        (127, 212, 255, 255),
        line_width,
    )

    mask = squircle_mask(size)
    image.putalpha(mask)
    return image


def render_menu_bar(size: int) -> Image.Image:
    """Black template image. macOS tints template status icons."""
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    inset = size * 0.08
    scale = (size - inset * 2) * 0.5
    line_width = max(1.6, size * 0.09)
    draw_mark(
        draw,
        size / 2,
        size / 2 + size * 0.02,
        scale,
        (0, 0, 0, 255),
        (0, 0, 0, 255),
        (0, 0, 0, 255),
        line_width,
    )
    return image


def render_tray_sheet() -> Image.Image:
    """Fixture-only tray mark states for the README. Not a hardware capture."""
    states = (
        ("Idle", (142, 149, 160, 255), None),
        ("Working", (10, 132, 255, 255), None),
        ("Approval", (255, 149, 0, 255), None),
        ("Several", (10, 132, 255, 255), "3"),
    )
    tile_w, tile_h = 180, 108
    sheet = Image.new("RGBA", (tile_w * len(states), tile_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(sheet)
    for index, (label, color, badge) in enumerate(states):
        origin = index * tile_w
        button = (
            origin + 26,
            18,
            origin + tile_w - 26,
            78,
        )
        draw.rounded_rectangle(button, radius=16, fill=(48, 50, 54, 255))
        draw_mark(
            draw,
            origin + tile_w / 2 - (8 if badge else 0),
            48,
            28,
            color,
            color,
            color,
            3.2,
        )
        if badge:
            cx, cy, r = origin + tile_w - 58, 32, 9
            draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 69, 58, 255))
            draw.text((cx - 3, cy - 6), badge, fill=(255, 255, 255, 255))
        draw.text((origin + 26, 86), label, fill=(70, 74, 82, 255))
    return sheet


def main() -> None:
    ICONSET.mkdir(parents=True, exist_ok=True)
    DOCS.mkdir(parents=True, exist_ok=True)
    master = None
    for name, size in SIZES.items():
        icon = render_icon(size)
        icon.save(ICONSET / name, "PNG")
        if size == 1024:
            master = icon
    if master is None:
        raise SystemExit("missing 1024 icon")
    master.resize((512, 512), Image.Resampling.LANCZOS).save(DOCS / "app-icon.png", "PNG")

    menu_dir = ROOT / "Resources"
    render_menu_bar(18).save(menu_dir / "MenuBarIcon.png", "PNG")
    render_menu_bar(36).save(menu_dir / "MenuBarIcon@2x.png", "PNG")

    # Light and dark menu-bar crops so the template mark can be reviewed.
    def menu_preview(background: tuple[int, int, int], tint: tuple[int, int, int, int]) -> Image.Image:
        canvas = Image.new("RGBA", (120, 44), background + (255,))
        mark = render_menu_bar(36)
        pixels = mark.load()
        for y in range(mark.height):
            for x in range(mark.width):
                _, _, _, alpha = pixels[x, y]
                if alpha:
                    pixels[x, y] = (*tint[:3], alpha)
        canvas.alpha_composite(mark, (42, 4))
        return canvas

    light = menu_preview((246, 246, 248), (40, 40, 42, 255))
    dark = menu_preview((38, 38, 40), (255, 255, 255, 255))
    pair = Image.new("RGBA", (120, 96), (0, 0, 0, 0))
    pair.alpha_composite(light, (0, 0))
    pair.alpha_composite(dark, (0, 52))
    pair.resize((360, 288), Image.Resampling.NEAREST).save(DOCS / "menubar-icon.png", "PNG")
    render_tray_sheet().save(DOCS / "tray-mark.png", "PNG")
    print("wrote app icon sizes, menu bar template, and docs previews")


if __name__ == "__main__":
    main()
