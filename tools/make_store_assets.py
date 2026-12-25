#!/usr/bin/env python3
"""Generates Google Play store listing graphics for Janji Kampung from original project art.

Outputs (under store/listing/):
  icon_512.png                 512x512 32-bit PNG app icon (same art as res://icon.svg)
  feature_graphic_1024x500.png 1024x500 24-bit PNG feature graphic
  screenshots/phone/*.png      1280x720 real gameplay captures (copied from a visual tour run)

Usage:
  python3 tools/make_store_assets.py [--tour-dir /tmp/jk_tour]
Requires Pillow. Run a visual tour first (tests/visual_tour.gd) to refresh screenshots.
"""
import os
import shutil
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "store", "listing")
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_ROUND = "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"
FONT_REG = "/System/Library/Fonts/Supplemental/Arial.ttf"

TEAL_D = (0x26, 0x4b, 0x49)
TEAL_DD = (0x12, 0x2a, 0x28)
TEAL = (0x2f, 0x7d, 0x74)
TEAL_L = (0x5f, 0xa8, 0x96)
CREAM = (0xf6, 0xed, 0xd9)
CURRY = (0xf2, 0xc1, 0x4e)
CURRY_D = (0xe0, 0xa5, 0x26)
SAMBAL = (0xb8, 0x3a, 0x2e)
INK = (0x26, 0x23, 0x1f)


def font(path, size):
    return ImageFont.truetype(path, size)


def draw_icon(size=512):
    """Vector-style redraw of res://icon.svg at 4x supersampling."""
    S = size * 4
    im = Image.new("RGBA", (S, S), TEAL_D + (255,))
    d = ImageDraw.Draw(im)
    u = S / 128.0

    def p(*xy):
        return [c * u for c in xy]

    # full-bleed square in dusty deep teal (Google Play applies its own corner mask)
    d.rectangle([0, 0, S, S], fill=TEAL_D + (255,))
    # subtle darker hill band at the bottom for depth
    d.ellipse(p(30, 96, 150, 168), fill=(0x1c, 0x3a, 0x38))
    # curry sun
    d.ellipse(p(96 - 16, 34 - 16, 96 + 16, 34 + 16), fill=CURRY)
    # paddy wave (behind house base)
    d.polygon(p(8, 112), fill=None) if False else None
    wave = [(8, 112), (32, 104), (56, 112), (80, 104), (104, 112), (128, 110), (128, 128), (0, 128)]
    d.polygon([(x * u, y * u) for x, y in wave], fill=TEAL_L)
    # house body (cream) with teal door and dark window
    d.rectangle(p(30, 70, 98, 104), fill=CREAM)
    d.rectangle(p(48, 82, 62, 104), fill=(0x3e, 0x8e, 0x86))
    d.rectangle(p(70, 80, 84, 94), fill=TEAL_D)
    # main gable roof (sambal red) + warm inner face
    d.polygon([(14 * u, 70 * u), (64 * u, 34 * u), (114 * u, 70 * u)], fill=SAMBAL)
    d.polygon([(34 * u, 70 * u), (64 * u, 48 * u), (94 * u, 70 * u)], fill=(0xc9, 0x6a, 0x2c))
    # soften edges and downsample
    im = im.resize((size, size), Image.LANCZOS)
    return im


def rounded_paste(canvas, img, xy, radius, border=None, border_w=0, shadow=True):
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    if shadow:
        sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        sh.paste(Image.new("RGBA", (w + border_w * 2, h + border_w * 2), (0, 0, 0, 150)), (xy[0] - border_w, xy[1] - border_w + 10))
        sh = sh.filter(ImageFilter.GaussianBlur(14))
        canvas.alpha_composite(sh)
    if border:
        bimg = Image.new("RGBA", (w + border_w * 2, h + border_w * 2), (0, 0, 0, 0))
        bmask = Image.new("L", bimg.size, 0)
        ImageDraw.Draw(bmask).rounded_rectangle([0, 0, bimg.size[0] - 1, bimg.size[1] - 1], radius=radius + border_w, fill=255)
        bimg.paste(Image.new("RGBA", bimg.size, border + (255,)), (0, 0))
        canvas.paste(bimg, (xy[0] - border_w, xy[1] - border_w), bmask)
    layer = img.convert("RGBA")
    canvas.paste(layer, xy, mask)


