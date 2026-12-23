"""Icone degli oggetti (24x24, il disegno sta in circa 16x16 al centro).

Ogni funzione restituisce un dizionario {(x, y): nome_colore}; il contorno in prugna notte lo
aggiunge make_art.outlined. La luce viene sempre dall'alto a sinistra: le forme tonde si
ombreggiano con shade() su una scala di colori della palette, dal più scuro al più chiaro.
Le stesse icone si vedono nello zaino (24px) e sul pavimento del dungeon (1:1, mai scalate).
"""
import math

LIGHT = (-0.55, -0.65, 0.52)
_n = math.sqrt(sum(c * c for c in LIGHT))
LIGHT = tuple(c / _n for c in LIGHT)

WATER = ["stagno_notte", "stagno", "stagno", "rugiada", "rugiada"]
HONEY = ["ambra", "miele_scuro", "miele", "miele", "lucciola"]
WOOD = ["humus", "corteccia", "nocciola", "nocciola", "biglietto"]
BREAD = ["corteccia", "nocciola", "miele_scuro", "miele", "lucciola"]
MOSS = ["muschio_profondo", "muschio_scuro", "muschio", "felce", "germoglio"]
GOLD = ["ambra", "miele_scuro", "miele", "lucciola", "lucciola"]
SHELL = ["corteccia", "nocciola", "corteccia_chiara", "biglietto", "biglietto"]


def shade(nx, ny, ramp, bias=0.0):
    """Tono di un punto di una superficie tonda (nx, ny tra -1 e 1) con la luce in alto a sinistra."""
    r2 = nx * nx + ny * ny
    nz = math.sqrt(max(0.0, 1.0 - min(1.0, r2)))
    d = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
    t = (d + 0.35) / 1.35 + bias
    i = int(t * len(ramp))
    return ramp[max(0, min(len(ramp) - 1, i))]


def is_specular(nx, ny, size=0.22):
    """Il riflesso: un puntino dove la superficie guarda la luce."""
    return (nx + 0.42) ** 2 + (ny + 0.48) ** 2 <= size * size


def sparkle(p, x, y, big=False):
    """Stellina a quattro punte (lucciola con il cuore chiaro)."""
    p[(x, y)] = "panna"
    arms = 2 if big else 1
    for k in range(1, arms + 1):
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
            p[(x + dx, y + dy)] = "lucciola"


def drop(ramp, spec="panna", reflect=None):
    """Goccia: pancia tonda, punta in alto leggermente piegata."""
    p = {}
    cx, cy, rx, ry = 11.5, 14.5, 6.2, 5.8
    for y in range(4, 21):
        for x in range(4, 20):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            inside = nx * nx + ny * ny <= 1
            if not inside and y < cy:
                # la punta: si stringe verso l'alto
                half = (y - 4) * 0.52
                inside = abs(x - cx + (cy - y) * 0.08) <= half
                if inside:
                    nx = (x - cx) / max(1.0, half + 0.5)
                    ny = -0.55
            if inside:
                p[(x, y)] = shade(nx, ny, ramp)
                if is_specular(nx, ny, 0.24):
                    p[(x, y)] = spec
    # riflesso di luce sul fondo, dentro l'ombra
    if reflect:
        for (x, y) in ((14, 18), (15, 17), (13, 19)):
            p[(x, y)] = reflect
    p[(9, 9)] = spec  # filo di luce sulla punta
    return p


def dew_pixels():
    return drop(WATER, "panna", "rugiada")


def sap_pixels():
    return drop(HONEY, "panna", "lucciola")


def popping_seed_pixels():
    """Seme scoppiettante: seme gonfio con la crepa che brucia e le scintille."""
    p = {}
    cx, cy, rx, ry = 11.0, 14.0, 5.0, 6.6
    for y in range(7, 21):
        for x in range(4, 19):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                p[(x, y)] = shade(nx, ny, WOOD, -0.15)
                if is_specular(nx, ny, 0.2):
                    p[(x, y)] = "biglietto"
    # crepa a zig zag che brilla
    for (x, y) in ((11, 8), (12, 9), (11, 10), (10, 11), (11, 12), (12, 13), (11, 14)):
        p[(x, y)] = "corallo"
    for (x, y) in ((12, 10), (10, 12), (12, 14)):
        p[(x, y)] = "amanita_scura"
    p[(11, 11)] = "lucciola"
    # scintille sopra
    sparkle(p, 16, 5)
    p[(18, 8)] = "corallo"; p[(14, 3)] = "lucciola"; p[(19, 4)] = "miele"
    return p


