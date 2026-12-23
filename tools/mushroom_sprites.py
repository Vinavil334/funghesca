"""Sprite 24x24 dei funghi personaggio, ognuno con la sua forma (non solo i colori).

Ogni specie è una funzione (direzione, fotogramma) -> {(x, y): nome colore}, senza contorno:
il contorno in prugna notte lo aggiunge make_art.outlined(). Le direzioni sono down, up, left, right
(right è lo specchio di left). Fotogramma 0 = fermo, 1 e 2 = passi.

Pezzi in comune: occhi, braccini, piedini. Il resto (cappello, gambo, dettagli) è della specie.
"""
import math

T = 24


# ---------------------------------------------------------------- pezzi in comune

def ellipse(p, cx, cy, rx, ry, color_at, y_min=-99, y_max=99):
    """Riempie un'ellisse; color_at(x, y, dx, dy, d) sceglie il colore (None = salta)."""
    for y in range(max(0, int(cy - ry) - 1), min(T, int(cy + ry) + 2)):
        if y < y_min or y > y_max:
            continue
        for x in range(max(0, int(cx - rx) - 1), min(T, int(cx + rx) + 2)):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            d = dx * dx + dy * dy
            if d <= 1:
                c = color_at(x, y, dx, dy, d)
                if c:
                    p[(x, y)] = c


## Espressioni dei ritratti nei dialoghi, nell'ordine delle colonne di art/characters/<nome>_volti.png.
EXPRESSIONS = ["normale", "felice", "arrabbiato", "preoccupato", "sorpreso"]
## L'espressione con cui si disegnano occhi e bocca (le sagome restano quelle di sempre).
expression = "normale"


def eyes(p, direction, cx, y, big=True, brows=None):
    """Occhi: 2x3 con luce (big) o 1x2 (piccoli). Di fronte due, di profilo uno, da dietro nessuno.
    Con un'espressione diversa da "normale" cambiano forma e sopracciglia."""
    def eye(x, side):
        if expression == "felice":
            # occhi chiusi a mezzaluna
            w = 2 if big else 1
            for k in range(w + 1):
                p[(x + k - (1 if big else 0) + (1 if big else 0), y + (1 if 0 < k < w else 0))] = "prugna_notte"
            p[(x - (1 if big else 0) + (1 if big else 0), y + 1)] = "prugna_notte"
            return
        if expression == "sorpreso":
            # occhi spalancati con la pupilla piccola, sopracciglia alte
            for k in range(3 if big else 2):
                p[(x, y + k)] = "panna"; p[(x + 1, y + k)] = "panna"
            p[(x + (0 if side < 0 else 1), y + 1)] = "prugna_notte"
            p[(x, y - 2)] = brows or "prugna_notte"; p[(x + 1, y - 2)] = brows or "prugna_notte"
            return
        if big:
            p[(x, y)] = "panna"; p[(x + 1, y)] = "prugna_notte"
            for k in (1, 2):
                p[(x, y + k)] = "prugna_notte"; p[(x + 1, y + k)] = "prugna_notte"
        else:
            p[(x, y)] = "panna"; p[(x, y + 1)] = "prugna_notte"
        brow = brows or "prugna_notte"
        if expression == "arrabbiato":
            # occhi stretti sotto le sopracciglia che scendono verso il naso
            inner, outer = (x + 1, x) if side < 0 else (x, x + 1)
            p[(outer, y - 1)] = brow; p[(inner, y)] = brow
            p[(outer + (-1 if side < 0 else 1), y - 2)] = brow
            p[(outer, y)] = "prugna_notte"
            return
        if expression == "preoccupato":
            # sopracciglia che salgono verso il naso
            inner, outer = (x + 1, x - 1) if side < 0 else (x, x + 2)
            p[(outer, y - 1)] = brow; p[(inner, y - 2)] = brow
            return
        if brows:
            p[(x - 1, y - 1)] = brows; p[(x, y - 1)] = brows; p[(x + 1, y - 2 if big else y - 1)] = brows
    if direction == "down":
        gap = 4 if big else 3
        eye(int(cx - gap / 2 - (1 if big else 0)), -1)
        eye(int(cx + gap / 2), 1)
    elif direction == "left":
        eye(int(cx - 2), -1)


