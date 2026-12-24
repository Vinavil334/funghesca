"""I terreni: pavimento, pareti e bordi di ogni dungeon e del villaggio.

Ogni terreno ha i suoi materiali (corteccia a venature nel Ceppo, lastre crepate nella Grotta,
cascatelle nel Ruscello...), non lo stesso disegno ricolorato. Pavimento e pareti non sono tile
sciolte ma toppe da 96x96 (4x4 caselle) che si ripetono senza giunte: una venatura, una radice o una
crepa attraversano più caselle e la griglia non si vede. FloorView prende la casella (x mod 4, y mod 4).

Un blocco dell'atlante (12x4 caselle), uno sotto l'altro nell'ordine di TERRAINS:
  colonne 0-3   pavimento (toppa 4x4)
  colonne 4-7   parete vista dall'alto (toppa 4x4)
  colonne 8-11  riga 0: fronte della parete (4 di fila, continue)
                riga 1: due cose speciali da posare sul pavimento, due ombre sotto la parete
                riga 2: due bordi a sinistra della parete, due a destra
                riga 3: due bordi in alto, due ombre a sinistra del pavimento
"""
import math
import random

from PIL import Image

T = 24
N = T * 4  # lato di una toppa
SHADOW = 105  # quanto copre l'ombra delle pareti sul pavimento (0-255)


# ---------------------------------------------------------------- strumenti

class Patch:
    """Una toppa che si ripete: quello che esce da un lato rientra dall'altro."""

    def __init__(self, base, w=N, h=N):
        self.w, self.h = w, h
        self.cells = {(x, y): base for y in range(h) for x in range(w)}

    def put(self, x, y, color):
        if color:
            self.cells[(int(x) % self.w, int(y) % self.h)] = color

    def get(self, x, y):
        return self.cells[(int(x) % self.w, int(y) % self.h)]


def noise(rnd, step, w=N, h=N):
    """Rumore morbido che si ripete: una funzione (x, y) -> 0..1, con macchie larghe circa `step`."""
    nx, ny = w // step, max(1, h // step)
    knots = [[rnd.random() for _ in range(nx)] for _ in range(ny)]

    def at(x, y):
        gx, gy = x / step, y / step
        ix, iy = math.floor(gx), math.floor(gy)
        fx, fy = gx - ix, gy - iy
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a, b = knots[iy % ny][ix % nx], knots[iy % ny][(ix + 1) % nx]
        c, d = knots[(iy + 1) % ny][ix % nx], knots[(iy + 1) % ny][(ix + 1) % nx]
        return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
    return at


def stain(p, rnd, color, amount, step=16):
    """Macchie larghe di un altro tono, dal bordo irregolare: `amount` è quanta superficie coprono."""
    big, small, fine = noise(rnd, step), noise(rnd, 6), noise(rnd, 3)
    value = {(x, y): big(x, y) + small(x, y) * 0.45 + fine(x, y) * 0.2 for y in range(p.h) for x in range(p.w)}
    limit = sorted(value.values())[int(len(value) * (1 - amount)) - 1]
    for (x, y), v in value.items():
        if v > limit:
            p.put(x, y, color)


