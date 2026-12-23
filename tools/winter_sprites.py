"""Nemici della seconda parte (Orto dimenticato, Cima del faggio, Conca di brina, Lacci neri).

Ogni nemico è una funzione (fotogramma) -> {(x, y): nome colore}: 24x24, guarda a sinistra, senza
contorno (lo aggiunge make_art.outlined). L'elenco ENEMIES alla fine dice come si chiama ogni foglio.
Stesso modo di disegnare degli altri: masse tonde con la luce dall'alto a sinistra, pochi colori,
un particolare che si riconosce da lontano.
"""
import math

T = 24


# ---------------------------------------------------------------- pezzi in comune

def blob(p, cx, cy, rx, ry, main, light=None, dark=None, y_min=0, y_max=T - 1):
    """Un'ellisse ombreggiata: luce in alto a sinistra, ombra in basso a destra."""
    for y in range(max(0, y_min), min(T, y_max + 1)):
        for x in range(T):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            color = main
            if light and dx < 0.1 and dy < -0.35 and dx + dy < -0.55:
                color = light
            elif dark and (dy > 0.45 or dx + dy > 0.95):
                color = dark
            p[(x, y)] = color


def line(p, x0, y0, x1, y1, color):
    """Un segmento di un pixel."""
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        p[(round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps))] = color


def path(p, points, color):
    """Una spezzata: zampe piegate, antenne, code."""
    for a, b in zip(points, points[1:]):
        line(p, a[0], a[1], b[0], b[1], color)


def dots(p, color, points):
    for q in points:
        p[q] = color


def face(p, x, y, big=True):
    """L'occhio di profilo: due pixel scuri con la luce."""
    p[(x, y)] = "panna"
    p[(x, y + 1)] = "prugna_notte"
    if big:
        p[(x + 1, y)] = "prugna_notte"
        p[(x + 1, y + 1)] = "prugna_notte"


# ---------------------------------------------------------------- Orto dimenticato

def earwig(f):
    """Forbicina: corpo lungo e lucido, la coda a pinza alzata sopra la schiena."""
    p = {}
    for i in range(6):
        blob(p, 6 + i * 2.2, 16 - (i > 3) * (i - 3) * 1.4, 2.6, 2.6, "ruggine" if i % 2 else "amanita_scura", None, "ruggine")
    blob(p, 4, 15, 2.8, 2.6, "rosa_canina", "corallo", "amanita_scura")
    p[(3, 14)] = "lucciola"
    path(p, [(3, 12), (1, 9), (3, 7)], "nocciola")
    o = f
    path(p, [(18, 11), (21, 9 - o), (21, 5 - o), (18, 3)], "miele_scuro")
    path(p, [(17, 11), (15 - o, 9), (14 - o, 6), (16, 4)], "miele_scuro")
    dots(p, "miele", [(21, 6 - o), (14 - o, 7), (20, 9 - o)])
    for i, x in enumerate((7, 10, 13)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 18), (x - 1, 20 - up), (x - 2, 21 - up)], "ruggine")
    return p


def aphid(f):
    """Afide: una goccia verde chiaro, gonfia di linfa, con due codine e le gambe sottili."""
    p = {}
    blob(p, 14, 13 + f * 0.4, 6.4, 6, "germoglio", "lichene", "felce")
    blob(p, 7, 15, 3, 2.8, "germoglio", "lichene", "felce")
    p[(6, 14)] = "amanita_scura"; p[(6, 15)] = "prugna_notte"
    path(p, [(6, 12), (3, 9 + f), (1, 10 + f)], "felce")
    path(p, [(18, 9), (20, 6)], "felce"); path(p, [(16, 8), (17, 4)], "felce")
    dots(p, "lucciola", [(20, 5), (17, 3 + f)])
    for i, x in enumerate((9, 13, 17)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 18), (x - 1, 21 - up)], "muschio")
    dots(p, "felce", [(13, 10), (16, 11), (12, 14), (17, 15)])
    return p


def potato_beetle(f):
    """Dorifora: cupola gialla a righe nere, testa arancio a puntini."""
    p = {}
    blob(p, 14, 13, 8, 6.4, "miele", "lucciola", "miele_scuro", y_max=18)
    for x in (9, 12, 15, 18):
        for y in range(7, 19):
            xx = x + round((13 - y) * 0.12 * (1 if x > 13 else -1) * -1)
            if (xx, y) in p:
                p[(xx, y)] = "inchiostro"
    blob(p, 5, 14.5, 3.4, 3.2, "corallo", None, "rosa_canina")
    dots(p, "prugna_notte", [(4, 14), (6, 13), (6, 16), (3, 14)])
    p[(3, 13)] = "panna"
    path(p, [(4, 11), (2, 8 + f)], "inchiostro")
    for i, x in enumerate((8, 13, 18)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 19), (x - 1, 21 - up)], "rosa_canina")
    return p