def mouth(p, direction, cx, y, blush=True):
    if direction == "down":
        c = int(cx)
        if expression == "felice":
            p[(c - 2, y - 1)] = "prugna"; p[(c - 1, y)] = "prugna"; p[(c, y)] = "prugna"; p[(c + 1, y - 1)] = "prugna"
            p[(c - 1, y + 1)] = "corallo"; p[(c, y + 1)] = "corallo"
        elif expression == "arrabbiato":
            for k in range(-2, 2):
                p[(c + k, y)] = "prugna_notte"
        elif expression == "preoccupato":
            p[(c - 2, y + 1)] = "prugna"; p[(c - 1, y)] = "prugna"; p[(c, y)] = "prugna"; p[(c + 1, y + 1)] = "prugna"
        elif expression == "sorpreso":
            p[(c - 1, y)] = "prugna_notte"; p[(c, y)] = "prugna_notte"
            p[(c - 1, y + 1)] = "prugna_notte"; p[(c, y + 1)] = "prugna_notte"
        else:
            p[(c - 1, y)] = "prugna"; p[(c, y)] = "prugna"
        if blush and expression != "arrabbiato":
            color = "corallo" if expression == "felice" else "rosa_pallido"
            p[(c - 4, y)] = color; p[(c + 3, y)] = color
        if expression == "preoccupato":
            p[(c + 6, y - 6)] = "rugiada"; p[(c + 6, y - 5)] = "rugiada"; p[(c + 7, y - 5)] = "panna"
    elif direction == "left":
        p[(int(cx) - 2, y)] = "prugna"
        if blush:
            p[(int(cx), y)] = "rosa_pallido"


def arms(p, direction, cx, y, frame, half_width, color="avena", shade="corteccia_chiara"):
    """Braccini che oscillano camminando."""
    swing = {0: 0, 1: -1, 2: 1}[frame]
    if direction == "left":
        ax = int(cx) + 1 + swing
        for k in range(3):
            p[(ax, y + k)] = shade; p[(ax + 1, y + k)] = color if k == 2 else shade
    else:
        for x, s in ((int(cx - half_width) - 2, swing), (int(cx + half_width) + 1, -swing)):
            for k in range(2):
                p[(x, y + k + s)] = color; p[(x + 1, y + k + s)] = color


