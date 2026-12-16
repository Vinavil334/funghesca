"""Icone dell'equipaggiamento (24x24, disegno in circa 16x16 al centro), nell'ordine di `icona`
in data/equipaggiamento.json. Stesso stile di item_sprites.py: luce dall'alto a sinistra,
contorno in prugna notte aggiunto da make_art.outlined.

    python3 tools/gear_sprites.py   # rifà solo art/items/gear.png
"""
import math

from item_sprites import shade, is_specular, sparkle, oak_leaf, WOOD, MOSS, GOLD, HONEY, SHELL

RED = ["amanita_scura", "ruggine", "rosa_canina", "corallo", "rosa_pallido"]
STONE = ["inchiostro", "prugna", "topina", "lilla_grigio", "corteccia_chiara"]
SLATE = ["stagno_notte", "stagno", "topina", "lilla_grigio", "panna"]
PEAT = ["inchiostro_profondo", "inchiostro", "prugna", "topina", "lilla_grigio"]
EARTH = ["humus", "humus", "corteccia", "nocciola", "biglietto"]
THREAD = ["topina", "lilla_grigio", "corteccia_chiara", "avena", "panna"]
MIST = ["prugna_chiara", "topina", "lilla_grigio", "avena", "panna"]
PINK = ["ruggine", "rosa_canina", "corallo", "rosa_pallido", "panna"]


