"""Draws the NEXORA mark (the slanted N) on transparency.

Run from the project root:  python tool/make_icon.py [preview_dir]
Writes the Android adaptive-icon foreground and legacy icon per density, and
assets/brand/nexora_mark.png. (The splash logo is drawn in Flutter:
lib/shared/components/animated_mark.dart.) The mark follows the web favicon's
motif (the N, without the orbit ring), redrawn as clean shapes for a
white icon background.
"""
import os, sys
from PIL import Image, ImageDraw

NAVY = (11, 37, 99)        # left pillar, ring
BLUE = (21, 88, 230)       # right pillar
SKY_TOP = (0, 176, 255)    # ribbon gradient start
SKY_BOT = (30, 80, 235)    # ribbon gradient end
K = 0.90  # mark scale inside the 108-unit canvas (leaves white space like system icons)

def lerp(a, b, t): return tuple(round(a[i] + (b[i]-a[i])*t) for i in range(3))

def mark(size):
    """The N on a transparent `size`×`size` canvas, in 108-unit space."""
    S = 4  # supersample for smooth edges
    W = size * S
    u = W / 108.0
    T = lambda v: 54 + (v - 54) * K
    P = lambda pts: [(T(x)*u, T(y)*u) for x, y in pts]
    img = Image.new('RGBA', (W, W), (0, 0, 0, 0))

    d = ImageDraw.Draw(img)
    # Slanted N: left pillar, ribbon (gradient), right pillar.
    left = P([(28, 74), (37.5, 74), (45.5, 34), (36, 34)])
    right = P([(62.5, 74), (72, 74), (80, 34), (70.5, 34)])
    ribbon = P([(36, 34), (46.5, 34), (72, 74), (61.5, 74)])
    d.polygon(left, fill=NAVY + (255,))
    grad = Image.new('RGBA', (W, W))
    gd = ImageDraw.Draw(grad)
    for y in range(W):
        gd.line([(0, y), (W, y)], fill=lerp(SKY_TOP, SKY_BOT, y / W) + (255,))
    m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).polygon(ribbon, fill=255)
    img.paste(grad, (0, 0), m)
    d.polygon(right, fill=BLUE + (255,))

    return img.resize((size, size), Image.LANCZOS)

if __name__ == '__main__':
    res = 'android/app/src/main/res'
    for dpi, f in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
        n = round(108*f)
        mark(n).save(f'{res}/drawable-{dpi}/ic_launcher_foreground.png', optimize=True)
        # Legacy (pre-adaptive) icon: white circle + mark.
        leg = round(48*f)
        c = Image.new('RGBA', (leg, leg), (0, 0, 0, 0))
        ImageDraw.Draw(c).ellipse((0, 0, leg-1, leg-1), fill=(255, 255, 255, 255))
        mk = mark(round(leg*108/72)).crop((round(leg*18/72),)*2 + (round(leg*18/72)+leg,)*2)
        c.alpha_composite(mk)
        c.save(f'{res}/mipmap-{dpi}/ic_launcher.png', optimize=True)
    big = mark(1024)
    big.crop((180, 180, 844, 844)).resize((512, 512), Image.LANCZOS).save('assets/brand/nexora_mark.png', optimize=True)

    if len(sys.argv) > 1:
        n = 432
        fg = mark(n)
        out = Image.new('RGBA', (n*2 + 260, n), (196, 200, 212, 255))
        r = n*36/108
        for i, kind in enumerate(['circle', 'squircle']):
            icon = Image.alpha_composite(Image.new('RGBA', (n, n), (255, 255, 255, 255)), fg)
            mm = Image.new('L', (n, n), 0)
            dd = ImageDraw.Draw(mm)
            box = (n/2-r, n/2-r, n/2+r, n/2+r)
            dd.ellipse(box, fill=255) if kind == 'circle' else dd.rounded_rectangle(box, radius=r*0.45, fill=255)
            out.paste(icon, (i*(n+40), 0), mm)
        small = Image.alpha_composite(Image.new('RGBA', (n, n), (255, 255, 255, 255)), fg)
        mm = Image.new('L', (n, n), 0); ImageDraw.Draw(mm).ellipse((n/2-r, n/2-r, n/2+r, n/2+r), fill=255)
        small.putalpha(mm); small = small.resize((150, 150), Image.LANCZOS)
        out.paste(small, (2*n + 90, (n-150)//2), small)
        out.save(os.path.join(sys.argv[1], 'white_icon_preview.png'))
    print('ok')