def spots(rnd, step, jitter=0.7, w=N, h=N):
    """Punti sparsi ma ben distribuiti (uno per riquadro da `step`)."""
    out = []
    for gy in range(h // step):
        for gx in range(w // step):
            out.append((int((gx + 0.5 + (rnd.random() - 0.5) * jitter) * step), int((gy + 0.5 + (rnd.random() - 0.5) * jitter) * step)))
    return out


def stamp(p, x, y, rows, colors):
    """Un disegnino a lettere: `colors` dice il colore di ogni lettera, il punto è vuoto."""
    for dy, row in enumerate(rows):
        for dx, ch in enumerate(row):
            if ch != ".":
                p.put(x + dx, y + dy, colors[ch])


def clumps(p, rnd, step, rx, ry, dark, mid, light, high=None, speckle=0.0, snowy=False):
    """Mucchi tondi che si coprono dal fondo in avanti: chiome, cuscini di muschio, cumuli di neve."""
    items = []
    for (x, y) in spots(rnd, step, 0.8, p.w, p.h):
        k = 0.8 + rnd.random() * 0.45
        for ox in (-p.w, 0, p.w):
            for oy in (-p.h, 0, p.h):
                items.append((y + oy, x + ox, rx * k, ry * k, rnd.random()))
    items.sort()
    for (cy, cx, ax, ay, _) in items:
        for y in range(int(cy - ay) - 1, int(cy + ay) + 2):
            for x in range(int(cx - ax) - 1, int(cx + ax) + 2):
                if not (0 <= x < p.w and 0 <= y < p.h):
                    continue
                dx, dy = (x - cx) / ax, (y - cy) / ay
                bump = 0.1 * math.sin(math.atan2(dy, dx) * 7 + cx)
                d = dx * dx + dy * dy
                if d > 1 + bump:
                    continue
                c = mid
                if d > 0.72 + bump and dy > -0.3 or dy > 0.55:
                    c = dark
                elif (dy < -0.15 + 0.12 * math.sin(x * 1.3 + cx) if snowy else dx + dy < -0.35) and d < (1 if snowy else 0.72):
                    c = light
                    if high and dx + dy < (-0.35 if snowy else -0.7) and d < 0.6:
                        c = high
                if speckle and c != dark and ((x * 7 + y * 13) % 11) / 11 < speckle:
                    c = {mid: dark, light: mid, high: light}.get(c, c)
                p.put(x, y, c)


def slabs(p, rnd, step, crack, light, dark, tones=(), squash=1.0):
    """Lastre di pietra o di ghiaccio, con le crepe e gli spigoli in luce e in ombra."""
    pts = spots(rnd, step, 0.85, p.w, p.h)
    tone = [rnd.choice(tones) if tones and rnd.random() < 0.5 else None for _ in pts]
    owner = {}
    for y in range(p.h):
        for x in range(p.w):
            best = None
            for i, (cx, cy) in enumerate(pts):
                dx, dy = abs(x - cx), abs(y - cy)
                dx, dy = min(dx, p.w - dx), min(dy, p.h - dy) * squash
                d = dx * dx + dy * dy
                if best is None or d < best[0]:
                    best = (d, i)
            owner[(x, y)] = best[1]

    def own(x, y):
        return owner[(x % p.w, y % p.h)]
    for (x, y), i in owner.items():
        if own(x - 1, y) != i or own(x, y - 1) != i:
            p.put(x, y, crack)
        elif own(x - 2, y) != i or own(x, y - 2) != i or own(x - 1, y - 1) != i:
            p.put(x, y, light)
        elif own(x + 1, y) != i or own(x, y + 1) != i:
            p.put(x, y, dark)
        elif tone[i]:
            p.put(x, y, tone[i])


def strand(p, rnd, x, y, angle, length, width, light, main, dark, wander=0.35):
    """Una radice o un laccio che serpeggia: luce sopra, ombra sotto."""
    aim = angle
    for i in range(int(length)):
        aim += (rnd.random() - 0.5) * wander + (angle - aim) * 0.08
        x += math.cos(aim)
        y += math.sin(aim)
        w = width * (1 - 0.6 * i / length) if width > 1 else width
        nx, ny = -math.sin(aim), math.cos(aim)
        if ny < 0 or (ny == 0 and nx < 0):
            nx, ny = -nx, -ny
        p.put(round(x + nx * (w / 2 + 1)), round(y + ny * (w / 2 + 1)), dark)
        k = -w / 2
        while k <= w / 2:
            p.put(round(x + nx * k), round(y + ny * k), light if k < -w / 2 + 0.9 and w > 1 else main)
            k += 0.5


LEAVES = [["..aa", "abba", "ab.."], ["aa..", "abba", "..ba"], [".a.", "aba", "ab."], ["ab.", ".ba", "..a"]]
BIG_LEAVES = [["...aa.", ".aaba.", "aabaa.", "abaa..", "b....."], [".aa...", ".abaa.", "..abaa", "...aba", ".....b"],
              ["..a..", ".aba.", "aabaa", ".aba.", "..b.."]]
TUFTS = [["a..a.", ".a.a.", ".aba."], [".a..", ".a.a", ".ba."], ["a.a", ".ab"]]


def scatter(p, rnd, step, shapes, palettes, chance=1.0):
    """Disegnini sparsi (foglie, ciuffi, sassolini), ognuno coi colori di una delle tavolozze."""
    for (x, y) in spots(rnd, step):
        if rnd.random() < chance:
            stamp(p, x, y, rnd.choice(shapes), rnd.choice(palettes))


def pebbles(p, rnd, step, chance, light, main, dark, big=3.2):
    for (x, y) in spots(rnd, step):
        if rnd.random() > chance:
            continue
        rx = 1.6 + rnd.random() * (big - 1.6)
        ry = rx * 0.7
        for dy in range(-4, 5):
            for dx in range(-5, 6):
                d = (dx / rx) ** 2 + (dy / ry) ** 2
                if d <= 1:
                    p.put(x + dx, y + dy, light if dx + dy < -rx * 0.5 else main)
                elif (dx / rx) ** 2 + ((dy - 1) / ry) ** 2 <= 1:
                    p.put(x + dx, y + dy, dark)


# ---------------------------------------------------------------- pavimenti

def litter_floor(rnd):
    """Lettiera: muschio con foglie cadute, quasi tutte ormai color terra."""
    p = Patch("muschio_scuro")
    stain(p, rnd, "muschio_profondo", 0.3)
    scatter(p, rnd, 12, BIG_LEAVES, [{"a": "muschio_profondo", "b": "muschio"}, {"a": "muschio_profondo", "b": "muschio_profondo"}], 0.4)
    scatter(p, rnd, 16, BIG_LEAVES + LEAVES, [{"a": "corteccia", "b": "humus"}, {"a": "humus", "b": "corteccia"}, {"a": "ambra", "b": "corteccia"}], 0.36)
    scatter(p, rnd, 16, TUFTS, [{"a": "muschio", "b": "muschio"}], 0.55)
    return p


def meadow_floor(rnd):
    """Prato: erba a chiazze, ciuffi più chiari, qualche trifoglio."""
    p = Patch("muschio")
    stain(p, rnd, "muschio_scuro", 0.16, 24)
    scatter(p, rnd, 8, TUFTS, [{"a": "felce", "b": "felce"}], 0.45)
    scatter(p, rnd, 32, [["a.a", ".b.", "a.a"]], [{"a": "germoglio", "b": "felce"}], 0.7)
    return p


def wood_floor(rnd):
    """Ceppo: legno a venature lunghe, con i nodi che le fanno piegare."""
    p = Patch("corteccia")
    knots = [(rnd.randrange(N), rnd.randrange(N), 5 + rnd.random() * 3) for _ in range(2)]
    wave = noise(rnd, 24)
    for y in range(N):
        for x in range(N):
            v = y + wave(x, y) * 9
            for (kx, ky, r) in knots:
                dx, dy = (x - kx + N / 2) % N - N / 2, (y - ky + N / 2) % N - N / 2
                d = math.hypot(dx * 0.55, dy)
                v += (3.2 if dy > 0 else -3.2) * math.exp(-(d / r) ** 2)
            band = v % 8
            if band < 1 and wave(x + 31, y * 3) > 0.3:
                p.put(x, y, "humus")
            elif 1 <= band < 2 and wave(x + 57, y * 2) > 0.62:
                p.put(x, y, "nocciola")
    for (kx, ky, r) in knots:
        for dy in range(-4, 5):
            for dx in range(-7, 8):
                d = (dx / (r * 0.75)) ** 2 + ((dy + dx * 0.12) / (r * 0.42)) ** 2
                if d <= 1:
                    p.put(kx + dx, ky + dy, "humus" if d > 0.55 or d < 0.12 else "corteccia")
    scatter(p, rnd, 24, [["a"], ["aa"]], [{"a": "nocciola"}], 0.6)
    return p


def cave_floor(rnd):
    """Grotta: lastre di pietra crepate, con il muschio che fa luce nelle fessure."""
    p = Patch("prugna")
    slabs(p, rnd, 24, "inchiostro", "prugna_chiara", "prugna")
    stain(p, rnd, None, 0.1)
    light = noise(rnd, 16)
    for y in range(N):  # le crepe spariscono qua e là, la luce sugli spigoli solo a tratti
        for x in range(N):
            c = p.get(x, y)
            if c == "prugna_chiara" and light(x, y) < 0.6 or c == "inchiostro" and light(x + 40, y + 9) < 0.28:
                p.put(x, y, "prugna")
    for (x, y) in spots(rnd, 32):
        for _ in range(5):
            p.put(x + rnd.randrange(-3, 4), y + rnd.randrange(-2, 3), rnd.choice(["miele_scuro", "ambra", "lucciola"]))
    scatter(p, rnd, 24, [["ab"], ["a"]], [{"a": "prugna_chiara", "b": "inchiostro"}], 0.7)
    return p


def stream_floor(rnd):
    """Ruscello: greto di ciottoli lisci, con i rivoli d'acqua tra uno e l'altro."""
    p = Patch("prugna_chiara")
    stain(p, rnd, "prugna", 0.26, 16)
    pebbles(p, rnd, 12, 0.3, "topina", "prugna_chiara", "prugna", 4.4)
    pebbles(p, rnd, 24, 0.75, "lilla_grigio", "topina", "prugna", 3.2)
    for (x, y) in spots(rnd, 48):  # rivoli
        for i in range(9 + rnd.randrange(6)):
            p.put(x + i, y + round(math.sin(i / 2.5)), "stagno")
            if 2 < i < 7:
                p.put(x + i, y + 1 + round(math.sin(i / 2.5)), "stagno_notte")
    return p


def garden_floor(rnd):
    """Orto: terra lavorata a solchi, con zolle e germogli rimasti senza padrone."""
    p = Patch("nocciola")
    wave = noise(rnd, 24)
    for y in range(N):
        for x in range(N):
            v = (y + wave(x, y) * 4) % 12
            if v < 2 and wave(x * 1.0, y + 50) > 0.22:
                p.put(x, y, "corteccia")
            elif 2 <= v < 3 and wave(x + 20, y + 11) > 0.58:
                p.put(x, y, "corteccia")
    pebbles(p, rnd, 24, 0.5, "corteccia_chiara", "nocciola", "corteccia", 2.4)
    scatter(p, rnd, 24, [["a.a", ".b."], ["a..a", ".ba."]], [{"a": "felce", "b": "muschio"}], 0.55)
    return p


def bog_floor(rnd):
    """Torbiera: torba molle, cuscini di sfagno e pozze ferme che riflettono."""
    p = Patch("muschio_profondo")
    stain(p, rnd, "muschio_scuro", 0.22, 16)
    rim = noise(rnd, 6)
    water = set()
    for (cx, cy, rx, ry) in ((22, 26, 13, 6), (31, 31, 9, 5), (74, 70, 8, 4)):
        water |= {(x, y) for y in range(N) for x in range(N) if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 0.65 + rim(x, y) * 0.6}
    for (x, y) in water:
        p.put(x, y, "stagno_notte")
        if (x, (y - 1) % N) not in water:
            p.put(x, y, "prugna_notte")
    for (x, y) in spots(rnd, 8, 0.9):  # riflessi
        if all((x + i) % N < N and ((x + i) % N, y % N) in water and ((x + i) % N, (y - 1) % N) in water for i in range(4)):
            for i in range(4):
                p.put(x + i, y, "stagno")
    scatter(p, rnd, 16, TUFTS, [{"a": "muschio", "b": "muschio_scuro"}], 0.6)
    return p


def root_floor(rnd):
    """Radici: terra nera attraversata da radici sottili."""
    p = Patch("humus")
    stain(p, rnd, "prugna_notte", 0.24, 16)
    for k in range(5):
        strand(p, rnd, rnd.randrange(N), rnd.randrange(N), rnd.choice((0.3, -0.35, 2.7, 1.2)), 60 + rnd.randrange(30), 2.0,
               "corteccia", "corteccia", "prugna_notte")
    scatter(p, rnd, 24, [["ab"], ["ab", "bb"]], [{"a": "corteccia", "b": "ruggine"}], 0.7)
    return p


def beech_floor(rnd):
    """Faggio: il dorso liscio dei rami alti, con le lenticelle e il lichene."""
    p = Patch("prugna_chiara")
    stain(p, rnd, "topina", 0.09, 24)
    wave = noise(rnd, 24)
    for (x, y) in spots(rnd, 8, 0.9):
        if wave(x, y) < 0.35:
            continue
        for i in range(2 + rnd.randrange(6)):
            p.put(x + i, y, "prugna")
        p.put(x + 1, y + 1, "prugna")
    scatter(p, rnd, 32, LEAVES, [{"a": "ambra", "b": "miele_scuro"}, {"a": "corteccia", "b": "nocciola"}], 0.7)
    return p


def frost_floor(rnd):
    """Conca: neve ventata, a dune basse, con l'ombra azzurra nei solchi."""
    p = Patch("lilla_grigio")
    big, small = noise(rnd, 24), noise(rnd, 12)
    for y in range(N):
        for x in range(N):
            v = (y + big(x, y) * 15 + small(x, y) * 6) % 32
            size = 3 + small(x + 21, y + 5) * 12
            if v < size:
                p.put(x, y, "avena")
                if v < 1.5 and small(x + 9, y) > 0.4:
                    p.put(x, y, "panna")
            elif v < size + 1:
                p.put(x, y, "corteccia_chiara")
            elif v > 31 and small(x + 40, y) > 0.5:
                p.put(x, y, "topina")
    scatter(p, rnd, 24, [["a"], ["a.", ".a"]], [{"a": "panna"}, {"a": "rugiada"}], 0.8)
    return p


def cord_floor(rnd):
    """Lacci: terra nera, cordoni appena in rilievo e i puntini di luce del legno marcio."""
    p = Patch("inchiostro")
    stain(p, rnd, "prugna_notte", 0.32, 16)
    for k in range(5):
        strand(p, rnd, rnd.randrange(N), rnd.randrange(N), rnd.choice((0.2, -0.5, 1.9, 2.8)), 70, 1.6,
               "prugna", "prugna", "inchiostro_profondo", 0.5)
    for (x, y) in spots(rnd, 32):
        for _ in range(3):
            p.put(x + rnd.randrange(-3, 4), y + rnd.randrange(-2, 3), rnd.choice(["stagno", "felce", "germoglio"]))
    return p


def village_floor(rnd):
    """La Radura: prato curato, con i fiori a gruppetti e non a scacchiera."""
    p = Patch("muschio")
    stain(p, rnd, "muschio_scuro", 0.035, 16)
    scatter(p, rnd, 8, TUFTS, [{"a": "felce", "b": "felce"}, {"a": "muschio_scuro", "b": "muschio_scuro"}], 0.34)
    for (x, y) in spots(rnd, 48):
        petal = rnd.choice(["panna", "panna", "lucciola", "rosa_pallido"])
        for k in range(rnd.choice((2, 3, 4))):
            stamp(p, x + (k % 2) * 8 + rnd.randrange(-2, 3), y + (k // 2) * 7 + rnd.randrange(-2, 2), [".a.", "aba", ".a."], {"a": petal, "b": "miele"})
    return p


def snow_floor(rnd):
    """La Radura d'inverno: neve fresca, ombre leggere e fili d'erba che bucano."""
    p = Patch("avena")
    stain(p, rnd, "panna", 0.34, 24)
    big = noise(rnd, 24)
    for y in range(N):
        for x in range(N):
            v = (y + big(x, y) * 20) % 32
            if v < 1 and big(x + 30, y) > 0.45:
                p.put(x, y, "corteccia_chiara")
    scatter(p, rnd, 24, TUFTS, [{"a": "felce", "b": "corteccia_chiara"}, {"a": "nocciola", "b": "corteccia_chiara"}], 0.4)
    return p


# ---------------------------------------------------------------- pareti dall'alto

def earth_wall(rnd):
    p = Patch("humus")
    stain(p, rnd, "prugna_notte", 0.34, 16)
    pebbles(p, rnd, 24, 0.5, "corteccia", "humus", "prugna_notte", 4)
    for k in range(4):
        strand(p, rnd, rnd.randrange(N), rnd.randrange(N), rnd.choice((0.5, -0.6, 2.3, 1.4)), 70, 3.4, "nocciola", "corteccia", "prugna_notte")
    return p


def hedge_wall(rnd):
    p = Patch("muschio_profondo")
    clumps(p, rnd, 12, 8, 6.5, "muschio_profondo", "muschio_scuro", "muschio", None, 0.12)
    scatter(p, rnd, 12, [["a..a", ".a.a", ".aa."]], [{"a": "muschio"}], 0.5)
    return p


def rings_wall(rnd):
    """Il legno tagliato di netto: gli anelli degli anni attorno a due cuori."""
    p = Patch("inchiostro")
    hearts = [(24, 30, 1.0), (72, 78, 0.9)]
    wob = noise(rnd, 16)
    for y in range(N):
        for x in range(N):
            d = min(math.hypot((x - hx + N / 2) % N - N / 2, ((y - hy + N / 2) % N - N / 2) * 1.25) * k for (hx, hy, k) in hearts)
            v = (d + wob(x, y) * 5) % 7
            if v < 1.4:
                p.put(x, y, "humus")
            elif v < 2.2 and wob(x + 40, y) > 0.55:
                p.put(x, y, "corteccia")
            elif v > 6 and wob(x, y + 40) > 0.6:
                p.put(x, y, "prugna_notte")
    return p


def rock_wall(rnd):
    p = Patch("inchiostro")
    slabs(p, rnd, 16, "prugna_notte", "prugna", "prugna_notte", ("prugna_notte",))
    return p


def water_wall(rnd):
    """L'acqua fonda che sta tra una riva e l'altra: increspature e qualche riflesso."""
    p = Patch("stagno_notte")
    big = noise(rnd, 24)
    for (x, y) in spots(rnd, 12, 0.9):
        n = 4 + rnd.randrange(6)
        tone = "stagno" if big(x, y) > 0.35 else "prugna"
        for i in range(n):
            p.put(x + i, y - (1 if 1 < i < n - 2 else 0), tone)
    scatter(p, rnd, 32, [["aa"], ["a.a"]], [{"a": "rugiada"}], 0.6)
    return p


def brick_wall(rnd):
    """Il muretto dell'orto visto da sopra: mattoni scuri, qualcuno spaccato, erba nelle fughe."""
    p = Patch("humus")
    for row in range(N // 8):
        for col in range(N // 16):
            x0, y0 = col * 16 + (row % 2) * 8, row * 8
            tone = rnd.choice(["humus", "ruggine", "ruggine", "humus"])
            for y in range(8):
                for x in range(16):
                    if y == 0 or x == 0:
                        p.put(x0 + x, y0 + y, "prugna_notte")
                    else:
                        p.put(x0 + x, y0 + y, "corteccia" if tone == "humus" and y == 1 and x % 5 else "amanita_scura" if tone == "ruggine" and y == 1 and x % 7 else tone)
    scatter(p, rnd, 24, TUFTS, [{"a": "muschio", "b": "muschio_scuro"}], 0.5)
    return p


def moss_wall(rnd):
    p = Patch("prugna_notte")
    clumps(p, rnd, 16, 10, 7.5, "prugna_notte", "muschio_profondo", "muschio_scuro", None)
    scatter(p, rnd, 12, [["a"], ["a", "a"]], [{"a": "muschio"}, {"a": "stagno_notte"}], 0.6)
    return p


def roots_wall(rnd):
    p = Patch("prugna_notte")
    for k in range(17):
        strand(p, rnd, rnd.randrange(N), rnd.randrange(N), rnd.choice((0.7, 0.9, 2.2, 2.5, 1.5)), 75, 5, "ruggine" if k % 3 else "corteccia", "humus",
               "prugna_notte", 0.3)
    return p


def leaf_wall(rnd):
    """La chioma del faggio in autunno."""
    p = Patch("humus")
    clumps(p, rnd, 12, 8, 6.5, "humus", "corteccia", "ambra", None, 0.18)
    scatter(p, rnd, 12, LEAVES, [{"a": "ambra", "b": "miele_scuro"}, {"a": "ruggine", "b": "ambra"}], 0.42)
    return p


def ice_wall(rnd):
    p = Patch("stagno")
    slabs(p, rnd, 24, "stagno_notte", "rugiada", "stagno_notte", ("stagno",))
    for (x, y) in spots(rnd, 24):  # riflessi in diagonale nel ghiaccio
        for i in range(3 + rnd.randrange(4)):
            p.put(x + i, y - i, "rugiada")
    return p


def cords_wall(rnd):
    p = Patch("inchiostro_profondo")
    for k in range(16):
        strand(p, rnd, rnd.randrange(N), rnd.randrange(N), rnd.choice((1.2, 1.5, 1.8, 0.4)), 80, 4, "prugna", "inchiostro", "inchiostro_profondo", 0.35)
    scatter(p, rnd, 32, [["a"], ["a.a"]], [{"a": "stagno"}], 0.7)
    return p


def bush_wall(rnd):
    p = Patch("muschio_profondo")
    clumps(p, rnd, 16, 11, 9, "muschio_profondo", "muschio_scuro", "muschio", "felce", 0.1)
    return p


def snow_bush_wall(rnd):
    p = Patch("muschio_profondo")
    clumps(p, rnd, 16, 11, 9, "muschio_profondo", "muschio_scuro", "avena", "panna", 0.0, True)
    return p


# ---------------------------------------------------------------- fronte della parete (96x24, continuo)

def face_strip(rnd, kind, col):
    """Il fronte: un labbro in luce in alto, il materiale, il piede in ombra. `col` = colori del terreno."""
    p = Patch(col["mid"], N, T)
    hi, mid, lo, rim = col["high"], col["mid"], col["low"], col["rim"]
    wave, streak = noise(rnd, 12, N, T), noise(rnd, 4, N, T)
    if kind == "terra":  # strati di terra con sassi e radici che pendono
        for x in range(N):
            for y in range(T):
                if (y + round(wave(x, 0) * 5)) % 8 == 0 and wave(x, 12) > 0.3:
                    p.put(x, y, lo)
        for (x, y) in spots(rnd, 12, 0.8, N, T):
            for (dx, dy, c) in ((0, 0, hi), (1, 0, hi), (2, 0, mid), (0, 1, hi), (1, 1, mid), (2, 1, lo), (0, 2, lo), (1, 2, lo)):
                p.put(x + dx, max(5, min(18, y + dy)), c)
        hang(p, rnd, lo, hi, 11)
    elif kind == "corteccia":  # placche verticali di corteccia
        x = 0
        while x < N:
            w = rnd.choice((5, 6, 7, 8))
            for y in range(T):
                sway = round(math.sin(y / 5 + x) * 0.8)
                p.put(x + sway, y, lo)
                p.put(x + sway + 1, y, hi if wave(x, y) > 0.35 else mid)
            for y in (6 + rnd.randrange(12),):
                for i in range(1, w - 1):
                    p.put(x + i, y + (i % 2), lo)
            x += w
    elif kind == "roccia":
        slabs(p, rnd, 12, lo, hi, lo, (mid,), 0.8)
        for x in range(N):  # colature che scendono dal bordo
            if wave(x, 5) > 0.72:
                for y in range(3, 7 + round(wave(x, 9) * 8)):
                    p.put(x, y, hi if x % 2 else mid)
    elif kind == "cascata":
        for x in range(N):
            v = streak(x, 0) + rnd.random() * 0.3
            start, end = rnd.randrange(-6, 8), T - rnd.randrange(12)
            for y in range(T):
                c = lo if v < 0.42 else mid
                if v > 0.62 and start < y < end:
                    c = hi
                if v > 0.95 and start + 3 < y < start + 9:
                    c = "panna"
                p.put(x, y, c)
    elif kind == "mattoni":
        for row in range(4):
            for col_ in range(N // 12):
                x0, y0 = col_ * 12 + (row % 2) * 6, 3 + row * 5
                tone = rnd.choice((mid, mid, mid, col["alt"]))
                for y in range(5):
                    for x in range(12):
                        c = lo if y == 4 or x == 11 else hi if y == 0 and x < 9 else tone
                        if y0 + y < T:
                            p.put(x0 + x, y0 + y, c)
    elif kind == "muschio":
        clumps(p, rnd, 8, 6, 5, lo, mid, hi)
        hang(p, rnd, hi, col["rim"], 7)
    elif kind == "radici":
        for k in range(15):
            strand(p, rnd, rnd.randrange(N), -2, 1.57 + (rnd.random() - 0.5) * 0.7, 28, 4.5, hi, mid, lo, 0.4)
    elif kind == "foglie":
        clumps(p, rnd, 8, 6.5, 5, lo, mid, hi, col.get("top"), 0.0 if hi == "avena" else 0.12, hi == "avena")
    elif kind == "ghiaccio":  # candele di ghiaccio sotto l'orlo di neve
        for x in range(N):
            v = (x * 7 + round(wave(x, 0) * 6)) % 6
            for y in range(T):
                p.put(x, y, hi if v == 0 else lo if v == 3 else mid)
        for (x, _) in spots(rnd, 8, 0.9, N, 8):
            h = 5 + rnd.randrange(9)
            for y in range(2, 2 + h):
                p.put(x, y, "panna"); p.put(x + 1, y, "rugiada" if y < h else None); p.put(x + 2, y, "stagno_notte")
    # labbro: un filo scuro, il bordo in luce che ondeggia, l'ombra che gli sta sotto
    if kind not in ("foglie", "muschio"):
        for x in range(N):
            d = 2 + round(wave(x, 17) * 1.6)
            for y in range(d):
                p.put(x, y, rim)
            p.put(x, d, lo)
            if rnd.random() < 0.3:
                p.put(x, rnd.randrange(d), col.get("top", rim))
    # piede: ombra a denti, così la parete poggia invece di finire con una riga
    foot = noise(rnd, 6, N, T)
    for x in range(N):
        h = 2 + round(foot(x, 3) * 2.4)
        if kind == "cascata":
            for y in range(T - h - 1, T):
                p.put(x, y, "panna" if (x + y) % 3 else "rugiada")
            p.put(x, T - 1, "stagno")
            continue
        for y in range(T - h, T):
            p.put(x, y, "prugna_notte" if col.get("foot") is None else col["foot"])
        p.put(x, T - h - 1, lo)
    return p


def hang(p, rnd, main, light, step):
    """Radichette o fili di muschio che pendono dal bordo."""
    x = rnd.randrange(step)
    while x < p.w:
        n = 5 + rnd.randrange(9)
        xx = x
        for y in range(2, 2 + n):
            p.put(xx, y, light if y < 5 else main)
            if rnd.random() < 0.25:
                xx += rnd.choice((-1, 1))
        x += step // 2 + rnd.randrange(step)


# ---------------------------------------------------------------- cose speciali da posare sul pavimento

SPECIALS = {
    "fungo": (["..aaa..", ".abaaa.", "aaaabaa", "..ccc..", "...cd..", "...cd.."], ["..aa..", ".abaa.", "..cd..", "..cd.."]),
    "fiore": (["..a..", ".aba.", "..a..", "..c..", ".cc.."], [".a...", "aba..", ".a.a.", ".caba", ".c.a.", ".c.c."]),
    "cristallo": (["...a..", "..aba.", ".aabc.", ".abbc.", ".abbc.", "..bc.."], ["..a...", ".aba..", ".abca.", ".abcab", ".bbcbc"]),
}


def special(kind, k, colors):
    p = {}
    rows = SPECIALS[kind][k]
    ox, oy = (9, 9) if k == 0 else (8, 11)
    for dy, row in enumerate(rows):
        for dx, ch in enumerate(row):
            if ch != ".":
                p[(ox + dx, oy + dy)] = colors[ch]
    return p


# ---------------------------------------------------------------- i terreni

def _col(high, mid, low, rim, **more):
    return {"high": high, "mid": mid, "low": low, "rim": rim, **more}


# nome: pavimento, parete, (fronte, colori), bordo (in luce, in ombra), terra che si vede nei morsi del bordo, speciale
TERRAINS = {
    "lettiera": (litter_floor, earth_wall, ("terra", _col("nocciola", "corteccia", "humus", "nocciola", top="corteccia_chiara")),
                 ("nocciola", "corteccia"), "muschio_profondo", ("fungo", {"a": "rosa_canina", "b": "panna", "c": "avena", "d": "corteccia_chiara"})),
    "prato": (meadow_floor, hedge_wall, ("foglie", _col("muschio", "muschio_scuro", "muschio_profondo", "felce", foot="muschio_profondo")),
              ("felce", "muschio"), "muschio_scuro", ("fiore", {"a": "lucciola", "b": "miele", "c": "muschio_scuro"})),
    "ceppo": (wood_floor, rings_wall, ("corteccia", _col("corteccia", "humus", "prugna_notte", "nocciola", top="corteccia_chiara")),
              ("nocciola", "corteccia"), "humus", ("fungo", {"a": "miele_scuro", "b": "miele", "c": "avena", "d": "corteccia_chiara"})),
    "grotta": (cave_floor, rock_wall, ("roccia", _col("prugna_chiara", "prugna", "prugna_notte", "prugna_chiara", top="topina")),
               ("prugna_chiara", "prugna"), "inchiostro", ("cristallo", {"a": "lucciola", "b": "miele", "c": "miele_scuro"})),
    "ruscello": (stream_floor, water_wall, ("cascata", _col("rugiada", "stagno", "stagno_notte", "rugiada", top="panna")),
                 ("topina", "topina"), "prugna", ("fungo", {"a": "rugiada", "b": "panna", "c": "lichene", "d": "topina"})),
    "orto": (garden_floor, brick_wall, ("mattoni", _col("rosa_canina", "amanita_scura", "ruggine", "corallo", alt="rosa_canina", top="rosa_pallido")),
             ("rosa_canina", "amanita_scura"), "corteccia", ("fiore", {"a": "miele", "b": "ambra", "c": "muschio"})),
    "torbiera": (bog_floor, moss_wall, ("muschio", _col("muschio", "muschio_scuro", "muschio_profondo", "felce")),
                 ("muschio", "muschio_scuro"), "prugna_notte", ("fungo", {"a": "lilla_grigio", "b": "panna", "c": "topina", "d": "prugna_chiara"})),
    "radici": (root_floor, roots_wall, ("radici", _col("amanita_scura", "ruggine", "prugna_notte", "corteccia", top="nocciola")),
               ("amanita_scura", "ruggine"), "prugna_notte", ("fungo", {"a": "topina", "b": "lilla_grigio", "c": "prugna_chiara", "d": "prugna"})),
    "faggio": (beech_floor, leaf_wall, ("foglie", _col("miele_scuro", "ambra", "corteccia", "miele", top="miele", foot="humus")),
               ("miele_scuro", "ambra"), "prugna", ("fungo", {"a": "miele", "b": "lucciola", "c": "avena", "d": "nocciola"})),
    "conca": (frost_floor, ice_wall, ("ghiaccio", _col("rugiada", "stagno", "stagno_notte", "panna", top="avena", foot="stagno_notte")),
              ("panna", "avena"), "topina", ("cristallo", {"a": "panna", "b": "rugiada", "c": "stagno"})),
    "lacci": (cord_floor, cords_wall, ("radici", _col("prugna", "inchiostro", "inchiostro_profondo", "stagno_notte", top="germoglio", foot="inchiostro_profondo")),
              ("prugna_chiara", "prugna"), "inchiostro_profondo", ("cristallo", {"a": "germoglio", "b": "felce", "c": "muschio"})),
    "villaggio": (village_floor, bush_wall, ("foglie", _col("muschio", "muschio_scuro", "muschio_profondo", "felce", top="felce", foot="muschio_profondo")),
                  ("muschio", "muschio_scuro"), "muschio_scuro", None),
    "villaggio_neve": (snow_floor, snow_bush_wall, ("foglie", _col("avena", "muschio_scuro", "muschio_profondo", "panna", top="panna", foot="muschio_profondo")),
                       ("avena", "muschio_scuro"), "corteccia_chiara", None),
}


def bites(rnd, length, depth):
    """Profilo irregolare che si ripete dopo `length` pixel."""
    a = noise(rnd, 6, length, 6)
    return [round(a(i, 0) * depth) for i in range(length)]


def block(name, seed, C):
    """Il blocco dell'atlante di un terreno."""
    floor_fn, wall_fn, (kind, col), (lit, shaded), gap, extra = TERRAINS[name]
    img = Image.new("RGBA", (T * 12, T * 4), (0, 0, 0, 0))

    def paste(p, ox, oy):
        for (x, y), c in p.items():
            img.putpixel((ox + x, oy + y), C[c])
    paste(floor_fn(random.Random(seed)).cells, 0, 0)
    paste(wall_fn(random.Random(seed + 1)).cells, N, 0)
    paste(face_strip(random.Random(seed + 2), kind, col).cells, N * 2, 0)
    if extra:
        for k in range(2):
            p = special(extra[0], k, extra[1])
            dark = {(x + dx, y + dy) for (x, y) in p for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1))} - set(p)
            paste({q: "prugna_notte" for q in dark}, N * 2 + k * T, T)
            paste(p, N * 2 + k * T, T)
    rnd = random.Random(seed + 3)
    leafy = kind in ("foglie", "muschio")
    line = "muschio_profondo" if leafy and name != "faggio" else "humus" if name == "faggio" else "prugna_notte"
    long = T * 2
    shade = C["inchiostro_profondo"][:3] + (SHADOW,)
    # ombre sul pavimento: sotto la parete e lungo quella di sinistra
    drop, side = bites(rnd, long, 3.4), bites(rnd, long, 2.4)
    for i in range(long):
        for k in range(2 + drop[i]):
            img.putpixel((N * 2 + T * 2 + i, T + k), shade)
        for k in range(1 + side[i]):
            img.putpixel((N * 2 + T * 2 + (i // T) * T + k, T * 3 + i % T), shade)
    # bordi della parete: il pavimento morde il ciglio, poi il filo scuro e il ciglio
    left, right, top = bites(rnd, long, 3), bites(rnd, long, 3), bites(rnd, long, 3)
    for i in range(long):
        tile, along = i // T, i % T
        for (cut, rim, at) in ((left[i], lit, lambda k: (N * 2 + tile * T + k, T * 2 + along)),
                               (right[i], shaded, lambda k: (N * 2 + T * 2 + tile * T + T - 1 - k, T * 2 + along)),
                               (top[i], lit, lambda k: (N * 2 + tile * T + along, T * 3 + k))):
            for k in range(cut):
                img.putpixel(at(k), C[gap])
            img.putpixel(at(cut), C[line])
            img.putpixel(at(cut + 1), C[rim])
            if not leafy or i % 5 < 3:
                img.putpixel(at(cut + 2), C[rim if i % 7 else line])
            if i % 7 != 3:
                img.putpixel(at(cut + 3), C[line])
    return img


def atlas(C):
    img = Image.new("RGBA", (T * 12, T * 4 * len(TERRAINS)), (0, 0, 0, 0))
    for i, name in enumerate(TERRAINS):
        img.paste(block(name, 100 + i * 10, C), (0, i * T * 4))
    return img


# ---------------------------------------------------------------- sentiero e piazza del villaggio

def path_patch(rnd):
    """Terra battuta: chiazze calpestate, sassolini, i segni dei passi."""
    p = Patch("nocciola")
    pebbles(p, rnd, 16, 0.6, "corteccia_chiara", "nocciola", "corteccia", 2.6)
    scatter(p, rnd, 12, [["aaa", ".a."], ["aa"], [".aa", "aa."], ["a.a"]], [{"a": "corteccia"}], 0.7)
    return p


def plaza_patch(rnd):
    """Acciottolato: pietre tonde di misure diverse, consumate, con l'erba nelle fughe."""
    p = Patch("topina")
    slabs(p, rnd, 12, "corteccia", "lilla_grigio", "prugna_chiara", ("topina",), 1.25)
    worn = noise(rnd, 16)
    for y in range(N):
        for x in range(N):
            if p.get(x, y) == "lilla_grigio" and worn(x, y) < 0.5:
                p.put(x, y, "topina")
            elif p.get(x, y) == "corteccia" and worn(x + 50, y) > 0.74:
                p.put(x, y, "muschio")
    return p


def village_ground(C):
    """art/village/terreno.png: la toppa del sentiero e quella della piazza, una accanto all'altra."""
    img = Image.new("RGBA", (N * 2, N))
    for i, fn in enumerate((path_patch, plaza_patch)):
        for (x, y), c in fn(random.Random(300 + i)).cells.items():
            img.putpixel((i * N + x, y), C[c])
    return img