def moss_pixels():
    """Muschio morbido: un cuscinetto con i ciuffi in cima e due capsule sugli steli."""
    p = {}
    cx, cy, rx, ry = 11.5, 19.0, 8.2, 8.0
    for y in range(10, 21):
        for x in range(3, 21):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1 and y <= 20:
                c = shade(nx, ny * 0.8, MOSS)
                # trama: puntini più chiari e più scuri a scacchiera larga
                if (x * 3 + y * 5) % 7 == 0:
                    c = MOSS[min(4, MOSS.index(c) + 1)]
                elif (x * 5 + y * 3) % 9 == 0:
                    c = MOSS[max(0, MOSS.index(c) - 1)]
                p[(x, y)] = c
    # ciuffi sul bordo di sopra
    for x in (5, 8, 11, 14, 17):
        top = min(y for (xx, y) in p if xx == x)
        p[(x, top - 1)] = "germoglio"
        p[(x + 1, top - 1)] = "lichene" if x < 12 else "felce"
    # steli con le capsule
    for (sx, h) in ((9, 5), (15, 4)):
        top = min(y for (xx, y) in p if xx == sx)
        for k in range(1, h):
            p[(sx, top - k)] = "muschio"
        p[(sx, top - h)] = "ruggine"; p[(sx + 1, top - h)] = "amanita_scura"
        p[(sx, top - h - 1)] = "corallo"
    return p


def return_seed_pixels():
    """Seme di ritorno: seme d'acqua chiara con la spirale e le stelline (riporta al villaggio)."""
    p = {}
    cx, cy, rx, ry = 11.5, 13.5, 5.6, 6.6
    for y in range(6, 21):
        for x in range(5, 19):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                p[(x, y)] = shade(nx, ny, WATER, 0.1)
                if is_specular(nx, ny, 0.22):
                    p[(x, y)] = "panna"
    # spirale chiara al centro
    for k in range(14):
        a = k * 0.62
        r = 0.4 + k * 0.22
        x, y = int(round(cx + math.cos(a) * r)), int(round(cy + 0.5 + math.sin(a) * r * 1.15))
        if (x, y) in p:
            p[(x, y)] = "panna" if k % 3 else "rugiada"
    sparkle(p, 4, 6)
    sparkle(p, 19, 9)
    p[(18, 19)] = "lucciola"; p[(5, 19)] = "rugiada"
    return p


def acorn_parts(ramp, cap_dark="humus", cap_mid="corteccia", cap_light="nocciola", ox=0, oy=0):
    """Ghianda: noce ombreggiata, cappello a scaglie e picciolo."""
    p = {}
    cx, cy, rx, ry = 11.5, 14.8, 5.0, 5.6
    for y in range(10, 21):
        for x in range(6, 18):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                p[(x + ox, y + oy)] = shade(nx, ny, ramp)
                if is_specular(nx, ny, 0.26):
                    p[(x + ox, y + oy)] = "panna"
    p[(12 + ox, 20 + oy)] = ramp[0]  # punta
    # cappello: cupola più larga della noce, con le scaglie a scacchiera
    for y in range(7, 12):
        half = (3.5, 5, 5.5, 6, 5.5)[y - 7]
        for x in range(4, 20):
            if abs(x - 11.5) <= half:
                light = x < 11 and y < 10
                c = cap_light if light else cap_mid
                if (x + y) % 2 == 0:
                    c = cap_dark if not light else cap_mid
                if y == 11:
                    c = cap_dark
                p[(x + ox, y + oy)] = c
    p[(11 + ox, 6 + oy)] = cap_mid; p[(12 + ox, 6 + oy)] = cap_mid
    p[(12 + ox, 5 + oy)] = cap_dark; p[(13 + ox, 4 + oy)] = cap_dark  # picciolo storto
    return p


