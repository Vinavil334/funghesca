"""La Quercia che ricresce e le stagioni del villaggio: il germoglio accanto all'Anello, l'albero
della scena finale nelle sue età, la neve sui tetti e il prato d'inverno.

I disegni sono dizionari {(x, y): nome colore} senza contorno (lo aggiunge make_art.add_outline);
snow_cap lavora invece su un'immagine già fatta.
"""
import math
import random


def blob(p, cx, cy, rx, ry, color_at):
    """Un'ellisse; color_at(dx, dy) riceve la posizione da -1 a 1 e restituisce il colore."""
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = color_at(dx, dy)


def limb(p, x0, y0, x1, y1, w0, w1, rng):
    """Un ramo (o il tronco): si assottiglia da w0 a w1, luce a sinistra e corteccia a solchi."""
    steps = max(1, int(math.hypot(x1 - x0, y1 - y0)))
    for i in range(steps + 1):
        t = i / steps
        cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        w = max(1.0, w0 + (w1 - w0) * t)
        for k in range(int(-w / 2), int(w / 2) + 1):
            x, y = round(cx + k), round(cy)
            if k < -w * 0.25:
                c = "nocciola"
            elif k > w * 0.28:
                c = "humus"
            else:
                c = "humus" if w > 4 and (x * 7 + (y // 3) * 5) % 9 == 0 else "corteccia"
            p[(x, y)] = c


def leaf(p, x, y, side, size=1):
    """Una foglia di quercia, con i lobi: `side` dice da che parte sporge."""
    shape = [(0, 0), (1, -1), (2, -1), (1, 0), (2, 0), (3, -1), (3, 0), (4, -1), (2, -2), (4, 0)]
    if size > 1:
        shape += [(5, -1), (5, -2), (4, -2), (3, -2), (6, -2), (5, 0), (3, 1), (6, -1)]
    for (dx, dy) in shape:
        p[(x + dx * side, y + dy)] = "germoglio" if dy <= -1 else "felce"
    p[(x + 2 * side, y - 1)] = "muschio"


def sprout(stage):
    """Il germoglio della Quercia in un riquadro 48x48: 1 = una fogliolina nella neve, 2 = stretto
    dai lacci neri di Armilla, 3 = libero, con le foglie nuove. Attorno, un cerchio di sassi."""
    p = {}
    blob(p, 24, 40, 14, 5, lambda dx, dy: "corteccia" if dy < 0.2 else "humus")
    for k in range(12):  # i sassi, a cerchio
        a = math.tau * k / 12
        x, y = 24 + math.cos(a) * 16, 40 + math.sin(a) * 6
        blob(p, x, y, 2.4, 1.8, lambda dx, dy: "lilla_grigio" if dx + dy < 0 else "topina")
    if stage == 1:
        for (x, y) in ((14, 37), (15, 37), (16, 38), (31, 38), (32, 37), (33, 37), (20, 43), (21, 43), (28, 43)):
            p[(x, y)] = "panna"
    top = {1: 32, 2: 28, 3: 22}[stage]
    for y in range(top, 40):
        p[(24, y)] = "germoglio" if stage == 1 else "nocciola"
        if stage == 3:
            p[(25, y)] = "corteccia"
    if stage == 1:
        leaf(p, 25, top, 1)
        p[(23, top)] = "felce"
        p[(22, top - 1)] = "germoglio"
    elif stage == 2:
        leaf(p, 25, top, 1)
        leaf(p, 23, top + 2, -1)
        for y, half in ((30, 2), (33, 3), (36, 4)):  # i lacci girano intorno al fusto
            for x in range(24 - half, 25 + half):
                p[(x, y + (1 if x > 24 else 0))] = "prugna_notte" if x % 3 else "prugna"
        for (x0, y0, step) in ((28, 37, 1), (20, 37, -1)):
            for i in range(9):
                p[(x0 + i * step, y0 + (i % 3 == 1) + i // 4)] = "prugna_notte"
    else:
        leaf(p, 26, top + 5, 1, 2)
        leaf(p, 23, top + 7, -1, 2)
        leaf(p, 25, top, 1, 2)
        p[(24, top - 1)] = "germoglio"
        for (x, y, c) in ((12, 35, "rosa_pallido"), (35, 35, "lucciola"), (17, 34, "panna"), (31, 34, "rosa_pallido")):
            p[(x, y)] = c
            p[(x, y + 1)] = "felce"
    return p


def bench(old=False):
    """La panca di Mastro Coprino (48x48, poggia a y 40): un'asse su due ceppetti; vecchia, col muschio."""
    p = {}
    for x0 in (13, 31):
        for y in range(34, 41):
            for x in range(x0, x0 + 5):
                p[(x, y)] = "nocciola" if x == x0 else ("humus" if x > x0 + 3 else "corteccia")
    for x in range(10, 39):
        p[(x, 31)] = "corteccia_chiara"
        p[(x, 32)] = "nocciola"
        p[(x, 33)] = "humus" if x % 7 == 3 else "corteccia"
    for x in (11, 12, 36, 37):  # le teste dell'asse, coi loro anelli
        p[(x, 32)] = "avena"
    if old:
        for x in (*range(10, 18), *range(24, 31), 35, 36):
            p[(x, 31)] = "felce" if x % 3 else "germoglio"
        for (x, y) in ((11, 32), (13, 32), (26, 32), (28, 32), (14, 36), (32, 37), (32, 38)):
            p[(x, y)] = "muschio"
        for (x, c) in ((21, "ruggine"), (34, "ambra")):  # due funghetti sull'asse
            p[(x, 30)] = "avena"
            for k in (-1, 0, 1):
                p[(x + k, 29)] = c
    return p


def lamp(old=False):
    """Una lanterna appesa a un rametto piantato in terra (48x48, poggia a y 40); vecchia, con
    l'edera attorno e la luce ancora accesa."""
    p = {}
    for y in range(17, 41):
        x = 20 + (y in range(24, 31))
        p[(x, y)] = "nocciola"
        p[(x + 1, y)] = "corteccia"
    for (x, y) in ((22, 17), (23, 16), (24, 16), (25, 16), (26, 16), (27, 17), (19, 16), (18, 15)):
        p[(x, y)] = "corteccia"
    p[(27, 18)] = "humus"
    for x in range(25, 30):  # il cappellino e il fondo
        p[(x, 19)] = "miele_scuro"
        p[(x, 26)] = "miele_scuro"
    for y in range(20, 26):
        for x in range(24, 31):
            p[(x, y)] = "miele_scuro" if x in (24, 30) else ("panna" if x == 27 and y > 20 else "lucciola")
    blob(p, 20.5, 40, 5, 1.6, lambda dx, dy: "lilla_grigio" if dx < 0 else "topina")
    if old:
        for k, y in enumerate(range(19, 40, 2)):
            side = 1 if k % 2 else -1
            p[(20 + side, y)] = "felce"
            p[(20 + side * 2, y - 1)] = "germoglio" if k % 3 else "muschio"
            p[(20, y + 1)] = "muschio"
        blob(p, 20.5, 40, 6, 1.6, lambda dx, dy: "felce" if dx < 0 else "muschio")
    return p


def left_alone(old=False):
    """Il posto lasciato vuoto: niente, e dopo tanti anni un anello di funghi nuovi (48x48)."""
    p = {}
    if not old:
        return p
    caps = ("corallo", "miele", "ambra", "rosa_canina")
    for k in sorted(range(9), key=lambda k: math.sin(math.tau * k / 9)):
        a = math.tau * k / 9
        x, y = round(24 + math.cos(a) * 17), round(35 + math.sin(a) * 6)
        for d in range(3):
            p[(x, y - d)] = "avena"
        for d in range(-2, 3):
            p[(x + d, y - 3)] = caps[k % 4]
            if abs(d) < 2:
                p[(x + d, y - 4)] = caps[k % 4]
        p[(x - 1, y - 4)] = "panna"
    return p


# Quello che si può lasciare accanto al germoglio, nell'ordine delle opzioni della scelta
# "germoglio" (data/scelte.json); ognuno nuovo e invecchiato.
KEEPSAKES = [bench, lamp, left_alone]


# Le età della Quercia nella scena finale: larghezza della chioma, altezza, tronco, ciuffi di foglie.
AGES = [
    {"height": 26, "trunk": 2, "spread": 8, "clumps": 5, "size": 5},
    {"height": 58, "trunk": 5, "spread": 22, "clumps": 14, "size": 9},
    {"height": 112, "trunk": 12, "spread": 52, "clumps": 34, "size": 15},
    {"height": 176, "trunk": 24, "spread": 104, "clumps": 78, "size": 21},
]
OAK_W, OAK_H = 280, 200


def oak(age):
    """La Quercia a una certa età, in un riquadro OAK_W x OAK_H: poggia sul fondo, al centro."""
    a = AGES[age]
    rng = random.Random(40 + age)
    wood, crown = {}, {}
    cx, base = OAK_W // 2, OAK_H - 4
    top = base - a["height"]
    fork = base - int(a["height"] * 0.42)
    limb(wood, cx, base, cx, fork, a["trunk"], a["trunk"] * 0.7, rng)
    for k in range(int(a["trunk"] * 0.7)):  # il piede si allarga nelle radici
        spread = a["trunk"] * 0.5 + (a["trunk"] * 0.7 - k) ** 1.35 * 0.5
        for x in range(int(cx - spread), int(cx + spread) + 1):
            if (x * 3) % 7 or k < 2:
                wood.setdefault((x, base - k), "corteccia" if x < cx + spread * 0.3 else "humus")
    # i rami vanno ai ciuffi di foglie
    ry = (fork - top) * 0.62
    cy = top + ry * 0.92
    clumps = []
    for i in range(a["clumps"]):
        ang = i * 2.39996  # a girasole: ciuffi ben distribuiti
        r = math.sqrt((i + 0.5) / a["clumps"])
        clumps.append((cx + math.cos(ang) * r * a["spread"], cy + math.sin(ang) * r * ry, a["size"] * rng.uniform(0.75, 1.15)))
    for (x, y, s) in clumps[::3]:
        limb(wood, cx, fork + 2, x, y, max(1.0, a["trunk"] * 0.4), 1, rng)
    clumps.sort(key=lambda c: -c[1])  # prima quelli in basso, in ombra
    for (x, y, s) in clumps:
        depth = (y - (cy - ry)) / (2 * ry)

        def tone(dx, dy, depth=depth, x=x, y=y, s=s):
            px, py = int(x + dx * s), int(y + dy * s)
            n = (px * 13 + py * 7 + (px * py) % 5) % 11
            light = -dx * 0.5 - dy - depth * 0.9 + 0.35
            if light > 0.75 and n > 3:
                return "germoglio"
            if light > 0.15:
                return "felce" if n > 1 else "germoglio"
            if light > -0.6:
                return "muschio" if n > 1 else "felce"
            return "muschio_scuro" if n else "muschio"
        blob(crown, x, y, s, s * 0.72, tone)
        for k in range(int(s * 1.6)):  # il bordo a lobi, foglia per foglia
            t = math.tau * k / int(s * 1.6)
            lx, ly = x + math.cos(t) * s, y + math.sin(t) * s * 0.72
            blob(crown, lx, ly, 1.6, 1.4, lambda dx, dy, t=t, depth=depth: "muschio_scuro" if math.sin(t) > 0.3 or depth > 0.85 else ("felce" if math.sin(t) < -0.4 else "muschio"))
    if age >= 2:  # ghiande
        for (x, y, s) in clumps[::5]:
            gx, gy = int(x), int(y + s * 0.4)
            for (dx, dy, c) in ((0, 0, "corteccia"), (1, 0, "corteccia"), (0, 1, "miele"), (1, 1, "miele_scuro"), (0, 2, "miele_scuro")):
                crown[(gx + dx, gy + dy)] = c
    wood.update(crown)
    return wood


# ---------------------------------------------------------------- neve

def snow_cap(img, palette, depth=4):
    """Neve sui tetti: su ogni colonna i primi pixel sotto il contorno diventano neve, più spessa
    dove il tetto è piatto."""
    out = img.copy()
    w, h = img.size
    tops = []
    for x in range(w):
        y = next((y for y in range(h) if img.getpixel((x, y))[3] > 0), h)
        tops.append(y)
    for x in range(w):
        if tops[x] >= h - 6:
            continue
        slope = max(abs(tops[x] - tops[max(0, x - 1)]), abs(tops[min(w - 1, x + 1)] - tops[x]))
        thick = max(1, depth - slope) + (x * 7 % 5 == 0)
        for k in range(1, thick + 1):
            y = tops[x] + k
            if y < h and img.getpixel((x, y))[3] > 0:
                out.putpixel((x, y), palette["panna" if k < thick else "lilla_grigio"])
    return out


# ---------------------------------------------------------------- trappole della seconda parte

T = 24


def trap_branch(spent=False):
    """Ramo ballerino: un rametto in bilico sul vuoto; scattato, sta ancora oscillando."""
    p = {}
    tilt = 5 if spent else 0
    for x in range(2, 22):
        y = 13 + round((x - 12) / 10 * tilt)
        p[(x, y)] = "nocciola"
        p[(x, y + 1)] = "corteccia"
        if x % 6 == 0:
            p[(x, y + 2)] = "corteccia"
    for (x, y) in ((5, 11), (6, 10), (16, 11), (17, 10), (18, 11)):
        p[(x, y + round((x - 12) / 10 * tilt))] = "miele_scuro"
    for i in range(6):  # i fili di vento
        p[(4 + i, 18)] = "rugiada"
        p[(13 + i, 7)] = "rugiada"
    p[(10, 17)] = "rugiada"
    p[(19, 6)] = "rugiada"
    return p


def trap_ice(spent=False):
    """Ghiaccio sottile: una lastra chiara con le crepe; rotto, l'acqua scura e i pezzi attorno."""
    p = {}
    blob(p, 11.5, 13, 9.5, 6.5, lambda dx, dy: ("stagno_notte" if dx * dx + dy * dy < 0.6 else "rugiada") if spent
         else ("panna" if dx + dy < -0.7 else "rugiada"))
    if not spent:
        for (x, y) in ((11, 13), (10, 12), (9, 11), (8, 11), (12, 14), (13, 15), (12, 12), (13, 11), (14, 10), (15, 10), (10, 14), (9, 15)):
            p[(x, y)] = "stagno"
    else:
        for (x, y) in ((8, 12), (9, 12), (14, 14), (15, 14), (12, 11)):
            p[(x, y)] = "panna"
    return p


def trap_snow(spent=False):
    """Neve sul ramo: l'ombra di un mucchio pronto a cadere; caduto, è un mucchietto per terra."""
    p = {}
    if spent:
        blob(p, 12, 16, 8, 4, lambda dx, dy: "panna" if dy < 0.1 else "lilla_grigio")
        blob(p, 10, 13, 4, 3, lambda dx, dy: "panna")
        return p
    blob(p, 11.5, 17, 7, 2.4, lambda dx, dy: "topina")
    for x in range(3, 21):  # il ramo sopra
        p[(x, 6)] = "nocciola"
        p[(x, 7)] = "corteccia"
    blob(p, 11, 4.5, 7, 2.6, lambda dx, dy: "panna" if dy < 0.4 else "lilla_grigio")
    p[(12, 10)] = "panna"
    p[(9, 12)] = "panna"
    return p


def trap_noose(spent=False):
    """Laccio teso: un cappio di filo nero lucido; scattato, è un filo floscio e rotto."""
    p = {}
    if spent:
        for i in range(16):
            p[(4 + i, 15 + round(math.sin(i * 0.8) * 1.6))] = "prugna_notte" if i % 4 else "prugna_chiara"
        return p
    for k in range(40):
        a = math.tau * k / 40
        x, y = round(11.5 + math.cos(a) * 7.5), round(13 + math.sin(a) * 4.5)
        p[(x, y)] = "prugna_chiara" if math.sin(a) < -0.6 else "prugna_notte"
        p[(x, y + 1)] = "prugna_notte"
    for i in range(6):
        p[(18 + i // 2, 12 - i)] = "prugna_notte"
    return p


TRAPS = [trap_branch, trap_ice, trap_snow, trap_noose]


# ---------------------------------------------------------------- migliorie nuove di Mastro Coprino

def hearth():
    """Focolare di sasso (48x48): un anello di pietre con il fuoco e un paiolo di tisana."""
    p = {}
    blob(p, 24, 40, 15, 5, lambda dx, dy: "inchiostro" if dx * dx + dy * dy < 0.55 else "topina")
    for k in range(11):
        a = math.tau * k / 11
        blob(p, 24 + math.cos(a) * 14, 40 + math.sin(a) * 4.6, 3.2, 2.6, lambda dx, dy: "lilla_grigio" if dx + dy < 0 else "topina")
    for (dx, h, c) in ((-6, 7, "ruggine"), (-3, 11, "ambra"), (0, 14, "miele"), (3, 11, "ambra"), (6, 7, "ruggine"), (-1, 9, "lucciola"), (1, 8, "lucciola")):
        for i in range(h):
            half = max(0, round((1 - i / h) * 2.4))
            for x in range(-half, half + 1):
                p[(24 + dx + x, 40 - i)] = c
    for y in range(12, 42):  # i due pali e la traversa
        for x in (8, 39):
            p[(x, y)] = "nocciola"
            p[(x + 1, y)] = "corteccia"
    for x in range(7, 42):
        p[(x, 12)] = "nocciola"
        p[(x, 13)] = "corteccia"
    for y in range(14, 18):
        p[(24, y)] = "topina"
    blob(p, 24, 22, 6, 4.5, lambda dx, dy: "topina" if dx < -0.3 else "inchiostro")
    for x in range(18, 31):
        p[(x, 18)] = "lilla_grigio"
    return p


def perch():
    """Posatoio della Ghiandaia (48x48): un ramo secco piantato in terra, col nido e una campanella."""
    p = {}
    for y in range(12, 46):
        p[(24, y)] = "nocciola"
        p[(25, y)] = "corteccia"
        p[(23, y)] = "nocciola" if y > 30 else "corteccia"
    for i in range(10):
        p[(25 + i, 20 - i // 3)] = "corteccia"
        p[(24 - i, 26 - i // 2)] = "corteccia"
    blob(p, 24, 10, 9, 4.5, lambda dx, dy: ("humus" if dy < -0.25 else "nocciola") if (int(dx * 9) + int(dy * 4)) % 3 else "corteccia_chiara")
    for (x, y, c) in ((21, 8, "miele"), (22, 8, "miele"), (25, 7, "stagno"), (26, 7, "rugiada"), (27, 8, "miele_scuro")):
        p[(x, y)] = c
    for (x, y) in ((34, 18), (33, 19), (34, 19), (35, 19), (33, 20), (34, 20), (35, 20), (32, 21), (33, 21), (34, 21), (35, 21), (36, 21)):
        p[(x, y)] = "miele"
    p[(34, 22)] = "miele_scuro"
    for x in range(19, 31):
        if x % 3:
            p[(x, 46)] = "corteccia"
    return p


UPGRADES = [hearth, perch]