def draw_feature(screenshot_path):
    W, H = 1024, 500
    SS = 2
    w, h = W * SS, H * SS
    im = Image.new("RGBA", (w, h), TEAL_DD + (255,))
    d = ImageDraw.Draw(im)
    # banded overcast-morning sky
    top = (0x16, 0x33, 0x31)
    bot = (0x3d, 0x6b, 0x66)
    bands = 18
    for i in range(bands):
        f = i / (bands - 1)
        c = tuple(int(top[k] + (bot[k] - top[k]) * f) for k in range(3))
        d.rectangle([0, int(h * 0.80 * i / bands), w, int(h * 0.80 * (i + 1) / bands) + 1], fill=c)
    # sun with soft glow
    sx, sy, sr = int(w * 0.79), int(h * 0.27), int(h * 0.115)
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for k, a in [(3.0, 26), (2.1, 44), (1.45, 70)]:
        r = int(sr * k)
        gd.ellipse([sx - r, sy - r, sx + r, sy + r], fill=CURRY + (a,))
    glow = glow.filter(ImageFilter.GaussianBlur(18 * SS))
    im.alpha_composite(glow)
    d = ImageDraw.Draw(im)
    d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(0xf7, 0xd9, 0x8a))
    # distant hills
    d.polygon([(0, int(h * 0.74)), (int(w * 0.14), int(h * 0.58)), (int(w * 0.30), int(h * 0.70)), (int(w * 0.46), int(h * 0.56)),
               (int(w * 0.64), int(h * 0.69)), (int(w * 0.84), int(h * 0.57)), (w, int(h * 0.68)), (w, h), (0, h)], fill=(0x2c, 0x54, 0x50))
    # paddy bands
    for i in range(5):
        y0 = h * (0.74 + i * 0.055)
        col = tuple(int(a + (b - a) * (i / 4.0)) for a, b in zip((0xc9, 0xa2, 0x3a), (0x2e, 0x58, 0x33)))
        d.polygon([(0, y0), (w, y0 - 16 * SS + i * 3 * SS), (w, y0 + h * 0.07), (0, y0 + h * 0.07)], fill=col)

    # left text block
    x0 = int(w * 0.062)
    kicker = "SIMULASI KEHIDUPAN KAMPUNG · KEDAH"
    fk = font(FONT_BOLD, 17 * SS)
    d.text((x0 + 2 * SS, int(h * 0.135) + 2 * SS), kicker, font=fk, fill=(0, 0, 0, 120))
    d.text((x0, int(h * 0.135)), kicker, font=fk, fill=CURRY)
    f_title = font(FONT_ROUND, 92 * SS)
    ty = int(h * 0.165)
    d.text((x0 + 3 * SS, ty + 4 * SS), "JANJI", font=f_title, fill=(8, 16, 15, 140))
    d.text((x0, ty), "JANJI", font=f_title, fill=CREAM)
    ty2 = ty + 88 * SS
    d.text((x0 + 3 * SS, ty2 + 4 * SS), "KAMPUNG", font=f_title, fill=(8, 16, 15, 140))
    d.text((x0, ty2), "KAMPUNG", font=f_title, fill=CURRY)
    # tagline
    ft = font(FONT_REG, 19 * SS)
    tag1 = "Satu pagi selepas hujan. Satu janji yang Mat"
    tag2 = "sendiri pilih untuk pegang."
    tly = ty2 + 112 * SS
    d.text((x0 + 2 * SS, tly + 2 * SS), tag1, font=ft, fill=(0, 0, 0, 130))
    d.text((x0, tly), tag1, font=ft, fill=CREAM)
    d.text((x0 + 2 * SS, tly + 26 * SS + 2 * SS), tag2, font=ft, fill=(0, 0, 0, 130))
    d.text((x0, tly + 26 * SS), tag2, font=ft, fill=CREAM)
    # feature chips
    chips = ["Luar talian", "Bahasa Melayu", "Tanpa iklan"]
    fc = font(FONT_BOLD, 15 * SS)
    cx = x0
    cy = int(h * 0.845)
    for c in chips:
        tw = d.textlength(c, font=fc)
        pad = 14 * SS
        d.rounded_rectangle([cx, cy, cx + tw + pad * 2, cy + 32 * SS], radius=16 * SS, fill=(0x10, 0x25, 0x23, 235), outline=CURRY + (220,), width=max(2, int(1.5 * SS)))
        d.text((cx + pad, cy + 7 * SS), c, font=fc, fill=CREAM)
        cx += int(tw + pad * 2 + 10 * SS)

    # right: real gameplay screenshot in a cream-bordered frame
    shot = Image.open(screenshot_path).convert("RGBA")
    sw = int(w * 0.405)
    sh = int(sw * shot.size[1] / shot.size[0])
    shot = shot.resize((sw, sh), Image.LANCZOS)
    px = int(w * 0.56)
    py = int(h * 0.50 - sh * 0.5)
    rounded_paste(im, shot, (px, py), radius=20 * SS, border=CREAM, border_w=5 * SS, shadow=True)

    im = im.convert("RGB").resize((W, H), Image.LANCZOS)
    return im