def acorn_pixels(ox=0, oy=0):
    return acorn_parts(HONEY, ox=ox, oy=oy)


def bread_pixels():
    """Pane di ghianda: pagnotta tonda, crosta dorata, due tagli e un po' di farina."""
    p = {}
    cx, cy, rx, ry = 12.0, 14.0, 8.6, 6.0
    for y in range(8, 21):
        for x in range(3, 21):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                p[(x, y)] = shade(nx, ny * 1.1, BREAD)
    # base più scura, appoggiata
    for x in range(5, 20):
        if (x, 19) in p:
            p[(x, 19)] = "corteccia"
    # tagli in diagonale: chiari dentro, ombra sotto
    for cut in (0, 4):
        for k in range(4):
            x, y = 8 + cut + k, 13 - k + (1 if cut else 0)
            p[(x, y)] = "biglietto"
            p[(x, y + 1)] = "miele_scuro"
    for (x, y) in ((7, 11), (10, 10), (14, 11), (16, 13)):
        p[(x, y)] = "panna"  # farina
    return p


def lantern_pixels():
    """Lanterna di lucciola: gabbietta di legno, vetro che brilla, maniglia ad anello."""
    p = {}
    for y in range(8, 21):
        for x in range(6, 18):
            edge_x = x in (6, 17)
            if y in (8, 9) or y in (19, 20) or edge_x:
                c = "corteccia" if x > 11 or y in (9, 20) else "nocciola"
                if y == 20 or x == 17:
                    c = "humus"
                p[(x, y)] = c
            else:
                d = math.hypot((x - 11.5) / 4.5, (y - 14.5) / 4.5)
                p[(x, y)] = "panna" if d < 0.3 else "lucciola" if d < 0.65 else "miele" if d < 0.95 else "miele_scuro"
    for y in range(10, 19):  # listello di mezzo
        p[(11, y)] = "corteccia" if y % 4 else "nocciola"
    p[(11, 14)] = "panna"
    # tettuccio e anello
    for x in range(7, 17):
        p[(x, 7)] = "corteccia" if x > 11 else "nocciola"
    for x in range(9, 15):
        p[(x, 6)] = "humus"
    for (x, y) in ((10, 5), (10, 4), (11, 3), (12, 3), (13, 4), (13, 5)):
        p[(x, y)] = "topina"
    # riflesso sul vetro
    p[(8, 11)] = "panna"; p[(8, 12)] = "panna"
    return p


def vial_pixels():
    """Ampolla di torba: vetro tondo, acqua scura con la superficie chiara, tappo di sughero."""
    p = {}
    cx, cy, rx, ry = 11.5, 15.0, 6.6, 5.8
    for y in range(9, 21):
        for x in range(4, 20):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                if y >= 14:
                    c = shade(nx, ny, ["stagno_notte", "stagno_notte", "stagno", "stagno"])
                elif y == 13:
                    c = "stagno"
                else:
                    c = shade(nx, ny, ["topina", "lilla_grigio", "rugiada", "rugiada"])
                p[(x, y)] = c
    for (x, y) in ((7, 11), (6, 12), (6, 13), (7, 16)):
        p[(x, y)] = "panna"  # arco di luce sul vetro
    p[(15, 17)] = "rugiada"; p[(16, 16)] = "stagno"
    for y in range(6, 10):  # collo
        for x in range(10, 14):
            p[(x, y)] = "rugiada" if x == 10 else "lilla_grigio" if x < 13 else "topina"
    for y in range(3, 6):  # tappo
        for x in range(9, 15):
            p[(x, y)] = "nocciola" if x < 12 and y < 5 else "corteccia"
    p[(10, 3)] = "biglietto"
    return p