def blob(p, cx, cy, rx, ry, ramp, bias=0.0, spec=0.0, test=None):
    """Ellisse ombreggiata; `test(x, y)` può scartare dei pixel."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            nx, ny = (x - cx) / rx, (y - cy) / ry
            if nx * nx + ny * ny <= 1 and (test is None or test(x, y)):
                p[(x, y)] = shade(nx, ny, ramp, bias)
                if spec and is_specular(nx, ny, spec):
                    p[(x, y)] = "panna"
    return p


def inside_poly(x, y, poly):
    hit = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def poly(p, points, ramp, bias=0.0):
    xs = [q[0] for q in points]
    ys = [q[1] for q in points]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    rx, ry = max(1.0, (max(xs) - min(xs)) / 2), max(1.0, (max(ys) - min(ys)) / 2)
    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(int(min(xs)), int(max(xs)) + 1):
            if inside_poly(x + 0.5, y + 0.5, points):
                p[(x, y)] = shade((x - cx) / rx, (y - cy) / ry, ramp, bias)
    return p


def line(p, a, b, color, width=1):
    steps = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) + 1
    for k in range(steps + 1):
        t = k / steps
        x = round(a[0] + (b[0] - a[0]) * t)
        y = round(a[1] + (b[1] - a[1]) * t)
        for w in range(width):
            p[(x + w, y)] = color
    return p


# ---------------------------------------------------------------- copricapi

def acorn_hood():
    """Cappuccio di ghianda: la cupola squamata, vista di tre quarti."""
    p = {}
    blob(p, 11.5, 14, 8, 6.5, WOOD, -0.1, test=lambda x, y: y <= 16)
    for (x, y) in list(p):
        if (x + y * 2) % 4 == 0 and y < 16:
            p[(x, y)] = "humus"
        elif (x * 2 + y) % 5 == 0:
            p[(x, y)] = "biglietto"
    for x in range(4, 20):  # bordo
        p[(x, 16)] = "corteccia"
        p[(x, 17)] = "humus" if x % 2 else "corteccia"
    line(p, (11, 6), (12, 4), "corteccia")  # picciolo
    p[(13, 4)] = "humus"
    return p


def poppy_petal():
    """Petalo di papavero: ventaglio rosso con la macchia scura alla base."""
    p = {}
    for y in range(4, 21):
        for x in range(3, 21):
            dx, dy = x - 11.5, y - 19
            d = math.hypot(dx, dy)
            ang = math.atan2(dx, -dy)
            edge = 14 + 1.2 * math.sin(ang * 7)
            if d <= edge and abs(ang) < 1.05:
                p[(x, y)] = shade(dx / 14, (dy + 7) / 9, RED)
                if d < 4:
                    p[(x, y)] = "prugna_notte" if d < 2.5 else "amanita_scura"
    for k in (-0.5, 0, 0.5):  # venature
        for d in range(5, 12, 2):
            p[(round(11.5 + math.sin(k) * d), round(19 - math.cos(k) * d))] = "ruggine"
    p[(8, 8)] = "panna"; p[(9, 8)] = "rosa_pallido"
    return p


def fern_frond():
    """Fronda di felce: lo stelo che si arrotola in cima, con le foglioline."""
    p = {}
    pts = []
    for k in range(40):
        t = k / 39
        pts.append((7 + t * 6, 21 - t * 15))
    for (x, y) in pts:
        p[(round(x), round(y))] = "muschio_scuro"
    for i in range(3, 36, 5):  # foglioline alternate
        x, y = pts[i]
        side = 1 if (i // 5) % 2 else -1
        length = 5 - i / 12
        for k in range(1, int(length) + 1):
            p[(round(x) + side * k, round(y) - k // 2)] = MOSS[3] if k < length - 1 else MOSS[4]
            p[(round(x) + side * k, round(y) - k // 2 + 1)] = MOSS[2]
    cx, cy = 14.5, 6  # ricciolo in cima
    for k in range(30):
        a = k / 30 * 5.2
        r = 3.2 - k / 12
        p[(round(cx + math.cos(a) * r), round(cy + math.sin(a) * r))] = "felce" if k < 15 else "germoglio"
    return p


def stag_horn():
    """Corno di cervo volante: una mandibola curva con il dente."""
    p = {}
    for k in range(60):
        t = k / 59
        a = -0.4 + t * 2.4
        r = 8
        cx, cy = 12 + math.cos(a) * r - 2, 16 - math.sin(a) * r
        w = 3.2 - t * 2.2
        blob(p, cx, cy, w, w, EARTH[:1] + ["ruggine", "corteccia", "nocciola", "biglietto"], 0.05)
    blob(p, 11, 9, 2, 1.6, ["humus", "ruggine", "corteccia", "nocciola", "nocciola"])  # dente
    p[(9, 11)] = "biglietto"; p[(10, 10)] = "panna"
    return p


def claw_helm():
    """Elmo di chela: mezza chela grigia rovesciata a cupola, con le punte."""
    p = {}
    blob(p, 11.5, 15, 8, 6, SLATE, spec=0.2, test=lambda x, y: y <= 17)
    for x in range(4, 20):
        p[(x, 17)] = "stagno_notte"
    poly(p, [(6, 11), (4, 4), (9, 9)], SLATE, 0.1)
    poly(p, [(17, 11), (19, 4), (14, 9)], SLATE, 0.1)
    for (x, y) in ((8, 14), (11, 13), (14, 14)):
        p[(x, y)] = "stagno"
    return p


def bark_plate():
    """Scaglia di corteccia: una placca spessa con i solchi."""
    p = {}
    poly(p, [(5, 6), (17, 4), (19, 19), (6, 20)], EARTH, -0.05)
    for x0 in (8, 12, 16):
        for y in range(5, 20):
            x = x0 + (1 if (y // 3) % 2 else 0) - (y - 5) // 10
            if (x, y) in p:
                p[(x, y)] = "humus"
    for (x, y) in ((7, 8), (10, 12), (14, 7), (17, 15)):
        p[(x, y)] = "biglietto"
    blob(p, 15, 9, 1.4, 1.4, MOSS)  # un ciuffo di muschio
    return p


def mist_crown():
    """Corona di nebbia: un anello di nebbiolina con le punte e una goccia di luce."""
    p = {}
    for y in range(4, 21):
        for x in range(2, 22):
            nx, ny = (x - 11.5) / 8.5, (y - 14) / 4.5
            r = nx * nx + ny * ny
            if 0.45 <= r <= 1:
                p[(x, y)] = shade(nx, ny, MIST)
    for cx in (5, 11.5, 18):  # punte
        poly(p, [(cx - 2, 12), (cx, 4 if cx == 11.5 else 6), (cx + 2, 12)], MIST, 0.15)
    sparkle(p, 12, 13)
    p[(6, 15)] = "panna"; p[(17, 16)] = "avena"
    return p


# ---------------------------------------------------------------- amuleti

def string_loop(p, top=3, bottom=9, color="nocciola"):
    """Il laccio da cui pende l'amuleto."""
    for k in range(20):
        a = math.pi * k / 19
        p[(round(11.5 + math.cos(a) * 5), round(bottom - math.sin(a) * (bottom - top)))] = color
    return p