def rose_chafer(f):
    """Cetonia dorata: scarabeo tozzo verde e oro che apre un'elitra per farsi ammirare."""
    p = {}
    for x in range(12, 22):  # l'ala che spunta
        for y in range(3 + f, 9):
            if ((x - 17) / 5) ** 2 + ((y - 7 - f) / 3.4) ** 2 <= 1:
                p[(x, y)] = "lichene" if (x + y) % 3 else "rugiada"
    blob(p, 13.5, 13, 8.4, 6.6, "felce", "lucciola", "muschio", y_max=19)
    for y in range(7, 20):
        if (12, y) in p:
            p[(12, y)] = "muschio_scuro"
    dots(p, "miele", [(8, 10), (9, 9), (10, 9), (15, 9), (16, 9), (17, 10), (19, 12)])
    dots(p, "panna", [(17, 14), (15, 16), (9, 15), (19, 15)])
    blob(p, 4.5, 14, 3, 3, "muschio", "germoglio", "muschio_scuro")
    face(p, 3, 13, False)
    path(p, [(3, 11), (1, 9), (1, 7 + f)], "miele_scuro"); dots(p, "miele", [(0, 7 + f), (1, 6 + f)])
    for i, x in enumerate((7, 13, 18)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 19), (x - 2, 21 - up)], "muschio_scuro")
    return p


def mole_cricket(f):
    """Grillotalpa: velluto bruno, zampe a rastrello davanti, un filo di paglia in bocca."""
    p = {}
    blob(p, 16, 15, 7, 4.8, "nocciola", "biglietto", "corteccia")
    for x in (14, 17, 20):
        for y in range(10, 20):
            if (x, y) in p:
                p[(x, y)] = "corteccia"
    blob(p, 9, 13, 5.4, 5.2, "corteccia", "nocciola", "humus")
    blob(p, 4.6, 13, 3, 3, "nocciola", "biglietto", "corteccia")
    face(p, 3, 12)
    line(p, 2, 15, 0, 13, "miele"); p[(0, 12)] = "lucciola"
    path(p, [(4, 10), (3, 6), (1, 4 + f)], "corteccia"); path(p, [(6, 10), (7, 6), (6, 3 + f)], "corteccia")
    d = f
    path(p, [(8, 17), (6, 18 + d), (4, 18 + d)], "nocciola")
    for k in range(4):  # il rastrello
        p[(1 + k, 19 + d)] = "biglietto"; p[(1 + k, 18 + d)] = "biglietto"
        if k % 2 == 0:
            p[(1 + k, 20 + d)] = "biglietto"
    path(p, [(15, 19), (14, 21 - d)], "corteccia"); path(p, [(19, 19), (21, 17), (22, 21 - d)], "corteccia")
    path(p, [(22, 14), (23, 11)], "corteccia")
    return p


# ---------------------------------------------------------------- Cima del faggio

