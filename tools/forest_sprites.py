"""Nemici della prima parte (Lettiera, Prato, Ceppo, Grotta, Ruscello, Torbiera, Radici).

Come winter_sprites.py: ogni nemico è una funzione (fotogramma) -> {(x, y): nome colore}, 24x24,
guarda a sinistra, senza contorno (lo aggiunge make_art.outlined). Ognuno ha un muso che si capisce
e una posa sua: chi salta è accovacciato, chi striscia si inarca, chi vola ha le ali che battono.
Muffe, formiche, tarli, millepiedi e falene sono ancora in make_art.py.
"""
import math

from winter_sprites import blob, dots, line, path

T = 24


# ---------------------------------------------------------------- pezzi in comune

def limb(p, points, w0, w1, main, light=None, dark=None):
    """Un corpo o un ramo che si assottiglia lungo una spezzata morbida: luce sopra, ombra sotto."""
    curve = _smooth(points)
    n = len(curve)
    for i, (cx, cy) in enumerate(curve):
        r = (w0 + (w1 - w0) * i / max(1, n - 1)) / 2
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                d = math.hypot(x - cx, y - cy)
                if d > r + 0.15:
                    continue
                k = (x - cx) * 0.45 + (y - cy)
                p[(x, y)] = light if light and k < -r * 0.45 else dark if dark and k > r * 0.5 else main


def _smooth(points, steps=10):
    """Punti fitti lungo una curva di Catmull-Rom."""
    pts = [points[0], *points, points[-1]]
    out = []
    for a, b, c, d in zip(pts, pts[1:], pts[2:], pts[3:]):
        for i in range(steps):
            t = i / steps
            out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                                    + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return out + [points[-1]]


def eye(p, x, y, iris="panna"):
    """Un occhio da 2x2: la luce in alto a sinistra, il resto scuro."""
    dots(p, "prugna_notte", [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)])
    p[(x, y)] = iris


def recolored(fn, names):
    """Lo stesso disegno con altri colori (varianti rare e guardiani)."""
    return lambda f: {k: names.get(c, c) for k, c in fn(f).items()}


# ---------------------------------------------------------------- Lettiera di foglie

def snail(f):
    """Lumachino: guscio tondo con la spirale, collo alto e occhi sulle antenne."""
    p = {}
    for x in range(3, 23):  # il piede, che si assottiglia nella coda
        top = 17 + max(0, x - 17) // 2
        for y in range(top, 21):
            p[(x, y)] = "topina" if y == 20 else "lilla_grigio"
    limb(p, [(6, 18), (5.5, 14 - f * 0.5), (5, 11 - f * 0.5)], 6, 5, "lilla_grigio", "corteccia_chiara", "topina")
    for (x0, x1) in ((4, 2 + f), (7, 8 - f)):
        line(p, x0, 9 - f, x1, 5 - f, "topina")
        dots(p, "prugna_notte", [(x1, 4 - f), (x1, 5 - f)])
        p[(x1, 4 - f)] = "panna"
    dots(p, "prugna", [(3, 13), (4, 14)])  # bocca
    p[(6, 13)] = "rosa_pallido"
    blob(p, 14.5, 11, 7.2, 7, "miele", "lucciola", "miele_scuro")
    for i in range(70):  # la spirale, dal bordo al cuore
        t = i / 70
        a = 0.9 + t * math.tau * 1.75
        r = 5.6 * (1 - t) + 0.4
        p[(round(14.5 + math.cos(a) * r), round(11 + math.sin(a) * r))] = "ambra"
    p[(11, 7)] = "panna"
    return p


def opal_snail(f):
    """Lumaca opalina (rara): guscio di madreperla azzurra e rosa, corpo chiaro."""
    p = recolored(snail, {"miele": "rugiada", "miele_scuro": "stagno", "ambra": "rosa_pallido", "lucciola": "lichene",
                          "lilla_grigio": "corteccia_chiara", "corteccia_chiara": "panna", "topina": "lilla_grigio"})(f)
    p[(21, 3 + f)] = "panna"; p[(22, 4 + f)] = "rugiada"
    return p