def holed_stone():
    p = {}
    string_loop(p)
    blob(p, 11.5, 14, 6.5, 6, STONE, spec=0.18, test=lambda x, y: (x - 12) ** 2 + (y - 13) ** 2 > 3.2)
    for (x, y) in ((10, 12), (11, 11), (12, 11)):
        p[(x, y)] = "prugna_notte"
    return p


def amber_drop():
    p = {}
    string_loop(p, 3, 8)
    blob(p, 11.5, 14.5, 5.5, 6, HONEY, spec=0.24)
    for y in range(7, 10):
        p[(11, y)] = "miele_scuro"; p[(12, y)] = "miele"
    p[(12, 15)] = "humus"; p[(13, 15)] = "corteccia"; p[(12, 16)] = "humus"  # la spora dentro
    return p


def nettle_seed():
    p = {}
    blob(p, 11.5, 13, 5, 6, MOSS, spec=0.2)
    for a in range(0, 360, 40):  # pungiglioni
        r = math.radians(a)
        for k in (6, 7, 8):
            p[(round(11.5 + math.cos(r) * k * 0.9), round(13 + math.sin(r) * k))] = "lichene" if k < 8 else "panna"
    return p


def golden_scallop():
    p = {}
    for y in range(4, 21):
        for x in range(2, 22):
            dx, dy = x - 11.5, y - 19
            d = math.hypot(dx, dy)
            ang = math.atan2(dx, -dy)
            if d <= 13 and abs(ang) < 1.15:
                c = shade(dx / 13, (dy + 6) / 9, GOLD)
                if abs((ang * 6) % 1.0 - 0.5) < 0.12:
                    c = "miele_scuro"
                p[(x, y)] = c
    for x in range(8, 16):  # cerniera
        p[(x, 20)] = "ambra"
    p[(8, 9)] = "panna"
    return p


def moss_heart():
    p = {}
    def heart(x, y):
        left = (x - 8.5) ** 2 + (y - 9.5) ** 2 <= 17
        right = (x - 15) ** 2 + (y - 9.5) ** 2 <= 17
        tri = inside_poly(x + 0.5, y + 0.5, [(4, 11), (20, 11), (11.75, 20.5)])
        return left or right or tri
    for y in range(4, 22):
        for x in range(3, 21):
            if heart(x, y):
                c = shade((x - 11.75) / 8.5, (y - 12) / 8.5, MOSS, 0.05)
                if (x * 3 + y * 5) % 7 == 0:
                    c = "lichene"
                p[(x, y)] = c
    p[(7, 8)] = "germoglio"; p[(6, 9)] = "panna"
    return p


def firefly_vial():
    p = {}
    blob(p, 11.5, 15, 6, 5.5, ["stagno_notte", "stagno", "stagno", "rugiada", "panna"], spec=0.2)
    for y in range(6, 11):  # collo
        for x in range(10, 14):
            p[(x, y)] = "stagno" if x < 12 else "rugiada"
    for x in range(9, 15):
        p[(x, 5)] = "corteccia"; p[(x, 4)] = "nocciola"
    blob(p, 12, 15.5, 2.3, 2.3, ["miele", "lucciola", "lucciola", "panna", "panna"])
    sparkle(p, 12, 15)
    p[(8, 13)] = "panna"
    return p


def peat_gem():
    p = {}
    poly(p, [(11.5, 3), (19, 11), (11.5, 21), (4, 11)], PEAT, 0.05)
    line(p, (4, 11), (19, 11), "inchiostro")
    line(p, (11, 3), (8, 11), "topina")
    line(p, (12, 3), (15, 11), "prugna")
    p[(9, 7)] = "panna"; p[(10, 8)] = "lilla_grigio"
    p[(12, 16)] = "muschio"  # un filo di Micelio dentro
    p[(11, 17)] = "felce"
    return p


# ---------------------------------------------------------------- radici

def braided_threads():
    p = {}
    for k in range(80):
        t = k / 79 * math.pi * 2
        for phase, ramp_shift in ((0, 0.0), (math.pi, -0.25)):
            x = 11.5 + math.cos(t) * 6.5
            y = 13 + math.sin(t) * 6 + math.sin(t * 5 + phase) * 1.4
            c = shade(math.cos(t) * 0.8, math.sin(t) * 0.8, THREAD, ramp_shift)
            p[(round(x), round(y))] = c
            p[(round(x) + 1, round(y))] = c
    for (x, y) in ((5, 16), (6, 18), (18, 17)):  # fili che pendono
        p[(x, y)] = "lilla_grigio"; p[(x, y + 1)] = "topina"
    return p


