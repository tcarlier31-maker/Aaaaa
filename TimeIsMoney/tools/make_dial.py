"""Génère le fond du cadran (resources/drawables/dial.png), l'icône et un aperçu.
Usage : python3 tools/make_dial.py   (depuis le dossier TimeIsMoney)
"""
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

random.seed(7)
S = 4                     # sur-échantillonnage pour un rendu lisse
N = 390
W = N * S
C = W / 2
SERIF = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"

def polar(a, r, p=0.0):
    a = math.radians(a)
    return (C + math.sin(a) * r + math.cos(a) * p, C - math.cos(a) * r + math.sin(a) * p)

# ---------- Fond papier blanc cassé ----------
def paper():
    base = Image.new("RGB", (W, W), (236, 234, 229))
    noise = Image.effect_noise((W // 2, W // 2), 10).resize((W, W)).filter(ImageFilter.GaussianBlur(2))
    noise = noise.point(lambda v: 128 + (v - 128) * 0.5)
    tex = Image.merge("RGB", [noise] * 3)
    base = ImageChops.overlay(base, tex)
    # léger assombrissement vers le bord
    vig = Image.new("L", (W, W), 0)
    ImageDraw.Draw(vig).ellipse([W * .08, W * .08, W * .92, W * .92], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(W * .08))
    dark = Image.new("RGB", (W, W), (205, 202, 196))
    return Image.composite(base, dark, vig)

# ---------- Carré central à coins arrondis, rail chemin de fer ----------
def square(img):
    d = ImageDraw.Draw(img)
    col = (70, 70, 70)
    ho, hi = 104 * S, 95 * S
    d.rounded_rectangle([C - ho, C - ho, C + ho, C + ho], 14 * S, outline=col, width=int(1.6 * S))
    d.rounded_rectangle([C - hi, C - hi, C + hi, C + hi], 10 * S, outline=col, width=int(1.2 * S))
    for m in range(60):
        a = m * 6
        k = max(abs(math.sin(math.radians(a))), abs(math.cos(math.radians(a))))
        if k < 0.93:               # pas de traits dans les coins arrondis
            continue
        d.line([polar(a, hi / k), polar(a, ho / k)], fill=col, width=int(1 * S))

# ---------- Chiffres romains serif, rayonnants ----------
NUMS = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

def numerals(img):
    font = ImageFont.truetype(SERIF, 54 * S)
    for i, t in enumerate(NUMS):
        box = font.getbbox(t)
        w, h = box[2] - box[0], box[3] - box[1]
        g = Image.new("L", (w + 8 * S, h + 8 * S), 0)
        ImageDraw.Draw(g).text((4 * S - box[0], 4 * S - box[1]), t, font=font, fill=255)
        g = g.resize((int(g.width * 0.78), g.height))          # police condensée
        g = g.rotate(-i * 30, resample=Image.BICUBIC, expand=True)
        cx, cy = polar(i * 30, 154 * S)
        pos = (int(cx - g.width / 2), int(cy - g.height / 2))
        shadow = Image.new("RGB", g.size, (150, 148, 144))
        img.paste(shadow, (pos[0] + S, pos[1] + S), g.point(lambda v: v * 0.5))
        img.paste(Image.new("RGB", g.size, (14, 14, 14)), pos, g)

# ---------- Tag "TIME IS MONEY" à la bombe ----------
G = {
    "T": [[0, 1, 5, 0.6, 11, 0], [5.5, 0.6, 5.3, 8, 5, 14]],
    "I": [[2.5, 0, 2.8, 7, 2.5, 14]],
    "M": [[0.2, 14, 0.4, 6, 0.8, 0.3, 5, 8.5, 9.2, 0.3, 9.7, 7, 10, 14]],
    "E": [[9.5, 0.4, 1.2, 0.5, 1, 7, 1.2, 13.6, 10, 13.5], [1.2, 7, 8, 6.8]],
    "1": [[0, 0.6, 4.3, 0.3, 8.5, 0.3], [4.3, 0.3, 4.4, 7, 4.2, 13.6], [0, 13.8, 4.2, 13.6, 8.5, 13.5]],
    "S": [[9.6, 2.2, 7, 0.2, 3, 0.2, 0.6, 2.8, 1.8, 6, 8.2, 7.8, 10, 10.8, 7.8, 13.8, 3, 14, 0, 11.8]],
    "O": [[5.5, 0, 1.8, 1.2, 0.2, 7, 1.6, 12.8, 5, 14, 8.6, 12.8, 10, 7, 8.6, 1.4, 5.5, 0]],
    "N": [[0.3, 14, 0.2, 7, 0.4, 0, 5, 7, 9.6, 14, 9.7, 7, 9.8, 0]],
    "Y": [[0, 0, 2.6, 4.6, 5, 7.6, 7.6, 4.4, 10, 0], [5, 7.6, 5, 11, 5, 14]],
}
ADV = {"I": 5.5, "1": 8.5}
# coulures : (index lettre, x, longueur) en unités de grille
DRIPS = {"TIME": [(2, 9.7, 5), (3, 1.0, 3)], "1S": [(0, 4.2, 6), (1, 0.4, 2.5)],
         "MONEY": [(0, 0.3, 4), (2, 9.8, 7), (3, 1.2, 3), (4, 5.0, 6)]}

def chaikin(p, n=3):
    for _ in range(n):
        if len(p) < 3:
            return p
        q = [p[0]]
        for a, b in zip(p, p[1:]):
            q += [(.75 * a[0] + .25 * b[0], .75 * a[1] + .25 * b[1]), (.25 * a[0] + .75 * b[0], .25 * a[1] + .75 * b[1])]
        p = q + [p[-1]]
    return p

def word(m, d, txt, width, height, cy, pen, tilt):
    gap = 3.0
    units = sum(ADV.get(c, 11) for c in txt) + gap * (len(txt) - 1)
    kx, ky = width * S / units, height * S / 14
    cs, sn = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    tf = lambda x, y: (C + x * cs - y * sn, C + cy * S + x * sn + y * cs)
    ox = -units / 2
    starts = []
    for c in txt:
        starts.append(ox)
        for st in G[c]:
            pts = [tf((ox + st[j]) * kx, (st[j + 1] - 7) * ky) for j in range(0, len(st), 2)]
            pts = chaikin(pts)
            r = pen * S / 2
            for x, y in pts:
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
            d.line(pts, fill=255, width=int(pen * S))
        ox += ADV.get(c, 11) + gap
    for li, x, ln in DRIPS.get(txt, []):
        x0, y0 = tf((starts[li] + x) * kx, 7 * ky)
        y1 = y0 + ln * ky
        w = pen * S * 0.42
        d.line([(x0, y0 - 2 * S), (x0, y1)], fill=255, width=int(w))
        d.ellipse([x0 - w * .75, y1 - w * .75, x0 + w * .75, y1 + w * .75], fill=255)

def tag(img):
    m = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(m)
    word(m, d, "TIME", 205, 42, -77, 12, -2)
    word(m, d, "1S", 70, 52, -16, 13, 0)
    word(m, d, "MONEY", 216, 46, 67, 12, 1)
    # effet bombe : bords flous + postillons de peinture
    m = m.filter(ImageFilter.GaussianBlur(1.1 * S))
    spr = Image.new("L", (W, W), 0)
    sd = ImageDraw.Draw(spr)
    halo = m.filter(ImageFilter.GaussianBlur(5 * S)).resize((N, N))
    px = halo.load()
    for y in range(N):
        for x in range(N):
            v = px[x, y]
            if 8 < v < 200 and random.random() < v / 4000:
                r = random.uniform(0.3, 0.9) * S
                X, Y = x * S + random.uniform(0, S), y * S + random.uniform(0, S)
                sd.ellipse([X - r, Y - r, X + r, Y + r], fill=230)
    m = ImageChops.lighter(m, spr)
    # légère irrégularité de densité de peinture
    grain = Image.effect_noise((W // 3, W // 3), 40).resize((W, W)).filter(ImageFilter.GaussianBlur(3))
    m = ImageChops.multiply(m, grain.point(lambda v: min(255, 240 + v * 0.06)))
    red = Image.new("RGB", (W, W), (196, 16, 38))
    img.paste(red, (0, 0), m)

def build():
    img = paper()
    square(img)
    numerals(img)
    tag(img)
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, W - 1, W - 1], fill=255)
    out = Image.new("RGB", (W, W), (0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out.resize((N, N), Image.LANCZOS)

# ---------- Aiguilles (uniquement pour l'aperçu ; sur la montre, c'est le code) ----------
def hands_preview(dial, h=10, mi=8, s=35):
    W2 = N * S
    img = dial.resize((W2, W2), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    c = W2 / 2
    def pol(a, r, p=0.0):
        a = math.radians(a)
        return (c + math.sin(a) * r + math.cos(a) * p, c - math.cos(a) * r + math.sin(a) * p)
    def hand(a, L, w):
        out = [pol(a, -14 * S), pol(a, L * .2, w * S), pol(a, L * .78, w * S * .8), pol(a, L)]
        out += [pol(a, L * .78, -w * S * .8), pol(a, L * .2, -w * S)]
        sh = [(x + 3 * S, y + 4 * S) for x, y in out]
        d.polygon(sh, fill=(150, 148, 144))
        d.polygon(out, fill=(200, 204, 210), outline=(70, 74, 80), width=int(1.2 * S))
        lume = [pol(a, L * .26, w * S * .45), pol(a, L * .76, w * S * .38), pol(a, L * .86), pol(a, L * .76, -w * S * .38), pol(a, L * .26, -w * S * .45)]
        d.polygon(lume, fill=(250, 250, 248))
    hand(h * 30 + mi * .5, 102 * S, 6)
    hand(mi * 6 + s * .1, 160 * S, 5)
    a = s * 6
    d.line([pol(a, -32 * S), pol(a, 176 * S)], fill=(110, 112, 116), width=int(1.6 * S))
    for r, col in ((8, (90, 94, 100)), (6, (205, 208, 213)), (2, (120, 122, 126))):
        d.ellipse([c - r * S, c - r * S, c + r * S, c + r * S], fill=col)
    return img.resize((N, N), Image.LANCZOS)

if __name__ == "__main__":
    dial = build()
    dial.save("resources/drawables/dial.png")
    hands_preview(dial).save("preview.png")
    dial.resize((70, 70), Image.LANCZOS).save("resources/drawables/launcher_icon.png")