SCREENSHOTS = [
    ("02_start.png", "01_mula_di_rumah.png"),
    ("07_zaleha_choices.png", "02_bisik_warung_janji.png"),
    ("16_lan_choices.png", "03_lan_di_titi.png"),
    ("24_fishing_tension_mid.png", "04_mancing_di_parit.png"),
    ("52_bendang.png", "05_bendang_dan_tali_air.png"),
    ("71_rubber_overlay.png", "06_menoreh_getah.png"),
    ("86_harvest_carry.png", "07_tuai_padi_kak_suri.png"),
    ("56_pasar_malam.png", "08_pasar_malam.png"),
]


def main():
    tour_dir = "/tmp/jk_tour"
    if "--tour-dir" in sys.argv:
        tour_dir = sys.argv[sys.argv.index("--tour-dir") + 1]
    os.makedirs(os.path.join(OUT, "screenshots", "phone"), exist_ok=True)
    icon = draw_icon(512)
    icon.save(os.path.join(OUT, "icon_512.png"), "PNG")
    print("wrote", os.path.join(OUT, "icon_512.png"), icon.size, icon.mode)
    src_shot = os.path.join(tour_dir, "02_start.png")
    if not os.path.exists(src_shot):
        src_shot = os.path.join(ROOT, "docs", "screenshots", "02_start.png")
    fg = draw_feature(src_shot)
    fg.save(os.path.join(OUT, "feature_graphic_1024x500.png"), "PNG")
    print("wrote", os.path.join(OUT, "feature_graphic_1024x500.png"), fg.size, fg.mode)
    copied = 0
    for src, dst in SCREENSHOTS:
        p = os.path.join(tour_dir, src)
        if not os.path.exists(p):
            p = os.path.join(ROOT, "docs", "screenshots", src)
        if os.path.exists(p):
            im = Image.open(p).convert("RGB")
            # Play phone screenshots: 16:9, 320..3840 px. Keep the real 1280x720 capture untouched.
            im.save(os.path.join(OUT, "screenshots", "phone", dst), "PNG")
            copied += 1
        else:
            print("missing", p)
    print("copied screenshots:", copied)


if __name__ == "__main__":
    main()
