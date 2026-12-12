#!/usr/bin/env python3
"""Render Lino DMG background, help-folder icon, and volume icon."""

from __future__ import annotations

import math
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
MASCOT = ROOT / "lino/Assets/Icons/LinoIcon.icon/Assets/Mascot.png"
APP_ICON = ROOT / "lino/Assets/Catalogs/Assets.xcassets/LinoIcon.appiconset/Icon-1024.png"
PINGFANG = (
    "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/"
    "86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc"
)
SF = "/System/Library/Fonts/SFNS.ttf"

# Content size of the Finder icon view, in points.
WIDTH = 780
HEIGHT = 536

# Icon centers, in points, matching scripts/make-dmg.sh.
APP_POS = (214, 236)
APPS_POS = (566, 236)
HELP_POS = (390, 392)

PAPER = (244, 240, 232, 255)
PAPER_DEEP = (232, 226, 214, 255)
INK = (36, 35, 32, 255)
INK_SOFT = (92, 88, 80, 255)
INK_FAINT = (138, 132, 120, 255)
CREAM = (245, 241, 233, 255)
CHARCOAL = (28, 28, 26, 255)
WELL = (255, 252, 247, 180)
WELL_EDGE = (36, 35, 32, 28)


def font_en(size: int, rounded: bool = False) -> ImageFont.FreeTypeFont:
    path = "/System/Library/Fonts/SFNSRounded.ttf" if rounded else SF
    return ImageFont.truetype(path, size)


def font_zh(size: int, weight: str = "regular") -> ImageFont.FreeTypeFont:
    index = {"regular": 3, "medium": 7, "semibold": 11, "light": 15}[weight]
    if os.path.exists(PINGFANG):
        return ImageFont.truetype(PINGFANG, size, index=index)
    return ImageFont.truetype("/System/Library/Fonts/Hiragino Sans GB.ttc", size, index=0 if weight == "regular" else 2)


def rounded_rect(draw: ImageDraw.ImageDraw, box, radius, fill=None, outline=None, width=1):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def grain(size: tuple[int, int], amount: int = 10) -> Image.Image:
    # Deterministic fine grain so the paper does not look flat.
    w, h = size
    noise = Image.effect_noise((w, h), amount).convert("L")
    noise = noise.filter(ImageFilter.GaussianBlur(0.4))
    overlay = Image.new("RGBA", size, (255, 255, 255, 0))
    px = overlay.load()
    npx = noise.load()
    for y in range(h):
        for x in range(w):
            v = npx[x, y]
            if v > 148:
                px[x, y] = (255, 255, 255, 10)
            elif v < 108:
                px[x, y] = (70, 64, 52, 8)
    return overlay


def vertical_wash(size: tuple[int, int]) -> Image.Image:
    w, h = size
    img = Image.new("RGBA", size, PAPER)
    draw = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(h - 1, 1)
        # Soft top light, slightly warmer toward the bottom.
        r = int(247 - 10 * t)
        g = int(243 - 12 * t)
        b = int(235 - 14 * t)
        draw.line([(0, y), (w, y)], fill=(r, g, b, 255))
    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((w * 0.18, -h * 0.28, w * 0.82, h * 0.42), fill=(255, 252, 246, 90))
    glow = glow.filter(ImageFilter.GaussianBlur(48))
    img.alpha_composite(glow)
    return img