def nimble_rootlets():
    p = {}
    for i, (x0, bend) in enumerate(((8, -1), (11, 0), (14, 1))):
        for y in range(6, 21):
            x = round(x0 + bend * (y - 6) / 4 + math.sin(y * 0.8 + i) * 0.8)
            p[(x, y)] = "nocciola" if y < 14 else "biglietto"
            if y < 10:
                p[(x + 1, y)] = "corteccia"
    for y in (8, 12, 16):  # segni di velocità
        line(p, (2, y), (5, y), "rugiada")
    p[(19, 10)] = "rugiada"; p[(20, 10)] = "stagno"
    return p


def earth_clod():
    p = {}
    blob(p, 11.5, 14, 8, 6, EARTH, -0.05)
    for (x, y) in ((7, 12), (13, 15), (16, 11), (9, 17)):
        p[(x, y)] = "prugna"  # sassolini
        p[(x + 1, y)] = "topina"
    blob(p, 7, 9, 2, 1.5, MOSS)
    blob(p, 16, 9, 1.5, 1.2, MOSS)
    return p


def ant_legs():
    p = {}
    for i, y0 in enumerate((7, 12, 17)):
        knee = (11 + (i - 1) * 2, y0 - 3)
        line(p, (5, y0), knee, "ruggine")
        line(p, knee, (19, y0 + 1), "amanita_scura")
        p[knee] = "corallo"
        p[(19, y0 + 1)] = "prugna_notte"
    blob(p, 4.5, 12, 1.8, 6, RED, 0.1)
    return p


def oak_root():
    p = {}
    for k in range(50):
        t = k / 49
        x = 5 + t * 13
        y = 8 + math.sin(t * 3.2) * 4 + t * 7
        w = 2.8 - t * 1.8
        blob(p, x, y, w, w, EARTH, 0.0)
    oak_leaf(p, 15, 7)
    return p


def paddle_legs():
    p = {}
    for x0, flip in ((8, -1), (15, 1)):
        line(p, (x0, 4), (x0 + flip * 2, 12), "stagno_notte", 2)
        poly(p, [(x0 + flip * 2 - 3, 11), (x0 + flip * 2 + 3, 11), (x0 + flip * 3 + 4, 21), (x0 + flip * 3 - 4, 21)], SLATE, 0.05)
        for y in (15, 18):
            p[(x0 + flip * 3, y)] = "stagno"
    p[(7, 14)] = "panna"
    return p


def mole_claws():
    p = {}
    blob(p, 11, 15, 6.5, 5, PINK, spec=0.18)
    for i in range(4):
        x = 7 + i * 3
        line(p, (x, 10), (x + 1, 4 + (i % 2)), "corteccia_chiara")
        p[(x + 1, 4 + (i % 2))] = "panna"
        p[(x, 9)] = "topina"
    return p


def living_root():
    p = {}
    for k in range(60):
        t = k / 59
        a = t * 4.4
        r = 7.5 - t * 4
        blob(p, 11.5 + math.cos(a) * r, 13 + math.sin(a) * r * 0.9, 2.8 - t * 1.3, 2.8 - t * 1.3, MOSS, 0.05)
    blob(p, 11.5, 13, 2.8, 2.8, ["ruggine", "rosa_canina", "corallo", "rosa_pallido", "panna"])  # il cuore
    p[(4, 6)] = "germoglio"; p[(5, 5)] = "lichene"
    return p


ICONS = [acorn_hood, poppy_petal, fern_frond, stag_horn, claw_helm, bark_plate, mist_crown,
         holed_stone, amber_drop, nettle_seed, golden_scallop, moss_heart, firefly_vial, peat_gem,
         braided_threads, nimble_rootlets, earth_clod, ant_legs, oak_root, paddle_legs, mole_claws,
         living_root]


def save_sheet(path):
    from PIL import Image
    from make_art import outlined, T
    icons = [fn() for fn in ICONS]
    sheet = Image.new("RGBA", (T * len(icons), T), (0, 0, 0, 0))
    for i, p in enumerate(icons):
        clean = {k: v for k, v in p.items() if 1 <= k[0] <= 22 and 1 <= k[1] <= 22}
        sheet.paste(outlined(clean), (i * T, 0))
    sheet.save(path)


if __name__ == "__main__":
    from pathlib import Path
    save_sheet(Path(__file__).resolve().parent.parent / "art/items/gear.png")