def feet(p, direction, cx, frame, y=19, width=3, color="nocciola", dark="corteccia"):
    """Piedini che si alternano: uno si alza a ogni passo."""
    left_up, right_up = frame == 1, frame == 2
    if direction == "left":
        spots = [(int(cx) - 4, left_up), (int(cx) + 1, right_up)]
    else:
        spots = [(int(cx) - 3 - width // 2, left_up), (int(cx) + 2, right_up)]
    for x0, up in spots:
        down = 0 if up else 1
        for x in range(x0, x0 + width + 1):
            p[(x, y + down)] = color
            p[(x, y + 1 + down)] = dark if x in (x0, x0 + width) else color


def stem(p, x0, x1, y0, y1, main="avena", shade="corteccia_chiara", light="panna", bulge=None):
    """Gambo con luce a sinistra e ombra a destra; bulge(y) allarga di qualche pixel."""
    for y in range(y0, y1 + 1):
        extra = bulge(y) if bulge else 0
        a, b = x0 - extra, x1 + extra
        for x in range(a, b + 1):
            c = main
            if x >= b - 1:
                c = shade
            elif x == a and y > y0 + 1:
                c = light
            p[(x, y)] = c


def mirror(fn):
    """Per la direzione right: specchia il profilo sinistro."""
    def wrapped(direction, frame):
        if direction == "right":
            return {(T - 1 - x, y): c for (x, y), c in fn("left", frame).items()}
        return fn(direction, frame)
    return wrapped


# ---------------------------------------------------------------- specie

@mirror
def amanita(direction, frame):
    """Cupola rossa con verruche bianche, gambo snello con anello a gonnellina e volva alla base."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 10.5 if side else 11.5
    def cap(x, y, dx, dy, d):
        if y > 11 + bob:
            return None
        if y >= 10 + bob or (d > 0.72 and dx > 0):
            return "amanita_scura"
        if dx < -0.25 and dy < -0.45:
            return "corallo"
        return "rosa_canina"
    ellipse(p, cx, 11.5 + bob, 10.5 if not side else 10, 9, cap)
    warts = {"down": [(6, 6, 2), (13, 4, 2), (17, 8, 1), (9, 9, 1), (3, 9, 1), (11, 7, 1)],
             "up": [(8, 4, 2), (14, 6, 2), (5, 8, 1), (11, 9, 1), (18, 8, 1)],
             "left": [(3, 8, 1), (7, 4, 2), (12, 7, 2), (16, 9, 1)]}[direction]
    for (x, y, s) in warts:
        for dx in range(s):
            for dy in range(s):
                if (x + dx, y + dy + bob) in p and p[(x + dx, y + dy + bob)] != "amanita_scura":
                    p[(x + dx, y + dy + bob)] = "panna"
    stem(p, 9, 14, 12 + bob, 19, bulge=lambda y: 1 if y >= 18 else 0)
    for x in range(8, 16):  # lamelle
        p[(x, 12 + bob)] = "corteccia_chiara" if x % 2 else "topina"
    # anello a gonnellina sotto il cappello
    for x in range(8, 16):
        p[(x, 13 + bob)] = "panna"
    for x in range(8, 16, 2):
        p[(x, 14 + bob)] = "lilla_grigio"
    # volva: la coppa alla base
    for x in range(7, 17):
        p[(x, 18)] = "biglietto" if x not in (7, 16) else "corteccia_chiara"
    if direction != "up":
        eyes(p, direction, cx, 15 + bob)
        mouth(p, direction, cx, 18 + bob - 1 if side else 18)
    arms(p, direction, cx, 15 + bob, frame, 3)
    feet(p, direction, cx, frame)
    return p


@mirror
def porcino(direction, frame):
    """Cappello marrone largo e basso con i pori gialli sotto, gambo a botte con il reticolo."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 11 if side else 11.5
    def cap(x, y, dx, dy, d):
        if y > 9 + bob:
            return None
        if y >= 8 + bob or (d > 0.7 and dx > 0.2):
            return "humus"
        if dx < -0.2 and dy < -0.5:
            return "nocciola"
        return "corteccia"
    ellipse(p, cx, 10 + bob, 11.5, 7.5, cap)
    for x in range(2, 22):  # pori gialli sotto il cappello
        if (x, 9 + bob) in p:
            p[(x, 10 + bob)] = "miele" if x % 2 else "miele_scuro"
    # gambo a botte, chiaro con il reticolo
    def barrel(y):
        return 2 if 14 <= y <= 17 else (1 if y in (13, 18) else 0)
    stem(p, 8, 15, 11 + bob, 19, main="biglietto", shade="nocciola", light="panna", bulge=barrel)
    for (x, y) in ((8, 13), (10, 12), (13, 13), (15, 12), (7, 16), (16, 17)):
        if (x, y + bob) in p:
            p[(x, y + bob)] = "corteccia_chiara"
    if direction != "up":
        eyes(p, direction, cx, 14 + bob)
        mouth(p, direction, cx, 18)
    arms(p, direction, cx, 15 + bob, frame, 6, color="biglietto", shade="nocciola")
    feet(p, direction, cx, frame, width=4)
    return p


@mirror
def chiodino(direction, frame):
    """Un grappolo: un chiodino in mezzo e due fratellini attaccati alla base, cappelli color miele."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 11 if side else 11.5
    def honey(shade, light, top):
        def color_at(x, y, dx, dy, d):
            if y > top:
                return None
            if y >= top - 1 or (d > 0.7 and dx > 0):
                return shade
            if dx < -0.2 and dy < -0.4:
                return light
            return "miele"
        return color_at
    # fratellini (prima, così il chiodino principale ci va sopra)
    sib = 1 - bob
    for (sx, sy, flip) in (((4, 13 + sib, False), (19, 14 + sib, True)) if not side else ((17, 12 + sib, True),)):
        stem(p, sx - 1, sx + 1, sy + 1, 20, main="biglietto", shade="corteccia_chiara", light="biglietto")
        ellipse(p, sx, sy + 1, 3.6, 3.2, honey("miele_scuro", "lucciola", sy + 1))
        p[(sx - 1 if not flip else sx, sy + 3)] = "prugna_notte"
        p[(sx + (1 if not flip else -1), sy - 1)] = "ambra"
    # chiodino principale: cappello piccolo con squamette
    ellipse(p, cx, 9 + bob, 7.5, 6.5, honey("miele_scuro", "lucciola", 9 + bob))
    for (x, y) in ((8, 5), (12, 4), (15, 7), (10, 7), (6, 8), (14, 5)):
        if (x, y + bob) in p and p[(x, y + bob)] == "miele":
            p[(x, y + bob)] = "ambra"
    stem(p, 9, 14, 10 + bob, 19, main="biglietto", shade="corteccia_chiara")
    for x in range(8, 16):  # anello scuro
        p[(x, 11 + bob)] = "ambra"
    if direction != "up":
        eyes(p, direction, cx, 13 + bob)
        mouth(p, direction, cx, 17)
    arms(p, direction, cx, 14 + bob, frame, 3, color="biglietto", shade="corteccia_chiara")
    feet(p, direction, cx, frame, width=2)
    return p


@mirror
def esca(direction, frame):
    """Fungo a mensola a forma di zoccolo: fasce grigie e marroni, brace accesa in cima, sopracciglia burbere."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 11 if side else 11.5
    top, bottom = 3 + bob, 11 + bob
    bands = ["lilla_grigio", "topina", "topina", "nocciola", "topina", "prugna_chiara", "corteccia", "corteccia", "humus"]
    for i, y in enumerate(range(top, bottom + 1)):
        half = 5.5 + i * 0.85
        a = int(cx - half - (2 if side else 0) * (i / 8))
        b = int(cx + half - (3 if side else 0) * (i / 8))
        for x in range(max(0, a), min(T, b + 1)):
            c = bands[min(i, len(bands) - 1)]
            if x >= b - 1 and c not in ("humus", "corteccia"):
                c = "prugna_chiara"
            p[(x, y)] = c
    # orlo chiaro sotto lo zoccolo (dove cresce il fungo)
    for x in range(int(cx - 8), int(cx + 9)):
        if (x, bottom) in p:
            p[(x, bottom)] = "corteccia_chiara" if x % 3 else "nocciola"
    # brace
    p[(int(cx), top - 1)] = "corallo"; p[(int(cx) + 1, top - 1)] = "miele"
    p[(int(cx), top - 2)] = "lucciola"
    if frame == 2:
        p[(int(cx) + 1, top - 3)] = "corallo"
    stem(p, 9, 14, 12 + bob, 19, main="corteccia_chiara", shade="nocciola", light="biglietto")
    if direction != "up":
        eyes(p, direction, cx, 14 + bob, brows="humus")
        mouth(p, direction, cx, 18, blush=False)
    arms(p, direction, cx, 15 + bob, frame, 3, color="corteccia_chiara", shade="nocciola")
    feet(p, direction, cx, frame)
    return p


@mirror
def morchella(direction, frame):
    """Cappello alto a cono con gli alveoli, gambo bianco, curva sul bastone."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 10.5 if side else 11.5
    for y in range(0 + bob, 12 + bob):
        half = 1.5 + (y - bob) * 0.55
        for x in range(int(cx - half), int(cx + half) + 1):
            ridge = (y % 3 == 0) or ((x + (y // 3) * 2) % 4 == 0)
            c = "nocciola" if ridge else "humus"
            if ridge and x < cx - 1 and y < 7 + bob:
                c = "biglietto"
            p[(x, y)] = c
    stem(p, 9, 14, 12 + bob, 19, main="avena", shade="corteccia_chiara")
    for (x, y) in ((10, 14), (13, 16), (11, 18)):
        p[(x, y)] = "corteccia_chiara"  # rughe del gambo
    if direction != "up":
        eyes(p, direction, cx, 14 + bob, big=False)
        mouth(p, direction, cx, 17)
    # bastone
    sx = 18 if direction != "left" else 4
    for y in range(11, 21):
        p[(sx, y)] = "corteccia"
    p[(sx - 1, 11)] = "corteccia"; p[(sx + 1, 11)] = "nocciola"
    arms(p, direction, cx, 15 + bob, frame if direction != "down" else 0, 3)
    feet(p, direction, cx, frame, width=2)
    return p


@mirror
def vescia(direction, frame):
    """Vescia: palla bianca senza gambo con verruchette e un buchino in cima da cui sbuffa."""
    p = {}
    bob = 1 if frame else 0
    cx = 11.5 if direction != "left" else 11
    def body(x, y, dx, dy, d):
        if dy > 0.55:
            return "corteccia_chiara"
        if dx > 0.45 and d > 0.5:
            return "lilla_grigio"
        if dx < -0.2 and dy < -0.3:
            return "panna"
        return "avena"
    ellipse(p, cx, 12.5 + bob, 9, 8, body)
    for (x, y) in ((8, 8), (13, 6), (16, 10), (6, 12), (11, 10), (15, 15), (8, 16)):
        if (x, y + bob) in p:
            p[(x, y + bob)] = "biglietto"
    p[(int(cx), 5 + bob)] = "corteccia"; p[(int(cx) + 1, 5 + bob)] = "humus"
    if frame == 1:
        p[(int(cx), 3)] = "lilla_grigio"; p[(int(cx) + 1, 2)] = "lilla_grigio"
    if direction != "up":
        eyes(p, direction, cx, 11 + bob)
        mouth(p, direction, cx, 15 + bob)
    arms(p, direction, cx, 14 + bob, frame, 7)
    feet(p, direction, cx, frame, width=3)
    return p


@mirror
def gallinaccio(direction, frame):
    """Gallinaccio: imbuto giallo con l'orlo ondulato e le pieghe che scendono lungo il gambo."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    for i, y in enumerate(range(3 + bob, 12 + bob)):
        half = 10 - i * 0.9
        for x in range(int(cx - half), int(cx + half) + 1):
            c = "miele"
            if i == 0:
                c = "lucciola" if (x // 2) % 2 else "miele"
            elif x > cx + half - 2:
                c = "miele_scuro"
            elif i > 2 and (x - int(cx)) % 3 == 0:
                c = "miele_scuro"  # pieghe
            p[(x, y)] = c
    for x in range(int(cx - 10), int(cx + 11), 3):  # orlo ondulato
        p.pop((x, 3 + bob), None)
    stem(p, 9, 14, 12 + bob, 19, main="lucciola", shade="miele_scuro", light="panna")
    if direction != "up":
        eyes(p, direction, cx, 13 + bob)
        mouth(p, direction, cx, 17)
    arms(p, direction, cx, 15 + bob, frame, 3, color="lucciola", shade="miele_scuro")
    feet(p, direction, cx, frame, color="miele_scuro", dark="ambra")
    return p


@mirror
def prataiolo(direction, frame):
    """Prataiolo: bottoncino bianco e tondo, lamelle rosa, gambo corto e tozzo."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    def cap(x, y, dx, dy, d):
        if y > 11 + bob:
            return None
        if y >= 10 + bob or (d > 0.7 and dx > 0.2):
            return "lilla_grigio"
        if dx < -0.2 and dy < -0.4:
            return "panna"
        return "avena"
    ellipse(p, cx, 11.5 + bob, 8, 7.5, cap)
    for x in range(5, 19):
        if (x, 11 + bob) in p:
            p[(x, 12 + bob)] = "rosa_pallido" if x % 2 else "corallo"
    stem(p, 8, 15, 13 + bob, 19, main="avena", shade="lilla_grigio")
    if direction != "up":
        eyes(p, direction, cx, 14 + bob)
        mouth(p, direction, cx, 18)
    arms(p, direction, cx, 15 + bob, frame, 4)
    feet(p, direction, cx, frame)
    return p


@mirror
def mazza(direction, frame):
    """Mazza di tamburo: cappello piatto e larghissimo a squame, umbone in mezzo, gambo lungo e sottile."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    for y in range(3 + bob, 7 + bob):
        half = 6 + (y - 3 - bob) * 2.2
        for x in range(int(cx - half), int(cx + half) + 1):
            c = "avena"
            if (x + y) % 3 == 0:
                c = "corteccia"  # squame
            if y == 6 + bob:
                c = "corteccia_chiara"
            p[(x, y)] = c
    for x in range(int(cx) - 2, int(cx) + 3):  # umbone
        p[(x, 2 + bob)] = "corteccia"
    p[(int(cx), 1 + bob)] = "humus"
    stem(p, 10, 13, 7 + bob, 19, main="avena", shade="corteccia_chiara")
    for y in range(8, 19, 2):  # disegno a zigzag del gambo
        p[(10 + (y // 2) % 3, y + bob if y + bob < 20 else y)] = "nocciola"
    for x in range(9, 15):  # anello
        p[(x, 10 + bob)] = "panna"
    if direction != "up":
        eyes(p, direction, cx, 12 + bob, big=False)
        mouth(p, direction, cx, 15 + bob)
    arms(p, direction, cx, 13 + bob, frame, 2)
    feet(p, direction, cx, frame, width=2)
    return p


@mirror
def ovolo(direction, frame):
    """Ovolo: cappello liscio arancio-oro senza verruche, lamelle e gambo gialli, grande volva bianca
    a uovo da cui spunta, sopracciglia altezzose."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 10.5 if side else 11.5
    def cap(x, y, dx, dy, d):
        if y > 10 + bob:
            return None
        if y >= 9 + bob or (d > 0.7 and dx > 0.1):
            return "ambra"
        if dx < -0.2 and dy < -0.35:
            return "lucciola"
        return "miele_scuro" if d > 0.45 else "miele"
    ellipse(p, cx, 10.5 + bob, 9.5 if not side else 9, 8, cap)
    p[(int(cx) - 3, 4 + bob)] = "panna"; p[(int(cx) - 2, 4 + bob)] = "panna"  # riflesso lucido
    for x in range(int(cx) - 6, int(cx) + 7):  # lamelle gialle
        if (x, 10 + bob) in p:
            p[(x, 11 + bob)] = "lucciola" if x % 2 else "miele"
    stem(p, 9, 14, 12 + bob, 18, main="lucciola", shade="miele", light="panna")
    # volva a uovo: grande, bianca, a coppa
    for y in range(15, 21):
        half = 5.5 - abs(y - 17.5) * 0.6
        for x in range(int(cx - half), int(cx + half) + 1):
            if y >= 16 or x <= cx - 3 or x >= cx + 3:
                p[(x, y)] = "lilla_grigio" if x > cx + half - 1.5 else "panna"
    if direction != "up":
        eyes(p, direction, cx, 13 + bob, brows="ambra")
        mouth(p, direction, cx, 16 + bob if side else 16, blush=False)
    arms(p, direction, cx, 14 + bob, frame, 3, color="lucciola", shade="miele")
    return p


@mirror
def russola(direction, frame):
    """Russola: cappello basso e piatto, un po' infossato al centro, rosso corallo; lamelle e gambo
    bianchissimi e dritti; sorriso furbo."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    for i, y in enumerate(range(5 + bob, 10 + bob)):
        half = 7 + i * 1.0 if i < 3 else 9.5
        for x in range(int(cx - half), int(cx + half) + 1):
            c = "corallo"
            if i == 0 and abs(x - cx) < 3:
                c = "rosa_canina"  # centro infossato
            elif i == 0:
                c = "rosa_pallido"
            elif x > cx + half - 2 or i == 4:
                c = "rosa_canina"
            p[(x, y)] = c
    for x in range(int(cx - 8), int(cx + 9)):  # lamelle fitte
        p[(x, 10 + bob)] = "panna" if x % 2 else "lilla_grigio"
    stem(p, 9, 14, 11 + bob, 19, main="panna", shade="lilla_grigio", light="panna")
    if direction != "up":
        eyes(p, direction, cx, 12 + bob)
        if direction == "down":  # sorriso storto
            p[(int(cx) - 1, 17)] = "prugna"; p[(int(cx), 17)] = "prugna"; p[(int(cx) + 1, 16)] = "prugna"
        else:
            mouth(p, direction, cx, 17)
    arms(p, direction, cx, 14 + bob, frame, 3, color="panna", shade="lilla_grigio")
    feet(p, direction, cx, frame, color="lilla_grigio", dark="topina")
    return p


@mirror
def lattario(direction, frame):
    """Lattario: cappello a imbuto basso arancio con anelli concentrici e macchie verdi,
    una goccia di latte che cola dalle lamelle, gambo corto e tozzo."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    for i, y in enumerate(range(5 + bob, 12 + bob)):
        half = 9.5 - max(0, i - 3) * 1.2
        for x in range(int(cx - half), int(cx + half) + 1):
            r = abs(x - cx) + i * 0.6
            c = "miele_scuro" if int(r) % 3 == 0 else "nocciola"
            if i == 0:
                c = "corteccia" if abs(x - cx) < 4 else "nocciola"  # conca al centro
            if x > cx + half - 1.5:
                c = "corteccia"
            p[(x, y)] = c
    for (x, y) in ((int(cx) - 6, 7), (int(cx) + 4, 9), (int(cx) - 2, 10)):
        if (x, y + bob) in p:
            p[(x, y + bob)] = "felce"
    stem(p, 9, 14, 12 + bob, 19, main="miele", shade="miele_scuro", light="biglietto")
    p[(int(cx) + 5, 12 + bob)] = "panna"; p[(int(cx) + 5, 13 + bob)] = "panna"  # goccia di latte
    if direction != "up":
        eyes(p, direction, cx, 14 + bob, big=False)
        mouth(p, direction, cx, 17)
    arms(p, direction, cx, 15 + bob, frame, 3, color="miele", shade="miele_scuro")
    feet(p, direction, cx, frame, color="miele_scuro", dark="ambra")
    return p


@mirror
def trombetta(direction, frame):
    """Trombetta: un corno cavo grigio scuro che si apre verso l'alto, con la bocca nera
    e l'orlo arricciato; niente gambo vero, il corno si stringe fino ai piedi."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    for i, y in enumerate(range(3 + bob, 18)):
        half = max(2.0, 8.5 - i * 0.55)
        for x in range(int(cx - half), int(cx + half) + 1):
            c = "prugna"
            if x > cx + half - 1.5:
                c = "inchiostro"
            elif x < cx - half + 1.5:
                c = "prugna_chiara"
            elif (x + i) % 4 == 0 and i > 2:
                c = "prugna_chiara"  # venature che scendono
            p[(x, y)] = c
    # bocca del corno: vuota e scura, con l'orlo arricciato
    for x in range(int(cx - 7), int(cx + 8)):
        p[(x, 4 + bob)] = "inchiostro_profondo"
    for x in range(int(cx - 5), int(cx + 6)):
        p[(x, 5 + bob)] = "inchiostro_profondo"
    for x in range(int(cx - 9), int(cx + 10)):
        if x % 3 != 0:
            p[(x, 3 + bob)] = "topina"
    if direction == "up":
        for x in range(int(cx - 6), int(cx + 7)):
            p[(x, 4 + bob)] = "prugna"
    if direction != "up":
        eyes(p, direction, cx, 10 + bob)
        mouth(p, direction, cx, 14 + bob, blush=False)
    arms(p, direction, cx, 12 + bob, frame, 4, color="prugna_chiara", shade="prugna")
    feet(p, direction, cx, frame, color="prugna", dark="inchiostro")
    return p


@mirror
def gelone(direction, frame):
    """Gelone (orecchione): un ventaglio grigio azzurro piegato da una parte, come una mensola,
    con le lamelle che scendono lungo un gambo corto e storto, attaccato di lato."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    lean = -1 if direction == "left" else 1
    def cap(x, y, dx, dy, d):
        if y > 10 + bob:
            return None
        if dy > 0.45:
            return "stagno"
        if dx * lean > 0.35 and d > 0.45:
            return "stagno"
        if dx * lean < -0.3 and dy < -0.2:
            return "lichene"
        return "rugiada"
    # il ventaglio è spostato da un lato rispetto al gambo
    ellipse(p, cx + 2 * lean, 8 + bob, 10, 6, cap)
    for x in range(int(cx + 2 * lean - 9), int(cx + 2 * lean + 10)):  # orlo a onde
        if (x % 4 == 0) and (x, 3 + bob) in p:
            p.pop((x, 3 + bob))
    for x in range(int(cx + 2 * lean - 7), int(cx + 2 * lean + 8), 2):  # lamelle sotto
        if (x, 10 + bob) in p:
            p[(x, 11 + bob)] = "lilla_grigio"
    stem(p, 10 - lean, 13 - lean, 11 + bob, 19, main="lilla_grigio", shade="topina", light="panna")
    if direction != "up":
        eyes(p, direction, cx - lean, 13 + bob, big=False, brows="prugna")
        mouth(p, direction, cx - lean, 16 + bob)
    arms(p, direction, cx - lean, 14 + bob, frame, 3, color="lilla_grigio", shade="topina")
    feet(p, direction, cx - lean, frame, color="topina", dark="prugna")
    return p


@mirror
def gambasecca(direction, frame):
    """Gambasecca: la viaggiatrice dei prati. Cappellino a campana color nocciola con l'umbone in
    cima, gambo lungo, sottile e un po' storto, e una bisaccia di foglia sulla schiena."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    def cap(x, y, dx, dy, d):
        if y > 8 + bob:
            return None
        if dy > 0.3:
            return "corteccia"
        if dx > 0.4 and d > 0.4:
            return "corteccia"
        if dx < -0.2 and dy < -0.3:
            return "corteccia_chiara"
        return "nocciola"
    ellipse(p, cx, 7.5 + bob, 6.5, 5, cap)
    for x in (int(cx), int(cx) + 1):  # l'umbone in cima
        p[(x, 2 + bob)] = "humus"
    for x in range(int(cx - 6), int(cx + 7), 2):  # lamelle radi sotto l'orlo
        if (x, 8 + bob) in p:
            p[(x, 9 + bob)] = "humus"
    # la bisaccia di foglia sulla schiena (dietro, o di lato verso cui non si guarda)
    if direction != "down":
        bx = int(cx) + (3 if direction == "left" else -6)
        if direction == "up":
            bx = int(cx) - 3
        for y in range(10 + bob, 17 + bob):
            for x in range(bx, bx + 6):
                p[(x, y)] = "felce" if (x + y) % 4 else "muschio"
        for x in range(bx, bx + 6):
            p[(x, 10 + bob)] = "muschio_scuro"
    stem(p, 9, 14, 9 + bob, 15 + bob, main="avena", shade="corteccia_chiara", light="panna")
    stem(p, 10, 13, 15 + bob, 20, main="avena", shade="corteccia_chiara", light="panna")
    if direction == "down":
        # la cinghia della bisaccia di traverso sul gambo
        for k in range(4):
            p[(10 + k, 15 + k)] = "corteccia"
    if direction != "up":
        eyes(p, direction, cx, 11 + bob)
        mouth(p, direction, cx, 14 + bob, blush=False)
    arms(p, direction, cx, 14 + bob, frame, 3, color="avena", shade="corteccia_chiara")
    feet(p, direction, cx, frame, y=20, width=2, color="corteccia_chiara", dark="corteccia")
    return p


def coprino(direction, frame):
    """Mastro Coprino, il costruttore: cappello alto e stretto a uovo, bianco e sfrangiato di
    squame, con l'orlo che si scioglie in inchiostro e gocciola; gambo corto con la cintura
    degli attrezzi e una matita di legno."""
    p = {}
    bob = 1 if frame else 0
    cx = 11 if direction == "left" else 11.5
    top = 1 + bob
    bottom = 10 + bob
    for y in range(top, bottom + 1):
        t = (y - top) / (bottom - top)
        half = 2.2 + 3.2 * min(1.0, t * 1.6)  # stretto in cima, poi dritto come una campana
        for x in range(int(cx - half), int(cx + half) + 1):
            dx = (x - cx) / half
            c = "panna"
            if dx > 0.45:
                c = "lilla_grigio"
            elif dx < -0.5 and t < 0.6:
                c = "panna"
            if t < 0.2:
                c = "corteccia_chiara" if dx < 0.3 else "nocciola"  # la punta bruna
            elif y % 3 == 1 and (x + y // 3) % 3 == 0 and t < 0.85:
                c = "corteccia_chiara"  # le squame sfrangiate, a file
            if y == bottom or (y == bottom - 1 and x % 3 == 0):
                c = "prugna_notte" if (x + y) % 2 else "inchiostro"  # l'orlo che diventa inchiostro
            p[(x, y)] = c
    for (dx, length) in ((-5, 3), (-4, 1), (5, 2)):  # gocce d'inchiostro, ai lati del gambo
        for k in range(length):
            p[(int(cx + dx), bottom + 1 + k)] = "prugna_notte"
    stem(p, 9, 14, 11 + bob, 20, main="avena", shade="corteccia_chiara", light="panna")
    # la cintura degli attrezzi
    for x in range(9, 15):
        p[(x, 18 + bob)] = "corteccia"
    p[(10 if direction != "left" else 13, 19)] = "nocciola"
    if direction != "up":
        eyes(p, direction, cx, 12 + bob)
        mouth(p, direction, cx, 15 + bob, blush=True)
    arms(p, direction, cx, 14 + bob, frame, 3, color="avena", shade="corteccia_chiara")
    # la matita in mano (a destra di chi guarda), di legno con la punta scura
    if direction in ("down", "right"):
        hx = int(cx) + 5
        for k in range(4):
            p[(hx, 12 + bob + k)] = "miele" if k else "humus"
    feet(p, direction, cx, frame, y=20, width=2, color="corteccia_chiara", dark="corteccia")
    return p


@mirror
def grigino(direction, frame):
    """Il Grigiore tornato piccolo: un batuffolo di muffa con tre capocchie di spilli in testa.
    Niente cappello e niente gambo: è l'unico della squadra che non è un fungo da cesta."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 11 if side else 11.5
    # spilli con la capocchia (gli sporangi), che dondolano
    sway = {0: 0, 1: -1, 2: 1}[frame]
    for (x, top, base) in ((int(cx) - 5, 4, 9), (int(cx), 1, 7), (int(cx) + 5, 3, 9)):
        for y in range(top + bob, base + bob + 1):
            p[(x + (sway if y < top + 3 + bob else 0), y)] = "lilla_grigio"
        for (dx, dy) in ((0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)):
            p[(x + sway + dx, top + bob + dy)] = "prugna" if (dx, dy) != (-1, 0) else "topina"
    def fluff(x, y, dx, dy, d):
        if d > 0.8 and (x * 3 + y * 5) % 4 == 0:
            return None  # bordo peloso
        if dy > 0.5 or (d > 0.7 and dx > 0.2):
            return "prugna_chiara"
        if dx < -0.15 and dy < -0.4:
            return "avena"
        return "lilla_grigio" if (x + y * 2) % 7 else "topina"
    ellipse(p, cx, 13.5 + bob, 7.6, 6.6, fluff)
    if direction != "up":
        eyes(p, direction, cx, 13 + bob)
        mouth(p, direction, cx, 17 + bob)
    arms(p, direction, cx, 15 + bob, frame, 6, color="lilla_grigio", shade="topina")
    feet(p, direction, cx, frame, width=2, color="topina", dark="prugna_chiara")
    return p


@mirror
def zio_secco(direction, frame):
    """Un porcino seccato al sole: una fetta sottile come carta, il cappello arricciato, tutto rughe."""
    p = {}
    bob = 1 if frame else 0
    side = direction == "left"
    cx = 11 if side else 11.5
    half = 6 if side else 10
    for x in range(int(cx - half), int(cx + half) + 1):
        t = (x - cx) / half
        top = 7 + round(2.4 * t * t) - (3 if abs(t) > 0.85 else 0) + bob  # orli arricciati in su
        for y in range(top, top + (4 if abs(t) < 0.6 else 3)):
            p[(x, y)] = "nocciola" if y == top else ("corteccia" if (x + y) % 5 else "humus")
        if abs(t) < 0.8:
            p[(x, top + (4 if abs(t) < 0.6 else 3))] = "biglietto"
    for y in range(11 + bob, 20):  # gambo sottile e storto
        lean = 1 if 13 < y < 17 else 0
        for x in range(9 + lean, 14 + lean):
            p[(x, y)] = "corteccia_chiara" if x < 12 + lean else "nocciola"
    for (x, y) in ((10, 13), (12, 19), (11, 18)):
        p[(x, y + bob if y < 18 else y)] = "nocciola"
    if direction != "up":
        eyes(p, direction, cx, 14 + bob, brows="panna")
        mouth(p, direction, cx, 18, blush=False)
        for dx in range(-3, 3):  # baffi di filo
            if dx not in (-1, 0):
                p[(int(cx) + dx, 17)] = "panna"
    arms(p, direction, cx, 15 + bob, frame, 3, color="nocciola", shade="corteccia")
    feet(p, direction, cx, frame, width=2, color="corteccia", dark="humus")
    return p


SPECIES = {
    "funghetto": amanita, "porcino": porcino, "chiodino": chiodino, "esca": esca, "morchella": morchella,
    "vescia": vescia, "gallinaccio": gallinaccio, "prataiolo": prataiolo, "mazza": mazza,
    "ovolo": ovolo, "russola": russola, "lattario": lattario,
    "trombetta": trombetta, "gelone": gelone, "gambasecca": gambasecca, "coprino": coprino,
    "grigino": grigino, "zio_secco": zio_secco,
}


def portrait(species, expr):
    """Il fungo di fronte e fermo con un'espressione (per i ritratti dei dialoghi)."""
    global expression
    expression = expr
    try:
        return species("down", 0)
    finally:
        expression = "normale"