def beetle(f):
    """Coleottero: corazza blu lucida divisa in due, corsaletto e un cornetto sulla testa."""
    p = {}
    legs(p, (9, 14, 19), f, "inchiostro")
    blob(p, 15, 12.5, 7.6, 6.8, "stagno", "rugiada", "stagno_notte", y_max=18)
    for y in range(6, 19):  # la linea tra le elitre, curva
        x = 17 + round(math.sin((y - 6) / 13 * math.pi) * 1.4)
        if (x, y) in p:
            p[(x, y)] = "stagno_notte"
    dots(p, "panna", [(11, 8), (12, 8)])
    blob(p, 7.5, 13.5, 2.8, 4.6, "stagno_notte", "stagno", "inchiostro", y_max=18)
    blob(p, 4.5, 14.5, 2.8, 2.6, "inchiostro", "prugna", None)
    p[(3, 14)] = "lucciola"; p[(4, 14)] = "prugna_notte"
    path(p, [(3, 12), (1, 10 - f), (1, 8 - f)], "prugna")
    path(p, [(5, 11), (4, 8 + f)], "inchiostro")
    return p


def golden_beetle(f):
    """Scarabeo dorato (raro): il coleottero con la corazza d'oro e un luccichio che va e viene."""
    p = recolored(beetle, {"stagno": "miele", "stagno_notte": "miele_scuro", "rugiada": "lucciola"})(f)
    p[(19 - f, 3)] = "panna"
    dots(p, "lucciola", [(18 - f, 3), (20 - f, 3), (19 - f, 2), (19 - f, 4)])
    return p


def legs(p, xs, f, color, ground=21):
    """Zampette piegate che si alternano."""
    for i, x in enumerate(xs):
        up = f if i % 2 else 1 - f
        path(p, [(x, ground - 4), (x - 1, ground - 2 - up), (x - 2, ground - up)], color)


def spider(f):
    """Ragnetto: addome gonfio con la macchia a clessidra, zampe col ginocchio più alto del corpo."""
    p = {}
    for i, (hip, knee, foot) in enumerate((((9, 14), (5, 6), (1, 19)), ((11, 14), (10, 5), (6, 21)),
                                          ((13, 14), (17, 5), (18, 21)), ((14, 14), (21, 7), (22, 19)))):
        up = f if i % 2 else 1 - f
        path(p, [hip, (knee[0], knee[1] + up), (foot[0], foot[1] - up)], "humus")
        p[(knee[0], knee[1] + up)] = "corteccia"
    blob(p, 15, 11.5, 5.6, 5.4, "corteccia", "nocciola", "humus")
    dots(p, "corallo", [(14, 10), (15, 10), (16, 10), (15, 11), (15, 12), (14, 13), (15, 13), (16, 13)])
    blob(p, 7.5, 14, 3.9, 3.5, "corteccia", "nocciola", "humus")
    dots(p, "lucciola", [(5, 13), (8, 13)])
    dots(p, "prugna_notte", [(5, 14), (8, 14)])
    dots(p, "miele", [(6, 11), (8, 11)])
    dots(p, "panna", [(5, 17), (7, 17)])
    return p


def worm(f):
    """Lombrico: si inarca per andare avanti, testa alzata e il collare chiaro."""
    p = {}
    hump = 11 + f * 3
    limb(p, [(21, 19), (17, 17), (14, hump), (10, 16.5 - f), (7, 18), (4, 15 - f), (4, 10 - f)], 3.4, 5.2, "corallo", "rosa_pallido", "rosa_canina")
    body = _smooth([(21, 19), (17, 17), (14, hump), (10, 16.5 - f), (7, 18), (4, 15 - f), (4, 10 - f)])
    for i in range(4, len(body) - 12, 6):  # anelli
        x, y = body[i]
        for d in (0, 1):
            q = (round(x), round(y) + d)
            if p.get(q) == "corallo":
                p[q] = "rosa_canina"
    for (x, y) in body[34:42]:  # collare
        for d in (-2, -1, 0, 1, 2):
            q = (round(x), round(y) + d)
            if q in p:
                p[q] = "rosa_pallido" if d < 2 else "corallo"
    eye(p, 3, 9 - f)
    p[(2, 12 - f)] = "amanita_scura"; p[(3, 12 - f)] = "amanita_scura"
    return p


# ---------------------------------------------------------------- Ceppo cavo

def stag(f):
    """Cervo volante: due mandibole ramificate come corna, corazza ruggine lucida."""
    p = {}
    legs(p, (11, 15, 20), f, "humus")
    blob(p, 16, 13, 7, 6.6, "amanita_scura", "rosa_canina", "ruggine", y_max=18)
    for y in range(7, 19):
        x = 17 + round(math.sin((y - 7) / 12 * math.pi) * 1.4)
        if (x, y) in p:
            p[(x, y)] = "ruggine"
    dots(p, "corallo", [(12, 9), (13, 8)])
    blob(p, 9.5, 13.5, 2.6, 5, "humus", "corteccia", "prugna_notte", y_max=18)
    blob(p, 6.5, 14, 2.8, 3, "humus", "corteccia", None)
    p[(5, 13)] = "lucciola"; p[(6, 13)] = "prugna_notte"
    o = f
    limb(p, [(6, 11), (4, 9 - o), (3, 5 - o), (5, 2 - o)], 2.2, 1, "corteccia", "nocciola")
    dots(p, "nocciola", [(5, 6 - o), (6, 5 - o)])
    limb(p, [(4, 15), (2, 14 + o), (1, 10 + o), (2, 7 + o)], 1.8, 1, "corteccia", "nocciola")
    return p