def paste_mascot_badge(canvas: Image.Image, scale: int, center: tuple[int, int], size: int) -> None:
    badge = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bd = ImageDraw.Draw(badge)
    radius = int(size * 0.23)
    bd.rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=CHARCOAL)
    # Gentle top highlight.
    highlight = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    hd = ImageDraw.Draw(highlight)
    hd.rounded_rectangle((1, 1, size - 2, int(size * 0.46)), radius=radius, fill=(255, 255, 255, 18))
    badge.alpha_composite(highlight)

    mascot = Image.open(MASCOT).convert("RGBA")
    mark = int(size * 0.72)
    mascot = mascot.resize((mark, mark), Image.Resampling.LANCZOS)
    badge.alpha_composite(mascot, ((size - mark) // 2, (size - mark) // 2 + int(size * 0.02)))

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    x = center[0] * scale - size // 2
    y = center[1] * scale - size // 2
    sd.rounded_rectangle((x, y + 3 * scale, x + size, y + size + 3 * scale), radius=radius, fill=(40, 34, 24, 36))
    shadow = shadow.filter(ImageFilter.GaussianBlur(5 * scale))
    canvas.alpha_composite(shadow)
    canvas.alpha_composite(badge, (x, y))


def draw_well(canvas: Image.Image, scale: int, center: tuple[int, int], box: int, radius: int) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center[0] * scale, center[1] * scale
    half = box * scale // 2
    rect = (cx - half, cy - half, cx + half, cy + half)
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        (rect[0], rect[1] + 2 * scale, rect[2], rect[3] + 3 * scale),
        radius=radius * scale,
        fill=(70, 60, 42, 22),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(6 * scale))
    canvas.alpha_composite(shadow)
    d.rounded_rectangle(rect, radius=radius * scale, fill=WELL, outline=WELL_EDGE, width=max(1, scale))
    canvas.alpha_composite(layer)


def draw_arrow(canvas: Image.Image, scale: int) -> None:
    d = ImageDraw.Draw(canvas)
    y = APP_POS[1] * scale
    x0 = (APP_POS[0] + 86) * scale
    x1 = (APPS_POS[0] - 92) * scale
    color = (36, 35, 32, 150)
    d.line((x0, y, x1 - 8 * scale, y), fill=color, width=max(2, int(1.6 * scale)))
    # Three small dots trailing toward the chevron, quiet rather than cartoonish.
    for i, dx in enumerate((0, 10, 20)):
        pass
    head = [
        (x1 - 11 * scale, y - 7 * scale),
        (x1, y),
        (x1 - 11 * scale, y + 7 * scale),
    ]
    d.line(head[:2], fill=color, width=max(2, int(1.6 * scale)))
    d.line(head[1:], fill=color, width=max(2, int(1.6 * scale)))

    caption = "安装  ·  Install"
    f = font_zh(11 * scale, "medium")
    d.text(((x0 + x1) / 2, y + 16 * scale), caption, font=f, fill=INK_FAINT, anchor="mt")


def render_background(scale: int) -> Image.Image:
    size = (WIDTH * scale, HEIGHT * scale)
    canvas = vertical_wash(size)
    canvas.alpha_composite(grain(size, amount=12))

    paste_mascot_badge(canvas, scale, (WIDTH // 2, 46), 52 * scale)

    d = ImageDraw.Draw(canvas)
    d.text(
        (WIDTH * scale / 2, 86 * scale),
        "Lino",
        font=font_en(28 * scale),
        fill=INK,
        anchor="mt",
    )
    d.text(
        (WIDTH * scale / 2, 122 * scale),
        "把 Lino 拖到「应用程序」即可安装",
        font=font_zh(13 * scale, "medium"),
        fill=INK_SOFT,
        anchor="mt",
    )
    d.text(
        (WIDTH * scale / 2, 140 * scale),
        "Drag Lino into Applications to install",
        font=font_en(12 * scale),
        fill=INK_FAINT,
        anchor="mt",
    )

    draw_well(canvas, scale, APP_POS, 132, 28)
    draw_well(canvas, scale, APPS_POS, 132, 28)
    draw_arrow(canvas, scale)

    d = ImageDraw.Draw(canvas)
    d.text(
        (WIDTH * scale / 2, 492 * scale),
        "首次打开若被拦截，请打开下方文件夹",
        font=font_zh(11 * scale, "regular"),
        fill=INK_FAINT,
        anchor="mt",
    )
    d.text(
        (WIDTH * scale / 2, 508 * scale),
        "If macOS blocks the first launch, open the folder above",
        font=font_en(11 * scale),
        fill=INK_FAINT,
        anchor="mt",
    )
    return canvas.convert("RGB")


def render_folder_icon(size: int = 512) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle((54, 148, 462, 448), radius=46, fill=(40, 32, 22, 46))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    img.alpha_composite(shadow)

    d.rounded_rectangle((68, 108, 236, 188), radius=24, fill=(214, 206, 190, 255))
    d.rounded_rectangle((48, 146, 468, 446), radius=44, fill=(232, 224, 208, 255))
    d.rounded_rectangle((48, 174, 468, 446), radius=44, fill=(246, 241, 230, 255))
    d.rounded_rectangle((78, 206, 438, 412), radius=30, fill=(36, 35, 32, 255))

    q = font_en(148)
    d.text((258, 304), "?", font=q, fill=CREAM, anchor="mm")
    return img


def render_volume_iconset(dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    icon = Image.open(APP_ICON).convert("RGBA")
    # Place the app icon on a transparent canvas so the volume icon matches the product.
    for name, px in (
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ):
        icon.resize((px, px), Image.Resampling.LANCZOS).save(dest / name)


def render_preview(bg: Image.Image, folder: Image.Image, dest: Path) -> None:
    preview = bg.convert("RGBA")
    scale = preview.size[0] // WIDTH
    icon = Image.open(APP_ICON).convert("RGBA").resize((112 * scale, 112 * scale), Image.Resampling.LANCZOS)
    folder_i = folder.resize((84 * scale, 84 * scale), Image.Resampling.LANCZOS)

    def paste_center(im: Image.Image, pos: tuple[int, int]) -> None:
        x = pos[0] * scale - im.size[0] // 2
        y = pos[1] * scale - im.size[1] // 2
        preview.alpha_composite(im, (x, y))

    paste_center(icon, APP_POS)
    # Applications placeholder, drawn as a simple folder stand-in for layout review.
    apps = Image.new("RGBA", (112 * scale, 112 * scale), (0, 0, 0, 0))
    ad = ImageDraw.Draw(apps)
    ad.rounded_rectangle((8 * scale, 28 * scale, 104 * scale, 96 * scale), radius=16 * scale, fill=(86, 156, 214, 255))
    ad.rounded_rectangle((8 * scale, 18 * scale, 52 * scale, 40 * scale), radius=8 * scale, fill=(120, 180, 226, 255))
    paste_center(apps, APPS_POS)
    paste_center(folder_i, HELP_POS)
    preview.convert("RGB").save(dest)


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "assets/dmg")
    out.mkdir(parents=True, exist_ok=True)

    bg1 = render_background(1)
    bg2 = render_background(2)
    bg1.save(out / "background.png", optimize=True)
    bg2.save(out / "background@2x.png", optimize=True)

    folder = render_folder_icon(512)
    folder.save(out / "folder-icon.png")

    render_volume_iconset(out / "VolumeIcon.iconset")
    render_preview(bg1, folder, out / "preview.png")
    print(out)


if __name__ == "__main__":
    main()