def wasp(f):
    """Vespa: vita sottile, addome a goccia a strisce, pungiglione; vola inclinata."""
    p = {}
    for (cx, cy) in ((12, 5 + f * 2), (16, 6 + f)):
        for y in range(1, 11):
            for x in range(6, 23):
                if ((x - cx) / 4.6) ** 2 + ((y - cy) / 2.4) ** 2 <= 1:
                    p[(x, y)] = "rugiada" if (x + y) % 4 else "panna"
    blob(p, 9.5, 12, 3.2, 3, "inchiostro", "prugna", None)
    blob(p, 5, 13, 2.8, 2.8, "miele", "lucciola", "miele_scuro")
    p[(4, 12)] = "prugna_notte"; p[(4, 13)] = "prugna_notte"; p[(3, 12)] = "panna"
    path(p, [(4, 10), (2, 8)], "inchiostro"); path(p, [(6, 10), (5, 7)], "inchiostro")
    for i in range(9):
        r = [1, 2, 3, 3.4, 3.2, 2.8, 2, 1.4, 0.6][i]
        for y in range(T):
            yy = 14 + i * 0.6
            if abs(y - yy) <= r:
                p[(12 + i, y)] = "miele" if (i // 2) % 2 else "inchiostro"
    dots(p, "topina", [(21, 20), (22, 21)])
    path(p, [(9, 15), (8, 18), (6, 18 + f)], "inchiostro"); path(p, [(11, 15), (11, 19 + f)], "inchiostro")
    return p


def procession(f):
    """Processionaria: bruco di seta con ciuffi di peli che pungono."""
    p = {}
    for i in range(6):
        y = 15 - round(1.6 * abs(math.sin((i + f * 0.7) * 1.1)))
        blob(p, 19 - i * 2.8, y, 2.6, 3, "nocciola" if i % 2 else "miele_scuro", "biglietto", "corteccia")
        for dx in (-1, 0, 1):
            line(p, round(19 - i * 2.8), y - 3, round(19 - i * 2.8) + dx * 2, y - 6 + abs(dx), "panna" if dx == 0 else "lilla_grigio")
        p[(round(19 - i * 2.8), y + 3)] = "humus"
    blob(p, 3.6, 15, 2.6, 2.8, "humus", "corteccia", None)
    p[(2, 14)] = "lucciola"; p[(4, 14)] = "lucciola"
    return p


def tit(f):
    """Cinciallegra: palla di piume gialla e blu, guancia bianca, becco corto."""
    p = {}
    path(p, [(17, 14), (20, 12), (23, 11)], "stagno_notte"); path(p, [(17, 15), (21, 13)], "stagno")
    blob(p, 12.5, 13, 7, 6.6, "miele", "lucciola", "miele_scuro")
    for y in range(8, 18):  # ala
        for x in range(12, 20):
            if ((x - 15) / 4.4) ** 2 + ((y - 12 - f) / 4) ** 2 <= 1:
                p[(x, y)] = "stagno" if y > 10 + f else "rugiada"
    line(p, 13, 15 + f, 18, 13 + f, "panna")
    blob(p, 7.6, 8, 4.8, 4.4, "inchiostro", "stagno_notte", None)
    blob(p, 7.4, 9.6, 2.6, 1.8, "panna", None, None)
    p[(5, 7)] = "panna"; p[(6, 7)] = "prugna_notte"
    dots(p, "prugna_chiara", [(2, 9), (1, 9), (2, 8)])
    line(p, 9, 13, 10, 18, "inchiostro")
    path(p, [(11, 19), (11, 21), (9, 21)], "nocciola"); path(p, [(14, 19), (14, 21 - f), (12, 21 - f)], "nocciola")
    return p


def longhorn(f):
    """Cerambice: corpo stretto color corteccia e antenne lunghissime che si curvano all'indietro."""
    p = {}
    blob(p, 14, 15, 7.4, 3.8, "stagno", "rugiada", "stagno_notte")
    dots(p, "prugna_notte", [(11, 13), (11, 14), (15, 13), (15, 14), (19, 14), (13, 17), (17, 17)])
    blob(p, 5.4, 14.4, 3, 2.8, "stagno_notte", "stagno", None)
    p[(4, 13)] = "lucciola"
    ant = [(4, 11), (4, 7), (8, 3 + f), (14, 2 + f), (20, 4 + f), (23, 7 + f)]
    path(p, ant, "rugiada")
    for i in range(5, 24, 4):
        for q in list(p):
            if q[0] == i and q[1] < 10:
                p[q] = "inchiostro"
    path(p, [(5, 11), (7, 8), (12, 6 + f), (18, 8 + f)], "stagno")
    path(p, [(3, 16), (1, 17), (3, 18)], "inchiostro")
    for i, x in enumerate((9, 14, 19)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 18), (x + 1, 20 - up), (x, 21 - up)], "stagno_notte")
    return p


def squirrel(f):
    """Scoiattolo: la coda più grande di lui, ciuffi alle orecchie, una ghianda stretta al petto."""
    p = {}
    for y in range(1, 21):  # coda a esse
        for x in range(12, 24):
            d1 = ((x - 18.5) / 4.8) ** 2 + ((y - 7 - f * 0.6) / 6.2) ** 2
            d2 = ((x - 18) / 3.4) ** 2 + ((y - 15) / 5) ** 2
            if d1 <= 1 or d2 <= 1:
                p[(x, y)] = "rosa_canina" if x < 20 else "amanita_scura"
                if d1 < 0.35:
                    p[(x, y)] = "corallo"
    blob(p, 11, 16, 4.6, 5.2, "rosa_canina", "corallo", "amanita_scura")
    blob(p, 9, 17, 2.2, 3.6, "avena", None, None)
    blob(p, 7.6, 9, 4.4, 3.8, "rosa_canina", "corallo", None)
    blob(p, 5, 11, 1.8, 1.3, "avena", None, None)
    p[(3, 10)] = "prugna_notte"
    face(p, 6, 8)
    dots(p, "amanita_scura", [(8, 5), (9, 4), (9, 5), (10, 3), (6, 5), (6, 4), (5, 3)])
    dots(p, "nocciola", [(5, 15), (6, 15), (5, 16), (6, 16)]); dots(p, "corteccia", [(4, 14), (5, 14), (6, 14), (7, 14)])
    p[(5, 13)] = "corteccia"
    dots(p, "amanita_scura", [(7, 16), (8, 16)])
    for x in range(7, 14):
        p[(x, 21)] = "amanita_scura" if x > 8 else "rosa_canina"
    return p