# ---------------------------------------------------------------- Prato

def grasshopper(f):
    """Cavalletta: zampa posteriore a molla più alta della schiena, antenne buttate indietro."""
    p = {}
    h = f
    path(p, [(5, 9 - h), (7, 4 - h), (12, 2 - h)], "muschio")
    limb(p, [(20, 16), (13, 14 - h), (6, 13 - h)], 3, 5.4, "felce", "germoglio", "muschio")
    limb(p, [(9, 11 - h), (15, 12 - h), (22, 14)], 2.6, 1.6, "muschio", "felce")  # ala chiusa
    blob(p, 5.5, 12 - h, 3.4, 3.8, "felce", "germoglio", "muschio")
    eye(p, 4, 10 - h)
    dots(p, "muschio_scuro", [(3, 14 - h), (4, 14 - h)])
    limb(p, [(12, 16 - h), (15, 11 - h), (18, 6 - h)], 4, 1.8, "germoglio", "lichene", "felce")  # coscia
    path(p, [(18, 6 - h), (19, 13), (20, 20), (17, 21)], "miele_scuro")
    path(p, [(7, 15 - h), (6, 18), (4, 21)], "muschio")
    path(p, [(10, 16 - h), (10, 19), (8, 21)], "muschio")
    return p


def bumblebee(f):
    """Bombo: una palla di pelo a fasce, il muso scuro e le ali troppo piccole."""
    p = {}
    w = f * 2
    limb(p, [(12, 8), (13, 4 + w), (17, 2 + w)], 3, 5, "lichene", "panna", "rugiada")
    limb(p, [(10, 8), (9, 5 + w), (10, 2 + w)], 2.4, 3.6, "rugiada", "lichene")
    blob(p, 13.5, 13.5, 7.6, 6.4, "miele", "lucciola", "miele_scuro")
    for y in range(T):
        bend = round((1 - ((y - 13.5) / 6.4) ** 2) * 1.6) if abs(y - 13.5) <= 6.4 else 0
        for x in range(T):
            if (x, y) not in p or y < 7:
                continue
            k = x - bend
            if k in (9, 10, 11) or k in (15, 16):
                p[(x, y)] = "prugna" if y < 10 else "inchiostro"
            elif k >= 18:
                p[(x, y)] = "avena" if y < 16 else "lilla_grigio"
    for (x, y) in ((8, 6), (14, 6), (19, 8), (21, 11), (21, 16), (17, 20), (12, 20), (8, 19)):  # peluria
        p[(x, y)] = "miele" if x < 17 else "avena"
    blob(p, 6, 14.5, 3.6, 3.6, "inchiostro", "prugna", None)
    eye(p, 4, 13)
    path(p, [(5, 11), (3, 9), (1, 9 + f)], "inchiostro")
    for x in (9, 13, 16):
        path(p, [(x, 19), (x - 1, 21 + f % 2)], "inchiostro")
    return p


def mantis(f):
    """Mantide: ritta sulle zampe, falci giunte davanti e occhi enormi."""
    p = {}
    s = f
    for (a, b, c) in (((14, 16), (11, 17), (9, 22)), ((16, 17), (15, 19), (14, 22)), ((18, 17), (21, 16), (22, 22))):
        path(p, [a, b, c], "muschio")
    limb(p, [(12, 14), (17, 15), (22, 11)], 4.4, 2, "felce", "germoglio", "muschio")  # addome e ali
    limb(p, [(13, 12), (18, 12), (23, 9)], 2, 1, "lichene", "panna", "germoglio")
    limb(p, [(13, 15), (11 - s * 0.5, 10), (9 - s, 6)], 3, 2.2, "felce", "germoglio", "muschio")  # torace
    limb(p, [(11 - s, 10), (6 - s, 12), (4 - s, 7)], 2.4, 1.6, "germoglio", "lichene", "felce")  # falci
    path(p, [(4 - s, 7), (6 - s, 10), (7 - s, 14)], "muschio")
    dots(p, "avena", [(5 - s, 9), (3 - s, 6)])
    for y, (x0, x1) in enumerate(((5, 12), (6, 11), (7, 10))):  # testa a triangolo
        for x in range(x0, x1 + 1):
            p[(x - s, 3 + y)] = "germoglio" if y < 2 else "felce"
    for x in (5, 11):
        dots(p, "miele", [(x - s, 2), (x + 1 - s, 2), (x - s, 3), (x + 1 - s, 3)])
        p[(x - s, 3)] = "prugna_notte"
    path(p, [(8 - s, 2), (7 - s, 0)], "muschio"); path(p, [(10 - s, 2), (11 - s, 0)], "muschio")
    return p


