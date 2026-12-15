"""Draws the Google Play listing graphics from the same mark as the launcher icon.

Run from the project root:  python tool/make_store_graphics.py
Writes:
  store/icon-512.png             Play app icon, 512x512, opaque (Play rounds the corners itself)
  store/feature-graphic.png      Play feature graphic, 1024x500, opaque
"""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from make_icon import mark, NAVY, BLUE

OUT = 'store'
FONT = 'assets/fonts/Inter-{}.ttf'
WHITE = (255, 255, 255)
INDIGO = (79, 70, 229)  # app primary


def font(weight, size):
    return ImageFont.truetype(FONT.format(weight), size)


def icon(size=512):
    """The launcher icon as a square: white background, the mark's visible 72 of 108 units."""
    n = round(size * 108 / 72)
    m = mark(n)
    off = (n - size) // 2
    out = Image.new('RGBA', (size, size), WHITE + (255,))
    out.alpha_composite(m.crop((off, off, off + size, off + size)))
    return out.convert('RGB')


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def tracked(draw, xy, text, fnt, fill, tracking):
    """Text with extra letter spacing; returns the width drawn."""
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=fnt, fill=fill)
        x += draw.textlength(ch, font=fnt) + tracking
    return x - tracking - xy[0]


def feature(w=1024, h=500):
    S = 2  # supersample
    W, H = w * S, h * S
    deep = (7, 22, 64)

    # Diagonal gradient: deep navy (left) to brand blue / indigo (right).
    bg = Image.new('RGB', (W, H))
    px = bg.load()
    for y in range(H):
        for x in range(0, W):
            t = min(1.0, max(0.0, (x / W) * 0.8 + (y / H) * 0.2))
            c = lerp(deep, NAVY, t / 0.45) if t < 0.45 else lerp(NAVY, BLUE, (t - 0.45) / 0.55)
            px[x, y] = lerp(c, INDIGO, max(0.0, t - 0.75) * 0.6)
    img = bg.convert('RGBA')

    # Soft glow behind the icon tile.
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((60 * S, 40 * S, 460 * S, 460 * S), fill=(0, 176, 255, 70))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(70 * S)))

    # Orbit arc, the motif of the web logo.
    arc = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ad = ImageDraw.Draw(arc)
    ad.ellipse((-260 * S, 150 * S, 1240 * S, 760 * S), outline=(255, 255, 255, 38), width=3 * S)
    ad.ellipse((520 * S, -380 * S, 1500 * S, 330 * S), outline=(255, 255, 255, 26), width=2 * S)
    img.alpha_composite(arc)

    # Large faint N on the right edge for depth.
    ghost = mark(760 * S)
    alpha = ghost.getchannel('A').point(lambda a: a * 0.10)
    ghost = Image.new('RGBA', ghost.size, WHITE + (0,))
    ghost.putalpha(alpha)
    img.alpha_composite(ghost, (W - 520 * S, (H - ghost.height) // 2 + 40 * S))

    # Icon tile: white rounded square with a soft shadow.
    tile = 196 * S
    tx, ty = 92 * S, (H - tile) // 2
    shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((tx, ty + 14 * S, tx + tile, ty + tile + 14 * S), radius=46 * S, fill=(0, 8, 30, 120))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(18 * S)))
    t = Image.new('RGBA', (tile, tile), (0, 0, 0, 0))
    mask = Image.new('L', (tile, tile), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, tile - 1, tile - 1), radius=46 * S, fill=255)
    t.paste(icon(tile).convert('RGBA'), (0, 0), mask)
    img.alpha_composite(t, (tx, ty))

    # Wordmark, tagline and modules.
    d = ImageDraw.Draw(img)
    x = tx + tile + 56 * S
    tracked(d, (x, 118 * S), 'NEXORA', font('Bold', 84 * S), WHITE, 6 * S)
    d.text((x + 3 * S, 222 * S), 'by BondByte', font=font('Medium', 22 * S), fill=(190, 210, 255))
    d.text((x, 268 * S), 'ERP + HRMS for your business,', font=font('SemiBold', 33 * S), fill=WHITE)
    d.text((x, 310 * S), 'right in your pocket.', font=font('SemiBold', 33 * S), fill=WHITE)

    cx, cy = x, 376 * S
    cf = font('Medium', 18 * S)
    for label in ['Sales', 'Stock', 'Approvals', 'Payroll', 'Self-service']:
        tw = d.textlength(label, font=cf)
        box = (cx, cy, cx + tw + 32 * S, cy + 38 * S)
        chip = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(chip).rounded_rectangle(box, radius=19 * S, fill=(255, 255, 255, 34), outline=(255, 255, 255, 70), width=S)
        img.alpha_composite(chip)
        d = ImageDraw.Draw(img)
        d.text((cx + 16 * S, cy + 8 * S), label, font=cf, fill=WHITE)
        cx = box[2] + 10 * S

    return img.resize((w, h), Image.LANCZOS).convert('RGB')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    icon().save(f'{OUT}/icon-512.png', optimize=True)
    feature().save(f'{OUT}/feature-graphic.png', optimize=True)
    for f in ('icon-512.png', 'feature-graphic.png'):
        p = f'{OUT}/{f}'
        im = Image.open(p)
        print(p, im.size, im.mode, f'{os.path.getsize(p) / 1024:.0f} KB')