def oak_seed_pixels():
    """Seme della Quercia: grossa ghianda d'oro che brilla."""
    p = acorn_parts(GOLD, cap_dark="ambra", cap_mid="miele_scuro", cap_light="miele")
    sparkle(p, 4, 5, big=True)
    sparkle(p, 20, 15)
    p[(19, 4)] = "lucciola"; p[(4, 19)] = "lucciola"; p[(17, 21)] = "miele"
    return p


def honey_jar_pixels():
    """Barattolo di miele: vetro tondeggiante, coperchio di stoffa a quadretti legato, etichetta."""
    p = {}
    for y in range(9, 21):
        for x in range(5, 19):
            nx = (x - 11.5) / 6.8
            if y in (9, 20) and abs(nx) > 0.85:
                continue
            c = shade(nx, -0.2, HONEY)
            if y >= 19:
                c = "miele_scuro" if abs(nx) < 0.7 else "ambra"
            p[(x, y)] = c
    for y in range(10, 18):
        p[(7, y)] = "lucciola" if y < 16 else "miele"
    p[(7, 11)] = "panna"; p[(7, 12)] = "panna"
    for y in range(13, 17):  # etichetta
        for x in range(10, 16):
            p[(x, y)] = "biglietto" if y in (13, 14) else "avena"
    p[(12, 15)] = "corteccia"; p[(13, 15)] = "corteccia"
    for y in range(5, 9):  # stoffa a quadretti
        for x in range(4, 20):
            if y == 5 and x in (4, 19):
                continue
            c = "rosa_canina" if (x // 2 + y // 2) % 2 else "panna"
            if y == 8:
                c = "amanita_scura" if (x // 2) % 2 else "rosa_pallido"
            p[(x, y)] = c
    for x in range(5, 19):  # spago
        p[(x, 9)] = "miele_scuro" if x % 3 else "ambra"
    p[(18, 10)] = "miele"; p[(18, 11)] = "miele"; p[(18, 12)] = "miele_scuro"  # goccia che cola
    return p


def oak_leaf(p, cx, cy, flip=False):
    """Foglia di quercia con i lobi, color autunno, con la nervatura."""
    s = -1 if flip else 1
    for y in range(cy - 4, cy + 5):
        for x in range(cx - 5, cx + 6):
            u, v = (x - cx) * s, y - cy
            lobe = 0.75 + 0.4 * abs(math.cos(u * 0.85))
            if (u / 5.0) ** 2 + (v / (3.4 * lobe)) ** 2 <= 1:
                p[(x, y)] = "miele" if v < 0 else "miele_scuro"
                if v >= 2:
                    p[(x, y)] = "ambra"
    for k in range(-4, 5):
        p[(cx + k * s, cy)] = "ambra"
    for k in (-2, 1):
        p[(cx + k * s, cy - 1)] = "ambra"; p[(cx + k * s, cy + 1)] = "ambra"
    p[(cx - 3 * s, cy - 2)] = "lucciola"


def branch_pixels():
    """Ramo della Quercia: legno con il lato in luce, due foglie di quercia."""
    p = {}
    for k in range(18):
        x, y = 3 + k, 20 - int(k * 0.62)
        p[(x, y)] = "nocciola"; p[(x, y + 1)] = "corteccia"
        if k < 12:
            p[(x, y + 2)] = "humus"
    for (x, y) in ((9, 15), (8, 14), (7, 13), (14, 12), (15, 11)):
        p[(x, y)] = "corteccia"
    oak_leaf(p, 7, 10)
    oak_leaf(p, 15, 6, flip=True)
    p[(19, 9)] = "humus"  # punta spezzata
    return p


def shell_pixels():
    """Conchiglia cantante: guscio a spirale ombreggiato, bocca rosata."""
    p = {}
    cx, cy, R = 11.0, 13.0, 7.0
    for y in range(5, 21):
        for x in range(3, 20):
            dx, dy = x - cx, y - cy
            d = math.hypot(dx, dy)
            if d <= R:
                ang = math.atan2(dy, dx)
                band = (d - ang / math.pi * 1.6) % 3.2
                c = shade(dx / R, dy / R, SHELL)
                if band < 0.9:
                    c = "corteccia" if d > 2 else "humus"
                p[(x, y)] = c
                if is_specular(dx / R, dy / R, 0.18):
                    p[(x, y)] = "panna"
    for y in range(15, 21):  # bocca
        for x in range(15, 21):
            if (x - 18) ** 2 / 9 + (y - 18) ** 2 / 7 <= 1:
                p[(x, y)] = "rosa_pallido" if x + y < 36 else "corallo"
    p[(17, 17)] = "panna"
    return p


# ---------------------------------------------------------------- seconda parte

def _ball(p, cx, cy, rx, ry, ramp, bias=0.0):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1:
                p[(x, y)] = "panna" if is_specular(nx, ny, 0.18) else shade(nx, ny, ramp, bias)


def _stroke(p, a, b, color, width=1):
    steps = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) + 1
    for k in range(steps + 1):
        x = round(a[0] + (b[0] - a[0]) * k / steps)
        y = round(a[1] + (b[1] - a[1]) * k / steps)
        for w in range(width):
            p[(x + w, y)] = color


def chestnut_pixels():
    """Castagna calda: lucida, con il taglio aperto e un filo di vapore."""
    p = {}
    _ball(p, 11.5, 14.5, 6.6, 5.6, ["ruggine", "ruggine", "amanita_scura", "corteccia", "nocciola"], 0.05)
    for x in range(7, 17):
        if (x, 19) in p:
            p[(x, 19)] = "corteccia_chiara"
    _stroke(p, (9, 12), (14, 15), "lucciola"); _stroke(p, (14, 12), (9, 15), "miele")
    p[(11, 8)] = "corteccia"; p[(12, 7)] = "corteccia"
    for (x, y) in ((7, 5), (8, 4), (7, 3), (15, 6), (16, 5), (15, 4)):
        p[(x, y)] = "avena"
    return p


def tea_pixels():
    """Tisana di tiglio: un guscio di noce pieno, con la fogliolina."""
    p = {}
    _ball(p, 11.5, 13.5, 7, 6.4, WOOD, 0.0)
    for (x, y) in list(p):
        if y < 11:
            del p[(x, y)]
    for x in range(5, 19):
        p[(x, 11)] = "biglietto"
        if 6 < x < 17:
            p[(x, 12)] = "lucciola" if x < 11 else "miele"
    _stroke(p, (13, 11), (16, 5), "muschio")
    for (x, y) in ((15, 6), (16, 6), (17, 5), (17, 6), (15, 5), (16, 4), (18, 5)):
        p[(x, y)] = "germoglio" if x < 17 else "felce"
    for (x, y) in ((8, 8), (9, 7), (8, 6), (9, 5)):
        p[(x, y)] = "avena"
    return p


def ink_pen_pixels():
    """La penna di Coprino: una scheggia di canna con la punta nera d'inchiostro."""
    p = {}
    _stroke(p, (17, 4), (9, 15), "nocciola", 3); _stroke(p, (17, 4), (9, 15), "biglietto", 1)
    _stroke(p, (8, 16), (6, 19), "inchiostro", 2)
    for (x, y) in ((11, 11), (12, 11), (13, 11), (12, 12)):
        p[(x, y)] = "rosa_canina"
    for (x, y) in ((5, 20), (4, 20), (10, 20), (11, 20), (10, 19)):
        p[(x, y)] = "inchiostro"
    return p


def blue_feather_pixels():
    """La piuma a righe della Ghiandaia."""
    p = {}
    for i in range(15):
        x, y = 6 + i * 0.75, 19 - i
        w = [0, 1, 2, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 1, 0][i]
        for d in range(-w, w + 1):
            c = ("rugiada", "stagno")[(i // 2) % 2] if d < 0 else ("panna", "topina")[(i // 3) % 2]
            p[(round(x) + d, y)] = c
        p[(round(x), y)] = "inchiostro"
    p[(5, 20)] = "corteccia_chiara"; p[(5, 21)] = "corteccia_chiara"
    return p


def pine_cone_pixels():
    """Una pigna secca, ottima per il fuoco."""
    p = {}
    _ball(p, 11.5, 12.5, 5.6, 7.6, WOOD, 0.0)
    for (x, y) in list(p):
        if (x + y) % 4 == 0 or (x - y) % 4 == 0:
            p[(x, y)] = "humus"
    _stroke(p, (11, 4), (12, 3), "corteccia", 2)
    return p


def snowdrop_pixels():
    """Un bucaneve con la testa china e un po' di neve al piede."""
    p = {}
    _stroke(p, (11, 18), (11, 7), "felce"); _stroke(p, (11, 7), (14, 5), "felce")
    _stroke(p, (9, 18), (6, 10), "muschio", 2); _stroke(p, (13, 18), (15, 13), "felce", 2)
    for y in range(6, 12):
        w = [0, 1, 2, 2, 2, 1][y - 6]
        for d in range(-w, w + 1):
            p[(15 + d, y)] = "panna" if d < 1 else "lilla_grigio"
    p[(14, 11)] = "germoglio"; p[(16, 11)] = "germoglio"
    for x in range(5, 18):
        p[(x, 19)] = "panna" if x % 3 else "rugiada"
        if 6 < x < 16:
            p[(x, 18)] = "avena"
    return p


def music_box_pixels():
    """Un carillon di legno scavato in una noce, con la manovella."""
    p = {}
    for y in range(9, 19):
        for x in range(4, 17):
            p[(x, y)] = shade((x - 10) / 9, (y - 14) / 7, WOOD, 0.05)
    for x in range(4, 17):
        p[(x, 9)] = "biglietto"; p[(x, 13)] = "humus"
    for x in (6, 9, 12, 14):
        p[(x, 11)] = "lucciola"; p[(x, 16)] = "miele_scuro"
    _stroke(p, (17, 13), (19, 13), "topina"); _stroke(p, (19, 13), (19, 9), "topina"); p[(19, 8)] = "rosa_canina"; p[(20, 8)] = "rosa_canina"
    for (x, y) in ((8, 6), (9, 6), (9, 5), (9, 4), (10, 4), (14, 7), (14, 6), (14, 5)):
        p[(x, y)] = "panna"
    return p


def glowing_wood_pixels():
    """Legno luminoso: una scheggia marcia che fa luce fredda."""
    p = {}
    _stroke(p, (5, 17), (16, 6), "corteccia", 4); _stroke(p, (5, 18), (17, 7), "humus", 3)
    for (x, y) in ((8, 14), (9, 13), (11, 12), (12, 10), (13, 10), (15, 8), (10, 15), (14, 11), (7, 16)):
        p[(x, y)] = "germoglio"
    for (x, y) in ((9, 14), (12, 11), (15, 7)):
        p[(x, y)] = "lichene"
    sparkle(p, 7, 7); sparkle(p, 17, 14)
    return p


def fern_pack_pixels():
    """Lo zaino di felce di Gambasecca, secco e leggero."""
    p = {}
    _ball(p, 11.5, 13.5, 6.4, 6.4, MOSS, 0.1)
    for y in range(8, 20, 3):
        for x in range(5, 19):
            if (x, y) in p and x % 2:
                p[(x, y)] = "muschio_scuro"
    _stroke(p, (8, 7), (11, 4), "corteccia"); _stroke(p, (15, 7), (12, 4), "corteccia")
    p[(11, 12)] = "miele"; p[(12, 12)] = "miele"; p[(11, 13)] = "miele_scuro"; p[(12, 13)] = "miele_scuro"
    return p


ICONS = [dew_pixels, sap_pixels, popping_seed_pixels, moss_pixels, return_seed_pixels, acorn_pixels,
         bread_pixels, lantern_pixels, vial_pixels, oak_seed_pixels, honey_jar_pixels, branch_pixels,
         shell_pixels,
         # 13-14 da mangiare e da bere, 15-21 oggetti delle missioni della seconda parte
         chestnut_pixels, tea_pixels, ink_pen_pixels, blue_feather_pixels, pine_cone_pixels, snowdrop_pixels,
         music_box_pixels, glowing_wood_pixels, fern_pack_pixels]