# ---------------------------------------------------------------- Grotta delle lucciole

def firefly(f):
    """Lucciola selvatica: testa nascosta sotto lo scudo, la pancia a lanterna che pulsa."""
    p = {}
    w = f * 2
    limb(p, [(10, 9), (13, 5 + w), (18, 3 + w)], 2.4, 4, "lilla_grigio", "panna", "topina")
    blob(p, 16.5, 14, 5.4, 4.6, "lucciola" if f == 0 else "miele", "panna" if f == 0 else "lucciola", "miele" if f == 0 else "miele_scuro")
    for y in range(10, 19):  # segmenti della lanterna
        for x in (15, 18):
            if (x + (y > 13), y) in p:
                p[(x + (y > 13), y)] = "miele" if f == 0 else "miele_scuro"
    limb(p, [(8, 12), (13, 10), (19, 10)], 5, 2.6, "inchiostro", "prugna", None)
    blob(p, 6.5, 13, 3.4, 3.4, "rosa_canina", "corallo", "amanita_scura")
    blob(p, 4.6, 14.4, 2.4, 2.2, "inchiostro", None, None)
    p[(3, 14)] = "panna"; p[(4, 14)] = "lucciola"
    path(p, [(4, 12), (2, 10 + f), (1, 7 + f)], "inchiostro"); path(p, [(5, 12), (5, 9), (4, 7 - f)], "inchiostro")
    for i, x in enumerate((8, 11, 14)):
        path(p, [(x, 16), (x - 1, 19), (x - 2 + (i + f) % 2, 20)], "inchiostro")
    return p


def newt(f):
    """Tritone di grotta: pallido e senza sole, un ventaglio di branchie rosse e la coda a pinna."""
    p = {}
    wag = f * 2 - 1
    limb(p, [(12, 15), (17, 16 + wag), (20, 13), (22, 9 + wag * 2)], 5, 2, "rosa_pallido", "avena", "corallo")
    path(p, [(16, 12 + wag), (19, 10), (21, 6 + wag * 2)], "corallo")  # cresta
    limb(p, [(5, 14), (9, 15), (13, 15)], 5.4, 5.4, "rosa_pallido", "avena", "corallo")
    blob(p, 5.5, 13, 4.4, 3.8, "rosa_pallido", "avena", "corallo")
    for i, (x, y) in enumerate(((8, 7), (11, 8), (12, 11))):  # branchie
        path(p, [(8, 12), (x + (f if i % 2 else 0), y)], "rosa_canina")
        p[(x + (f if i % 2 else 0), y)] = "corallo"; p[(x - 1, y + 1)] = "corallo"
    eye(p, 3, 11)
    dots(p, "rosa_canina", [(1, 15), (2, 15), (3, 16), (4, 16)])
    for (a, b, c) in (((7, 17), (6, 19 - f), (4, 20)), ((13, 17), (14, 19), (12 + f, 20))):
        path(p, [a, b, c], "corallo")
        p[(c[0] - 1, c[1])] = "rosa_pallido"
    dots(p, "corallo", [(10, 13), (13, 14), (16, 15 + wag)])
    return p