def jay(f):
    """Ghiandaia: ciuffo ritto, petto rosato, il lampo azzurro a righe sull'ala, coda scura."""
    p = {}
    path(p, [(17, 15), (23, 19)], "inchiostro"); path(p, [(17, 16), (22, 20)], "inchiostro"); path(p, [(17, 14), (23, 18)], "prugna")
    blob(p, 12.5, 13, 7, 5.8, "nocciola", "rosa_pallido", "corteccia")
    blob(p, 7.4, 7.4, 4.4, 4, "nocciola", "rosa_pallido", None)
    crest = -f
    dots(p, "corteccia", [(8, 3 + crest), (9, 3 + crest), (10, 2 + crest), (9, 4), (10, 4), (11, 3 + crest), (11, 4), (11, 5)])
    dots(p, "panna", [(6, 5), (7, 4)])
    for y in range(9, 18):  # ala
        for x in range(12, 21):
            if ((x - 16) / 4.8) ** 2 + ((y - 13 - f) / 3.6) ** 2 <= 1:
                p[(x, y)] = "inchiostro"
    for k in range(5):  # il lampo azzurro
        for y in range(3):
            p[(12 + k, 11 + y + f)] = ("rugiada", "stagno")[(k + y) % 2]
    line(p, 14, 15 + f, 18, 15 + f, "panna")
    p[(5, 6)] = "panna"; p[(6, 6)] = "prugna_notte"; p[(5, 7)] = "prugna_notte"
    dots(p, "inchiostro", [(3, 8), (2, 8), (1, 9), (2, 9), (3, 9), (5, 10), (6, 10), (4, 10)])
    path(p, [(11, 18), (11, 21), (9, 21)], "corteccia"); path(p, [(15, 18), (15, 21 - f), (13, 21 - f)], "corteccia")
    return p


# ---------------------------------------------------------------- Conca di brina

def springtail(f):
    """Collembolo: pulce delle nevi, un ovetto blu notte con la molla sotto la coda."""
    p = {}
    up = f * 3
    blob(p, 13, 15 - up, 5.4, 4.2, "prugna", "topina", "inchiostro")
    blob(p, 6.6, 14 - up, 3, 2.8, "prugna_chiara", "lilla_grigio", "prugna")
    face(p, 5, 13 - up, False)
    path(p, [(6, 11 - up), (4, 8 - up), (2, 8 - up)], "topina"); path(p, [(8, 11 - up), (8, 8 - up)], "topina")
    dots(p, "rugiada", [(11, 13 - up), (15, 13 - up), (17, 15 - up)])
    path(p, [(17, 18 - up), (20, 20), (16, 21)], "rugiada")
    for x in (8, 11, 14):
        path(p, [(x, 18 - up), (x - 1, 20 - up)], "inchiostro")
    if f:
        dots(p, "panna", [(9, 21), (13, 22), (19, 22)])
    return p


def scorpionfly(f):
    """Boreo: insetto delle nevi, becco lungo, ali ridotte a uncini, zampe alte da camminatore."""
    p = {}
    blob(p, 14, 12, 6, 3.2, "muschio", "germoglio", "muschio_scuro")
    path(p, [(19, 12), (22, 9), (21, 7)], "miele_scuro"); p[(20, 7)] = "miele"
    for x in (12, 15):
        path(p, [(x, 9), (x + 2, 6 - f), (x + 4, 7 - f)], "nocciola")
    blob(p, 7, 11, 2.8, 2.6, "muschio", "germoglio", None)
    face(p, 6, 10, False)
    path(p, [(5, 13), (4, 16), (4, 18)], "miele_scuro")
    path(p, [(6, 8), (3, 5), (1, 6 + f)], "nocciola")
    for i, x in enumerate((9, 13, 17)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 14), (x - 3, 17 - up), (x - 2, 21 - up)], "miele_scuro")
        path(p, [(x + 1, 14), (x + 3, 17 - up), (x + 3, 21 - up)], "ambra")
    return p


