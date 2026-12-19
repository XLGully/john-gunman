"""Paints src/paint.png, the worn olive paint job build_crates.py wraps round the steroid crate.
usage: python godot/art/crates/paint_crate.py      (needs Pillow)
1000 px = 1 m. Regions (x, y, w, h): front/back, sides, lid, inside. Keep in step with ATLAS in build_crates.py.
"""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '../../ui/hud_art/Audiowide-Regular.ttf')
FRONT, SIDE, TOP, INSIDE = (0, 0, 1000, 560), (1000, 0, 600, 560), (0, 560, 1000, 600), (1000, 560, 600, 600)
OLIVE, DARK, CREAM, YELLOW, INK = (116, 122, 74), (44, 48, 30), (214, 204, 142), (214, 186, 78), (24, 25, 18)
random.seed(47)


def noise(w, h, cell):
    n = Image.effect_noise((max(2, w // cell), max(2, h // cell)), 90)
    return n.resize((w, h), Image.BICUBIC)


def olive(w, h, base=OLIVE):
    im = Image.new('RGB', (w, h), base)
    for cell, k in ((90, 0.22), (22, 0.16), (3, 0.1)):
        g = noise(w, h, cell).point(lambda v, k=k: int(255 * (1 - k) + (v - 128) * k))
        im = ImageChops.multiply(im, Image.merge('RGB', (g, g, g)))
    return im


def stencil(d, xy, text, size, fill=CREAM, anchor='lm'):
    f = ImageFont.truetype(FONT, size)
    d.text(xy, text, font=f, fill=fill, anchor=anchor)


def worn(im, art, amount=185):
    """Lay painted art on the crate, flaked off where the noise is high."""
    flake = noise(*im.size, 5).point(lambda v: 0 if v > amount + 25 else 255)
    scuff = noise(*im.size, 26).point(lambda v: 255 if v < amount + 5 else 150)
    a = ImageChops.multiply(art.getchannel('A'), ImageChops.multiply(flake, scuff))
    im.paste(art.convert('RGB'), (0, 0), a)


def syringe(d, cx, cy, k, art):
    """Pictogram, tilted like the one on an ammo box."""
    s = Image.new('RGBA', (int(260 * k), int(260 * k)), (0, 0, 0, 0))
    q = ImageDraw.Draw(s)
    r = lambda x0, y0, x1, y1, c=INK: q.rectangle([v * k for v in (x0, y0, x1, y1)], fill=c)
    r(118, 10, 142, 44); r(96, 6, 164, 20); r(84, 60, 176, 74); r(122, 44, 138, 70)
    r(98, 74, 162, 184)
    for y in (96, 118, 140, 162):
        r(98, y, 128, y + 7, CREAM)
    r(112, 184, 148, 200); r(126, 200, 134, 252)
    s = s.rotate(38, Image.BICUBIC)
    art.alpha_composite(s, (int(cx - s.width / 2), int(cy - s.height / 2)))


def plate(art, cx, cy, size):
    d = ImageDraw.Draw(art)
    h = size / 2
    d.rounded_rectangle([cx - h, cy - h, cx + h, cy + h], size * 0.14, fill=INK)
    d.rounded_rectangle([cx - h * .92, cy - h * .92, cx + h * .92, cy + h * .92], size * 0.12, fill=CREAM)
    syringe(d, cx, cy, size / 290, art)


def band(d, w, y, h):
    """Yellow band with black hazard slashes at the corners."""
    d.rectangle([0, y, w, y + h], fill=YELLOW)
    for x0, x1 in ((0, 150), (w - 150, w)):
        for x in range(x0 - h, x1, 44):
            p = [(x, y + h), (x + 22, y + h), (x + 22 + h, y), (x + h, y)]
            d.polygon([(min(max(a, x0), x1), b) for a, b in p], fill=INK)


def scratches(im, n):
    d = ImageDraw.Draw(im)
    w, h = im.size
    for _ in range(n):
        x, y, l = random.randrange(w), random.randrange(h), random.randrange(8, 70)
        dx = random.choice((-1, 1)) * l
        d.line([x, y, x + dx, y + random.randrange(-18, 18)], fill=random.choice(((128, 132, 92), (54, 56, 36), (150, 148, 120))), width=random.choice((1, 1, 2)))


def edges(im):
    """Bare metal rubbed through along the edges, grime at the foot."""
    w, h = im.size
    m = Image.new('L', (w, h), 255)
    ImageDraw.Draw(m).rectangle([9, 9, w - 10, h - 10], fill=0)
    m = ImageChops.multiply(m.filter(ImageFilter.GaussianBlur(5)), noise(w, h, 7).point(lambda v: 255 if v > 150 else 40))
    im.paste((150, 150, 128), (0, 0), m)
    g = Image.linear_gradient('L').resize((w, h)).point(lambda v: max(0, v - 170))
    im.paste((30, 30, 20), (0, 0), g)


def face(box, draw, n=60):
    im = olive(box[2], box[3])
    art = Image.new('RGBA', im.size, (0, 0, 0, 0))
    draw(art, ImageDraw.Draw(art))
    worn(im, art)
    scratches(im, n)
    edges(im)
    return im


def front(art, d):
    band(d, 1000, 300, 74)
    plate(art, 500, 290, 250)
    stencil(d, (500, 446), 'HUMAN USE ONLY', 21, anchor='mm')
    stencil(d, (500, 478), 'ANBL-137  24 DOSES', 16, anchor='mm')
    stencil(d, (205, 200), 'STEROIDS', 38, anchor='mm')
    stencil(d, (205, 240), 'LOT 47-B', 20, anchor='mm')
    stencil(d, (795, 198), 'THIS END', 24, anchor='mm')
    stencil(d, (795, 236), 'PUMPED', 38, anchor='mm')


def side(art, d):
    band(d, 600, 300, 74)
    plate(art, 160, 250, 170)
    x = 330
    while x < 520:
        w = random.choice((3, 3, 5, 8))
        d.rectangle([x, 400, x + w, 470], fill=CREAM)
        x += w + random.choice((3, 4, 7))
    stencil(d, (330, 490), '4 700137 470001', 18)
    stencil(d, (80, 420), 'KEEP DRY', 26)
    stencil(d, (80, 454), 'KEEP HUGE', 26)


def top(art, d):
    d.rectangle([0, 262, 1000, 338], fill=YELLOW)
    plate(art, 500, 300, 300)
    stencil(d, (165, 218), 'STEROIDS', 40, anchor='mm')
    stencil(d, (835, 382), 'STEROIDS', 40, anchor='mm')


out = Image.new('RGB', (1600, 1160), OLIVE)
for box, fn in ((FRONT, front), (SIDE, side), (TOP, top)):
    out.paste(face(box, fn), box[:2])
ins = olive(INSIDE[2], INSIDE[3], DARK)
scratches(ins, 25)
out.paste(ins, INSIDE[:2])
out.save(os.path.join(HERE, 'src/paint.png'))