def _mole(f, fur, light, dark, old):
    """Talpa: muso a punta col naso a stella, mani a pala con le unghie, occhi quasi chiusi."""
    p = {}
    limb(p, [(20, 17), (22, 17 - f), (23, 15 - f)], 1.6, 1, "rosa_pallido")
    blob(p, 14.5, 13.5 + f * 0.5, 8, 7, fur, light, dark, y_max=20)
    limb(p, [(11, 14), (7, 14 + f * 0.5), (3, 15 + f * 0.5)], 9, 3.4, fur, light, dark)
    for (x, y) in ((12, 9), (15, 8), (18, 10), (14, 12), (17, 13), (20, 13), (13, 16), (17, 17)):  # pelo
        p[(x, y)] = light; p[(x + 1, y + 1)] = dark
    for (dx, dy) in ((0, 0), (-1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1)):  # naso a stella
        p[(2 + dx, 15 + f + dy)] = "corallo" if (dx, dy) == (0, 0) else "rosa_pallido"
    dots(p, "prugna_notte", [(6, 12 + f), (7, 12 + f)])
    line(p, 4, 18, 7, 18, "rosa_canina" if not old else dark)
    blob(p, 9.5, 18.5 - f, 3, 2.4, "rosa_pallido", "avena", "corallo")
    for y in (17, 19, 21):
        p[(6, y - f)] = "panna"; p[(7, y - f)] = "panna"
    for x in (15, 16, 17, 18):
        p[(x, 21)] = "corallo" if x == 18 else "rosa_pallido"
    if old:
        dots(p, "panna", [(4, 11 + f), (5, 10 + f), (6, 10 + f), (7, 10 + f), (8, 11 + f)])  # sopracciglia
        path(p, [(4, 17 + f), (4, 20 + f), (6, 21 + f)], "panna"); path(p, [(5, 17 + f), (6, 20 + f)], "lilla_grigio")  # barba
        dots(p, "lilla_grigio", [(13, 8), (17, 9), (20, 12)])
    return p


def mole(f):
    return _mole(f, "corteccia", "nocciola", "humus", False)


def old_mole(f):
    return _mole(f, "prugna_chiara", "topina", "prugna", True)


# ---------------------------------------------------------------- Ruscello di muschio

def strider(f):
    """Gerride: visto un po' dall'alto, un fuso sottile tra quattro zampe spalancate; ogni piede increspa l'acqua."""
    p = {}
    s = f
    for (hip, knee, foot) in (((9, 11), (7, 7), (2, 5 + s)), ((13, 11), (16, 7), (22, 4 + s)),
                             ((9, 13), (6, 16), (1, 20 - s)), ((13, 13), (16, 17), (21, 20 - s))):
        for dx in (-1, 0, 1):  # il cerchio nell'acqua
            p[(foot[0] + dx, foot[1] + 1)] = "rugiada" if dx < 1 else "stagno"
        path(p, [hip, knee, foot], "nocciola")
        p[knee] = "biglietto"
    limb(p, [(6, 12), (11, 12), (20, 12)], 4, 1.2, "stagno_notte", "stagno", "inchiostro")
    dots(p, "rugiada", [(9, 11), (11, 11), (13, 11)])
    blob(p, 5, 12, 2.4, 2.4, "stagno_notte", "stagno", "inchiostro")
    p[(4, 11)] = "panna"; p[(4, 13)] = "panna"; p[(5, 11)] = "prugna_notte"; p[(5, 13)] = "prugna_notte"
    path(p, [(3, 11), (1, 10)], "stagno"); path(p, [(3, 13), (1, 14)], "stagno")
    return p


def tadpole(f):
    """Girino grigio: testone lucido, occhio tondo e una coda a velo."""
    p = {}
    wag = 1 if f else -1
    limb(p, [(11, 13), (15, 13 + wag), (19, 13 - wag), (22, 12 - wag)], 7, 2, "topina", "lilla_grigio", "topina")  # velo
    limb(p, [(11, 13.5), (15, 13.5 + wag), (19, 13.5 - wag), (21, 12.5 - wag)], 3, 1, "prugna_chiara", None, "prugna")
    blob(p, 8, 13, 6.2, 5.6, "prugna_chiara", "topina", "prugna")
    blob(p, 7.5, 16, 3.6, 2, "topina", None, None)
    p[(7, 16)] = "prugna_chiara"; p[(8, 15)] = "prugna_chiara"; p[(9, 16)] = "prugna_chiara"
    dots(p, "lilla_grigio", [(6, 9), (7, 9), (5, 10)])
    dots(p, "panna", [(4, 11), (5, 11), (4, 12)]); dots(p, "prugna_notte", [(5, 12), (6, 11), (6, 12), (5, 13), (6, 13)])
    dots(p, "prugna_notte", [(2, 15), (3, 16)])
    path(p, [(12, 17), (14, 19), (13 + f, 20)], "topina")
    return p