def harvestman(f):
    """Opilione di brina: un bottone chiaro sospeso su otto zampe sottilissime."""
    p = {}
    for i, (kx, fx) in enumerate(((3, 1), (6, 5), (17, 18), (20, 22))):
        up = f if i % 2 else 0
        path(p, [(12, 12), (kx, 5 + (i in (1, 2)) * -1 + up), (fx, 21 - up)], "rugiada")
    for i, (kx, fx) in enumerate(((5, 3), (9, 9), (14, 14), (18, 20))):
        up = 0 if i % 2 else f
        path(p, [(12, 13), (kx, 8 + up), (fx, 21 - up)], "stagno")
    blob(p, 11.5, 12.5, 4.6, 3.6, "lilla_grigio", "panna", "topina")
    p[(9, 11)] = "prugna_notte"; p[(9, 12)] = "prugna_notte"; p[(12, 11)] = "prugna_notte"; p[(12, 12)] = "prugna_notte"
    dots(p, "rugiada", [(14, 12), (13, 14), (10, 14)])
    return p


def icicle(f):
    """Ghiacciolo: una scheggia che cammina, tre punte e due occhi freddi."""
    p = {}
    for cx, top, half, base in ((12, 2 - f, 4.6, 19), (5, 9 + f, 2.6, 19), (18.5, 7, 3, 19)):
        for y in range(max(0, top), base + 1):
            w = half * (y - top) / (base - top)
            for x in range(T):
                if abs(x - cx) <= w + 0.3:
                    c = "rugiada"
                    if x < cx - w * 0.3:
                        c = "panna"
                    elif x > cx + w * 0.4:
                        c = "stagno"
                    p[(x, y)] = c
    for x in range(2, 22):
        p[(x, 20)] = "rugiada" if x % 4 else "panna"
        if x % 3 == f:
            p[(x, 21)] = "stagno"
    dots(p, "stagno_notte", [(9, 13), (9, 14), (13, 13), (13, 14)])
    dots(p, "stagno_notte", [(10, 17), (11, 16), (12, 17)])
    return p


def stoat(f):
    """Ermellino d'inverno: bianco e lunghissimo, arcuato, solo la punta della coda è nera."""
    p = {}
    for i in range(13):
        x = 7 + i
        y = 15 - 4.6 * math.sin(i / 12 * math.pi) - (f if 3 < i < 9 else 0)
        blob(p, x, y, 2.8, 3.4, "panna" if i % 5 else "avena", None, "lilla_grigio")
    path(p, [(19, 14), (21, 11), (22, 8)], "panna"); path(p, [(20, 14), (22, 11), (23, 8)], "avena")
    dots(p, "inchiostro", [(22, 7), (22, 6), (23, 7), (23, 6), (23, 5)])
    blob(p, 5.6, 13, 3.6, 3, "panna", None, "lilla_grigio")
    dots(p, "avena", [(6, 9), (7, 9), (6, 10), (7, 10)]); p[(6, 10)] = "rosa_pallido"
    p[(4, 12)] = "prugna_notte"; p[(4, 13)] = "prugna_notte"
    dots(p, "corallo", [(2, 14)]); dots(p, "prugna", [(3, 15), (4, 15)])
    d = f
    for x, o in ((8, d), (10, 1 - d), (17, 1 - d), (19, d)):
        path(p, [(x, 17), (x - 1, 21 - o)], "avena"); p[(x - 2, 21 - o)] = "avena"
    return p


def frost_lady(f):
    """La Galaverna: un mantello di aghi di ghiaccio, il volto pallido, una corona di rami brinati."""
    p = {}
    for y in range(9, 22):  # mantello
        w = 3 + (y - 9) * 0.62
        for x in range(T):
            if abs(x - 11.5) <= w:
                k = (x * 2 + y + f) % 5
                p[(x, y)] = "panna" if k == 0 else ("rugiada" if x < 13 else "stagno")
    for x in range(1, 23):  # orlo di aghi
        if (x + f) % 2 == 0 and (x, 21) in p:
            p[(x, 22)] = "panna"
    blob(p, 11.5, 8, 4.2, 4, "avena", "panna", "lilla_grigio")
    dots(p, "stagno_notte", [(9, 8), (9, 9), (13, 8), (13, 9)])
    dots(p, "rugiada", [(9, 10), (13, 10)])
    dots(p, "stagno", [(11, 11), (12, 11)])
    path(p, [(8, 5), (6, 2), (4, 1 + f)], "rugiada"); path(p, [(15, 5), (17, 2), (19, 1 + f)], "rugiada")
    path(p, [(11, 4), (11, 0)], "panna"); path(p, [(6, 2), (7, 0)], "panna"); path(p, [(17, 2), (16, 0)], "panna")
    path(p, [(6, 14), (3, 12 + f), (1, 13 + f)], "rugiada"); path(p, [(17, 14), (20, 12 + f), (22, 13 + f)], "stagno")
    dots(p, "panna", [(1, 12 + f), (0, 14 + f), (22, 12 + f), (23, 14 + f)])
    return p


