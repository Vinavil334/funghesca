"""Gli sfondi della battaglia classica: art/battle/<terreno>.png, uno per ogni terreno dei dungeon.

Un foglio è largo 640x117: a sinistra lo sfondo intero (320x117), a destra il primo piano trasparente
(320x117) che passa davanti a chi combatte. Il gioco li disegna a scala 2, come la mappa.

Il pavimento è lo stesso disegno di quello che si calpesta in esplorazione (terrain_tiles.py), visto
di sbieco; dietro ogni posto ha la sua scena, ad altezza di fungo. Regole: chi combatte sta coi piedi
attorno alla riga 89, quindi lì dietro (righe 55-85) niente particolari chiari e minuti; sotto ci sono
nomi e barre, quindi il pavimento verso il basso va in ombra; il primo piano sta solo negli angoli.
"""
import math
import random

from PIL import Image

from terrain_tiles import TERRAINS, Patch, clumps, noise, slabs, strand

W, H = 320, 117
EDGE = 74  # dove comincia il pavimento
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

# il gradino più scuro e quello più chiaro di ogni colore, per ombre e fasci di luce
DARKER = {
    "panna": "avena", "avena": "lilla_grigio", "corteccia_chiara": "topina", "lilla_grigio": "topina", "topina": "prugna_chiara",
    "prugna_chiara": "prugna", "prugna": "inchiostro", "inchiostro": "prugna_notte", "prugna_notte": "inchiostro_profondo",
    "inchiostro_profondo": "inchiostro_profondo", "lichene": "germoglio", "germoglio": "felce", "felce": "muschio", "muschio": "muschio_scuro",
    "muschio_scuro": "muschio_profondo", "muschio_profondo": "prugna_notte", "nocciola": "corteccia", "corteccia": "humus",
    "humus": "prugna_notte", "lucciola": "miele", "miele": "miele_scuro", "miele_scuro": "ambra", "ambra": "corteccia",
    "corallo": "rosa_canina", "rosa_canina": "amanita_scura", "amanita_scura": "ruggine", "ruggine": "humus", "rosa_pallido": "topina",
    "rugiada": "stagno", "stagno": "stagno_notte", "stagno_notte": "inchiostro", "biglietto": "corteccia_chiara",
}
LIGHTER = {
    "inchiostro_profondo": "prugna_notte", "prugna_notte": "inchiostro", "inchiostro": "prugna", "prugna": "prugna_chiara",
    "prugna_chiara": "topina", "muschio_profondo": "muschio_scuro", "muschio_scuro": "muschio", "muschio": "felce", "felce": "germoglio",
    "humus": "corteccia", "corteccia": "nocciola", "nocciola": "corteccia_chiara", "stagno_notte": "stagno", "stagno": "rugiada",
    "ruggine": "amanita_scura", "ambra": "miele_scuro",
}

# troppo chiari per stare sotto le scritte
SPECKS = {"panna", "avena", "lilla_grigio", "corteccia_chiara", "topina", "lucciola", "miele", "miele_scuro", "lichene", "germoglio", "felce", "rugiada"}


# ---------------------------------------------------------------- strumenti

class Scene(Patch):
    """Un quadro: come una toppa, ma quello che esce dal bordo si perde. Senza fondo è trasparente."""

    def __init__(self, base=None):
        super().__init__(base, W, H)
        if base is None:
            self.cells = {}

    def put(self, x, y, color):
        x, y = int(x), int(y)
        if color and 0 <= x < W and 0 <= y < H:
            self.cells[(x, y)] = color

    def get(self, x, y):
        return self.cells.get((int(x), int(y)))

    def shift(self, x, y, table):
        c = self.get(x, y)
        if c:
            self.put(x, y, table.get(c, c))


def threshold(x, y):
    return (BAYER[y % 4][x % 4] + 0.5) / 16


def blend(p, value, colors, box=(0, 0, W, H)):
    """Passaggi a retino tra i colori: value(x, y) da 0 (il primo) a 1 (l'ultimo)."""
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            v = max(0.0, min(0.999, value(x, y))) * (len(colors) - 1)
            k = int(v)
            # il retino occupa solo il centro del passaggio: le campiture restano pulite
            p.put(x, y, colors[k + 1] if (v - k - 0.5) * 2.2 + 0.5 > threshold(x, y) else colors[k])


def sky(p, colors, bottom=EDGE):
    blend(p, lambda x, y: y / bottom, colors, (0, 0, W, bottom + 4))


def glow(cx, cy, rx, ry):
    return lambda x, y: 1 - math.hypot((x - cx) / rx, (y - cy) / ry)