def diving_beetle(f):
    """Ditisco: corazza d'acqua orlata d'oro, un remo peloso al posto della zampa."""
    p = {}
    r = f * 3
    path(p, [(9, 17), (7, 20), (5, 20)], "miele_scuro"); path(p, [(12, 18), (11, 21)], "miele_scuro")
    blob(p, 14, 12, 8.4, 6.6, "stagno_notte", "stagno", "inchiostro")
    for a in range(-6, 64):  # l'orlo dorato, dal muso alla coda
        t = a / 60 * math.pi
        p[(round(14 + math.cos(t) * 7.8), round(12 + math.sin(t) * 6))] = "miele_scuro" if a % 9 else "miele"
    for x in range(10, 21):
        if (x, 11) in p:
            p[(x, 11 - (x > 14) + (x > 18))] = "inchiostro"
    dots(p, "rugiada", [(10, 8), (11, 7), (12, 7), (17, 8)])
    blob(p, 6, 12.5, 2.8, 4.6, "stagno_notte", "stagno", "inchiostro")
    for y in range(9, 17):
        p[(8, y)] = "miele_scuro"
    blob(p, 3.8, 13.5, 2.4, 2.4, "inchiostro", "stagno_notte", None)
    p[(3, 12)] = "panna"; p[(3, 13)] = "lucciola"
    path(p, [(3, 11), (1, 8 + f)], "miele_scuro"); path(p, [(5, 11), (4, 7 - f)], "miele_scuro")
    limb(p, [(15, 16), (18 + f, 19 - f), (22, 21 - r)], 2, 2, "miele_scuro", "miele", "ambra")
    dots(p, "miele", [(20, 22 - r), (22, 22 - r), (23, 20 - r)])
    return p


def crayfish(f):
    """Gambero grigio: due chele alzate ad aprirsi, coda a segmenti ripiegata, antenne lunghe."""
    p = {}
    o = f
    path(p, [(8, 12), (13, 7), (19, 6 + f), (22, 8 + f)], "topina")  # antenna
    for (x, y) in ((21, 12), (22, 11), (23, 12), (22, 13), (22, 14), (23, 14), (22, 16), (23, 16), (21, 17), (22, 18)):  # ventaglio
        p[(x, y)] = "lilla_grigio" if y % 2 == 0 else "topina"
    for (x, y, r) in ((14, 15.5, 3.8), (17, 15.5, 3.3), (19.5, 15, 2.8)):  # coda a segmenti
        blob(p, x, y, r, r, "prugna_chiara", "topina", "prugna")
        for k in range(-3, 4):
            q = (round(x + r * 0.55), round(y) + k)
            if q in p:
                p[q] = "lilla_grigio" if k < 0 else "topina"
            q = (q[0] + 1, q[1])
            if q in p and abs(k) < 3:
                p[q] = "prugna"
    for i, x in enumerate((9, 12)):
        up = f if i % 2 else 1 - f
        path(p, [(x, 17), (x - 1, 19), (x - 2, 21 - up)], "prugna_chiara")
    limb(p, [(9, 14), (11, 11), (11, 9)], 2, 2, "prugna_chiara", "topina")  # chela dietro, più piccola
    limb(p, [(11, 9), (9 - o, 6), (10, 2)], 2.6, 1, "topina", "lilla_grigio")
    limb(p, [(11, 9), (14 + o, 6), (13, 3)], 2.2, 1, "prugna_chiara", "topina")
    blob(p, 9.5, 15, 4.6, 3.7, "prugna_chiara", "topina", "prugna")
    limb(p, [(7, 16), (3, 15), (4, 11)], 2.4, 2.4, "prugna_chiara", "topina", "prugna")  # chela davanti
    limb(p, [(4, 11), (1 - o * 0.5, 8), (3, 3)], 3.6, 1.2, "lilla_grigio", "panna", "topina")
    limb(p, [(4, 11), (7 + o * 0.5, 8), (6, 4)], 3, 1.2, "topina", "lilla_grigio", "prugna_chiara")
    dots(p, "corallo", [(2, 6), (6, 6), (10, 4)])
    line(p, 6, 13, 6, 12, "prugna"); line(p, 9, 12, 9, 11, "prugna")
    eye(p, 6, 13, "corallo")
    return p


# ---------------------------------------------------------------- Torbiera