# ---------------------------------------------------------------- Lacci neri

def cord(f):
    """Laccio nero: un cordone lucido che si alza come un serpente, con la punta chiara."""
    p = {}
    pts = []
    for i in range(40):
        t = i / 39
        x = 20 - 13 * t + 3.4 * math.sin(t * 7 + f * 0.8)
        y = 20 - 14 * t * t - 1.2 * math.sin(t * 9)
        pts.append((x, y))
    for (x, y) in pts:
        blob(p, x, y, 1.9, 1.9, "inchiostro", None, None)
    for i, (x, y) in enumerate(pts):
        if i % 3 == 0:
            p[(round(x - 0.6), round(y - 0.9))] = "prugna_chiara"
    x, y = pts[-1]
    blob(p, x, y, 2.6, 2.4, "biglietto", "panna", "miele_scuro")
    p[(round(x) - 1, round(y))] = "prugna_notte"; p[(round(x) + 1, round(y))] = "prugna_notte"
    for (x, d) in ((3, 0), (9, 1), (22, 0)):
        path(p, [(14, 21), (x, 21)], "inchiostro"); p[(x, 20)] = "prugna"
    return p


def sleepwalker(f):
    """Chiodino assonnato: gli occhi chiusi, il cappello scuro calato, un filo nero alla caviglia."""
    p = {}
    b = f
    for y in range(12 + b, 21):
        for x in range(9, 15):
            p[(x, y)] = "corteccia_chiara" if x > 12 else "biglietto"
    blob(p, 11.5, 10 + b, 7.4, 6, "miele_scuro", "miele", "ambra", y_max=11 + b)
    dots(p, "ambra", [(8, 6 + b), (12, 5 + b), (15, 8 + b), (10, 8 + b)])
    for x in range(8, 16):
        p[(x, 12 + b)] = "ambra"
    for x0 in (9, 13):
        dots(p, "prugna_notte", [(x0, 15 + b), (x0 + 1, 15 + b)])
    p[(11, 18)] = "prugna"; p[(12, 18)] = "prugna"
    path(p, [(8, 14 + b), (5, 14 + b), (4, 15 + b)], "biglietto"); path(p, [(15, 14 + b), (17, 15 + b)], "corteccia_chiara")
    dots(p, "nocciola", [(8, 21), (9, 21), (10, 21), (13, 21), (14, 21), (15, 21)])
    path(p, [(15, 20), (18, 21), (20, 19 + b), (23, 20)], "inchiostro"); path(p, [(18, 20), (20, 18 + b), (23, 19)], "prugna")
    if f == 0:
        dots(p, "lilla_grigio", [(19, 6), (20, 6), (20, 7), (19, 8), (20, 8)])
    else:
        dots(p, "lilla_grigio", [(20, 3), (21, 3), (22, 3), (21, 4), (20, 5), (21, 5), (22, 5)])
    return p


def click_beetle(f):
    """Elaterio: scarabeo stretto con due lumini verdi sulle spalle; scatta con uno schiocco."""
    p = {}
    tilt = f
    blob(p, 15, 14 - tilt, 7, 3.8, "humus", "corteccia", "prugna_notte")
    line(p, 9, 13 - tilt, 21, 14 - tilt, "prugna_notte")
    for x in (12, 16, 19):
        p[(x, 12 - tilt)] = "corteccia"
    blob(p, 7, 14, 3.4, 3.2, "corteccia", "nocciola", "humus")
    dots(p, "lucciola", [(6, 11), (7, 11), (9, 12)]); dots(p, "germoglio", [(5, 11), (8, 11), (6, 10), (7, 10)])
    blob(p, 3.6, 15, 1.8, 1.8, "humus", None, None); p[(3, 14)] = "lucciola"
    path(p, [(3, 13), (1, 10 + f)], "corteccia"); path(p, [(4, 13), (4, 9 + f)], "corteccia")
    for i, x in enumerate((7, 12, 17)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 17), (x - 2, 20 - up)], "corteccia")
    return p


