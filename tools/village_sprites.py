"""Costruzioni della Radura da 48x48: la casetta-fungo, il Nodo del Micelio, l'ingresso delle spedizioni.

Disegni {(x, y): nome colore} senza contorno (lo aggiunge make_art.pixels_image). Porta, finestra e
comignolo della casetta devono restare dove li accende VillageLayer (finestra in 30,27).
"""
import math
import random

from forest_sprites import limb


def _ellipse(p, cx, cy, rx, ry, color_at):
    """color_at(dx, dy, d) riceve la posizione da -1 a 1 e la distanza al quadrato; None = niente."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            d = dx * dx + dy * dy
            if d <= 1:
                c = color_at(dx, dy, d)
                if c:
                    p[(x, y)] = c


def _tufts(p, rnd, xs, y):
    """Ciuffi d'erba alla base: la casa sta nel prato, non appoggiata sopra."""
    for x in xs:
        for (dx, h) in ((-1, 2), (0, 3 + rnd.randrange(2)), (1, 2)):
            for k in range(h):
                p[(x + dx, y - k)] = "felce" if k == h - 1 else "muschio"


def _thread(p, points, w0, w1):
    """limb con la curva: un filo di micelio, chiaro sopra e verde sotto."""
    limb(p, points, w0, w1, "germoglio", "lichene", "felce")