def _frog(f, main, light, dark, belly, iris, warts):
    """Rana: accovacciata, pronta a saltare; occhi sporgenti, bocca larga, la gola che si gonfia."""
    p = {}
    d = f
    blob(p, 17, 15.5 + d * 0.5, 5.2, 5, main, light, dark, y_max=20)  # coscia
    blob(p, 11.5, 14.5 + d * 0.5, 7, 5.6, main, light, dark, y_max=20)
    blob(p, 7, 17, 4 + d * 0.8, 3 + d * 0.5, belly, "panna" if not warts else belly, None, y_max=20)  # gola e pancia
    blob(p, 8, 11.5 + d, 6.8, 4, main, light, None)
    for x in range(1, 13):  # bocca
        p[(x, 14 + d - (1 if x < 3 or x > 10 else 0))] = dark
    for ex in (5, 11):
        blob(p, ex, 7.5 + d, 2.5, 2.5, main, light, None)
        for (x, y) in ((ex - 1, 7), (ex, 7), (ex - 1, 8), (ex, 8)):
            p[(x, y + d)] = iris
        dots(p, "prugna_notte", [(ex - 1, 8 + d), (ex, 8 + d)])
    path(p, [(14, 18), (16, 15 + d), (20, 15 + d)], dark)
    for x in range(13, 22):  # zampe a terra
        p[(x, 21)] = main if x % 3 else dark
    for x in range(4, 9):
        p[(x, 21)] = main if x % 2 else dark
    dots(p, main, [(7, 20), (8, 20), (7, 19)])
    if warts:
        for (x, y) in ((8, 10), (13, 11), (16, 12), (19, 14), (12, 14), (18, 17), (15, 13)):
            p[(x, y + d)] = warts
            p[(x, y - 1 + d)] = light
    else:
        dots(p, dark, [(14, 11 + d), (15, 11 + d), (18, 13 + d), (8, 10 + d)])
    return p


def frog(f):
    return _frog(f, "felce", "germoglio", "muschio", "lichene", "lucciola", None)


def gray_toad(f):
    """Rospo del Grigiore: la rana coperta di verruche, con gli occhi corallo."""
    return _frog(f, "topina", "lilla_grigio", "prugna_chiara", "lilla_grigio", "corallo", "prugna")


def mosquito(f):
    """Zanzara: gobba, sospesa sulle zampe a trampolo, pancia piena e ali che frullano."""
    p = {}
    w = f * 4
    limb(p, [(11, 9), (15, 5 + w), (21, 3 + w)], 2, 3.6, "lilla_grigio", "panna", "topina")
    limb(p, [(10, 8), (11, 4 + w * 0.5), (15, 1 + w * 0.5)], 1.6, 2.6, "topina", "lilla_grigio")
    limb(p, [(12, 11), (16, 13), (20, 17)], 4, 3, "prugna_chiara", "topina", "prugna")
    dots(p, "rosa_canina", [(17, 14), (18, 14), (17, 15), (18, 16), (19, 16)]); p[(17, 13)] = "corallo"
    for (x, y) in ((14, 11), (14, 12), (14, 13), (16, 12)):
        p[(x, y)] = "inchiostro"
    blob(p, 10, 10.5, 3.4, 3.2, "prugna", "topina", "inchiostro")
    blob(p, 6.4, 12, 2.4, 2.4, "prugna", "prugna_chiara", "inchiostro")
    eye(p, 5, 11, "corallo")
    path(p, [(5, 14), (3, 17), (1, 20)], "lilla_grigio")
    path(p, [(5, 9), (3, 7), (1, 8)], "prugna_chiara")
    for (a, b, c, e) in (((8, 13), (6, 15), (7, 19), (5, 22)), ((10, 13), (10, 17), (11, 20), (10, 22)), ((12, 13), (14, 16), (14, 20), (16, 22))):
        path(p, [a, (b[0], b[1] - f), c, e], "prugna")
    return p


def leech(f):
    """Sanguisuga: si inarca come un ponte, la ventosa con i dentini già aperta."""
    p = {}
    top = 7 + f * 3
    limb(p, [(21, 19), (18, 13 + f), (13, top), (8, 9 + f * 2), (5, 14)], 4, 6, "stagno_notte", "stagno", "inchiostro")
    body = _smooth([(21, 19), (18, 13 + f), (13, top), (8, 9 + f * 2), (5, 14)])
    for i in range(3, len(body) - 6, 6):
        x, y = body[i]
        p[(round(x), round(y))] = "miele_scuro"
        p[(round(x) + 1, round(y) + 1)] = "inchiostro"
    for x in range(18, 24):  # ventosa di coda, a terra
        p[(x, 21)] = "stagno_notte"; p[(x, 20)] = "stagno" if x < 20 else "stagno_notte"
    blob(p, 4.5, 16, 3.8, 3.8, "stagno_notte", "stagno", None)
    blob(p, 4, 17, 3, 3, "corallo", "rosa_pallido", "rosa_canina")
    blob(p, 4, 17, 1.6, 1.6, "ruggine", None, None)
    dots(p, "panna", [(3, 15), (5, 15), (2, 17), (6, 17), (4, 19)])
    dots(p, "lucciola", [(5, 11 + f), (8, 11 + f)]); dots(p, "prugna_notte", [(5, 12 + f), (8, 12 + f)])
    return p


# ---------------------------------------------------------------- Radici profonde