def shaft(p, x, width, lean, bottom):
    """Un fascio di luce: schiarisce a retino quello che attraversa."""
    for y in range(bottom):
        fade = 0.62 - 0.4 * y / bottom
        for i in range(width + y // 5):
            if threshold(x + i, y) < fade:
                p.shift(x + i + int(y * lean), y, LIGHTER)


def mist(p, rnd, y0, height, color, density=0.6):
    """Un banco di nebbia: strisce lunghe a retino, più fitte al centro."""
    flow = noise(rnd, 40, W, 40)
    for y in range(y0, y0 + height):
        k = 1 - abs((y - y0) / height * 2 - 1)
        for x in range(W):
            if flow(x, y * 3) * 0.7 + k * 0.6 - (1 - density) > threshold(x, y) * 0.9:
                p.put(x, y, color)


def ridge(p, rnd, y, amp, step, color, rim=None, bottom=EDGE + 6):
    """Il profilo di una collina o di una macchia lontana."""
    a, b = noise(rnd, step, W, 8), noise(rnd, 8, W, 8)
    for x in range(W):
        top = round(y - a(x, 0) * amp - b(x, 0) * amp * 0.2)
        for yy in range(top, bottom):
            p.put(x, yy, rim if rim and yy == top else color)


def trunk(p, rnd, x, w, colors, top=0, bottom=EDGE + 4, flare=0.6, bark=True, lean=0.0):
    """Un tronco tondo: luce a sinistra, ombra a destra, le placche della corteccia e il piede largo."""
    hi, mid, lo, line = colors
    wave, grain = noise(rnd, 16, W, 128), noise(rnd, 4, W, 128)
    for y in range(top, bottom):
        spread = flare * w * max(0.0, 1 - (bottom - y) / (w * 0.9 + 6)) ** 2.2
        sway = (wave(5, y) - 0.5) * w * 0.12 + lean * (bottom - y)
        a, b = x - w / 2 - spread + sway, x + w / 2 + spread * 0.9 + sway
        for xx in range(round(a), round(b) + 1):
            t = (xx - a) / max(1.0, b - a)
            c = hi if t < 0.2 + wave(xx, y) * 0.1 else mid if t < 0.68 + (wave(xx + 40, y) - 0.5) * 0.22 else lo
            if bark:
                rib = grain(xx * 1.4 + wave(xx, y) * 5, y * 0.24)
                if rib < 0.27:
                    c = DARKER[c] if c != lo else line
                elif rib > 0.8 and t < 0.6:
                    c = hi
            p.put(xx, y, line if xx in (round(a), round(b)) else c)


def moss(p, rnd, x0, x1, y, depth, colors, only=None):
    """Muschio che copre un piede o un bordo e cola in basso (`only`: solo sopra questi colori)."""
    lo, mid, hi = colors
    w = noise(rnd, 6, W, 6)
    for x in range(x0, x1):
        k = 1 - abs((x - x0) / max(1, x1 - x0) * 2 - 1) ** 3
        d = round(depth * k * (0.35 + w(x, 0) * 0.9))
        for i in range(d):
            if only and p.get(x, y + i) not in only:
                continue
            p.put(x, y + i, hi if i == 0 and w(x, 3) > 0.35 else lo if i >= d - 1 else mid)


def mushroom(p, cx, base, r, height, cap, stem, dots=None, flat=0.62, tilt=0):
    """Un fungo grande visto da sotto in su: cappello con la luce a sinistra, lamelle, gambo.
    cap = (luce, medio, ombra, linea), stem = (luce, medio, ombra)."""
    top = base - height
    sw = max(2, round(r * 0.2))
    for y in range(top, base):
        k = (y - top) / max(1, height)
        half = sw * (0.85 + 0.5 * k * k)
        ox = round(tilt * (1 - k))
        for x in range(round(-half), round(half) + 1):
            p.put(cx + ox + x, y, stem[0] if x < -half * 0.35 else stem[2] if x > half * 0.4 else stem[1])
    hh = r * flat
    for y in range(round(-hh), round(r * 0.2) + 1):
        for x in range(-r, r + 1):
            if y <= 0:
                d = (x / r) ** 2 + (y / hh) ** 2
                inside = d <= 1
            else:
                d = (x / r) ** 2 + (y / (r * 0.2)) ** 2
                inside = d <= 1
            if not inside:
                continue
            if y > 0:
                c = cap[3] if d > 0.8 or abs(x) % 3 == 0 else stem[2]
            else:
                v = x / r * 0.8 + (y / hh) * 0.9 + 0.5
                c = cap[0] if v < -0.32 else cap[2] if v > 0.42 or y > -1.5 else cap[1]
            p.put(cx + tilt + x, top + y, c)
    for (dx, dy, s) in dots or []:
        for yy in range(s):
            for xx in range(s + 1):
                p.put(cx + tilt + round(dx * r) + xx, top - round(dy * hh) + yy, "avena" if dx < 0.2 else "corteccia_chiara")


def blade(p, x, base, length, bend, colors, width=2.2):
    """Un filo d'erba o una canna che si piega: colors = (luce, ombra)."""
    for i in range(length):
        k = i / length
        cx, w = x + bend * k * k, width * (1 - k * 0.85)
        for d in range(max(1, round(w))):
            p.put(round(cx - w / 2) + d, base - i, colors[0] if d == 0 else colors[1])


def fern(p, x, base, size, lean, colors, fronds=5):
    """Una felce: fronde ad arco con le foglioline che si accorciano verso la punta."""
    for f in range(fronds):
        a = -math.pi / 2 + (f - (fronds - 1) / 2) * 0.42 + lean
        length = size * (1 - abs(f - (fronds - 1) / 2) * 0.1)
        px_, py_ = float(x), float(base)
        for i in range(round(length)):
            k = i / length
            aim = a + math.copysign(k * k * 0.9, math.cos(a) or 1)
            px_ += math.cos(aim)
            py_ += math.sin(aim)
            p.put(round(px_), round(py_), colors[1])
            if i % 2 == 0 and i > 2:
                n = max(1, round((1 - k) * size * 0.2))
                for s in (-1, 1):
                    for j in range(1, n + 1):
                        p.put(round(px_ + math.cos(aim + s * 1.1) * j), round(py_ + math.sin(aim + s * 1.1) * j), colors[0] if s * math.cos(a) < 0 or j < n else colors[1])


def leaf(p, x, y, length, angle, colors, fat=0.42, teeth=0):
    """Una foglia grande con la nervatura: colors = (luce, ombra, nervatura)."""
    ca, sa = math.cos(angle), math.sin(angle)
    for yy in range(-length, length + 1):
        for xx in range(-length, length + 1):
            u, v = (xx * ca + yy * sa) / length, (-xx * sa + yy * ca) / length
            if not 0 <= u <= 1:
                continue
            half = fat * math.sin(math.pi * u ** 0.8) * (1 + (0.22 * (((u * teeth) % 1) - 0.5) if teeth else 0))
            if abs(v) <= half:
                p.put(x + xx, y + yy, colors[2] if abs(v) * length < 0.6 or (u * length * 0.8 + abs(v) * length) % 5 < 0.7 and abs(v) < half * 0.8 else colors[0] if v * (1 if ca >= 0 else -1) < 0 else colors[1])


def canopy(p, rnd, depth, colors, size=9, fall=0.5):
    """La chioma che scende dall'alto, a mucchi di foglie: colors = (ombra, medio, luce)."""
    shape = noise(rnd, 32, W, 8)
    rows = []
    for y in range(depth, -size, -max(3, size // 2)):
        for x in range(-4, W + 8, size):
            if y < depth * (1 - fall + shape(x % W, 0) * fall * 1.6) - size * 0.6:
                rows.append((x + rnd.randrange(-3, 4), y + rnd.randrange(-2, 3)))
    for (cx, cy) in rows:
        r = size * (0.7 + rnd.random() * 0.4)
        for y in range(int(-r), int(r) + 1):
            for x in range(int(-r * 1.2), int(r * 1.2) + 1):
                bump = 0.16 * math.sin(math.atan2(y, x) * 6 + cx)
                d = (x / (r * 1.2)) ** 2 + (y / r) ** 2
                if d < 1 + bump:
                    v = (x + y * 1.4) / r
                    p.put(cx + x, cy + y, colors[2] if v < -0.75 and d < 0.8 and (x + y) % 3 else colors[0] if v > 0.5 else colors[1])


def stone(p, cx, base, rx, ry, colors, top=None):
    """Un sasso tondo poggiato: colors = (luce, medio, ombra, linea); top = il colore che ha sopra (muschio, neve)."""
    for y in range(-round(ry) * 2, 1):
        for x in range(-round(rx) - 1, round(rx) + 2):
            d = (x / rx) ** 2 + ((y + ry * 0.8) / (ry * 1.2)) ** 2
            if d <= 1:
                v = x / rx * 0.8 + (y + ry) / ry + 0.16 * math.sin(x * 0.45 + cx) + 0.12 * math.sin(y * 0.8 + x * 0.3)
                c = colors[0] if v < -0.7 else colors[2] if v > 0.3 + 0.5 * threshold(cx + x, base + y) else colors[1]
                if rx > 14 and abs(math.sin(x * 0.13 + cx) * ry * 0.5 + y + ry * 0.55 + math.sin(x * 0.9) * 0.8) < 0.5:
                    c = colors[3]
                if top and (y + ry) / ry < -0.4 + 0.1 * math.sin(x * 0.7 + cx) + 0.12 * math.sin(x * 0.23 + cx):
                    c = top[0] if v < -0.5 else top[1]
                p.put(cx + x, base + y, colors[3] if d > 0.9 and v > 0.2 else c)


def spike(p, x, y, length, width, colors, down=True):
    """Stalattite, stalagmite o ghiacciolo: colors = (luce, medio, ombra)."""
    for i in range(length):
        w = width * (1 - i / length) ** 0.8
        for xx in range(round(-w / 2), round(w / 2) + 1):
            t = (xx + w / 2) / max(1.0, w)
            p.put(x + xx, y + i if down else y - i, colors[0] if t < 0.3 else colors[1] if t < 0.68 else colors[2])


def crystal(p, x, base, size, colors):
    for (dx, k, lean) in ((-size * 0.4, 0.6, -0.35), (size * 0.45, 0.7, 0.3), (0, 1.0, 0.0)):
        n = round(size * k * 1.6)
        w = max(2, round(size * k * 0.45))
        for i in range(n):
            half = w if i < n - w else n - i
            for xx in range(-half // 2, half // 2 + 1):
                p.put(round(x + dx + lean * i) + xx, base - i, colors[0] if xx < 0 else colors[1] if xx == 0 else colors[2])


def tuft_row(p, rnd, y, step, colors, tall=6):
    x = rnd.randrange(step)
    while x < W:
        for _ in range(rnd.choice((2, 3, 4))):
            blade(p, x + rnd.randrange(-3, 4), y + rnd.randrange(3), tall // 2 + rnd.randrange(tall), rnd.randrange(-4, 5), rnd.choice(colors), 1.6)
        x += step // 2 + rnd.randrange(step)


def ground(p, name, seed, rim, shade=0, edge=EDGE, deep=1):
    """Il pavimento del terreno visto di sbieco: schiacciato in fondo, in ombra verso chi guarda.
    rim = (ciglio, sotto il ciglio); shade = di quanti gradini si scurisce tutto (i pavimenti chiari; -1
    schiarisce quelli neri, dove i nemici scuri si perderebbero); deep = quanti gradini di ombra in
    basso, dove si leggono nomi e barre (lì niente puntini chiari)."""
    rnd = random.Random(seed)
    # due toppe diverse che si danno il cambio a chiazze: così non si vede che si ripetono
    tiles = [TERRAINS[name][0](random.Random(s)) for s in (seed, seed + 7)]
    swap, bank, dusk = noise(rnd, 32, W, 128), noise(rnd, 16, W, 8), noise(rnd, 16, W, 128)
    for x in range(W):
        top = edge + round((bank(x, 0) - 0.5) * 4)
        v = 0.0
        for y in range(top, H):
            v += 1 + 1.3 * max(0.0, 1 - (y - edge) / 22)
            c = tiles[0 if swap(x, y) < 0.5 else 1].get(x, v)
            low = (y - 90) / 14 + (dusk(x, y) - 0.5) * 0.5 > threshold(x, y)
            steps = max(0, shade) + (deep if low else 0)
            if shade < 0 and not low:
                c = LIGHTER.get(c, c)
            side = abs(x - W / 2) / (W / 2)
            steps += 1 if (side - 0.86) * 5 + (dusk(x + 50, y) - 0.5) * 0.4 > threshold(x, y) else 0
            for _ in range(steps):
                c = DARKER.get(c, c)
            while low and c in SPECKS:
                c = DARKER[c]
            p.put(x, y, rim[0] if y == top else rim[1] if y == top + 1 and (x * 7) % 5 else c)


def contact(p, x0, x1, y):
    """L'ombra di quello che poggia sul pavimento."""
    for x in range(x0, x1):
        k = 1 - abs((x - x0) / (x1 - x0) * 2 - 1)
        for i in range(round(1 + 3 * k)):
            p.shift(x, y + i, DARKER)


# ---------------------------------------------------------------- le scene
# ognuna riceve lo sfondo, il primo piano e il suo caso: gli elementi grandi hanno un posto deciso a mano

def litter(p, f, rnd):
    """Lettiera di foglie: tra i tronchi, con una radura di luce verde in fondo."""
    blend(p, glow(165, 40, 170, 78), ["prugna_notte", "muschio_profondo", "muschio_scuro", "muschio"])
    for x in (22, 62, 88, 118, 146, 186, 214, 240, 274, 306):
        trunk(p, rnd, x, 5 + rnd.randrange(5), ("muschio_scuro", "muschio_profondo", "muschio_profondo", "muschio_profondo"), bark=False, flare=0.4)
    ridge(p, rnd, 72, 9, 32, "muschio_profondo")
    for (x, s) in ((110, 13), (150, 10), (196, 12), (238, 11)):
        fern(p, x, 76, s, 0, ("muschio_scuro", "muschio_scuro"))
    bark = ("corteccia", "humus", "prugna_notte", "prugna_notte")
    trunk(p, rnd, 40, 26, bark)
    trunk(p, rnd, 284, 34, bark)
    trunk(p, rnd, 132, 13, bark, lean=0.05)
    for (x0, x1, y, d) in ((14, 68, 60, 24), (250, 320, 58, 26), (118, 148, 66, 14)):
        moss(p, rnd, x0, x1, y, d, ("muschio_profondo", "muschio_scuro", "muschio"), ("corteccia", "humus"))
    for (x, y, r) in ((51, 38, 7), (52, 45, 5), (271, 28, 8), (270, 36, 6)):  # mensole sul legno
        mushroom(p, x, y, r, 0, ("nocciola", "corteccia", "humus", "prugna_notte"), ("corteccia_chiara", "topina", "corteccia"), flat=0.4)
    cap = ("nocciola", "corteccia", "humus", "prugna_notte")
    mushroom(p, 184, 78, 17, 26, cap, ("topina", "prugna_chiara", "prugna"), flat=0.66)
    mushroom(p, 206, 78, 9, 13, cap, ("topina", "prugna_chiara", "prugna"), tilt=2)
    canopy(p, rnd, 15, ("prugna_notte", "muschio_profondo", "muschio_scuro"))
    for (x, w, lean) in ((92, 14, 0.45), (160, 20, 0.45), (222, 9, 0.45)):
        shaft(p, x, w, lean, 74)
    ground(p, "lettiera", 11, ("muschio", "muschio_scuro"))
    tuft_row(p, rnd, 76, 26, [("muschio", "muschio_scuro"), ("felce", "muschio")])
    for (x, y, s, a, c) in ((92, 79, 13, -0.5, ("ambra", "corteccia", "humus")), (238, 79, 12, -2.5, ("rosa_canina", "amanita_scura", "ruggine")),
                            (166, 79, 9, -0.3, ("corteccia", "humus", "prugna_notte"))):
        leaf(p, x, y, s, a, c)
    fern(f, 0, 118, 27, 0.35, ("muschio_profondo", "prugna_notte"), 6)
    fern(f, 319, 118, 24, -0.4, ("muschio_profondo", "prugna_notte"), 6)


def nettle(p, x, base, height, lean, colors, size=11):
    """Un'ortica: gambo dritto, coppie di foglie seghettate che ricadono, i fiori a grappolo in cima."""
    def at(i):
        return round(x + lean * i + 2 * math.sin(i / 17)), base - i
    n = max(2, round(height / (size * 1.25)))
    for k in range(n):
        i = round(height * (0.2 + 0.72 * k / n))
        s = round(size * (1 - 0.32 * k / n))
        droop = 0.5 - 0.5 * k / n
        for a in ((droop, math.pi - droop) if k % 2 == 0 else (droop - 0.5, math.pi + 0.5 - droop)):
            leaf(p, *at(i), s if k % 2 == 0 else round(s * 0.75), a, colors, 0.31, 4)
    for i in range(height):
        cx, cy = at(i)
        p.put(cx, cy, colors[0]); p.put(cx + 1, cy, colors[2])
    cx, cy = at(height)
    for k in range(9):
        p.put(cx - 2 + k % 3 * 2, cy + k // 3 * 2 - 2, "lichene" if k % 2 else "germoglio")
    leaf(p, cx, cy + 5, round(size * 0.55), -0.7, colors, 0.44)
    leaf(p, cx, cy + 5, round(size * 0.55), math.pi + 0.7, colors, 0.44)


def daisy(p, x, base, height, lean, r):
    for i in range(height):
        p.put(round(x + lean * i), base - i, "felce"); p.put(round(x + lean * i) + 1, base - i, "muschio_scuro")
    cx, cy = round(x + lean * height), base - height
    for y in range(-r, r + 1):
        for xx in range(-r - 1, r + 2):
            d = math.hypot(xx / 1.15, y / 0.8)
            if d <= r * (0.85 + 0.2 * math.cos(math.atan2(y / 0.8, xx / 1.15) * 9)):
                p.put(cx + xx, cy + y, "miele" if d < r * 0.36 and xx + y < 1 else "miele_scuro" if d < r * 0.4 else "avena" if xx + y < r * 0.3 else "lilla_grigio")


def meadow(p, f, rnd):
    """Prato delle ortiche: cielo aperto, erba alta come un bosco."""
    sky(p, ["stagno", "stagno", "rugiada", "rugiada", "lichene"])
    for (x, y, w) in ((70, 20, 34), (232, 14, 44), (160, 34, 26)):  # nuvole
        for k in range(5):
            cx, r = x + (k - 2) * w / 5, w / 6 * (1.25 - abs(k - 2) * 0.28)
            for yy in range(round(-r), 2):
                for xx in range(round(-r * 1.4), round(r * 1.4) + 1):
                    if (xx / (r * 1.4)) ** 2 + (yy / r) ** 2 <= 1:
                        p.put(cx + xx, y + yy, "lichene" if yy < -r * 0.3 else "rugiada" if y < 30 else "lichene")
    ridge(p, rnd, 62, 13, 40, "germoglio")
    ridge(p, rnd, 66, 10, 32, "felce")
    for k in range(120):  # erba lontana
        blade(p, rnd.randrange(W), 80, 12 + rnd.randrange(22), rnd.randrange(-8, 9), ("felce", "felce"), 1.8)
    for k in range(130):
        blade(p, rnd.randrange(W), 80, 9 + rnd.randrange(20), rnd.randrange(-9, 10), ("muschio", "muschio"), 2.2)
    green, dark = ("felce", "muschio", "muschio_scuro"), ("muschio", "muschio_scuro", "muschio_profondo")
    for (x, h, lean, s) in ((72, 46, 0.04, 13), (142, 40, -0.03, 12), (216, 48, 0.02, 13)):
        nettle(p, x, 78, h, lean, green, s)
    for (x, h, lean, s) in ((14, 70, 0.03, 21), (304, 72, -0.05, 22), (44, 40, -0.05, 13)):
        nettle(p, x, 80, h, lean, dark, s)
    daisy(p, 108, 78, 47, -0.05, 9)
    daisy(p, 176, 78, 38, 0.08, 7)
    daisy(p, 264, 78, 53, -0.04, 10)
    for k in range(70):
        blade(p, rnd.randrange(W), 80, 5 + rnd.randrange(13), rnd.randrange(-7, 8), rnd.choice((("muschio", "muschio_scuro"), ("muschio_scuro", "muschio_scuro"))), 2)
    ground(p, "prato", 21, ("felce", "muschio"), 1)
    tuft_row(p, rnd, 77, 20, [("felce", "muschio"), ("muschio", "muschio_scuro")])
    for k in range(9):
        blade(f, 1 + k * 2, 118, 14 + rnd.randrange(16), rnd.randrange(-5, 9), ("muschio_scuro", "muschio_profondo"), 3)
        blade(f, 319 - k, 118, 12 + rnd.randrange(16), rnd.randrange(-6, 4), ("muschio_scuro", "muschio_profondo"), 3)


def stump(p, f, rnd):
    """Ceppo cavo: dentro il tronco, con la luce che entra da un nodo caduto."""
    blend(p, glow(196, 24, 210, 95), ["prugna_notte", "humus", "humus", "corteccia"])
    wave, grain = noise(rnd, 32, W, 128), noise(rnd, 4, W, 128)
    hole = (196, 26)
    for y in range(H):  # le fibre del legno, che girano attorno al buco
        for x in range(W):
            dx, dy = x - hole[0], y - hole[1]
            d = math.hypot(dx, dy * 0.75)
            u = x + (30 * dx / max(8, d)) * math.exp(-d / 34) * -1 + (wave(x, y) - 0.5) * 16
            rib = u % 9
            broken = grain(x // 2, y * 0.15)
            if rib < 1.6 and broken > 0.2:
                p.shift(x, y, DARKER)
            elif 1.6 <= rib < 2.6 and broken > 0.55:
                p.shift(x, y, LIGHTER)
    for y in range(-30, 31):  # il buco: anelli attorno e fuori il chiarore del bosco
        for x in range(-30, 31):
            d = math.hypot(x / 1.05, y / 0.86) + (wave((x * 3) % W, y + 40) - 0.5) * 3
            if d < 15:
                p.put(hole[0] + x, hole[1] + y, "lucciola" if d < 6 + threshold(x, y) * 4 else "germoglio" if d < 11 + threshold(x, y) * 3 else "felce")
            elif d < 16.5:
                p.put(hole[0] + x, hole[1] + y, "corteccia_chiara" if x + y > 0 else "corteccia")
            elif d < 24 and int(d) % 3 == 0:
                p.put(hole[0] + x, hole[1] + y, "nocciola" if x + y > 6 else "humus")
    leaf(p, 184, 42, 9, -1.0, ("muschio", "muschio_scuro", "muschio_profondo"))
    for (x, w) in ((-6, 44), (322, 40)):  # le pareti che si chiudono ai lati
        trunk(p, rnd, x, w, ("humus", "prugna_notte", "prugna_notte", "inchiostro_profondo"), flare=0.5)
    cap, stem = ("miele", "miele_scuro", "ambra", "corteccia"), ("avena", "corteccia_chiara", "nocciola")
    for (x, y, r) in ((58, 30, 12), (68, 40, 9), (52, 47, 7), (274, 44, 12), (262, 54, 8)):  # mensole
        contact(p, x - r, x + r, y + 3)
        mushroom(p, x, y, r, 0, cap, stem, flat=0.42)
    for (x, r, h, t) in ((112, 7, 17, -2), (121, 9, 24, 1), (131, 6, 12, 3)):  # un cespo nell'angolo
        mushroom(p, x, 79, r, h, ("miele_scuro", "ambra", "corteccia", "humus"), ("corteccia_chiara", "nocciola", "corteccia"), tilt=t)
    for (x, w) in ((168, 26), (204, 12)):
        shaft(p, x, w, -0.42, 80)
    ground(p, "ceppo", 31, ("nocciola", "humus"), 0)
    for k in range(34):  # segatura
        x = 20 + rnd.randrange(280)
        p.put(x, 77 + rnd.randrange(6), "nocciola"); p.put(x + 1, 77 + rnd.randrange(6), "corteccia_chiara" if k % 4 == 0 else "nocciola")
    for (x, h, w) in ((3, 24, 9), (11, 15, 6), (318, 26, 10), (310, 13, 5)):  # schegge
        spike(f, x, 117, h, w, ("humus", "prugna_notte", "inchiostro_profondo"), down=False)


def cave(p, f, rnd):
    """Grotta delle lucciole: colonne di pietra e fili di luce che pendono."""
    wall = Patch("inchiostro", W, H)
    slabs(wall, rnd, 20, "prugna_notte", "prugna", "prugna_notte", ("prugna_notte",))
    p.cells.update(wall.cells)
    light = noise(rnd, 16, W, 128)
    for y in range(H):  # gli spigoli in luce solo a tratti
        for x in range(W):
            if p.get(x, y) == "prugna" and light(x, y) < 0.6:
                p.put(x, y, "inchiostro")
    blend_in = glow(150, 48, 92, 40)
    for y in range(6, EDGE + 4):  # la galleria che continua, piena di chiarore
        for x in range(W):
            v = blend_in(x, y) + (light(x, y) - 0.5) * 0.2
            if v > 0.06:
                p.put(x, y, "prugna_notte" if v < 0.12 else ["stagno_notte", "stagno_notte", "stagno"][min(2, int((v - 0.12) * 2.6 + threshold(x, y) * 0.8))])
    rock = ("prugna_chiara", "prugna", "inchiostro")
    for (x, n, w) in ((92, 20, 8), (118, 12, 6), (146, 17, 7), (178, 25, 9), (204, 13, 6)):
        spike(p, x, 8 + rnd.randrange(4), n, w, ("prugna", "inchiostro", "prugna_notte"))
    for (x, n, w) in ((104, 17, 10), (128, 9, 7), (190, 20, 11), (170, 8, 6)):
        spike(p, x, 77, n, w, ("prugna", "inchiostro", "prugna_notte"), down=False)
    for (x, w) in ((54, 17), (246, 22)):  # colonne
        for y in range(0, 80):
            half = w / 2 * (0.62 + 0.75 * ((y - 38) / 40) ** 2 + 0.08 * math.sin(y * 0.7))
            for xx in range(round(-half), round(half) + 1):
                t = (xx + half) / (2 * half)
                c = rock[0] if t < 0.2 else rock[1] if t < 0.62 else rock[2]
                if (y + round(1.6 * (xx / half) ** 2)) % 11 < 1 + (y // 11) % 2 and light(x + xx, y) > 0.35:
                    c = DARKER[c]
                p.put(x + xx, y, c)
    for (x, n, w) in ((14, 34, 16), (30, 18, 9), (74, 15, 8), (222, 14, 7), (276, 24, 11), (300, 38, 18)):
        spike(p, x, 0, n, w, rock)
    for k, (x, n) in enumerate(((40, 22), (84, 30), (100, 40), (134, 26), (160, 36), (212, 31), (228, 22), (268, 34), (288, 46))):  # fili di lucciole
        for y in range(4, n):
            if y % 5 == 4:
                p.put(x, y, "lucciola"); p.put(x, y + 1, "miele")
            elif y % 5 != 0:
                p.put(x, y, "miele_scuro" if y > n // 2 else "ambra")
    crystal(p, 74, 78, 9, ("lucciola", "miele", "miele_scuro"))
    crystal(p, 278, 79, 12, ("lucciola", "miele", "miele_scuro"))
    crystal(p, 154, 78, 6, ("miele", "miele_scuro", "ambra"))
    ground(p, "grotta", 41, ("prugna_chiara", "inchiostro"))
    for (x, r) in ((74, 18), (278, 24), (154, 12)):  # la luce dei cristalli sulla pietra
        for y in range(76, 90):
            for xx in range(-r, r + 1):
                if (xx / r) ** 2 + ((y - 77) / (r * 0.45)) ** 2 < threshold(x + xx, y):
                    p.shift(x + xx, y, {"prugna": "prugna_chiara", "inchiostro": "prugna"})
    for (x, h, w) in ((2, 25, 13), (13, 13, 8), (318, 28, 13), (308, 12, 7)):
        spike(f, x, 117, h, w, ("prugna", "inchiostro", "prugna_notte"), down=False)


def cascade(p, rnd, x0, x1, top, bottom):
    streak = noise(rnd, 4, W, 128)
    for x in range(x0, x1):
        v = streak(x, 0) * 0.7 + streak(x + 90, 0) * 0.3
        for y in range(top, bottom):
            c = "stagno" if v < 0.38 else "rugiada" if v < 0.72 else "lichene"
            if streak(x * 2, y * 0.2 + v * 50) < 0.3:
                c = "stagno_notte" if v < 0.38 else "stagno"
            if x in (x0, x1 - 1):
                c = "stagno_notte"
            p.put(x, y, c)
        for y in range(bottom - 3 - round(streak(x, 30) * 5), bottom + 2):
            if threshold(x, y) < 0.8:
                p.put(x, y, "panna" if (x + y) % 3 else "lichene")


def cattail(p, x, base, height, lean, colors=("muschio", "muschio_scuro"), head=("corteccia", "humus")):
    for i in range(height):
        p.put(round(x + lean * i), base - i, colors[0])
    for i in range(height - 11, height - 3):
        for d in range(3):
            p.put(round(x + lean * i) - 1 + d, base - i, head[0] if d < 2 else head[1])
    blade(p, x - 1, base, round(height * 0.7), -6, colors, 2)
    blade(p, x + 1, base, round(height * 0.55), 7, colors, 2)


def stream(p, f, rnd):
    """Ruscello di muschio: una cascata tra i massi, l'acqua che passa dietro alla riva."""
    blend(p, glow(160, 20, 190, 80), ["prugna_notte", "stagno_notte", "stagno_notte", "stagno", "rugiada"])
    ridge(p, rnd, 40, 22, 40, "stagno_notte")
    ridge(p, rnd, 56, 20, 32, "muschio_profondo")
    rock, wet = ("topina", "prugna_chiara", "prugna", "inchiostro"), ("prugna_chiara", "prugna", "inchiostro", "prugna_notte")
    green = ("muschio", "muschio_scuro")
    for (x, y, rx, ry) in ((104, 72, 36, 30), (214, 72, 38, 32), (60, 72, 34, 21), (262, 72, 36, 24)):
        stone(p, x, y, rx, ry, wet, green)
    cascade(p, rnd, 137, 181, 14, 66)
    for (x, y, rx, ry) in ((130, 24, 13, 9), (188, 26, 14, 10), (159, 19, 9, 5), (22, 74, 36, 34), (302, 74, 34, 36), (118, 72, 15, 11), (196, 72, 17, 10)):
        stone(p, x, y, rx, ry, rock, green)
    canopy(p, rnd, 12, ("prugna_notte", "muschio_profondo", "muschio_scuro"))
    water = noise(rnd, 16, W, 128)
    for y in range(63, 80):  # il ruscello
        for x in range(W):
            v = water(x + y * 5, y * 6)
            c = "stagno_notte" if v < 0.36 else "stagno"
            if v > 0.76 or y == 63 and v > 0.4:
                c = "rugiada"
            p.put(x, y, c)
    for x in range(128, 190):  # la schiuma sotto la cascata
        for y in range(61, 69):
            if ((x - 159) / 31) ** 2 + ((y - 64) / 4.5) ** 2 < 0.4 + threshold(x, y) * 0.6:
                p.put(x, y, "panna" if threshold(x + 1, y) < 0.6 else "rugiada")
    for (x, y, rx, ry) in ((84, 74, 11, 6), (232, 73, 13, 7), (109, 77, 6, 3)):
        stone(p, x, y, rx, ry, rock, green)
    for (x, h, lean) in ((42, 40, 0.08), (50, 31, -0.06), (272, 42, -0.08), (281, 33, 0.05), (264, 27, 0.02)):
        cattail(p, x, 80, h, lean)
    ground(p, "ruscello", 51, ("topina", "prugna_chiara"), 0, 77)
    for (x, y, rx, ry) in ((4, 118, 16, 11), (317, 118, 13, 12)):
        stone(f, x, y, rx, ry, ("prugna_chiara", "prugna", "inchiostro", "prugna_notte"), ("muschio_scuro", "muschio_profondo"))


def garden(p, f, rnd):
    """Orto dimenticato: il muretto al tramonto, i pali dei fagioli e gli ortaggi lasciati lì."""
    sky(p, ["prugna", "prugna_chiara", "rosa_pallido", "corallo", "miele"], 58)
    for (x, y, w) in ((60, 14, 60), (150, 22, 44), (250, 12, 70), (206, 30, 40), (30, 30, 34)):  # nuvole a strisce
        for i in range(w):
            for k in range(1 + round(2 * math.sin(math.pi * i / w))):
                p.put(x - w // 2 + i, y + k, "corallo" if y < 20 else "lucciola")
    ridge(p, rnd, 48, 15, 24, "prugna", None)
    for x in range(W):  # il muretto, con un pezzo crollato
        gap = max(0.0, 1 - abs(x - 176) / 32)
        top = 40 + round(22 * min(1.0, gap * 1.8)) // 5 * 5 + (1 if (x // 12) % 3 == 0 else 0)
        for y in range(top, 80):
            row = (y - 40) // 5
            xx = (x + (row % 2) * 6) % 12
            brick = random.Random((x + (row % 2) * 6) // 12 * 31 + row * 7).random()
            body = "amanita_scura" if brick < 0.55 else "ruggine" if brick < 0.85 else "rosa_canina"
            c = "humus" if (y - 40) % 5 == 4 or xx == 11 else body
            if (y - 40) % 5 == 0 and xx < 9 and c != "humus":
                c = {"ruggine": "amanita_scura", "amanita_scura": "rosa_canina", "rosa_canina": "corallo"}[body]
            p.put(x, y, "corallo" if y == top and c != "humus" else c)
    moss(p, rnd, 8, 84, 41, 9, ("muschio_profondo", "muschio_scuro", "muschio"))
    moss(p, rnd, 226, 312, 41, 12, ("muschio_profondo", "muschio_scuro", "muschio"))
    for (x, lean) in ((92, 0.13), (122, -0.13), (232, 0.12), (262, -0.12)):  # i pali legati in cima
        for i in range(70):
            xx = round(x + lean * i)
            p.put(xx, 80 - i, "nocciola"); p.put(xx + 1, 80 - i, "corteccia"); p.put(xx + 2, 80 - i, "humus")
    for (x0, x1, y) in ((93, 123, 42), (233, 263, 38)):
        for x in range(x0 + 2, x1 - 2):
            p.put(x, y + round(2 * math.sin(math.pi * (x - x0) / (x1 - x0))), "corteccia_chiara")
    for (x, lean) in ((92, 0.13), (262, -0.12), (122, -0.13)):  # il fagiolo che si arrampica
        for i in range(4, 60, 7):
            side = 1 if (i // 7) % 2 else -1
            leaf(p, round(x + lean * i) + 1, 80 - i, 8, -0.4 if side > 0 else math.pi + 0.4, ("felce", "muschio", "muschio_scuro"), 0.45)
    ground(p, "orto", 61, ("nocciola", "corteccia"), 1)
    for (x0, x1) in ((10, 64), (184, 226), (268, 310)):
        contact(p, x0, x1, 80)
    for (x, r) in ((36, 17), (288, 14)):  # cavoli
        for (dx, s, c) in ((-0.55, 0.8, ("muschio", "muschio_scuro")), (0.55, 0.8, ("muschio_scuro", "muschio_scuro")), (0, 0.85, ("felce", "muschio"))):
            for yy in range(-r, 5):
                for xx in range(-r, r + 1):
                    d = (xx / (r * s)) ** 2 + ((yy + r * 0.3) / (r * s * 0.85)) ** 2
                    if d <= 1:
                        vein = abs(xx) % 5 == 0 and yy > -r * 0.7
                        p.put(x + round(dx * r) + xx, 78 + yy, "muschio_profondo" if d > 0.88 else "germoglio" if vein and dx == 0 else c[0] if xx + yy < -r * 0.3 else c[1])
    for y in range(-11, 5):  # la zucca
        for x in range(-17, 18):
            d = (x / 17) ** 2 + ((y + 3) / 8) ** 2
            if d <= 1:
                rib = abs(math.sin((x / 17) * 5.2))
                p.put(204 + x, 78 + y, "ruggine" if d > 0.9 else "miele_scuro" if x + y < -8 and rib < 0.8 else "amanita_scura" if rib > 0.94 or x > 11 else "rosa_canina")
    for i in range(5):
        p.put(204 + i // 2, 67 - i, "muschio"); p.put(205 + i // 2, 67 - i, "muschio_scuro")
    tuft_row(p, rnd, 77, 40, [("muschio", "muschio_scuro"), ("felce", "muschio")])
    for (x, y, s, a) in ((0, 118, 22, -1.0), (4, 118, 18, -0.4), (-2, 114, 16, -1.5), (320, 118, 22, -2.1), (318, 118, 16, -2.7)):
        leaf(f, x, y, s, a, ("muschio_scuro", "muschio_profondo", "prugna_notte"), 0.36)


def dead_tree(p, rnd, x, base, height, w, colors, lean=0.0):
    """Un albero spoglio, coi rami storti."""
    def limb(x, y, a, length, w, depth):
        for i in range(round(length)):
            a += (rnd.random() - 0.5) * 0.22
            x += math.cos(a); y += math.sin(a)
            ww = max(1.0, w * (1 - 0.45 * i / length))
            for d in range(round(ww)):
                p.put(round(x - ww / 2 + d), round(y), colors[0] if d == 0 and ww > 1.5 else colors[1])
            if depth and i > length * 0.35 and rnd.random() < 0.13:
                limb(x, y, a + rnd.choice((-1, 1)) * (0.6 + rnd.random() * 0.5), length * 0.45, ww * 0.6, depth - 1)
    limb(x, base, -math.pi / 2 + lean, height, w, 2)


def bog(p, f, rnd):
    """Torbiera nebbiosa: alberi morti nella nebbia, pozze ferme e tife."""
    blend(p, glow(150, 46, 200, 74), ["inchiostro", "stagno_notte", "stagno_notte", "stagno", "stagno"])
    for (x, h, w) in ((86, 50, 3), (116, 62, 4), (168, 46, 3), (200, 66, 4), (250, 54, 3)):
        dead_tree(p, rnd, x, 74, h, w, ("prugna_chiara", "prugna_chiara"), rnd.random() * 0.2 - 0.1)
    mist(p, rnd, 42, 24, "stagno", 0.52)
    ridge(p, rnd, 70, 10, 32, "stagno_notte")
    for (x, h, w, lean) in ((42, 74, 9, 0.08), (142, 58, 5, -0.12), (282, 78, 11, -0.08), (228, 56, 5, 0.1)):
        dead_tree(p, rnd, x, 78, h, w, ("prugna", "inchiostro"), lean)
    for (x, n) in ((30, 15), (56, 19), (66, 12), (134, 11), (238, 14), (262, 18), (296, 21), (306, 13)):  # barbe di lichene
        for y in range(12, 12 + n):
            p.put(x + round(math.sin(y * 0.5)), y, "muschio" if y % 4 else "felce")
            p.put(x + 1 + round(math.sin(y * 0.5)), y, "muschio_scuro")
    mist(p, rnd, 58, 14, "stagno", 0.42)
    for (x, y, rx, ry) in ((76, 79, 24, 9), (182, 79, 30, 8), (256, 79, 22, 10), (16, 79, 24, 13)):  # cuscini di sfagno
        stone(p, x, y, rx, ry, ("muschio", "muschio_scuro", "muschio_profondo", "prugna_notte"))
    for (x, h, lean) in ((98, 34, 0.06), (106, 26, -0.05), (156, 30, -0.04), (214, 36, 0.05), (222, 28, 0.1), (312, 40, -0.08)):
        cattail(p, x, 79, h, lean, ("muschio_scuro", "muschio_profondo"))
    ground(p, "torbiera", 71, ("muschio", "muschio_scuro"))
    ripple = noise(rnd, 12, W, 128)
    for (cx, cy, rx, ry) in ((122, 80, 27, 3.4), (276, 81, 21, 3.2)):  # pozze
        for y in range(76, 88):
            for x in range(W):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + (ripple(x, y) - 0.5) * 0.4
                if d < 1:
                    p.put(x, y, "prugna_notte" if d > 0.72 and y < cy else "stagno" if ripple(x, y * 5) > 0.62 else "stagno_notte")
    for k in range(5):
        cattail(f, 1 + k * 4, 118, 25 - k * 3, 0.1, ("muschio_profondo", "prugna_notte"), ("humus", "prugna_notte"))
        blade(f, 319 - k * 2, 118, 28 - k * 4, -5, ("muschio_profondo", "prugna_notte"), 2.6)


def root(p, points, w0, w1, colors):
    """Una radice grossa lungo una curva (Bezier di 4 punti): tonda, con le grinze."""
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = points
    n = 260
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        x = u ** 3 * ax + 3 * u * u * t * bx + 3 * u * t * t * cx + t ** 3 * dx
        y = u ** 3 * ay + 3 * u * u * t * by + 3 * u * t * t * cy + t ** 3 * dy
        tx = 3 * (u * u * (bx - ax) + 2 * u * t * (cx - bx) + t * t * (dx - cx))
        ty = 3 * (u * u * (by - ay) + 2 * u * t * (cy - by) + t * t * (dy - cy))
        long = math.hypot(tx, ty) or 1
        nx, ny = -ty / long, tx / long
        if nx + ny * 1.5 > 0:
            nx, ny = -nx, -ny
        w = w0 + (w1 - w0) * t + math.sin(t * 19) * 0.5
        k = -w / 2
        while k <= w / 2:
            s = k / w + 0.5  # 1 = verso la luce
            c = colors[0] if s > 0.8 else colors[1] if s > 0.36 else colors[2]
            if w > 5:  # le grinze corrono lungo la radice e si interrompono
                for (at, turn) in ((0.32, 0.0), (0.56, 2.1), (0.76, 4.0)):
                    if abs(s - at - 0.05 * math.sin(t * 9 + turn)) * w < 0.55 and math.sin(t * 23 + turn * 3) > -0.25:
                        c = DARKER.get(c, c)
            if s < 0.1 or s > 0.97 and w > 5:
                c = colors[3]
            p.put(round(x + nx * k), round(y + ny * k), c)
            k += 0.5


def roots(p, f, rnd):
    """Radici profonde: sotto terra, tra radici grosse come archi."""
    blend(p, glow(156, 52, 180, 74), ["inchiostro_profondo", "prugna_notte", "humus", "humus", "corteccia"])
    for k in range(22):  # radichette lontane
        strand(p, rnd, rnd.randrange(W), -2, 1.57 + (rnd.random() - 0.5) * 0.8, 40 + rnd.randrange(44), 2, "humus", "humus", "prugna_notte", 0.35)
    far = ("corteccia", "humus", "prugna_notte", "prugna_notte")
    root(p, ((88, -4), (96, 30), (120, 36), (112, 82)), 9, 13, far)
    root(p, ((206, -4), (190, 26), (218, 46), (204, 82)), 8, 12, far)
    root(p, ((112, 34), (138, 14), (172, 20), (200, 40)), 6, 5, far)
    root(p, ((150, -4), (146, 22), (164, 30), (158, 52)), 5, 1, far)
    near = ("nocciola", "corteccia", "humus", "prugna_notte")
    root(p, ((-6, 12), (44, -8), (84, 14), (70, 84)), 16, 24, near)
    root(p, ((66, 26), (90, 6), (118, 6), (140, -6)), 11, 7, near)
    root(p, ((326, 4), (270, -10), (232, 18), (252, 84)), 19, 26, near)
    root(p, ((248, 34), (224, 14), (196, 12), (180, -6)), 11, 6, near)
    root(p, ((14, -4), (22, 28), (4, 44), (16, 84)), 13, 18, near)
    root(p, ((306, 20), (318, 40), (292, 56), (304, 84)), 12, 18, near)
    for (x, n) in ((36, 24), (48, 15), (96, 18), (128, 13), (216, 16), (270, 22), (284, 14)):
        strand(p, rnd, x, 6, 1.57, n, 1.4, "nocciola", "corteccia", "prugna_notte", 0.5)
    pale, stem = ("lilla_grigio", "topina", "prugna_chiara", "prugna"), ("topina", "prugna_chiara", "prugna")
    for (x, r, h, t) in ((150, 7, 15, -1), (161, 10, 22, 2), (173, 6, 11, 2), (40, 6, 10, -1), (278, 7, 12, 1)):
        mushroom(p, x, 79, r, h, pale, stem, tilt=t)
    for (x, y, rx, ry) in ((126, 78, 9, 5), (190, 78, 11, 6), (226, 78, 6, 4)):
        stone(p, x, y, rx, ry, ("prugna_chiara", "prugna", "inchiostro", "prugna_notte"))
    ground(p, "radici", 81, ("nocciola", "corteccia"))
    for (x0, x1) in ((50, 92), (232, 274), (2, 32), (290, 318), (142, 180)):
        contact(p, x0, x1, 78)
    root(f, ((-6, 100), (8, 94), (16, 104), (24, 122)), 9, 5, ("corteccia", "humus", "prugna_notte", "prugna_notte"))
    root(f, ((326, 96), (314, 92), (306, 106), (300, 122)), 9, 4, ("corteccia", "humus", "prugna_notte", "prugna_notte"))


def beech(p, f, rnd):
    """Cima del faggio: in alto sui rami, col bosco d'autunno sotto e il cielo intorno."""
    sky(p, ["stagno", "rugiada", "rugiada", "lichene", "biglietto"], 66)
    for (x, y, w) in ((96, 26, 60), (214, 18, 50), (150, 42, 70)):
        for i in range(w):
            for k in range(1 + round(3 * math.sin(math.pi * i / w) * (0.6 + 0.4 * math.sin(i * 0.7)))):
                p.put(x - w // 2 + i, y - k, "lichene" if y < 40 else "panna")
    ridge(p, rnd, 58, 9, 40, "topina")
    ridge(p, rnd, 65, 9, 24, "nocciola")
    far = Patch("ambra", W, H)
    clumps(far, rnd, 12, 9, 7, "corteccia", "ambra", "miele_scuro")
    top = noise(rnd, 16, W, 8)
    for x in range(W):  # le chiome degli altri alberi
        for y in range(70 - round(top(x, 0) * 9), 82):
            p.put(x, y, far.get(x, y))
    bark = ("topina", "prugna_chiara", "prugna", "inchiostro")
    root(p, ((52, 84), (54, 50), (40, 24), (44, -6)), 27, 19, bark)
    root(p, ((48, 40), (76, 26), (104, 26), (142, 10)), 11, 3, bark)
    root(p, ((102, 25), (112, 18), (116, 10), (128, -4)), 4, 2, bark)
    root(p, ((282, 84), (276, 52), (298, 30), (290, -6)), 23, 16, bark)
    root(p, ((284, 46), (258, 30), (234, 34), (200, 20)), 9, 2, bark)
    root(p, ((240, 32), (230, 22), (224, 12), (212, 4)), 4, 2, bark)
    for (x, y) in ((48, 58), (284, 62), (43, 18)):  # gli occhi della corteccia
        for i in range(-4, 5):
            p.put(x + i, y - round(2 - abs(i) * 0.5), "inchiostro"); p.put(x + i, y + round(1.6 - abs(i) * 0.4), "prugna")
    canopy(p, rnd, 19, ("corteccia", "ambra", "miele_scuro"), 9, 0.7)
    for (x, y, s, a, c) in ((140, 10, 11, 0.6, 0), (128, 14, 10, 1.3, 1), (112, 24, 10, 1.6, 0), (200, 20, 11, 2.5, 1), (212, 26, 10, 1.7, 0), (232, 32, 10, 1.4, 1),
                            (86, 28, 9, 1.8, 1), (256, 32, 9, 1.2, 0)):
        leaf(p, x, y, s, a, (("miele", "miele_scuro", "ambra"), ("miele_scuro", "ambra", "corteccia"))[c], 0.36)
    ground(p, "faggio", 91, ("topina", "prugna"))
    for (x0, x1) in ((34, 74), (264, 302)):
        contact(p, x0, x1, 77)
    for (x, y, s, a, c) in ((98, 80, 9, -0.3, 0), (178, 79, 8, -2.9, 1), (236, 80, 9, -0.2, 0), (134, 79, 7, 3.0, 1)):
        leaf(p, x, y, s, a, (("miele_scuro", "ambra", "corteccia"), ("rosa_canina", "amanita_scura", "ruggine"))[c], 0.34)
    for (x, y, s, a) in ((-2, 118, 24, -0.9), (0, 118, 18, -0.3), (-3, 112, 20, -1.4), (322, 118, 24, -2.2), (320, 118, 16, -2.8), (322, 110, 16, -1.8)):
        leaf(f, x, y, s, a, ("ambra", "corteccia", "humus"), 0.36)


def fir(p, x, base, height, snow, body):
    """Un abete carico di neve, a palchi."""
    tiers = max(3, height // 11)
    for y in range(height):
        k = y / height
        step = (k * tiers) % 1
        half = height * 0.3 * (0.18 + 0.82 * k) * (0.6 + 0.4 * step)
        for xx in range(round(-half), round(half) + 1):
            on_top = step < 0.5 - abs(xx) / max(1, half) * 0.25 + 0.12 * math.sin(xx * 1.7 + y)
            c = snow[0 if xx < half * 0.25 else 1] if on_top else body[0 if xx < 0 else 1]
            p.put(x + xx, base - height + y, c)
    for y in range(4):
        for xx in range(-1, 2):
            p.put(x + xx, base + y - 1, "humus")


def frost(p, f, rnd):
    """Conca di brina: abeti carichi di neve, dune e candele di ghiaccio."""
    sky(p, ["stagno_notte", "stagno_notte", "stagno", "stagno", "rugiada"], 66)
    for k in range(34):  # le prime stelle
        x, y = rnd.randrange(W), rnd.randrange(26)
        p.put(x, y, "rugiada" if k % 4 else "panna")
    ridge(p, rnd, 48, 22, 40, "prugna_chiara", "topina")
    ridge(p, rnd, 60, 14, 32, "topina", "lilla_grigio")
    for (x, h) in ((92, 24), (106, 30), (124, 22), (150, 27), (172, 21), (196, 31), (212, 24), (234, 28)):
        fir(p, x, 68, h, ("lilla_grigio", "topina"), ("stagno", "stagno_notte"))
    ridge(p, rnd, 73, 8, 40, "topina", "avena")
    for (x, h) in ((24, 66), (66, 46), (258, 52), (298, 72)):
        fir(p, x, 78, h, ("avena", "lilla_grigio"), ("muschio_scuro", "muschio_profondo"))
    ice = ("panna", "rugiada", "stagno")
    crystal(p, 140, 79, 13, ice)
    crystal(p, 218, 79, 9, ice)
    stone(p, 178, 79, 17, 8, ("topina", "prugna_chiara", "prugna", "inchiostro"), ("panna", "avena"))
    stone(p, 100, 79, 12, 6, ("topina", "prugna_chiara", "prugna", "inchiostro"), ("panna", "avena"))
    x = 2
    while x < W:  # ghiaccioli dal bordo in alto
        spike(p, x, 0, 4 + rnd.randrange(13), 3 + rnd.randrange(2), ice)
        x += 5 + rnd.randrange(9)
    ground(p, "conca", 101, ("panna", "avena"), 1, deep=2)
    for (x0, x1) in ((8, 42), (52, 82), (240, 278), (278, 318), (126, 156), (160, 198), (206, 232)):
        contact(p, x0, x1, 79)
    for (cx, w, h) in ((0, 21, 14), (319, 11, 11)):  # mucchi di neve davanti
        for x in range(-w, w + 1):
            t = round(h * math.cos(x / w * math.pi / 2) ** 0.8)
            for y in range(t):
                f.put(cx + x, 116 - y, "avena" if y >= t - 2 else "lilla_grigio" if y > t - 6 else "topina")


def cords(p, f, rnd):
    """Lacci neri: legno marcio che fa luce da solo, stretto da cordoni neri."""
    blend(p, glow(168, 54, 170, 66), ["inchiostro_profondo", "prugna_notte", "stagno_notte", "stagno_notte", "stagno"])
    for x in (74, 104, 134, 204, 236):
        trunk(p, rnd, x, 7 + rnd.randrange(6), ("inchiostro", "prugna_notte", "prugna_notte", "prugna_notte"), bark=False, flare=0.4)
    wood = ("prugna_chiara", "prugna", "inchiostro", "prugna_notte")
    trunk(p, rnd, 28, 34, wood)
    trunk(p, rnd, 292, 38, wood)
    # il ceppo spezzato in mezzo
    trunk(p, rnd, 166, 30, wood, top=50)
    for (x, h, w) in ((153, 6, 7), (160, 22, 9), (169, 11, 8), (178, 5, 7)):
        spike(p, x, 52, h, w, wood[:3], down=False)
    rot = noise(rnd, 8, W, 128)
    for (cx, cy, rx, ry) in ((22, 40, 9, 17), (296, 50, 12, 15), (166, 64, 11, 9), (284, 16, 7, 10), (36, 68, 9, 5)):  # il marcio che fa luce
        for y in range(round(cy - ry), round(cy + ry)):
            for x in range(cx - rx, cx + rx):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + (rot(x, y) - 0.5) * 1.5
                if d < 0.75:
                    p.put(x, y, "germoglio" if d < 0.05 else "felce" if d < 0.3 else "muschio" if d < 0.55 else "muschio_scuro")
    cord = ("prugna", "inchiostro_profondo", "inchiostro_profondo", "inchiostro_profondo")
    for (a, b, c, d, w) in (((-4, 20), (60, 44), (100, 6), (150, -4), 5), ((44, -4), (52, 40), (90, 52), (84, 84), 5), ((326, 30), (260, 56), (226, 10), (186, -4), 6),
                            ((244, -4), (262, 34), (226, 50), (240, 84), 5), ((8, -4), (56, 30), (-6, 54), (48, 84), 5), ((310, -4), (270, 30), (326, 56), (276, 84), 6),
                            ((112, 84), (124, 58), (150, 62), (190, 84), 4), ((120, -4), (118, 14), (126, 24), (122, 38), 3), ((206, -4), (212, 20), (200, 30), (206, 46), 3)):
        root(p, (a, b, c, d), w, w * 0.7, cord)
    for (x, y) in ((122, 39), (206, 47)):  # nodi appesi
        stone(p, x, y + 4, 4, 4, ("prugna", "inchiostro", "inchiostro_profondo", "inchiostro_profondo"))
        p.put(x - 1, y + 1, "germoglio"); p.put(x, y + 2, "felce")
    glowing = ("lichene", "germoglio", "felce", "muschio")
    for (x, r, h, t) in ((66, 5, 10, -1), (74, 7, 15, 1), (216, 6, 12, 1), (226, 4, 7, 1), (142, 4, 7, -1)):
        mushroom(p, x, 79, r, h, glowing, ("felce", "muschio", "muschio_scuro"), tilt=t)
    ground(p, "lacci", 111, ("topina", "prugna_chiara"), -1)
    for (x0, x1) in ((6, 56), (264, 318), (144, 188)):
        contact(p, x0, x1, 78)
    root(f, ((-6, 92), (18, 90), (2, 112), (26, 122)), 6, 4, cord)
    root(f, ((-4, 112), (10, 96), (14, 112), (8, 122)), 4, 3, cord)
    root(f, ((326, 90), (300, 96), (322, 110), (302, 122)), 6, 4, cord)


SCENES = {"lettiera": litter, "prato": meadow, "ceppo": stump, "grotta": cave, "ruscello": stream, "orto": garden,
          "torbiera": bog, "radici": roots, "faggio": beech, "conca": frost, "lacci": cords}


def sheet(name, C):
    back, front = Scene("prugna_notte"), Scene()
    SCENES[name](back, front, random.Random(500 + list(SCENES).index(name) * 10))
    img = Image.new("RGBA", (W * 2, H), (0, 0, 0, 0))
    for ox, p in ((0, back), (W, front)):
        for (x, y), c in p.cells.items():
            img.putpixel((ox + x, y), C[c])
    return img


def save_all(out, C):
    out.mkdir(parents=True, exist_ok=True)
    for name in SCENES:
        sheet(name, C).save(out / f"{name}.png")


if __name__ == "__main__":
    from make_art import C as COLORS, ROOT
    save_all(ROOT / "art/battle", COLORS)