def pseudoscorpion(f):
    """Pseudoscorpione: piccolo e tondo, due chele più lunghe di lui."""
    p = {}
    blob(p, 15, 15, 5.6, 4.6, "rosa_canina", "corallo", "amanita_scura")
    for y in (13, 15, 17):
        for x in range(12, 21):
            if (x, y) in p and x % 2:
                p[(x, y)] = "amanita_scura"
    blob(p, 9, 15, 3, 2.8, "nocciola", "biglietto", "corteccia")
    p[(7, 14)] = "prugna_notte"; p[(8, 13)] = "panna"
    o = f
    for (ax, ay, bx, by) in ((8, 12, 4, 7 - o), (8, 17, 3, 17 + o)):
        path(p, [(ax, ay), (ax - 1, by + 1), (bx + 1, by)], "corteccia")
        blob(p, bx, by, 2.4, 1.9, "rosa_canina", "corallo", None)
        dots(p, "miele_scuro", [(bx - 3, by - 1), (bx - 2, by - 1), (bx - 3, by + 1), (bx - 2, by + 1)])
        p.pop((bx - 3, by), None)
    for i, x in enumerate((11, 14, 17)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 19), (x - 1, 21 - up)], "nocciola")
    return p


def big_brother(f):
    """Chiodone: il fratello maggiore, cappello a ombrello scuro e gambo robusto, braccia conserte."""
    p = {}
    b = f
    for y in range(11 + b, 21):
        w = 3 + (1 if y > 14 else 0)
        for x in range(int(11.5 - w), int(11.5 + w) + 2):
            p[(x, y)] = "corteccia_chiara" if x > 13 else "biglietto"
    blob(p, 11.5, 9 + b, 11, 7.4, "miele_scuro", "miele", "ambra", y_max=10 + b)
    dots(p, "corteccia", [(5, 6 + b), (8, 4 + b), (11, 3 + b), (15, 4 + b), (18, 6 + b), (13, 6 + b), (9, 7 + b), (16, 8 + b), (4, 8 + b)])
    for x in range(8, 16):
        p[(x, 11 + b)] = "ambra"; p[(x, 12 + b)] = "nocciola"
    for x0, inner in ((8, 1), (13, 0)):
        dots(p, "prugna_notte", [(x0, 15 + b), (x0 + 1, 15 + b), (x0 + inner, 14 + b), (x0, 16 + b), (x0 + 1, 16 + b)])
    dots(p, "prugna_notte", [(10, 18), (11, 18), (12, 18), (13, 18)])
    for x in range(5, 19):
        p[(x, 19)] = "nocciola" if x % 5 else "corteccia_chiara"
    dots(p, "corteccia", [(7, 21), (8, 21), (9, 21), (10, 21), (13, 21), (14, 21), (15, 21), (16, 21)])
    path(p, [(17, 20), (20, 21), (23, 20 - b)], "inchiostro"); path(p, [(6, 20), (3, 21), (0, 20 - b)], "inchiostro")
    return p


def oak_echo(f):
    """Eco della Quercia: un ricordo di luce fredda a forma d'albero, con il volto nel tronco."""
    p = {}
    for (cx, cy, r) in ((6, 7, 4.8), (17, 7, 4.8), (11.5, 5, 5), (11.5, 9, 6)):
        for y in range(T):
            for x in range(T):
                if (x - cx) ** 2 + (y - cy + f * 0.5) ** 2 <= r * r:
                    k = (x * 3 + y * 5 + f * 2) % 7
                    p[(x, y)] = "lichene" if k == 0 else ("germoglio" if k < 4 else "rugiada")
    for y in range(12, 22):
        w = 3 if y < 19 else 3 + (y - 18)
        for x in range(12 - w, 12 + w):
            p[(x, y)] = "rugiada" if x < 12 else "stagno"
    dots(p, "stagno_notte", [(10, 14), (10, 15), (13, 14), (13, 15), (11, 18), (12, 18)])
    dots(p, "panna", [(4, 5), (9, 3 + f), (15, 4), (19, 8), (7, 9)])
    for (x, y) in ((2, 15), (21, 14), (4, 19), (19, 18)):  # foglie di luce che cadono
        p[(x, y + f)] = "lichene"
    return p