def mushroom_house():
    """Casetta-fungo: il gambo panciuto fa da muro, il cappello da tetto, le lamelle fanno ombra sulla porta."""
    p = {}
    for y in range(21, 46):  # gambo: stretto sotto il cappello, largo a terra
        half = 11 + ((y - 21) / 24) ** 2 * 3.5
        for x in range(int(24 - half), int(24 + half) + 1):
            k = (x - 24) / half
            c = "panna" if k < -0.55 else "avena" if k < 0.45 else "corteccia_chiara" if k < 0.82 else "lilla_grigio"
            if (x * 5 + (y // 5) * 3) % 13 == 0 and -0.5 < k:
                c = "corteccia_chiara" if c == "avena" else c
            if y < 25:  # ombra del cappello
                c = "corteccia_chiara" if k < 0.45 else "lilla_grigio"
            p[(x, y)] = c
    for y in range(30, 46):  # porta ad arco con lo stipite
        for x in range(17, 29):
            arch = ((x - 22.5) / 5.5) ** 2 + ((y - 35.5) / 5.5) ** 2
            if arch <= 1 or (y >= 35 and 17 <= x <= 28):
                inner = ((x - 22.5) / 4) ** 2 + ((y - 35.5) / 4) ** 2 <= 1 or (y >= 35 and 19 <= x <= 26)
                p[(x, y)] = ("humus" if x in (21, 24) else "corteccia") if inner else "nocciola" if x < 26 else "corteccia"
    p[(25, 39)] = "miele"; p[(25, 40)] = "miele_scuro"
    for x in range(17, 29):  # gradino di pietra
        p[(x, 45)] = "topina"; p[(x, 44)] = "lilla_grigio"
    _ellipse(p, 30.5, 27, 3.6, 3.6, lambda dx, dy, d: "nocciola" if d > 0.55 else "lucciola" if dy < 0 else "miele")
    for k in range(-2, 3):
        p[(30, 27 + k)] = "corteccia"; p[(30 + k, 27)] = "corteccia"
    for x in range(4, 45):  # lamelle sotto il cappello
        for y in range(20, 23 if 7 < x < 41 else 22):
            p[(x, y)] = "corteccia_chiara" if x % 3 else "nocciola"

    def cap(dx, dy, d):
        if dy > 0.02:
            return None
        light = dx * 0.75 + dy
        if dy > -0.12 or light > 0.35:
            return "ruggine" if dy > -0.07 else "amanita_scura"
        return "corallo" if light < -1.02 and d < 0.86 else "amanita_scura" if light > 0.02 else "rosa_canina"
    _ellipse(p, 24, 21, 23.5, 19.5, cap)
    for (x, y, r) in ((13, 11, 2.7), (23, 6, 2.3), (33, 11, 2.6), (19, 15, 1.7), (40, 16, 1.7), (6, 16, 1.6), (27, 15, 1.9)):  # verruche bianche
        _ellipse(p, x, y, r + 0.6, r, lambda dx, dy, d: "panna" if dx + dy < 0.5 else "rosa_pallido")
    _tufts(p, random.Random(5), (10, 14, 32, 37), 46)
    return p


def mycelium_node():
    """Nodo del Micelio: un ceppo vivo da cui i fili luminosi scendono nel prato e si diramano."""
    p = {}
    for pts in ([(17, 32), (10, 36), (5, 36), (1, 41)], [(11, 36), (9, 41), (4, 46)], [(20, 33), (17, 40), (19, 46)],
                [(28, 33), (30, 39), (26, 46)], [(31, 32), (38, 35), (42, 41), (46, 42)], [(37, 35), (42, 34), (47, 36)], [(30, 38), (35, 42), (36, 46)]):
        _thread(p, pts, 3.2, 1)
    for y in range(17, 35):  # il ceppo, che si allarga a terra
        half = 9.5 + max(0, y - 28) * 0.7
        for x in range(int(24 - half), int(24 + half) + 1):
            k = (x - 24) / half
            c = "nocciola" if k < -0.62 else "corteccia" if k < 0.55 else "humus"
            if (x * 7 + y // 6) % 6 == 0 and k > -0.6:
                c = "humus"
            p[(x, y)] = c
    _ellipse(p, 24, 17, 10, 4.2, lambda dx, dy, d: "corteccia" if d > 0.8 else "corteccia_chiara" if int(d * 5) % 2 else "biglietto")
    for pts in ([(23, 17), (19, 21), (20, 26), (17, 32)], [(24, 17), (27, 22), (25, 27), (28, 33)], [(27, 23), (31, 27), (31, 32)]):
        _thread(p, pts, 2, 2)  # i fili escono dal cuore del legno
    for (x, base, h, r) in ((24, 17, 11, 4.4), (17, 17, 5, 2.4), (31, 17, 7, 2.8)):  # funghetti di luce
        for y in range(base - h, base + 1):
            p[(x, y)] = "panna"
        _ellipse(p, x, base - h, r, r * 0.85, lambda dx, dy, d: None if dy > 0.25 else "lucciola" if dx + dy < -0.5 else "lichene" if dy < 0 else "germoglio")
    for (x, y) in ((1, 41), (4, 46), (46, 42), (47, 36), (36, 46), (19, 46)):
        p[(x, y)] = "lucciola"
    return p


def burrow_entrance():
    """Ingresso delle spedizioni: una tana sotto una zolla d'erba, con le radici ad arco e i gradini."""
    p = {}
    rnd = random.Random(9)

    def mound(dx, dy, d):
        if dy > 0.75:
            return None
        if dy < -0.35 + 0.1 * math.sin(dx * 17):
            return "felce" if dx + dy < -0.75 and d < 0.9 else "muschio" if dx < 0.45 else "muschio_scuro"
        return "corteccia" if dx < 0.5 else "humus"
    _ellipse(p, 24, 29, 23, 21, mound)
    for _ in range(14):  # sassolini nella terra
        x, y = rnd.randrange(3, 45), rnd.randrange(27, 42)
        if p.get((x, y)) == "corteccia":
            p[(x, y)] = "nocciola"; p[(x + 1, y)] = "nocciola"
    _ellipse(p, 24, 32, 14, 12.5, lambda dx, dy, d: "inchiostro_profondo" if d < 0.75 else "prugna_notte")
    for i, (y, half) in enumerate(((42, 10), (38, 8), (35, 6))):  # gradini che scendono nel buio
        for x in range(24 - half, 24 + half + 1):
            p[(x, y)] = ("nocciola", "corteccia", "humus")[i]
            p[(x, y + 1)] = ("corteccia", "humus", "prugna_notte")[i]
            p[(x, y + 2)] = ("humus", "prugna_notte", "prugna_notte")[i]
    for pts, w in (([(8, 45), (8, 35), (11, 24), (19, 18), (28, 18), (34, 21)], 4.5), ([(40, 45), (40, 34), (36, 23), (28, 17)], 4), ([(12, 27), (15, 31), (14, 35)], 1.6),
                   ([(31, 19), (30, 24), (32, 26)], 1.6), ([(20, 18), (21, 22)], 1.4)):
        limb(p, pts, w, max(1.2, w * 0.5), "corteccia", "nocciola", "humus")
    for x in range(4, 45):  # l'erba spiove sull'arco
        h = 1 + rnd.randrange(3)
        top = min((y for y in range(8, 30) if p.get((x, y)) in ("corteccia", "humus", "nocciola")), default=None)
        if top is not None and rnd.random() < 0.7:
            for y in range(top, top + h):
                p[(x, y)] = "muschio" if x < 34 else "muschio_scuro"
    for (x, y) in ((4, 43), (44, 43)):
        _ellipse(p, x, y, 3.4, 2.6, lambda dx, dy, d: "lilla_grigio" if dx + dy < -0.3 else "topina" if dy < 0.4 else "prugna_chiara")
    for (x, y) in ((13, 12), (33, 13)):  # due funghetti sulla zolla
        for k in range(3):
            p[(x, y - k)] = "avena"
        _ellipse(p, x, y - 3, 3, 2.4, lambda dx, dy, d: None if dy > 0.3 else "corallo" if dx + dy < -0.6 else "rosa_canina")
    return p
