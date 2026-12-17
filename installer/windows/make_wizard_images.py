#!/usr/bin/env python3
"""Inno Setup wizard rasmlarini (BMP) icon.png va splash.png dan yaratadi.
Ishlatish: python3 installer/windows/make_wizard_images.py  (Pillow kerak)
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
BG = (20, 14, 12)
ORANGE = (255, 143, 44)
BLUE = (41, 121, 255)
RED = (245, 44, 36)
LIGHT = (220, 226, 238)


def font(size, bold=True):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "C:/Windows/Fonts/arialbd.ttf",
    ):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def rounded_icon(size):
    """icon.png RGB (alfasiz) — burchaklarini yumaloq qilib shaffoflaydi."""
    icon = Image.open(ROOT / "icon.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], radius=int(size * 4 * 0.22), fill=255)
    icon.putalpha(mask.resize((size, size), Image.LANCZOS))
    return icon


def side(scale):
    w, h = 164 * scale, 314 * scale
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    icon = rounded_icon(96 * scale)
    im.paste(icon, ((w - icon.width) // 2, 56 * scale), icon)
    f = font(30 * scale)
    t = "ZARBA"
    tw = d.textlength(t, font=f)
    d.text(((w - tw) / 2, 168 * scale), t, font=f, fill=ORANGE)
    bw = 40 * scale
    y = 214 * scale
    d.rectangle([w // 2 - bw, y, w // 2 - 1, y + 3 * scale], fill=BLUE)
    d.rectangle([w // 2 + 1, y, w // 2 + bw, y + 3 * scale], fill=RED)
    f2 = font(11 * scale)
    t2 = "5 ga 5 taktik otishma"
    tw2 = d.textlength(t2, font=f2)
    d.text(((w - tw2) / 2, 228 * scale), t2, font=f2, fill=LIGHT)
    return im


def small(scale):
    s = 55 * scale
    im = Image.new("RGB", (s, s), (255, 255, 255))
    icon = rounded_icon(s - 6 * scale)
    im.paste(icon, (3 * scale, 3 * scale), icon)
    return im


side(1).save(OUT / "wizard-164x314.bmp")
side(2).save(OUT / "wizard-328x628.bmp")
small(1).save(OUT / "wizard-small-55.bmp")
small(2).save(OUT / "wizard-small-110.bmp")
print("OK")