def honey_mother(f):
    """Armilla: la madre del grappolo. Cappello enorme, anello a scialle, i lacci come una gonna."""
    p = {}
    b = f
    for y in range(11 + b, 21):
        w = 4 + (y - 11) * 0.28
        for x in range(T):
            if abs(x - 11.5) <= w:
                p[(x, y)] = "nocciola" if x > 14 else ("panna" if x < 9 else "biglietto")
    blob(p, 11.5, 9.4 + b, 11.8, 8.6, "miele", "lucciola", "miele_scuro", y_max=10 + b)
    dots(p, "ambra", [(4, 7 + b), (7, 5 + b), (10, 3 + b), (14, 3 + b), (17, 5 + b), (20, 7 + b), (12, 6 + b), (9, 8 + b), (16, 8 + b)])
    for x in range(1, 23):
        if (x, 10 + b) in p:
            p[(x, 10 + b)] = "ambra" if x % 2 else "miele_scuro"
    for x in range(6, 18):  # scialle
        p[(x, 12 + b)] = "avena"
        if x % 2:
            p[(x, 13 + b)] = "corteccia_chiara"
    for x0 in (8, 13):  # occhi dolci, socchiusi
        dots(p, "prugna_notte", [(x0, 15 + b), (x0 + 1, 15 + b), (x0 + 2, 15 + b), (x0 + 1, 16 + b)])
    dots(p, "prugna", [(10, 18), (11, 19), (12, 19), (13, 18)]); dots(p, "rosa_pallido", [(7, 17), (16, 17)])
    for i, x in enumerate((1, 4, 7, 11, 15, 19, 22)):  # lacci
        path(p, [(11, 20), ((x + 11) // 2, 21 - (i + f) % 2), (x, 22)], "inchiostro")
        p[(x, 21)] = "prugna"
    path(p, [(6, 15 + b), (3, 14), (1, 16 + f)], "biglietto"); path(p, [(17, 15 + b), (20, 14), (22, 16 + f)], "nocciola")
    return p


# ---------------------------------------------------------------- decorazioni del pavimento

def shard():
    """Un coccio di vaso, con la terra ancora attaccata."""
    p = {}
    for y in range(9, 16):
        for x in range(7, 17 - (y - 9) // 2):
            if x > 7 + (y - 9) // 2:
                p[(x, y)] = "rosa_canina" if y > 10 else "corallo"
    line(p, 7, 9, 16, 9, "rosa_pallido"); line(p, 9, 16, 13, 16, "ruggine")
    dots(p, "corteccia", [(16, 14), (17, 14), (18, 15), (17, 15)])
    return p


def label():
    """L'etichetta di legno di un'aiuola: chi la leggeva non c'è più."""
    p = {}
    for y in range(8, 13):
        line(p, 8, y, 16, y, "biglietto" if y < 12 else "nocciola")
    dots(p, "corteccia", [(10, 9), (11, 9), (13, 9), (14, 9), (10, 11), (12, 11), (13, 11)])
    line(p, 12, 13, 12, 18, "corteccia"); line(p, 11, 13, 11, 17, "nocciola")
    return p


def snow_heap():
    """Un mucchietto di neve."""
    p = {}
    blob(p, 12, 16, 7, 4, "avena", "panna", "topina", y_max=17)
    dots(p, "rugiada", [(9, 15), (14, 14), (16, 16)])
    return p


def frozen_tuft():
    """Un ciuffo d'erba gelato."""
    p = {}
    for k, (dx, h) in enumerate(((-4, 5), (-2, 8), (0, 10), (2, 7), (4, 5))):
        line(p, 12 + dx // 2, 18, 12 + dx, 18 - h, "rugiada" if k % 2 else "stagno")
        p[(12 + dx, 18 - h)] = "panna"
    return p


def black_cord():
    """Un laccio nero che attraversa la casella."""
    p = {}
    for x in range(T):
        y = round(12 + 3 * math.sin(x * 0.42))
        dots(p, "inchiostro_profondo", [(x, y), (x, y + 1)])
        if x % 4 == 1:
            p[(x, y - 1)] = "prugna"
    return p


def foxfire():
    """Funghetti che fanno luce fredda sul legno marcio."""
    p = {}
    for (x, y, r) in ((7, 14, 2), (13, 11, 3), (17, 16, 2)):
        for dx in range(-r, r + 1):
            p[(x + dx, y)] = "germoglio"
            if abs(dx) < r:
                p[(x + dx, y - 1)] = "lichene"
        p[(x, y + 1)] = "rugiada"; p[(x, y + 2)] = "stagno"
    return p


## Colonne 8-13 di art/dungeon/decorations.png.
DECOS = [shard, label, snow_heap, frozen_tuft, black_cord, foxfire]


## Nome del foglio in art/characters -> disegno.
ENEMIES = {
    "forbicina": earwig, "afide": aphid, "dorifora": potato_beetle, "cetonia": rose_chafer, "grillotalpa": mole_cricket,
    "vespa": wasp, "processionaria": procession, "cincia": tit, "cerambice": longhorn, "scoiattolo": squirrel, "ghiandaia": jay,
    "collembolo": springtail, "boreo": scorpionfly, "opilione": harvestman, "ghiacciolo": icicle, "ermellino": stoat, "galaverna": frost_lady,
    "laccio": cord, "sonnambulo": sleepwalker, "elaterio": click_beetle, "pseudoscorpione": pseudoscorpion,
    "chiodone": big_brother, "eco_quercia": oak_echo, "armilla": honey_mother,
}