def gray_root(f):
    """Radice grigia: un artiglio di radice malata che esce da terra, con un occhio nel nodo."""
    p = {}
    s = f
    for (x, y) in ((3, 20), (7, 21), (19, 21), (22, 19)):  # radici che lo tengono a terra
        limb(p, [(12, 17), ((12 + x) / 2, 18.5), (x, y)], 4, 1.4, "prugna_chiara", "topina", "prugna")
    limb(p, [(15, 13), (18, 10), (18 + s, 6), (21, 3 + s)], 3, 1, "prugna_chiara", "topina", "prugna")
    limb(p, [(13, 20), (15, 14), (12, 8 + s), (7, 5 + s), (3, 8 + s), (3, 11 + s)], 7.5, 1.6, "topina", "lilla_grigio", "prugna")
    limb(p, [(9, 6 + s), (9, 3 + s), (11, 1 + s)], 1.8, 1, "topina", "lilla_grigio")
    blob(p, 12.5, 11.5, 2.8, 2.6, "prugna", None, "inchiostro")
    dots(p, "corallo", [(12, 11), (13, 11), (12, 12), (13, 12)]); p[(12, 11)] = "lucciola"; p[(13, 12)] = "prugna_notte"
    dots(p, "prugna_chiara", [(15, 16), (14, 18), (12, 16), (8, 6 + s)])
    dots(p, "lichene", [(16, 15), (17, 16), (6, 4 + s), (10, 18), (20, 5 + s)])
    return p


def mother_root(f):
    """La Radice madre: un tronco di radici con una corona, due braccia e il seme stretto nel petto."""
    p = {}
    s = f
    for (x, y) in ((0, 21), (4, 22), (9, 22), (15, 22), (20, 22), (23, 20)):
        limb(p, [(12, 17), ((12 + x) / 2, 18.5), (x, y)], 5, 1.6, "prugna_chiara", "topina", "prugna")
    for (pts, w) in (([(8, 8), (5, 5), (5 - s, 1)], 3), ([(11, 6), (10, 3), (11 + s, 0)], 2.6), ([(15, 7), (17, 4), (16 + s, 0)], 3),
                     ([(17, 9), (20, 7), (22, 3 + s)], 2.6)):  # corona
        limb(p, pts, w, 1, "topina", "lilla_grigio", "prugna_chiara")
    limb(p, [(7, 11), (2, 10 + s), (1, 15 + s), (3, 17 + s)], 3.4, 1.4, "topina", "lilla_grigio", "prugna")
    limb(p, [(17, 12), (22, 11 - s), (22, 16 - s)], 3.2, 1.4, "prugna_chiara", "topina", "prugna")
    limb(p, [(12, 20), (13, 14), (12, 8)], 11, 9.5, "topina", "lilla_grigio", "prugna_chiara")
    for (x0, y0, x1, y1) in ((9, 11, 8, 19), (15, 6, 17, 12), (12, 5, 12, 6)):  # venature
        line(p, x0, y0, x1, y1, "prugna_chiara")
    for x in (8, 13):  # occhi
        dots(p, "prugna_notte", [(x, 7), (x + 1, 7), (x + 2, 7), (x, 8), (x + 1, 8), (x + 2, 8)])
        p[(x + 1, 8)] = "corallo"; p[(x, 8)] = "rosa_canina"
    line(p, 7, 5, 10, 6, "prugna"); line(p, 16, 5, 13, 6, "prugna")
    blob(p, 12, 14.5, 3.4, 3.6, "prugna_notte", None, None)
    blob(p, 12, 14.5, 2, 2.4, "miele" if f else "lucciola", "panna", "miele_scuro")
    line(p, 10, 12, 10, 17, "prugna_chiara"); line(p, 14, 12, 14, 17, "topina")
    dots(p, "lichene", [(6, 13), (18, 17), (16, 10), (7, 18), (5, 3)])
    return p


ENEMIES = {
    "lumachino": snail, "lumaca_opalina": opal_snail, "coleottero": beetle, "scarabeo_dorato": golden_beetle,
    "ragnetto": spider, "lombrico": worm, "cervo_volante": stag, "cavalletta": grasshopper, "bombo": bumblebee,
    "mantide": mantis, "lucciola_selvatica": firefly, "tritone": newt, "talpa": mole, "talpa_anziana": old_mole,
    "gerride": strider, "girino": tadpole, "ditisco": diving_beetle, "gambero_grigio": crayfish, "rana": frog,
    "rospo_grigio": gray_toad, "zanzara": mosquito, "sanguisuga": leech, "radice_grigia": gray_root, "radice_madre": mother_root,
}
