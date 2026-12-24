#!/usr/bin/env python3
"""Genera la grafica provvisoria del dungeon (tile 24px e funghetto) dalla palette ufficiale.

Uso: python3 tools/make_art.py   (richiede Pillow)
Scrive art/dungeon/tiles.png e art/characters/funghetto.png.
Tutti i colori vengono da art/palette/funghesca.hex: niente colori fuori palette.
Grafica segnaposto ma originale, da sostituire con quella disegnata a mano.
"""
from pathlib import Path
import math

from mushroom_sprites import SPECIES
from item_sprites import ICONS as ITEM_ICONS
from winter_sprites import ENEMIES as WINTER_ENEMIES
from season_sprites import (AGES, OAK_H, OAK_W, TRAPS as WINTER_TRAPS, UPGRADES as WINTER_UPGRADES,
                            WINTER_BUSH, WINTER_GRASS, oak, snow_cap, sprout)
import ui_sprites
import micelio_sprites
from fx_sprites import FX_ROWS, S as FX_SIZE, FRAMES as FX_FRAMES
import random

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
HEX = (ROOT / "art/palette/funghesca.hex").read_text().split()
NAMES = [
    "inchiostro_profondo", "prugna_notte", "inchiostro", "prugna", "prugna_chiara",
    "topina", "lilla_grigio", "corteccia_chiara", "avena", "panna",
    "muschio_profondo", "muschio_scuro", "muschio", "felce", "germoglio", "lichene",
    "ruggine", "amanita_scura", "rosa_canina", "corallo", "rosa_pallido",
    "ambra", "miele_scuro", "miele", "lucciola",
    "humus", "corteccia", "nocciola", "biglietto",
    "stagno_notte", "stagno", "rugiada",
]
C = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for n, h in zip(NAMES, HEX)}
T = 24


def px(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), C[color])


# ---------------------------------------------------------------- tile

def floor_tile(seed, mushroom=False):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["muschio_scuro"])
    for _ in range(18):
        px(img, rnd.randrange(T), rnd.randrange(T), "muschio_profondo")
    for _ in range(10):
        px(img, rnd.randrange(T), rnd.randrange(T), "muschio")
    for _ in range(3):  # ciuffi d'erba
        x, y = rnd.randrange(2, T - 2), rnd.randrange(4, T - 2)
        px(img, x, y, "felce"); px(img, x - 1, y - 1, "felce"); px(img, x + 1, y - 1, "muschio")
    for _ in range(2):  # sassolini
        x, y = rnd.randrange(1, T - 2), rnd.randrange(1, T - 2)
        px(img, x, y, "humus"); px(img, x + 1, y, "corteccia")
    if mushroom:  # funghetto decorativo
        x, y = 15, 13
        for dx in range(-2, 3):
            px(img, x + dx, y, "rosa_canina")
        for dx in range(-1, 2):
            px(img, x + dx, y - 1, "rosa_canina")
        px(img, x - 1, y - 1, "panna")
        px(img, x, y + 1, "avena"); px(img, x, y + 2, "avena")
        px(img, x - 3, y, "prugna_notte"); px(img, x + 3, y, "prugna_notte")
        px(img, x + 1, y + 2, "muschio_profondo")
    return img


def wall_top(seed):
    """Massa di terra e radici vista dall'alto (parete senza pavimento sotto)."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["humus"])
    for _ in range(30):
        px(img, rnd.randrange(T), rnd.randrange(T), "prugna_notte")
    for _ in range(2):  # radici
        x, y = rnd.randrange(T), 0
        while y < T:
            px(img, x, y, "corteccia")
            y += 1
            x += rnd.choice((-1, 0, 0, 1))
    return img


def wall_face(seed):
    """Parete con il pavimento subito sotto: corteccia a strisce, bordo chiaro, ombra in basso."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["corteccia"])
    for x in range(T):
        if rnd.random() < 0.35:
            for y in range(3, T - 4):
                if rnd.random() < 0.85:
                    px(img, x, y, "humus")
    for x in range(T):
        px(img, x, 0, "prugna_notte"); px(img, x, 1, "nocciola"); px(img, x, 2, "nocciola" if x % 5 else "corteccia_chiara")
        px(img, x, T - 3, "humus"); px(img, x, T - 2, "prugna_notte"); px(img, x, T - 1, "prugna_notte")
    for _ in range(4):  # nodi della corteccia
        x, y = rnd.randrange(2, T - 3), rnd.randrange(6, T - 7)
        px(img, x, y, "nocciola"); px(img, x + 1, y, "humus")
    return img


def bush_top(seed):
    """Chioma di cespugli e alberi vista dall'alto (bordo del villaggio)."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["muschio_profondo"])
    for _ in range(9):
        cx, cy, r = rnd.randrange(T), rnd.randrange(T), rnd.randrange(4, 8)
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                d = (x - cx) ** 2 + (y - cy) ** 2
                if d <= r * r:
                    color = "muschio_scuro"
                    if d < (r - 2) ** 2 and y < cy:
                        color = "muschio"
                    if d < (r - 4) ** 2 and y < cy - 1:
                        color = "felce"
                    px(img, x % T, y % T, color)
    return img


def bush_face(seed):
    """Cespugli con il prato sotto: bordo inferiore in ombra."""
    img = bush_top(seed)
    for x in range(T):
        h = 3 + (x * 7 % 5 == 0)
        for y in range(T - h, T):
            px(img, x, y, "muschio_profondo")
        px(img, x, T - h - 1, "muschio_scuro")
    return img


def meadow_tile(seed):
    """Prato del villaggio: più chiaro e con qualche fiore."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["muschio"])
    for _ in range(22):
        px(img, rnd.randrange(T), rnd.randrange(T), "muschio_scuro")
    for _ in range(14):
        px(img, rnd.randrange(T), rnd.randrange(T), "felce")
    for _ in range(2):
        x, y = rnd.randrange(2, T - 2), rnd.randrange(2, T - 2)
        color = rnd.choice(["panna", "rosa_pallido", "lucciola"])
        px(img, x, y, color); px(img, x - 1, y, color); px(img, x + 1, y, color); px(img, x, y - 1, color); px(img, x, y + 1, "miele")
        px(img, x, y, "miele")
    return img


def path_tile(seed):
    """Sentiero di terra battuta del villaggio, con sassolini."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["nocciola"])
    for _ in range(40):
        px(img, rnd.randrange(T), rnd.randrange(T), "corteccia")
    for _ in range(12):
        px(img, rnd.randrange(T), rnd.randrange(T), "miele_scuro")
    for _ in range(3):
        x, y = rnd.randrange(1, T - 2), rnd.randrange(1, T - 2)
        px(img, x, y, "corteccia_chiara"); px(img, x + 1, y, "corteccia_chiara"); px(img, x, y + 1, "corteccia"); px(img, x + 1, y + 1, "corteccia")
    return img


def plaza_tile(seed):
    """Piazza: ciottoli grigi e irregolari, con le fughe di terra scura."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (T, T), C["corteccia"])
    y = 0
    for row in range(3):
        x = -rnd.randrange(0, 6)
        while x < T:
            w = rnd.randrange(6, 10)
            for yy in range(y, y + 7):
                for xx in range(x, x + w - 1):
                    corner = yy in (y, y + 6) and xx in (x, x + w - 2)
                    if corner:
                        continue
                    shade = "topina"
                    if yy == y + 6 or xx == x + w - 2:
                        shade = "prugna_chiara"
                    elif yy == y and rnd.random() < 0.35:
                        shade = "lilla_grigio"
                    px(img, xx, yy, shade)
            x += w
        y += 8
    for _ in range(5):
        px(img, rnd.randrange(T), rnd.randrange(T), "humus")
    for _ in range(2):
        px(img, rnd.randrange(T), rnd.randrange(T), "felce")
    return img


def recolor(img, mapping):
    """Ricolora un tile: ogni colore della palette in `mapping` diventa un altro colore della palette."""
    out = img.copy()
    lookup = {C[a]: C[b] for a, b in mapping.items()}
    for y in range(out.height):
        for x in range(out.width):
            c = out.getpixel((x, y))
            if c in lookup:
                out.putpixel((x, y), lookup[c])
    return out


CEPPO_FLOOR = {"muschio_scuro": "corteccia", "muschio_profondo": "humus", "muschio": "nocciola", "felce": "corteccia_chiara",
               "rosa_canina": "miele_scuro"}
CEPPO_WALL = {"humus": "inchiostro", "prugna_notte": "prugna_notte", "corteccia": "humus", "nocciola": "corteccia", "corteccia_chiara": "nocciola"}
TORBA_FLOOR = {"muschio_scuro": "muschio_profondo", "muschio_profondo": "stagno_notte", "muschio": "muschio_scuro", "felce": "stagno",
               "humus": "muschio_profondo", "corteccia": "muschio_scuro", "rosa_canina": "lilla_grigio"}
PRATO_FLOOR = {"muschio_scuro": "muschio", "muschio_profondo": "muschio_scuro", "muschio": "felce", "felce": "germoglio",
               "humus": "muschio_scuro", "corteccia": "muschio_scuro", "rosa_canina": "lucciola", "avena": "panna"}
PRATO_WALL = {"humus": "muschio_profondo", "corteccia": "muschio_scuro", "nocciola": "muschio", "corteccia_chiara": "felce"}
RUSCELLO_FLOOR = {"muschio_scuro": "prugna_chiara", "muschio_profondo": "prugna", "muschio": "topina", "felce": "felce",
                  "humus": "prugna", "corteccia": "muschio", "rosa_canina": "rugiada", "avena": "lichene"}
RUSCELLO_WALL = {"humus": "stagno_notte", "corteccia": "stagno", "nocciola": "rugiada", "corteccia_chiara": "panna"}
GROTTA_FLOOR = {"muschio_scuro": "prugna", "muschio_profondo": "inchiostro", "muschio": "prugna_chiara", "felce": "lucciola",
                "humus": "inchiostro", "corteccia": "prugna_chiara", "rosa_canina": "lucciola", "avena": "lilla_grigio"}
GROTTA_WALL = {"humus": "inchiostro", "corteccia": "prugna", "nocciola": "prugna_chiara", "corteccia_chiara": "topina"}
RADICI_FLOOR = {"muschio_scuro": "humus", "muschio_profondo": "prugna_notte", "muschio": "corteccia", "felce": "ruggine",
                "rosa_canina": "lilla_grigio"}
RADICI_WALL = {"humus": "prugna_notte", "corteccia": "ruggine", "nocciola": "amanita_scura", "corteccia_chiara": "corteccia"}
# seconda parte: Orto (terra smossa e vasi rotti), Faggio (rami alti), Conca (neve), Lacci (nero e luce fredda)
ORTO_FLOOR = {"muschio_scuro": "nocciola", "muschio_profondo": "corteccia", "muschio": "biglietto", "felce": "germoglio",
              "humus": "rosa_canina", "corteccia": "corallo", "rosa_canina": "miele"}
ORTO_WALL = {"corteccia": "amanita_scura", "nocciola": "rosa_canina", "corteccia_chiara": "corallo"}
FAGGIO_FLOOR = {"muschio_scuro": "prugna_chiara", "muschio_profondo": "prugna", "muschio": "topina", "felce": "miele_scuro",
                "humus": "corteccia", "corteccia": "nocciola", "rosa_canina": "miele"}
FAGGIO_WALL = {"humus": "corteccia", "prugna_notte": "humus", "corteccia": "ambra", "nocciola": "miele_scuro", "corteccia_chiara": "miele"}
CONCA_FLOOR = {"muschio_scuro": "lilla_grigio", "muschio_profondo": "topina", "muschio": "avena", "felce": "rugiada",
               "humus": "topina", "corteccia": "avena", "rosa_canina": "stagno"}
CONCA_WALL = {"humus": "stagno", "prugna_notte": "stagno_notte", "corteccia": "rugiada", "nocciola": "panna", "corteccia_chiara": "panna"}
LACCI_FLOOR = {"muschio_scuro": "inchiostro", "muschio_profondo": "prugna_notte", "muschio": "prugna", "felce": "germoglio",
               "humus": "humus", "corteccia": "corteccia", "rosa_canina": "miele_scuro"}
LACCI_WALL = {"humus": "inchiostro_profondo", "prugna_notte": "inchiostro", "corteccia": "humus", "nocciola": "stagno", "corteccia_chiara": "germoglio"}
TORBA_WALL = {"humus": "muschio_profondo", "corteccia": "muschio_scuro", "nocciola": "felce", "corteccia_chiara": "germoglio"}


def stairs_tile():
    """Ceppo cavo con gradini di radice che scendono al piano di sotto (sotto si vede il pavimento
    del dungeon, lo disegna FloorView)."""
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    for y in range(3, 21):
        for x in range(3, 21):
            dx, dy = x - 11.5, y - 11.5
            d = (dx * dx) / 72 + (dy * dy) / 72
            if d <= 1:
                px(img, x, y, "corteccia")
            if d <= 0.62:
                px(img, x, y, "prugna_notte")
    for i, y in enumerate((8, 11, 14)):
        for x in range(8 + i, 16 - i):
            px(img, x, y, "nocciola")
            px(img, x, y + 1, "humus")
    for x in range(5, 19):
        px(img, x, 4 if 7 < x < 16 else 5, "nocciola")
    return img


# ---------------------------------------------------------------- funghetto

AMANITA = {"cap": "rosa_canina", "shade": "amanita_scura", "light": "corallo", "dots": "panna"}
PORCINO = {"cap": "corteccia", "shade": "humus", "light": "nocciola", "dots": None}
CHIODINO = {"cap": "miele", "shade": "miele_scuro", "light": "lucciola", "dots": "ambra"}
ESCA = {"cap": "topina", "shade": "corteccia", "light": "lilla_grigio", "dots": None, "band": "nocciola", "ember": True}
MORCHELLA = {"cap": "nocciola", "shade": "corteccia", "light": "biglietto", "dots": "humus", "tall": True}


def body_pixels(direction, frame, look=AMANITA):
    """Restituisce {(x, y): colore} del funghetto 24x24, senza contorno.
    frame 0 = fermo, 1 e 2 = passi (piedi e braccia si alternano, il corpo si abbassa di 1px)."""
    if direction == "right":
        # il profilo destro è lo specchio di quello sinistro
        return {(T - 1 - x, y): c for (x, y), c in body_pixels("left", frame, look).items()}
    p = {}
    bob = 1 if frame != 0 else 0
    side = direction == "left"
    cx = 10.5 if side else 11.5
    # cappello: semiellisse con orlo, più sporgente in avanti di profilo
    for y in range(2, 13):
        for x in range(T):
            rx = 10.5 if not side else (11.0 if x < cx else 9.5)
            dx, dy = (x - cx) / rx, (y - 11.5) / 9.0
            if dx * dx + dy * dy <= 1 and y <= 11:
                color = look["cap"]
                if y >= 10:
                    color = look["shade"]
                elif dx * dx + dy * dy > 0.70 and dx > 0:
                    color = look["shade"]
                elif dx < -0.25 and dy < -0.5:
                    color = look["light"]
                p[(x, y + bob)] = color
    dots = {"down": [(6, 6), (13, 4), (17, 8), (9, 9), (3, 9)],
            "up": [(8, 4), (14, 6), (5, 8), (11, 9), (17, 5), (19, 9)],
            "left": [(3, 8), (8, 4), (12, 7), (16, 5)]}[direction]
    if look["dots"] is None:
        dots = []
    for (x, y) in dots:
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            if (x + dx, y + dy + bob) in p and p[(x + dx, y + dy + bob)] != look["shade"]:
                p[(x + dx, y + dy + bob)] = look["dots"]
    if look.get("band"):  # fascia del fungo a mensola
        for (x, y), c in list(p.items()):
            if y - bob in (7, 8) and c != look["shade"]:
                p[(x, y)] = look["band"]
    if look.get("tall"):  # cappello alto a cupola (morchella): qualche alveolo in più sopra
        for x in range(7, 17):
            if (x - 11.5) ** 2 / 25 + 1 <= 1.2:
                p[(x, 1 + bob)] = look["cap"]
        for (x, y) in ((8, 3), (12, 2), (15, 4), (10, 6), (14, 8), (6, 8)):
            if (x, y + bob) in p:
                p[(x, y + bob)] = look["dots"]
    if look.get("ember"):  # la brace che non si spegne, in cima
        p[(11, 1 + bob)] = "corallo"; p[(12, 1 + bob)] = "miele"; p[(11, 0 + bob)] = "lucciola"; p[(12, 2 + bob)] = "rosa_canina"
    # gambo arrotondato, con luce a sinistra e ombra a destra
    for y in range(12, 20):
        inset = 1 if y == 19 else 0
        for x in range(8 + inset, 16 - inset):
            color = "avena"
            if x >= 14 - inset:
                color = "corteccia_chiara"
            elif x == 8 + inset and y > 13:
                color = "panna"
            p[(x, y + bob)] = color
    # lamelle: ombra sotto il cappello
    for x in range(8, 16):
        p[(x, 12 + bob)] = "corteccia_chiara" if x % 2 else "topina"
    # faccia
    def eye(x, y):
        p[(x, y)] = "panna"; p[(x + 1, y)] = "prugna_notte"
        p[(x, y + 1)] = "prugna_notte"; p[(x + 1, y + 1)] = "prugna_notte"
        p[(x, y + 2)] = "prugna_notte"; p[(x + 1, y + 2)] = "prugna_notte"
    if direction == "down":
        eye(9, 14 + bob); eye(13, 14 + bob)
        p[(8, 17 + bob)] = "rosa_pallido"; p[(15, 17 + bob)] = "rosa_pallido"
        p[(11, 17 + bob)] = "prugna"; p[(12, 17 + bob)] = "prugna"
    elif side:
        eye(9, 14 + bob)
        p[(11, 17 + bob)] = "rosa_pallido"
        p[(9, 17 + bob)] = "prugna"
    # braccini che oscillano
    swing = {0: 0, 1: -1, 2: 1}[frame]
    if side:
        ax = 12 + swing
        for y in range(15, 18):
            p[(ax, y + bob)] = "topina"; p[(ax + 1, y + bob)] = "topina" if y == 17 else "corteccia_chiara"
    else:
        for x, s in ((6, swing), (16, -swing)):
            for y in range(15, 17):
                p[(x, y + bob + s)] = "avena"; p[(x + 1, y + bob + s)] = "corteccia_chiara" if x == 16 else "avena"
    # piedini: si alternano nei fotogrammi di camminata
    left_up = frame == 1
    right_up = frame == 2
    if side:
        feet = [((7, 10), 0 if left_up else 1), ((12, 15), 0 if right_up else 1)]
    else:
        feet = [((8, 10), 0 if left_up else 1), ((13, 15), 0 if right_up else 1)]
    for (fx0, fx1), down in feet:
        for x in range(fx0, fx1 + 1):
            p[(x, 19 + down)] = "nocciola"
            p[(x, 20 + down)] = "corteccia" if x in (fx0, fx1) else "nocciola"
    return p


def sprite(direction, frame, look=AMANITA):
    return outlined(body_pixels(direction, frame, look))


def outlined(p):
    """Disegna i pixel e aggiunge il contorno automatico in prugna notte."""
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    for (x, y), color in p.items():
        px(img, x, y, color)
    for y in range(T):
        for x in range(T):
            if (x, y) in p:
                continue
            if any((x + dx, y + dy) in p for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px(img, x, y, "prugna_notte")
    return img


# ---------------------------------------------------------------- nemici (guardano a sinistra)

def snail_pixels(frame):
    """Lumachino: guscio a spirale miele, corpo lilla."""
    p = {}
    bob = frame
    for x in range(3, 21):  # corpo
        for y in range(17, 21):
            if x < 5 and y < 18:
                continue
            p[(x, y)] = "lilla_grigio" if y < 20 else "topina"
    for y in range(11, 17):  # testa
        for x in range(3, 7):
            p[(x, y)] = "lilla_grigio"
    p[(3, 9)] = "topina"; p[(3, 10)] = "topina"; p[(6, 8)] = "topina"; p[(6, 9)] = "topina"; p[(6, 10)] = "topina"
    p[(4, 13)] = "prugna_notte"; p[(4, 14)] = "prugna_notte"
    for y in range(4, 18):  # guscio
        for x in range(7, 21):
            dx, dy = (x - 13.5) / 7, (y - 11 + bob) / 7
            d = dx * dx + dy * dy
            if d <= 1:
                p[(x, y)] = "miele"
                if d > 0.65:
                    p[(x, y)] = "miele_scuro"
                # spirale: la striscia scura gira avvicinandosi al centro
                turn = (math.atan2(dy, dx) / (2 * math.pi)) % 1
                if d <= 0.65 and (math.sqrt(d) * 2.6 + turn) % 1 < 0.28:
                    p[(x, y)] = "ambra"
                if dx < -0.3 and dy < -0.4:
                    p[(x, y)] = "lucciola"
    return p


def beetle_pixels(frame):
    """Coleottero: corazza blu stagno con riflesso rugiada, zampette scure."""
    p = {}
    for y in range(8, 20):
        for x in range(6, 22):
            dx, dy = (x - 14) / 8, (y - 13.5) / 6
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = "stagno"
                if dy > 0.45:
                    p[(x, y)] = "stagno_notte"
                if dx < -0.2 and dy < -0.4:
                    p[(x, y)] = "rugiada"
    for y in range(9, 19):
        p[(15, y)] = "stagno_notte"
    for y in range(11, 17):  # testa
        for x in range(2, 7):
            if (x - 4) ** 2 + (y - 14) ** 2 <= 6:
                p[(x, y)] = "inchiostro"
    p[(3, 13)] = "lucciola"
    p[(1, 10)] = "inchiostro"; p[(2, 11)] = "inchiostro"
    lift = frame
    for i, x in enumerate((8, 13, 18)):  # zampe
        up = lift if i % 2 == 0 else 1 - lift
        p[(x, 20 - up)] = "inchiostro"; p[(x - 1, 21 - up)] = "inchiostro"
    return p


def golden_beetle_pixels(frame):
    """Scarabeo dorato (raro): il coleottero con la corazza d'oro e un luccichio che va e viene."""
    names = {"stagno": "miele", "stagno_notte": "miele_scuro", "rugiada": "lucciola"}
    p = {k: names.get(v, v) for k, v in beetle_pixels(frame).items()}
    p[(10, 9 + frame)] = "panna"
    p[(19 - frame, 5)] = "lucciola"; p[(19 - frame, 4)] = "panna"; p[(18 - frame, 5)] = "lucciola"
    return p


def opal_snail_pixels(frame):
    """Lumaca opalina (rara): guscio di madreperla azzurra e rosa, corpo chiaro."""
    names = {"miele": "rugiada", "miele_scuro": "stagno", "ambra": "rosa_pallido", "lucciola": "panna",
             "lilla_grigio": "corteccia_chiara", "topina": "lilla_grigio"}
    p = {k: names.get(v, v) for k, v in snail_pixels(frame).items()}
    p[(20, 3 + frame)] = "panna"; p[(21, 4 + frame)] = "rugiada"
    return p


def spider_pixels(frame):
    """Ragnetto: corpo castano a due palle con macchia corallo, otto zampette arcuate che si alternano."""
    p = {}
    for y in range(5, 17):  # addome
        for x in range(10, 22):
            dx, dy = (x - 15.5) / 6, (y - 10.5) / 5.2
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = "nocciola" if dy < -0.35 and dx < 0.2 else "corteccia"
    for (x, y) in ((15, 9), (16, 9), (15, 10), (16, 10), (14, 11), (17, 11), (15, 12), (16, 12)):  # macchia
        p[(x, y)] = "corallo"
    for y in range(10, 17):  # testa
        for x in range(3, 11):
            if (x - 7) ** 2 + (y - 13) ** 2 <= 10:
                p[(x, y)] = "corteccia" if y > 11 else "nocciola"
    p[(5, 12)] = "lucciola"; p[(7, 11)] = "lucciola"; p[(8, 12)] = "lucciola"
    p[(4, 16)] = "panna"; p[(6, 16)] = "panna"  # zanne
    for i, (x, side) in enumerate(((10, -1), (12, -1), (17, 1), (19, 1))):  # zampe: ginocchio alto, punta a terra
        up = frame if i % 2 == 0 else 1 - frame
        for (lx, ly) in ((x, 16), (x + side, 17 - up), (x + 2 * side, 18 - up), (x + 2 * side, 19), (x + 3 * side, 20)):
            p[(lx, ly)] = "humus"
    return p


def worm_pixels(frame):
    """Lombrico: corpo rosa ad anelli che ondeggia, un collare più chiaro."""
    p = {}
    for x in range(3, 22):
        wave = int(round(math.sin(x / 3.0 + frame * math.pi) * 1.5))
        top = 13 + wave if x > 7 else 9 + (x - 3) // 2 + wave
        for y in range(top, top + 6):
            if 0 <= y < 24:
                p[(x, y)] = "rosa_canina" if y >= top + 4 else "corallo"
                if y == top:
                    p[(x, y)] = "rosa_pallido"
        if x % 3 == 0:  # anelli
            for y in range(top + 1, top + 5):
                p[(x, y)] = "amanita_scura"
        if 9 <= x <= 11:  # collare
            for y in range(top, top + 5):
                p[(x, y)] = "rosa_pallido" if y < top + 4 else "corallo"
    head_top = 9 + int(round(math.sin(3 / 3.0 + frame * math.pi) * 1.5))
    p[(4, head_top + 2)] = "prugna_notte"
    return p


def mold_pixels(frame):
    """Muffina grigia: un ciuffo di muffa a nuvola, filamenti in cima, occhi lucciola."""
    p = {}
    puff = frame
    for (cx, cy, r) in ((8, 14, 5.2), (15, 13, 6), (12, 9 - puff, 5), (18, 17, 3.5)):
        for y in range(0, 24):
            for x in range(0, 24):
                d = ((x - cx) ** 2 + (y - cy) ** 2) / (r * r)
                if d <= 1:
                    shade = "lilla_grigio" if d < 0.45 and y < cy else ("topina" if y < cy + r * 0.4 else "prugna_chiara")
                    if (x, y) not in p or shade == "lilla_grigio":
                        p[(x, y)] = shade
    for y in range(18, 21):  # base
        for x in range(5, 20):
            if (x, y) not in p:
                p[(x, y)] = "prugna_chiara" if y < 20 else "prugna"
    for x in (7, 11, 14, 17):  # filamenti
        top = 4 - puff if x in (11, 14) else 7
        for y in range(top, top + 3):
            p[(x, y)] = "lichene" if y == top else "lilla_grigio"
    for (x, y) in ((9, 13), (13, 13)):
        p[(x, y)] = "lucciola"; p[(x, y + 1)] = "miele"
    for (x, y) in ((10, 16), (11, 17), (12, 16)):  # bocca
        p[(x, y)] = "prugna"
    return p


def stag_pixels(frame):
    """Cervo volante: elitre ruggine lucide, testa scura con grandi mandibole ramificate."""
    p = {}
    for y in range(9, 21):  # elitre
        for x in range(9, 23):
            dx, dy = (x - 16) / 7, (y - 14.5) / 6
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = "amanita_scura"
                if dy > 0.5:
                    p[(x, y)] = "ruggine"
                if dx < -0.1 and dy < -0.45:
                    p[(x, y)] = "rosa_canina"
    for y in range(10, 20):
        p[(17, y)] = "ruggine"
    for y in range(11, 18):  # testa
        for x in range(4, 10):
            if (x - 7) ** 2 + (y - 14) ** 2 <= 9:
                p[(x, y)] = "humus"
    p[(6, 13)] = "lucciola"
    open_ = frame  # mandibole che si aprono e chiudono
    for (x, y) in ((4, 11), (3, 10), (2, 9), (1, 8), (1, 7), (2, 6), (3, 9 - open_)):  # mandibola alta
        p[(x, y - open_)] = "corteccia"
    for (x, y) in ((4, 16), (3, 17), (2, 18), (1, 19), (1, 20), (2, 21), (3, 18 + open_)):  # mandibola bassa
        p[(x, y + open_)] = "corteccia"
    p[(2, 8 - open_)] = "nocciola"; p[(2, 19 + open_)] = "nocciola"
    for i, x in enumerate((10, 15, 20)):  # zampe
        up = frame if i % 2 == 0 else 1 - frame
        p[(x, 21 - up)] = "humus"; p[(x - 1, 22 - up)] = "humus"
    return p


def mother_mold_pixels(frame):
    """Madre Muffa: grande cupola di muffa grigia con corona di filamenti e occhi corallo."""
    p = {}
    puff = frame
    for y in range(0, 24):
        for x in range(0, 24):
            dx, dy = (x - 12) / 11, (y - 14 - puff * 0.5) / 9
            d = dx * dx + dy * dy
            if d <= 1 and y <= 21:
                p[(x, y)] = "lilla_grigio" if d < 0.35 and dy < 0 else ("topina" if dy < 0.45 else "prugna_chiara")
    for (cx, cy) in ((6, 12), (17, 10), (12, 17), (8, 18), (18, 16)):  # macchie scure
        for (ox, oy) in ((0, 0), (1, 0), (0, 1)):
            if (cx + ox, cy + oy) in p:
                p[(cx + ox, cy + oy)] = "prugna"
    for x in range(1, 23):  # base che cola
        if (x + puff) % 4 != 0:
            p[(x, 21)] = "prugna"; p[(x, 22)] = "prugna_chiara" if x % 3 else "prugna"
    for i, x in enumerate((4, 8, 12, 16, 20)):  # corona di filamenti
        h = 4 + (i % 2) * 2 + (puff if i % 2 == 0 else 0)
        top = 6 - h + 3
        for y in range(top, 7):
            p[(x, y)] = "lilla_grigio"
        p[(x, top)] = "lichene"; p[(x - 1, top)] = "lichene"; p[(x + 1, top)] = "lichene"
    for (x, y) in ((8, 12), (9, 12), (15, 12), (16, 12)):
        p[(x, y)] = "corallo"
    p[(8, 13)] = "rosa_canina"; p[(16, 13)] = "rosa_canina"
    for x in range(10, 15):  # bocca storta
        p[(x, 16 + (1 if x in (10, 14) else 0))] = "inchiostro"
    return p


def ant_pixels(frame, body="ruggine", dark="amanita_scura", crown=False):
    """Formica: tre segmenti (testa a sinistra, torace, addome grosso), zampe e antenne."""
    p = {}
    def blob(cx, cy, rx, ry, main, shade, light):
        for y in range(24):
            for x in range(24):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if d <= 1:
                    p[(x, y)] = light if (y < cy - ry * 0.35 and x < cx) else (shade if y > cy + ry * 0.4 else main)
    blob(17, 13, 5.2 if not crown else 6, 4.6 if not crown else 5.4, body, dark, "rosa_canina")
    blob(10.5, 14, 2.6, 2.4, body, dark, "rosa_canina")
    blob(5, 12, 3.2, 3, dark, "prugna_notte", body)
    p[(4, 11)] = "lucciola"
    for (x, y) in ((3, 8), (2, 7), (1, 6), (5, 8), (5, 7), (6, 6)):  # antenne
        p[(x, y - (frame if x < 4 else 0))] = "humus"
    p[(2, 14)] = "panna"; p[(1, 14)] = "panna"  # mandibole
    for i, x in enumerate((8, 11, 14)):
        up = frame if i % 2 == 0 else 1 - frame
        for (lx, ly) in ((x, 17), (x - 1, 18 - up), (x - 2, 19), (x - 2, 20)):
            p[(lx, ly)] = "humus"
    if crown:
        for (x, y) in ((3, 8), (4, 7), (5, 8), (6, 7), (7, 8)):
            p[(x, y)] = "miele"
        p[(5, 9)] = "lucciola"
        for x in range(13, 22):
            p[(x, 11)] = "miele_scuro"
    return p


def millipede_pixels(frame):
    """Millepiedi: corpo lungo a segmenti alternati, tante zampette che ondeggiano."""
    p = {}
    for i in range(7):
        cx = 3 + i * 3
        cy = 14 + (1 if (i + frame) % 2 else 0)
        for y in range(cy - 3, cy + 3):
            for x in range(cx - 2, cx + 2):
                p[(x, y)] = ("corteccia" if i % 2 else "nocciola") if y < cy + 2 else "humus"
        p[(cx - 1, cy - 3)] = "corteccia_chiara"
        lift = (i + frame) % 2
        p[(cx - 1, cy + 3 + lift)] = "ambra"; p[(cx, cy + 3 + lift)] = "ambra"; p[(cx - 1, cy + 4)] = "ambra"
    p[(2, 13)] = "lucciola"
    p[(1, 10)] = "ambra"; p[(0, 9)] = "ambra"; p[(3, 10)] = "ambra"; p[(3, 9)] = "ambra"
    return p


def larva_pixels(frame, main="avena", shade="corteccia_chiara", head="nocciola", spots=None, eyes="prugna_notte"):
    """Tarlo: larva a C, segmenti chiari e testa scura; con macchie grigie se è l'Antico."""
    p = {}
    wob = frame
    for a in range(0, 200):
        t = a / 200 * math.pi * 1.25 + 0.3
        cx, cy = 13 + math.cos(t) * 6, 13 + math.sin(t) * 6 * 0.8 + wob * 0.5
        r = 3.6 - a / 200 * 1.2
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    p[(x, y)] = shade if y > cy + r * 0.3 else main
    for k in range(4):  # solchi tra i segmenti
        t = 0.6 + k * 0.75
        x, y = int(13 + math.cos(t) * 6), int(13 + math.sin(t) * 4.8 + wob * 0.5)
        p[(x, y)] = shade; p[(x, y + 1)] = shade
    for y in range(6, 13):  # testa in alto a sinistra
        for x in range(3, 10):
            if (x - 6) ** 2 + (y - 9) ** 2 <= 9:
                p[(x, y)] = head
    p[(4, 8)] = eyes; p[(5, 11)] = "panna"; p[(3, 11)] = "panna"
    if spots:
        for (x, y) in ((14, 7), (18, 11), (16, 17), (11, 19), (19, 15)):
            if (x, y) in p:
                p[(x, y)] = spots; p[(x + 1, y)] = spots
        p[(4, 8)] = "corallo"; p[(6, 8)] = "corallo"
    return p


def frog_pixels(frame, main="felce", dark="muschio", belly="germoglio", warts=None, eye="lucciola"):
    """Rana: corpo accovacciato, occhio grande in alto, zampa posteriore piegata."""
    p = {}
    hop = frame
    for y in range(24):
        for x in range(24):
            dx, dy = (x - 12.5) / 9, (y - 15 - hop * 0.5) / 6
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = belly if (dy > 0.3 and dx < 0.2) else (dark if dy > 0.55 else main)
    for y in range(8, 14):  # testa e occhio
        for x in range(3, 11):
            if (x - 7) ** 2 / 16 + (y - 12) ** 2 / 9 <= 1:
                p[(x, y)] = main
    for (x, y) in ((6, 8), (7, 8), (6, 9), (7, 9), (8, 9)):
        p[(x, y)] = eye
    p[(7, 9)] = "prugna_notte"
    for x in range(3, 9):
        p[(x, 13)] = dark  # bocca
    for (x, y) in ((17, 19), (18, 20), (19, 21), (20, 21), (14, 21), (13, 21), (6, 20), (5, 21), (7, 21)):
        p[(x, y)] = dark
    if warts:
        for (x, y) in ((12, 11), (16, 12), (19, 14), (14, 15), (9, 15), (17, 17)):
            p[(x, y)] = warts
    return p


def mosquito_pixels(frame):
    """Zanzara: corpo sottile, ali chiare che battono, zampe lunghe e proboscide."""
    p = {}
    for x in range(8, 20):  # addome
        for y in range(11, 14):
            p[(x, y)] = "prugna_chiara" if (x // 2) % 2 else "prugna"
    for y in range(9, 14):  # torace
        for x in range(6, 10):
            p[(x, y)] = "prugna"
    p[(4, 10)] = "prugna"; p[(5, 10)] = "prugna"; p[(5, 9)] = "prugna"; p[(4, 9)] = "corallo"
    for x in range(0, 4):
        p[(x, 11)] = "topina"  # proboscide
    wing_up = frame == 0
    for (x, y) in ((9, 8), (10, 7), (11, 6), (12, 5), (11, 7), (12, 6), (13, 6), (12, 7), (10, 8), (13, 5)):
        p[(x, y if wing_up else y + 3)] = "lilla_grigio" if wing_up else "lichene"
    for (x0, dx) in ((7, -1), (9, 0), (11, 1)):  # zampe lunghe
        for k in range(1, 9):
            p[(x0 + dx * (k // 3), 13 + k)] = "inchiostro" if k < 8 else "prugna"
    return p


def leech_pixels(frame):
    """Sanguisuga: corpo molle che si allunga e si accorcia, ventosa corallo in testa."""
    p = {}
    stretch = frame
    for x in range(3, 22 - stretch * 2):
        h = 3 + int(2 * math.sin((x - 3) / (19 - stretch * 2) * math.pi)) + stretch
        top = 18 - h
        for y in range(top, 20):
            p[(x, y)] = "stagno_notte" if y > top + 1 else "stagno"
        if x % 3 == 0:
            p[(x, top + 2)] = "prugna"
    for y in range(14 - stretch, 20):
        p[(2, y)] = "corallo"; p[(3, y)] = "rosa_canina"
    p[(5, 16 - stretch)] = "lucciola"
    return p


def gray_heart_pixels(frame):
    """Il Grigiore: una massa di nebbia grigia con filamenti che colano e due occhi tristi."""
    p = {}
    puff = frame
    blobs = ((12, 12, 9.5), (6, 9 - puff, 5), (18, 8 + puff, 5), (12, 5, 5))
    for y in range(24):
        for x in range(24):
            for (cx, cy, r) in blobs:
                d = ((x - cx) ** 2 + (y - cy) ** 2) / (r * r)
                if d <= 1 and y <= 19:
                    c = "prugna_chiara" if y > cy + r * 0.3 else ("lilla_grigio" if d < 0.3 and y < cy else "topina")
                    if (x, y) not in p or c == "lilla_grigio":
                        p[(x, y)] = c
    for i, x in enumerate(range(3, 22, 3)):  # filamenti che colano
        length = 2 + (i + puff) % 3
        for y in range(19, 19 + length):
            p[(x, y)] = "prugna_chiara" if y < 19 + length - 1 else "prugna"
    for (x, y) in ((8, 11), (9, 11), (8, 12), (9, 12), (14, 11), (15, 11), (14, 12), (15, 12)):
        p[(x, y)] = "prugna_notte"
    p[(9, 11)] = "lucciola"; p[(15, 11)] = "lucciola"
    p[(8, 13)] = "rugiada"  # una lacrima
    for x in range(10, 15):
        p[(x, 16 - (1 if x in (11, 12, 13) else 0))] = "prugna"
    return p


def firefly_pixels(frame):
    """Lucciola selvatica: corpo scuro, coda che si accende e si spegne, ali trasparenti."""
    p = {}
    for x in range(5, 18):
        for y in range(10, 15):
            if ((x - 11) / 6.5) ** 2 + ((y - 12) / 2.6) ** 2 <= 1:
                p[(x, y)] = "inchiostro" if x < 13 else "prugna"
    glow = "lucciola" if frame == 0 else "miele"
    for x in range(15, 21):
        for y in range(10, 15):
            if ((x - 17.5) / 3.2) ** 2 + ((y - 12) / 2.6) ** 2 <= 1:
                p[(x, y)] = glow
    p[(17, 11)] = "panna"
    for (x, y) in ((4, 11), (3, 10), (2, 9), (4, 12)):
        p[(x, y)] = "inchiostro"
    p[(5, 11)] = "corallo"
    for (x, y) in ((9, 9), (10, 8), (11, 7), (12, 7), (13, 8), (10, 9), (11, 8), (12, 8)):
        p[(x, y - frame)] = "lilla_grigio"
    for x in (8, 11, 14):
        p[(x, 15)] = "inchiostro"; p[(x - 1, 16)] = "inchiostro"
    return p


def moth_pixels(frame, body="corteccia", wing="nocciola", spot="biglietto", big=False):
    """Falena: ali larghe e pelose con due occhi disegnati, antenne a piuma."""
    p = {}
    span = 10 if not big else 11
    up = frame
    for y in range(4, 20):
        for x in range(1, 23):
            dx = abs(x - 11.5)
            top = 6 + dx * 0.25 - up * (dx / span) * 2
            bottom = 18 - dx * 0.45
            if dx <= span and top <= y <= bottom and not (dx < 2):
                p[(x, y)] = wing if (x + y) % 4 else body
    for (cx, cy) in ((6, 11 - up), (17, 11 - up)):  # occhi sulle ali
        for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):
            p[(cx + dx, cy + dy)] = spot
        p[(cx, cy)] = "prugna_notte"
    for y in range(6, 19):  # corpo
        p[(11, y)] = body; p[(12, y)] = "humus"
    for (x, y) in ((10, 5), (9, 4), (8, 3), (13, 5), (14, 4), (15, 3)):
        p[(x, y)] = "corteccia_chiara"
    p[(11, 7)] = "lucciola"; p[(12, 7)] = "lucciola"
    if big:
        for x in range(9, 15):
            p[(x, 2)] = "lucciola"  # corona di luce della regina
        p[(11, 1)] = "panna"; p[(12, 1)] = "panna"
    return p


def newt_pixels(frame):
    """Tritone di grotta: rosa pallido quasi trasparente, coda lunga che ondeggia, branchie rosse."""
    p = {}
    for x in range(3, 22):
        wave = int(round(math.sin(x / 3.0 + frame * math.pi) * 1.2)) if x > 12 else 0
        thick = 3 if x < 13 else max(1, 3 - (x - 13) // 3)
        for y in range(14 - thick // 2 + wave, 14 + thick - thick // 2 + wave + 1):
            p[(x, y)] = "rosa_pallido" if y < 15 + wave else "corallo"
    for y in range(11, 16):
        for x in range(2, 8):
            if (x - 5) ** 2 / 9 + (y - 13.5) ** 2 / 6 <= 1:
                p[(x, y)] = "rosa_pallido"
    for (x, y) in ((6, 10), (7, 10), (7, 11), (8, 11)):
        p[(x, y)] = "rosa_canina"  # branchie
    p[(3, 12)] = "prugna_notte"
    for (x, y) in ((5, 17), (4, 18), (10, 17), (11, 18)):
        p[(x, y)] = "corallo"
    return p


def mole_pixels(frame, fur="humus", light="corteccia", nose="rosa_pallido", old=False):
    """Talpa: corpo tondo di pelliccia scura, mani a pala rosa, naso a stella."""
    p = {}
    for y in range(24):
        for x in range(24):
            d = ((x - 13) / 9.5) ** 2 + ((y - 14 - frame * 0.5) / 7) ** 2
            if d <= 1:
                p[(x, y)] = light if (y < 11 and x < 13) else fur
    for (x, y) in ((2, 13), (3, 12), (3, 14), (2, 12), (2, 14)):
        p[(x, y)] = nose
    p[(6, 11)] = "prugna_notte"
    for (x, y) in ((5, 18), (6, 18), (7, 18), (5, 19), (6, 19), (4, 19)):  # mano a pala
        p[(x, y + frame)] = nose
    for (x, y) in ((15, 21), (16, 21), (19, 20), (20, 20)):
        p[(x, y)] = nose
    if old:
        for (x, y) in ((9, 7), (13, 6), (16, 8), (19, 11), (12, 10)):
            p[(x, y)] = "lilla_grigio"
        for x in range(4, 9):
            p[(x, 10)] = "panna"  # baffi bianchi
    return p


def root_pixels(frame, main="topina", dark="prugna", tip="lilla_grigio", mother=False):
    """Radice grigia: un viluppo di radici malate che si torcono, con un occhio di muffa."""
    p = {}
    strands = 3 if not mother else 5
    for k in range(strands):
        phase = k * 1.7 + frame * 0.6
        for y in range(3 if mother else 6, 21):
            x = int(11.5 + math.sin(y / 3.0 + phase) * (3 + k) + (k - strands // 2) * 2)
            for w in range(2 if not mother else 3):
                if 0 <= x + w < 24:
                    p[(x + w, y)] = main if w == 0 else dark
    for x in range(3, 21):
        p[(x, 21)] = dark
        if x % 3 == 0:
            p[(x, 20)] = main
    eye_y = 10 if not mother else 8
    for (x, y) in ((10, eye_y), (11, eye_y), (12, eye_y), (10, eye_y + 1), (11, eye_y + 1), (12, eye_y + 1)):
        p[(x, y)] = tip
    p[(11, eye_y)] = "corallo"
    if mother:
        p[(14, eye_y)] = tip; p[(15, eye_y)] = "corallo"
        for (x, y) in ((11, 15), (12, 15), (11, 16), (12, 16)):
            p[(x, y)] = "lucciola"  # il seme stretto tra le radici
    return p


def grasshopper_pixels(frame, body="felce", dark="muschio", light="germoglio"):
    """Cavalletta: corpo lungo verde, zampa posteriore grande piegata, antenne lunghe."""
    p = {}
    hop = frame
    for x in range(5, 19):
        for y in range(11, 15):
            if ((x - 12) / 7) ** 2 + ((y - 13) / 2.2) ** 2 <= 1:
                p[(x, y - hop)] = light if y < 12 else (body if y < 14 else dark)
    for y in range(9, 14):  # testa
        for x in range(3, 8):
            if (x - 5) ** 2 + (y - 11.5) ** 2 <= 5:
                p[(x, y - hop)] = body
    p[(4, 10 - hop)] = "prugna_notte"; p[(4, 11 - hop)] = "panna"
    for k in range(6):  # antenne
        p[(4 - k // 2, 9 - k - hop)] = dark
    for (x, y) in ((14, 10), (15, 9), (16, 8), (17, 9), (18, 10), (19, 12), (20, 14), (21, 16), (21, 17)):  # zampone
        p[(x, y - hop)] = dark
    for (x, y) in ((8, 15), (7, 16), (11, 15), (11, 16), (11, 17)):
        p[(x, y)] = dark
    for x in range(8, 17):  # ala
        p[(x, 11 - hop)] = "muschio"
    return p


def bumblebee_pixels(frame):
    """Bombo: palla pelosa a strisce gialle e nere, alucce che vibrano."""
    p = {}
    for y in range(8, 20):
        for x in range(4, 20):
            if ((x - 12) / 7.5) ** 2 + ((y - 14) / 5.5) ** 2 <= 1:
                band = ((x - 4) // 3) % 2
                p[(x, y)] = "miele" if band else "inchiostro"
                if y < 10:
                    p[(x, y)] = "lucciola" if band else "prugna"
    for x in range(17, 20):
        for y in range(12, 17):
            if (x, y) in p:
                p[(x, y)] = "panna"  # coda bianca
    p[(5, 12)] = "panna"; p[(6, 12)] = "prugna_notte"
    for (x, y) in ((4, 9), (3, 8), (6, 8), (6, 7)):
        p[(x, y)] = "inchiostro"
    for x in range(8, 15):  # ali
        for y in range(4 + frame, 8):
            if ((x - 11) / 3.5) ** 2 + ((y - 6) / 2.2) ** 2 <= 1:
                p[(x, y)] = "rugiada" if (x + y) % 3 else "panna"
    p[(20, 14)] = "prugna_notte"
    return p


def mantis_pixels(frame):
    """Mantide: corpo sottile e verde in piedi, testa triangolare, zampe a falce piegate davanti."""
    p = {}
    sway = frame
    for y in range(9, 21):  # addome e torace in diagonale
        x = 13 + (y - 9) // 3
        for w in range(3 if y > 13 else 2):
            p[(x + w, y)] = "felce" if w == 0 else "muschio"
    for (x, y) in ((10, 4), (11, 4), (12, 4), (13, 4), (10, 5), (11, 5), (12, 5), (11, 6), (12, 6), (12, 7)):  # testa
        p[(x - sway, y)] = "germoglio"
    p[(10 - sway, 4)] = "miele"; p[(13 - sway, 4)] = "miele"
    for y in range(7, 10):
        p[(12, y)] = "felce"
    for (x, y) in ((11, 9), (10, 10), (9, 11), (8, 10), (7, 9), (7, 8), (8, 7)):  # falci
        p[(x - sway, y)] = "germoglio"
    for (x, y) in ((12, 10), (11, 11), (10, 12), (9, 12), (8, 11)):
        p[(x - sway, y)] = "felce"
    for (x, y) in ((14, 17), (12, 19), (11, 20), (18, 18), (19, 20), (16, 19)):
        p[(x, y)] = "muschio"
    for y in range(11, 18):  # ali chiuse
        p[(16, y)] = "lichene"
    return p


def strider_pixels(frame):
    """Gerride: corpo sottile e scuro, zampe lunghissime che toccano l'acqua con un cerchietto."""
    p = {}
    for x in range(8, 17):
        p[(x, 12)] = "corteccia"; p[(x, 13)] = "humus"
    p[(7, 12)] = "corteccia"; p[(6, 12)] = "nocciola"; p[(6, 11)] = "prugna_notte"
    s = frame
    legs = [((10, 13), (4, 17 + s)), ((12, 13), (2, 15 - s)), ((13, 13), (21, 17 - s)), ((15, 13), (22, 14 + s))]
    for (x0, y0), (x1, y1) in legs:
        n = max(abs(x1 - x0), abs(y1 - y0))
        for k in range(n + 1):
            x = round(x0 + (x1 - x0) * k / n); y = round(y0 + (y1 - y0) * k / n - math.sin(k / n * math.pi) * 3)
            p[(x, y)] = "corteccia_chiara"
        for dx in (-1, 0, 1):
            p[(x1 + dx, y1 + 1)] = "rugiada"
    return p


def tadpole_pixels(frame):
    """Girino grigio: testa tonda e coda che ondeggia, con macchie di grigio."""
    p = {}
    for y in range(9, 18):
        for x in range(3, 13):
            if ((x - 8) / 5) ** 2 + ((y - 13) / 4.2) ** 2 <= 1:
                p[(x, y)] = "topina" if y < 12 else "prugna_chiara"
    p[(6, 11)] = "panna"; p[(6, 12)] = "prugna_notte"; p[(10, 10)] = "lilla_grigio"
    for x in range(12, 23):
        y = 13 + int(round(math.sin(x / 2.0 + frame * math.pi) * 1.5))
        p[(x, y)] = "prugna_chiara"
        if x < 18:
            p[(x, y + 1)] = "topina"
    return p


def diving_beetle_pixels(frame):
    """Ditisco: scarabeo d'acqua ovale e lucido, scuro con il bordo dorato, zampe a remo."""
    p = {}
    for y in range(5, 21):
        for x in range(4, 21):
            d = ((x - 12) / 8) ** 2 + ((y - 13) / 7.5) ** 2
            if d <= 1:
                c = "stagno_notte"
                if d > 0.78:
                    c = "miele_scuro"
                elif x == 12:
                    c = "inchiostro"
                elif x < 10 and y < 10:
                    c = "stagno"
                p[(x, y)] = c
    for (x, y) in ((8, 4), (9, 3), (15, 4), (14, 3)):
        p[(x, y)] = "miele_scuro"
    p[(10, 6)] = "panna"; p[(14, 6)] = "panna"
    r = frame
    for (x, y) in ((3, 12 - r), (2, 13 - r), (1, 14 - r), (21, 12 + r), (22, 13 + r), (23, 14 + r)):
        p[(x, y)] = "stagno"
    return p


def crayfish_pixels(frame):
    """Gambero grigio: corpo a segmenti, due grandi chele alzate, coda a ventaglio."""
    p = {}
    for x in range(8, 21):  # corpo a segmenti
        for y in range(12, 18):
            if ((x - 14) / 6.5) ** 2 + ((y - 15) / 3) ** 2 <= 1:
                p[(x, y)] = "topina" if (x % 3) else "prugna_chiara"
    for (x, y) in ((20, 13), (21, 12), (22, 12), (21, 16), (22, 17), (22, 15), (22, 14)):  # coda
        p[(x, y)] = "lilla_grigio"
    open_ = frame
    for (cx, cy) in ((4, 7), (11, 6)):  # chele
        for x in range(cx, cx + 5):
            for y in range(cy, cy + 3):
                p[(x, y)] = "prugna_chiara" if y > cy else "topina"
        for x in range(cx, cx + 3):
            p[(x, cy - 1 - open_)] = "topina"
        p[(cx + 2, cy + 3)] = "prugna"; p[(cx + 3, cy + 4)] = "prugna"; p[(cx + 4, cy + 5)] = "prugna"
    p[(8, 11)] = "corallo"; p[(10, 11)] = "corallo"  # occhi su peduncoli
    p[(8, 12)] = "prugna"; p[(10, 12)] = "prugna"
    for x in (11, 14, 17):
        p[(x, 18)] = "prugna"; p[(x - 1, 19)] = "prugna"
    for (x, y) in ((6, 10), (5, 9)):
        p[(x, y)] = "lilla_grigio"  # antenna
    return p


# Le icone degli oggetti stanno in tools/item_sprites.py.


# ---------------------------------------------------------------- decorazioni (24x24, senza contorno)

def leaf(img, x, y, main, dark, angle_right=True):
    """Foglia caduta: ellisse allungata con nervatura."""
    for dy in range(-3, 4):
        for dx in range(-5, 6):
            if (dx / 5.5) ** 2 + (dy / 3.2) ** 2 <= 1:
                xx = x + dx + (dy if angle_right else -dy) // 2
                px(img, xx, y + dy, main)
    for dx in range(-4, 5):
        px(img, x + dx, y, dark)
    px(img, x + 6, y, dark); px(img, x + 7, y + 1, dark)


def deco_tiles():
    tiles = []
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0)); leaf(t, 11, 12, "ambra", "ruggine"); tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0)); leaf(t, 10, 10, "ruggine", "amanita_scura", False); leaf(t, 15, 16, "miele_scuro", "ambra"); tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0)); leaf(t, 12, 13, "miele_scuro", "ambra", False); tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0))  # sassi
    for (x, y, r) in ((8, 14, 3), (14, 12, 2), (16, 17, 2)):
        for dy in range(-r, r + 1):
            for dx in range(-r - 1, r + 2):
                if (dx / (r + 1)) ** 2 + (dy / r) ** 2 <= 1:
                    px(t, x + dx, y + dy, "topina" if dy < 0 else "prugna_chiara")
        px(t, x - 1, y - r, "lilla_grigio")
    tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0))  # ciuffo di felce
    for k in range(5):
        x0 = 12 + (k - 2) * 2
        for i in range(8 - abs(k - 2) * 2):
            px(t, x0 + (k - 2) * i // 3, 18 - i, "felce" if i % 2 else "germoglio")
    tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0))  # gruppetto di funghetti
    for (x, y, cap) in ((8, 15, "rosa_canina"), (13, 13, "corallo"), (15, 17, "rosa_canina")):
        for dx in range(-2, 3):
            px(t, x + dx, y, cap)
        for dx in range(-1, 2):
            px(t, x + dx, y - 1, cap)
        px(t, x, y + 1, "avena"); px(t, x, y + 2, "avena"); px(t, x - 1, y - 1, "panna")
        px(t, x - 3, y, "prugna_notte"); px(t, x + 3, y, "prugna_notte")
    tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0))  # radice che attraversa
    y = 8
    for x in range(T):
        px(t, x, y, "corteccia"); px(t, x, y + 1, "humus"); px(t, x, y - 1, "nocciola")
        if x % 6 == 5:
            y += 1
    tiles.append(t)
    t = Image.new("RGBA", (T, T), (0, 0, 0, 0))  # ghianda
    for p, c in acorn_pixels().items():
        px(t, p[0], p[1], c)
    tiles.append(t)
    from winter_sprites import DECOS
    for deco in DECOS:  # colonne 8-13: seconda parte
        t = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for (x, y), c in deco().items():
            px(t, x, y, c)
        tiles.append(t)
    return tiles


def gray_roots_tile():
    """Radici grigie che sbarrano un passaggio (stanza segreta): grovigli su fondo scuro."""
    p = {}
    for y in range(T):
        for x in range(T):
            p[(x, y)] = "inchiostro"
    for k, (x0, slope) in enumerate(((3, 0.5), (9, -0.4), (14, 0.3), (19, -0.6), (6, 0.9))):
        for y in range(T):
            x = int(x0 + math.sin(y / 3.0 + k) * 2 + (y - 12) * slope * 0.3)
            for dx in (0, 1):
                if 0 <= x + dx < T:
                    p[(x + dx, y)] = "topina" if dx == 0 else "prugna_chiara"
    for (x, y) in ((4, 5), (12, 9), (17, 15), (8, 19), (20, 4)):
        p[(x, y)] = "lilla_grigio"; p[(x + 1, y)] = "lilla_grigio"
    return p


def chest_pixels(open_=False):
    """Scrigno di corteccia con la fibbia di miele; aperto mostra il dentro vuoto."""
    p = {}
    top = 9 if not open_ else 11
    for y in range(top, 20):
        for x in range(4, 20):
            c = "nocciola" if (y - top) % 4 else "corteccia"
            if x in (4, 19) or y == 19:
                c = "corteccia"
            p[(x, y)] = c
    if open_:
        for y in range(11, 14):  # il dentro, vuoto e scuro
            for x in range(5, 19):
                p[(x, y)] = "inchiostro"
        for y in range(5, 9):  # coperchio ribaltato all'indietro, più stretto
            for x in range(6, 18):
                p[(x, y)] = "corteccia" if y in (5, 8) or x in (6, 17) else "corteccia_chiara"
        p[(11, 12)] = "miele"; p[(14, 13)] = "miele_scuro"  # una briciola d'oro rimasta
    else:
        for x in range(4, 20):
            p[(x, 9)] = "corteccia_chiara"
        for y in range(12, 16):
            p[(11, y)] = "miele"; p[(12, y)] = "miele"
        p[(11, 13)] = "ambra"; p[(12, 13)] = "miele_scuro"
    return p


def resin_door_pixels():
    """Porta di resina della stanza d'ambra: un blocco d'ambra lucida con le bolle e un buco per la chiave."""
    p = {}
    for y in range(1, T):
        for x in range(2, 22):
            edge = x in (2, 21) or y == 1
            c = "miele_scuro" if edge else ("ambra" if (x + y // 3) % 7 else "miele_scuro")
            if not edge and x < 7 and y < 10:
                c = "miele"  # il riflesso in alto a sinistra
            p[(x, y)] = c
    for (x, y) in ((5, 14), (16, 6), (13, 18), (18, 13), (9, 20)):  # bolle d'aria
        p[(x, y)] = "lucciola"
    for y in range(10, 15):  # il buco della chiave
        p[(11, y)] = "corteccia"; p[(12, y)] = "corteccia"
    p[(10, 11)] = "corteccia"; p[(13, 11)] = "corteccia"
    for x in range(2, 22):  # radici scure ai piedi
        if x % 3:
            p[(x, 23)] = "humus"
    return p


def amber_key_pixels():
    """Chiave d'ambra: anello tondo e stelo con due denti, ambra con il riflesso chiaro."""
    p = {}
    for y in range(T):
        for x in range(T):
            dx, dy = x - 8, y - 9
            d = dx * dx + dy * dy
            if 9 <= d <= 22:
                p[(x, y)] = "miele" if dx < 0 and dy < 0 else "ambra"
    for x in range(12, 20):
        p[(x, 9)] = "ambra"; p[(x, 10)] = "miele_scuro"
    for (x, y) in ((17, 11), (17, 12), (19, 11), (19, 12), (19, 13)):
        p[(x, y)] = "miele_scuro"
    p[(6, 7)] = "lucciola"
    return p


def amber_chest_pixels(open_=False):
    """Scrigno d'ambra: un blocco d'ambra lucida a forma di scrigno, bande di miele e fibbia chiara."""
    p = chest_pixels(open_)
    top = 9 if not open_ else 11
    for (x, y), c in list(p.items()):
        if y < top:
            if c == "corteccia_chiara":
                p[(x, y)] = "miele"  # il coperchio aperto
            continue
        if c == "nocciola":
            p[(x, y)] = "miele" if x < 8 and y < top + 4 else "ambra"  # riflesso in alto a sinistra
        elif c == "corteccia" and not (x in (4, 19) or y == 19):
            p[(x, y)] = "miele_scuro"
        elif c == "corteccia_chiara":
            p[(x, y)] = "lucciola"
    for y in range(top + 1, 19):
        for x in (7, 16):
            if p.get((x, y)) not in ("inchiostro", None):
                p[(x, y)] = "corteccia"
    if not open_:
        for y in range(12, 16):
            p[(11, y)] = "lucciola"; p[(12, y)] = "panna"
        p[(11, 13)] = "corteccia"; p[(12, 13)] = "corteccia"
    else:
        for (x, y) in ((9, 12), (13, 12), (15, 13)):  # ambra rimasta dentro
            p[(x, y)] = "ambra"
    return p


def trap_puff_pixels(spent=False):
    """Vescia scoppiona: tre palline bianche nascoste nel muschio; scoppiata, solo la buccia e la polvere."""
    p = {}
    for (cx, cy, r) in ((9, 15, 3.6), (15, 16, 2.8), (12, 11, 2.2)):
        for y in range(T):
            for x in range(T):
                dx, dy = (x - cx) / r, (y - cy) / r
                d = dx * dx + dy * dy
                if d <= 1:
                    if spent:
                        p[(x, y)] = "topina" if d > 0.5 else "inchiostro"
                    else:
                        p[(x, y)] = "panna" if dx < -0.2 and dy < -0.2 else ("lilla_grigio" if dy > 0.4 else "avena")
    if spent:
        for (x, y) in ((5, 8), (18, 9), (7, 5), (16, 4), (20, 13)):
            p[(x, y)] = "lilla_grigio"
    else:
        p[(9, 12)] = "corteccia"; p[(15, 14)] = "corteccia"
    for x in range(5, 19, 2):  # muschio attorno
        p.setdefault((x, 19), "muschio")
    return p


def trap_shrieker_pixels(spent=False):
    """Fungo urlatore: un funghetto viola con la bocca spalancata; spento, piegato e muto."""
    p = {}
    lean = 2 if spent else 0
    for y in range(13, 20):
        for x in range(10, 13):
            p[(x + (lean if y < 16 else 0), y)] = "avena" if x < 12 else "corteccia_chiara"
    for y in range(6, 13):
        half = 6 - abs(y - 9) * 0.9
        for x in range(int(11.5 - half), int(11.5 + half) + 1):
            p[(x + lean, y)] = "prugna_chiara" if y < 9 else "prugna"
    if not spent:
        for y in range(9, 12):  # la bocca aperta
            p[(11, y)] = "prugna_notte"; p[(12, y)] = "prugna_notte"
        for (x, y) in ((5, 5), (4, 8), (18, 5), (19, 8)):  # il grido
            p[(x, y)] = "rosa_pallido"
    else:
        p[(11 + lean, 10)] = "prugna_notte"
    return p


def trap_hole_pixels(spent=False):
    """Muschio cedevole: una toppa di muschio più chiaro con le crepe; dopo, una buca scura."""
    p = {}
    for y in range(T):
        for x in range(T):
            dx, dy = (x - 11.5) / 9, (y - 13) / 6.5
            d = dx * dx + dy * dy
            if d <= 1:
                if spent:
                    p[(x, y)] = "humus" if d > 0.6 else "prugna_notte"
                else:
                    p[(x, y)] = "felce" if (x * 3 + y) % 5 else "muschio"
    if not spent:
        for (x, y) in ((8, 12), (9, 13), (10, 13), (13, 11), (14, 12), (15, 14), (11, 15)):
            p[(x, y)] = "muschio_profondo"
    return p


def spring_pixels():
    """Fonte di rugiada: una pozza tonda con il bordo di muschio e una goccia che cade."""
    p = {}
    for y in range(T):
        for x in range(T):
            dx, dy = (x - 11.5) / 9.5, (y - 14) / 6.5
            d = dx * dx + dy * dy
            if d <= 1:
                p[(x, y)] = "felce" if d > 0.7 else ("rugiada" if dy < -0.2 and dx < 0.1 else "stagno")
    for (x, y) in ((8, 12), (13, 15), (10, 16)):
        p[(x, y)] = "panna"
    for y in range(2, 7):
        p[(12, y)] = "rugiada"
    p[(12, 7)] = "panna"
    return p


def acorn_pixels(ox=0, oy=0):
    p = {}
    for y in range(11, 19):
        for x in range(8, 16):
            if ((x - 11.5) / 4) ** 2 + ((y - 14) / 5) ** 2 <= 1:
                p[(x + ox, y + oy)] = "miele_scuro" if x < 13 else "ambra"
    for x in range(7, 17):
        p[(x + ox, 10 + oy)] = "corteccia"; p[(x + ox, 11 + oy)] = "nocciola" if x % 2 else "corteccia"
    for x in range(8, 16):
        p[(x + ox, 9 + oy)] = "corteccia"
    p[(12 + ox, 8 + oy)] = "humus"; p[(12 + ox, 7 + oy)] = "humus"
    p[(10 + ox, 13 + oy)] = "miele"
    return p


# ---------------------------------------------------------------- villaggio

def stump_house():
    """Bottega: ceppo cavo con porta, finestra e tetto di muschio. 72x72."""
    W = 72
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    p = {}
    for y in range(18, 66):
        for x in range(10, 62):
            c = "corteccia"
            if x < 14:
                c = "nocciola"
            elif x > 56:
                c = "humus"
            elif (x * 7 + y // 6) % 9 == 0:
                c = "humus"
            p[(x, y)] = c
    for x in range(6, 66):  # radici alla base
        for y in range(62, 68):
            if abs(x - 36) < 32 - (y - 62) * 3 and (x // 5 + y) % 3 != 0:
                p[(x, y)] = "corteccia"
    for y in range(8, 22):  # tetto di muschio
        for x in range(4, 68):
            if ((x - 36) / 32) ** 2 + ((y - 20) / 12) ** 2 <= 1:
                p[(x, y)] = "muschio" if (x + y) % 5 else "felce"
                if y > 18:
                    p[(x, y)] = "muschio_scuro"
    for y in range(40, 64):  # porta
        for x in range(30, 44):
            if ((x - 36.5) / 7) ** 2 + ((y - 46) / 8) ** 2 <= 1 or y >= 46:
                p[(x, y)] = "humus" if x < 42 else "prugna_notte"
    p[(40, 52)] = "miele"
    for y in range(28, 36):  # finestra illuminata
        for x in range(16, 26):
            p[(x, y)] = "lucciola" if (x != 21 and y != 32) else "corteccia"
    for x in range(44, 60):  # insegna
        for y in range(30, 38):
            p[(x, y)] = "biglietto"
    for (x, y) in ((48, 33), (49, 34), (50, 33), (53, 33), (54, 34), (55, 33)):
        p[(x, y)] = "ruggine"
    for (x, y), c in p.items():
        if 0 <= x < W and 0 <= y < W:
            img.putpixel((x, y), C[c])
    return add_outline(img)


def village_upgrades():
    """Migliorie del villaggio, una per riquadro 48x48 in fila (ordine di data/migliorie.json):
    dispensa (ceppo con lo sportello e i sacchi di ghiande, 2x2 caselle), lanterna (palo di
    ramo con la lanterna di lucciole, 1 casella), bancone (banco con la tettoia di foglie),
    ceppo d'allenamento (ceppo e fantoccio di muschio, 2x1), cantina (collinetta con la porta di
    radici), poi quelle dell'inverno (focolare, posatoio: season_sprites). Ognuna poggia sul fondo del suo riquadro."""
    W = 48
    sheet = Image.new("RGBA", (W * (5 + len(WINTER_UPGRADES)), W), (0, 0, 0, 0))

    def ell(p, cx, cy, rx, ry, color_at):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                dx, dy = (x - cx) / rx, (y - cy) / ry
                if dx * dx + dy * dy <= 1:
                    c = color_at(x, y, dx, dy)
                    if c:
                        p[(x, y)] = c

    # dispensa
    d = {}
    for y in range(14, 44):
        for x in range(8, 40):
            c = "corteccia"
            if x < 12:
                c = "nocciola"
            elif x > 35:
                c = "humus"
            elif (x * 5 + y // 5) % 11 == 0:
                c = "humus"
            d[(x, y)] = c
    ell(d, 24, 14, 16, 4, lambda x, y, dx, dy: "corteccia_chiara" if dy < 0.3 else "nocciola")  # il taglio del ceppo
    for r in (4, 8, 12):  # anelli del legno
        ell(d, 24, 14, r, r / 4, lambda x, y, dx, dy: "nocciola" if dx * dx + dy * dy > 0.8 else None)
    for y in range(22, 36):  # lo sportello
        for x in range(18, 30):
            d[(x, y)] = "humus" if x in (18, 29) or y in (22, 35) else ("corteccia_chiara" if (x // 2) % 2 else "nocciola")
    d[(27, 29)] = "miele"
    for (sx, sy) in ((4, 38), (36, 40)):  # sacchetti di ghiande
        ell(d, sx + 4, sy + 2, 4, 4, lambda x, y, dx, dy: "avena" if dx < 0.3 else "corteccia_chiara")
        d[(sx + 4, sy - 2)] = "corteccia"
        for (gx, gy) in ((sx + 3, sy - 1), (sx + 5, sy - 1)):
            d[(gx, gy)] = "miele_scuro"
    for x in range(6, 42):  # radici
        if x % 4 != 1:
            d[(x, 44)] = "corteccia"
    # lanterna
    l = {}
    for y in range(14, 46):
        l[(23, y)] = "corteccia"
        l[(24, y)] = "nocciola" if y % 5 else "corteccia_chiara"
    for x in range(24, 31):  # il braccio
        l[(x, 14)] = "corteccia"
    l[(30, 15)] = "corteccia"
    for y in range(16, 24):  # la lanterna di vetro, piena di lucciole
        for x in range(27, 34):
            edge = x in (27, 33) or y in (16, 23)
            l[(x, y)] = "corteccia" if edge else ("lucciola" if (x + y) % 3 else "miele")
    for x in range(26, 35):
        l[(x, 16)] = "muschio_scuro"
    for x in range(20, 28):
        l[(x, 46)] = "corteccia"
    # bancone
    b = {}
    for y in range(30, 45):
        for x in range(8, 40):
            c = "corteccia_chiara" if y < 33 else ("nocciola" if (x // 4) % 2 else "corteccia")
            b[(x, y)] = c
    for y in range(12, 45):
        for x in (9, 10, 37, 38):
            b[(x, y)] = "corteccia" if x in (9, 37) else "humus"
    for y in range(8, 16):  # la tettoia di foglie a festoni
        for x in range(5, 43):
            if y < 13 or (x % 6) in (1, 2, 3, 4) and y < 13 + (2 - abs((x % 6) - 2.5)):
                b[(x, y)] = "felce" if (x // 6) % 2 else "muschio"
                if y == 8:
                    b[(x, y)] = "muschio_scuro"
    for (x, y, c) in ((14, 28, "rugiada"), (15, 28, "rugiada"), (15, 27, "panna"), (21, 28, "miele"), (22, 28, "miele"),
                      (21, 27, "miele_scuro"), (28, 28, "muschio"), (29, 28, "felce"), (30, 28, "muschio"), (34, 28, "ambra"), (34, 27, "miele")):
        b[(x, y)] = c
    # ceppo d'allenamento: un ceppo a sinistra, il fantoccio di muschio a destra
    t = {}
    for y in range(30, 45):
        for x in range(4, 20):
            t[(x, y)] = "nocciola" if x < 7 else ("humus" if x > 17 else "corteccia")
    ell(t, 12, 30, 8, 2.5, lambda x, y, dx, dy: "corteccia_chiara")
    for (x, y) in ((10, 30), (13, 31), (15, 29)):  # tacche dei colpi
        t[(x, y)] = "humus"
    for y in range(26, 46):
        t[(35, y)] = "corteccia"
    for x in range(28, 43):
        t[(x, 30)] = "corteccia"
    ell(t, 35, 34, 6, 8, lambda x, y, dx, dy: "muschio_scuro" if dx > 0.4 else ("felce" if (x + y) % 4 == 0 else "muschio"))
    ell(t, 35, 22, 4, 4, lambda x, y, dx, dy: "muschio_scuro" if dx > 0.4 else "muschio")
    t[(34, 21)] = "humus"
    t[(37, 21)] = "humus"
    for y in range(34, 37):
        t[(30, y)] = "avena"
    # cantina: collinetta erbosa con una porta tonda di radici
    k = {}
    ell(k, 24, 44, 21, 20, lambda x, y, dx, dy: None if y > 45 else ("muschio_scuro" if dx > 0.5 else ("felce" if (x * 3 + y) % 7 == 0 else "muschio")))
    ell(k, 24, 40, 8, 9, lambda x, y, dx, dy: None if y > 45 else ("humus" if dx * dx + dy * dy < 0.6 else "corteccia"))
    for y in range(32, 46):
        for x in (20, 24, 28):
            if (x, y) in k and k[(x, y)] == "humus":
                k[(x, y)] = "corteccia"
    k[(26, 40)] = "miele"
    for i, part in enumerate((d, l, b, t, k, *[fn() for fn in WINTER_UPGRADES])):
        img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        for (x, y), c in part.items():
            if 0 <= x < W and 0 <= y < W:
                img.putpixel((x, y), C[c])
        sheet.paste(add_outline(img), (i * W, 0))
    return sheet


def mycelium_node():
    """Nodo del Micelio: ceppetto con un fascio di fili luminosi che scendono nel terreno. 48x48."""
    W = 48
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    p = {}
    for y in range(30, 44):  # radici e fili nel terreno
        for k in range(6):
            x = int(24 + math.sin(y / 3.0 + k) * (4 + k * 3))
            if 0 <= x < W:
                p[(x, y)] = "lichene" if (y + k) % 3 else "germoglio"
    for y in range(12, 34):  # ceppo
        for x in range(14, 34):
            if ((x - 24) / 10) ** 2 + ((y - 12) / 4) ** 2 >= 1 or y > 12:
                c = "corteccia"
                if x < 17:
                    c = "nocciola"
                elif x > 30:
                    c = "humus"
                p[(x, y)] = c
    for y in range(9, 16):  # anelli del taglio, in cima
        for x in range(14, 34):
            d = ((x - 24) / 10) ** 2 + ((y - 12) / 3.5) ** 2
            if d <= 1:
                p[(x, y)] = "corteccia_chiara" if int(d * 4) % 2 else "biglietto"
    for (x, y) in ((24, 12), (23, 12), (25, 12)):
        p[(x, y)] = "lichene"
    for k in range(5):  # filamenti che salgono e brillano
        x0 = 17 + k * 4
        for y in range(2 + (k % 2) * 3, 10):
            p[(x0 + (y % 2), y)] = "lichene"
        p[(x0, 1 + (k % 2) * 3)] = "lucciola"
    for (x, y), c in p.items():
        if 0 <= x < W and 0 <= y < W:
            img.putpixel((x, y), C[c])
    return add_outline(img)


def fairy_ring():
    """Anello delle fate, il cuore del villaggio: un cerchio d'erba scura con dodici funghetti
    di grandezze diverse (i davanti più grandi), una pietra con la runa del Micelio al centro e
    qualche fiore. 120x120 (5x5 caselle), centrato sulla casella dell'Anello."""
    W = 120
    cx, cy = 60, 62
    rnd = random.Random(77)
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    # prato fitto dentro il cerchio, bordo sfumato a ciuffi
    for y in range(W):
        for x in range(W):
            d = math.hypot((x - cx) / 1.0, (y - cy) / 0.82)
            if d < 50 + rnd.random() * 4:
                c = "muschio"
                if 40 < d < 47:
                    c = "muschio_scuro"  # l'anello d'erba scura dove crescono i funghi
                elif d < 18:
                    c = "felce" if rnd.random() < 0.3 else "muschio"
                elif rnd.random() < 0.12:
                    c = "felce"
                elif rnd.random() < 0.05:
                    c = "muschio_scuro"
                img.putpixel((x, y), C[c])
    # fili d'erba
    for _ in range(70):
        a = rnd.random() * math.tau
        r = rnd.random() * 48
        x, y = int(cx + math.cos(a) * r), int(cy + math.sin(a) * r * 0.82)
        for k in range(rnd.randrange(2, 4)):
            px(img, x, y - k, "germoglio" if k == 0 else "felce")
    # fiorellini
    for _ in range(9):
        a = rnd.random() * math.tau
        r = 22 + rnd.random() * 14
        x, y = int(cx + math.cos(a) * r), int(cy + math.sin(a) * r * 0.82)
        col = rnd.choice(["panna", "rosa_pallido", "lucciola"])
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            px(img, x + dx, y + dy, col)
        px(img, x, y, "miele")
    base = img
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))  # pietra e funghi, con il contorno
    # pietra al centro con la runa
    for y in range(-5, 6):
        for x in range(-9, 10):
            if (x / 9.5) ** 2 + (y / 5.5) ** 2 <= 1:
                c = "topina"
                if y <= -3:
                    c = "lilla_grigio"
                elif y >= 3:
                    c = "prugna_chiara"
                px(img, cx + x, cy + y, c)
    for x, y in ((-4, 0), (-3, -1), (-2, 0), (-1, 1), (0, 0), (1, -1), (2, 0), (3, 1), (4, 0), (0, -2), (0, 2)):
        px(img, cx + x, cy + y, "lichene")
    # funghetti sull'anello, dal fondo al davanti
    caps = []
    for k in range(12):
        a = math.tau * k / 12 + 0.13
        x, y = cx + math.cos(a) * 43, cy + math.sin(a) * 43 * 0.82
        size = 3 + int((math.sin(a) + 1) * 1.6) + (k % 3 == 0)
        caps.append((y, x, size, k))
    caps.sort()
    for y, x, size, k in caps:
        x, y = int(x), int(y)
        red = k % 4 != 1
        cap, shade, dot = ("rosa_canina", "amanita_scura", "panna") if red else ("nocciola", "corteccia", "biglietto")
        stem_h = size + 1
        # ombra
        for dx in range(-size, size + 1):
            px(img, x + dx, y + 1, "muschio_scuro")
        # gambo
        for yy in range(y - stem_h, y + 1):
            for xx in range(x - max(1, size // 3), x + max(1, size // 3) + 1):
                px(img, xx, yy, "panna" if xx < x + 1 else "corteccia_chiara")
        # cappello a cupola
        top = y - stem_h
        for yy in range(top - size, top + 2):
            for xx in range(x - size - 1, x + size + 2):
                if ((xx - x) / (size + 1.5)) ** 2 + ((yy - top - 1) / (size + 0.5)) ** 2 <= 1 and yy <= top + 1:
                    px(img, xx, yy, shade if yy >= top or xx > x + size // 2 else cap)
        px(img, x - size // 2, top - size // 2, dot)
        if size >= 4:
            px(img, x + 1, top - size + 1, dot)
            px(img, x + size // 2 + 1, top - 1, dot)
        px(img, x - size // 2 - 1, top - size // 2 - 1, "corallo")
    return Image.alpha_composite(base, add_outline(img))


def mushroom_house(cap="rosa_canina", shade="amanita_scura", dots="panna"):
    """Casetta-fungo: tetto a cappello con pois, muro di gambo con porta e finestra tonda. 48x48."""
    W = 48
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    p = {}
    for y in range(20, 46):  # muro
        for x in range(12, 36):
            p[(x, y)] = "avena" if x < 31 else "corteccia_chiara"
    for y in range(32, 46):  # porta
        for x in range(20, 28):
            if ((x - 23.5) / 4) ** 2 + ((y - 35) / 4) ** 2 <= 1 or y >= 35:
                p[(x, y)] = "corteccia" if x < 26 else "humus"
    p[(25, 39)] = "miele"
    for y in range(24, 30):  # finestra tonda
        for x in range(28, 34):
            if (x - 30.5) ** 2 + (y - 26.5) ** 2 <= 7:
                p[(x, y)] = "lucciola"
    for y in range(2, 22):  # tetto a cappello
        for x in range(0, 48):
            d = ((x - 24) / 23.5) ** 2 + ((y - 21) / 19) ** 2
            if d <= 1 and y <= 21:
                p[(x, y)] = shade if (y >= 19 or (d > 0.7 and x > 24)) else cap
    for (x, y) in ((12, 10), (22, 6), (32, 9), (18, 15), (37, 15), (8, 17), (27, 13)):
        for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 0), (2, 1)):
            if (x + dx, y + dy) in p and p[(x + dx, y + dy)] == cap:
                p[(x + dx, y + dy)] = dots
    for (x, y), c in p.items():
        if 0 <= x < W and 0 <= y < W:
            img.putpixel((x, y), C[c])
    return add_outline(img)


def burrow_entrance():
    """Ingresso del dungeon: buca tra le radici. 48x48."""
    W = 48
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    for y in range(W):
        for x in range(W):
            d = ((x - 24) / 20) ** 2 + ((y - 28) / 14) ** 2
            if d <= 1:
                img.putpixel((x, y), C["corteccia" if d > 0.6 else ("humus" if d > 0.35 else "inchiostro_profondo")])
    for k in range(4):  # radici ad arco
        for t in range(40):
            a = math.pi * (0.1 + 0.8 * t / 39)
            x = int(24 + math.cos(a) * (22 - k * 2))
            y = int(28 - math.sin(a) * (20 - k * 3))
            if 0 <= x < W and 0 <= y < W and k % 2 == 0:
                img.putpixel((x, y), C["nocciola" if k == 0 else "corteccia"])
    return add_outline(img)


def add_outline(img):
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < img.width and 0 <= yy < img.height and img.getpixel((xx, yy))[3] != 0:
                    out.putpixel((x, y), C["prugna_notte"])
                    break
    return out


def pixels_image(p, w, h):
    """Un disegno {(x, y): colore} in un'immagine w x h, con il contorno."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for (x, y), c in p.items():
        if 0 <= x < w and 0 <= y < h:
            img.putpixel((x, y), C[c])
    return add_outline(img)


def save_portraits(out):
    """Ritratti dei dialoghi: una riga con le espressioni di mushroom_sprites.EXPRESSIONS."""
    from mushroom_sprites import EXPRESSIONS, portrait
    for name, species in SPECIES.items():
        sheet = Image.new("RGBA", (T * len(EXPRESSIONS), T), (0, 0, 0, 0))
        for i, expr in enumerate(EXPRESSIONS):
            sheet.paste(outlined(portrait(species, expr)), (i * T, 0))
        sheet.save(out / f"{name}_volti.png")


def main():
    ui_sprites.main()  # cornici, carta e segni dell'interfaccia (art/ui)
    micelio_sprites.main()  # la terra, i nodi e i segni del Micelio (art/ui)
    tiles = [floor_tile(1), floor_tile(2), floor_tile(3), floor_tile(4, mushroom=True),
             wall_top(5), wall_face(6), stairs_tile(),
             bush_top(7), bush_face(8), meadow_tile(9), meadow_tile(10), meadow_tile(11)]
    for floor_map, wall_map in ((CEPPO_FLOOR, CEPPO_WALL), (TORBA_FLOOR, TORBA_WALL),  # colonne 12-17 e 18-23
                                (GROTTA_FLOOR, GROTTA_WALL), (RADICI_FLOOR, RADICI_WALL),  # 24-29 e 30-35
                                (PRATO_FLOOR, PRATO_WALL), (RUSCELLO_FLOOR, RUSCELLO_WALL),  # 36-41 e 42-47
                                (ORTO_FLOOR, ORTO_WALL), (FAGGIO_FLOOR, FAGGIO_WALL),  # 48-53 e 54-59
                                (CONCA_FLOOR, CONCA_WALL), (LACCI_FLOOR, LACCI_WALL)):  # 60-65 e 66-71
        tiles += [recolor(floor_tile(i), floor_map) for i in (21, 22, 23)]
        tiles += [recolor(floor_tile(24, mushroom=True), floor_map), recolor(wall_top(25), wall_map), recolor(wall_face(26), wall_map)]
    # villaggio d'inverno: cespugli e prato sotto la neve (72-76, come 7-11)
    tiles += [recolor(t, WINTER_BUSH) for t in (bush_top(7), bush_face(8))]
    tiles += [recolor(t, WINTER_GRASS) for t in (meadow_tile(9), meadow_tile(10), meadow_tile(11))]
    atlas = Image.new("RGBA", (T * len(tiles), T), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        atlas.paste(t, (i * T, 0))
    out = ROOT / "art/dungeon"; out.mkdir(parents=True, exist_ok=True)
    atlas.save(out / "tiles.png")

    # personaggi: ogni fungo ha la sua forma (tools/mushroom_sprites.py)
    out = ROOT / "art/characters"; out.mkdir(parents=True, exist_ok=True)
    for name, species in SPECIES.items():
        sheet = Image.new("RGBA", (T * 3, T * 4), (0, 0, 0, 0))
        for row, direction in enumerate(("down", "up", "left", "right")):
            for frame in range(3):
                sheet.paste(outlined(species(direction, frame)), (frame * T, row * T))
        sheet.save(out / f"{name}.png")
    save_portraits(out)

    for name, fn in (("lumachino", snail_pixels), ("coleottero", beetle_pixels), ("ragnetto", spider_pixels),
                     ("lombrico", worm_pixels), ("muffina", mold_pixels), ("cervo_volante", stag_pixels),
                     ("madre_muffa", mother_mold_pixels), ("formica", ant_pixels),
                     ("capitana_formica", lambda f: ant_pixels(f, "amanita_scura", "ruggine", crown=True)),
                     ("millepiedi", millipede_pixels), ("tarlo", larva_pixels),
                     ("tarlo_antico", lambda f: larva_pixels(f, "corteccia_chiara", "topina", "corteccia", spots="prugna_chiara")),
                     ("rana", frog_pixels), ("zanzara", mosquito_pixels), ("sanguisuga", leech_pixels),
                     ("rospo_grigio", lambda f: frog_pixels(f, "topina", "prugna_chiara", "lilla_grigio", warts="prugna", eye="corallo")),
                     ("grigiore", gray_heart_pixels), ("lucciola_selvatica", firefly_pixels), ("falena", moth_pixels),
                     ("falena_regina", lambda f: moth_pixels(f, "prugna", "lilla_grigio", "lucciola", big=True)),
                     ("tritone", newt_pixels), ("talpa", mole_pixels),
                     ("talpa_anziana", lambda f: mole_pixels(f, "prugna", "prugna_chiara", "rosa_pallido", old=True)),
                     ("radice_grigia", root_pixels), ("radice_madre", lambda f: root_pixels(f, "lilla_grigio", "prugna_chiara", "panna", mother=True)),
                     ("cavalletta", grasshopper_pixels), ("bombo", bumblebee_pixels), ("mantide", mantis_pixels),
                     ("gerride", strider_pixels), ("girino", tadpole_pixels), ("ditisco", diving_beetle_pixels),
                     ("gambero_grigio", crayfish_pixels),
                     ("scarabeo_dorato", golden_beetle_pixels), ("lumaca_opalina", opal_snail_pixels), *WINTER_ENEMIES.items()):
        sheet = Image.new("RGBA", (T * 2, T), (0, 0, 0, 0))
        for frame in range(2):
            sheet.paste(outlined(fn(frame)), (frame * T, 0))
        sheet.save(out / f"{name}.png")
    # guardiani che dopo la storia vivono al villaggio: lo stesso disegno sul foglio dei personaggi
    for name in ("grillotalpa", "ghiandaia"):
        sheet = Image.new("RGBA", (T * 3, T * 4), (0, 0, 0, 0))
        for row in range(4):
            for frame in range(3):
                pose = outlined(WINTER_ENEMIES[name](1 if frame == 2 else 0))
                sheet.paste(pose.transpose(Image.FLIP_LEFT_RIGHT) if row == 3 else pose, (frame * T, row * T))
        sheet.save(out / f"{name}_amico.png")
    # icone degli oggetti, ombreggiate con la luce dall'alto a sinistra (tools/item_sprites.py)
    icons = [fn() for fn in ITEM_ICONS]
    sheet = Image.new("RGBA", (T * len(icons), T), (0, 0, 0, 0))
    for i, p in enumerate(icons):
        sheet.paste(outlined(p), (i * T, 0))
    out = ROOT / "art/items"; out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / "items.png")
    # equipaggiamento (tools/gear_sprites.py)
    from gear_sprites import save_sheet as save_gear
    save_gear(out / "gear.png")

    # effetti di battaglia (tools/fx_sprites.py): una riga per effetto, 4 fotogrammi
    fx = Image.new("RGBA", (FX_SIZE * FX_FRAMES, FX_SIZE * len(FX_ROWS)), (0, 0, 0, 0))
    for row, (_, fn) in enumerate(FX_ROWS):
        for frame in range(FX_FRAMES):
            for (x, y), c in fn(frame).items():
                if 0 <= x < FX_SIZE and 0 <= y < FX_SIZE:
                    fx.putpixel((frame * FX_SIZE + x, row * FX_SIZE + y), C[c])
    out = ROOT / "art/fx"; out.mkdir(parents=True, exist_ok=True)
    fx.save(out / "fx.png")

    # cose speciali dei dungeon (FloorFeatures): radici grigie, scrigno chiuso e aperto, fonte
    feats = [outlined(gray_roots_tile()), outlined(chest_pixels()), outlined(chest_pixels(True)), outlined(spring_pixels()),
             # stanza d'ambra (colonne 4-7) e trappole (8-13: vescia, urlatore, buca; poi le stesse scattate)
             outlined(resin_door_pixels()), outlined(amber_key_pixels()), outlined(amber_chest_pixels()), outlined(amber_chest_pixels(True)),
             outlined(trap_puff_pixels()), outlined(trap_shrieker_pixels()), outlined(trap_hole_pixels()),
             outlined(trap_puff_pixels(True)), outlined(trap_shrieker_pixels(True)), outlined(trap_hole_pixels(True)),
             # trappole della seconda parte: ramo, ghiaccio, neve, laccio (14-17) e le stesse scattate (18-21)
             *[outlined(fn()) for fn in WINTER_TRAPS], *[outlined(fn(True)) for fn in WINTER_TRAPS]]
    sheet = Image.new("RGBA", (T * len(feats), T), (0, 0, 0, 0))
    for i, f in enumerate(feats):
        sheet.paste(f, (i * T, 0))
    sheet.save(ROOT / "art/dungeon/features.png")

    decos = deco_tiles()
    sheet = Image.new("RGBA", (T * len(decos), T), (0, 0, 0, 0))
    for i, d in enumerate(decos):
        sheet.paste(d, (i * T, 0))
    sheet.save(ROOT / "art/dungeon/decorations.png")

    out = ROOT / "art/village"; out.mkdir(parents=True, exist_ok=True)
    stump_house().save(out / "bottega.png")
    burrow_entrance().save(out / "ingresso.png")
    mycelium_node().save(out / "nodo.png")
    village_upgrades().save(out / "migliorie.png")
    mushroom_house().save(out / "casa.png")
    fairy_ring().save(out / "anello.png")
    # inverno: neve sui tetti
    for name, img in (("bottega", stump_house()), ("ingresso", burrow_entrance()), ("nodo", mycelium_node()), ("casa", mushroom_house())):
        snow_cap(img, C).save(out / f"{name}_neve.png")
    # il germoglio della Quercia (tre momenti) e la Quercia che cresce, per la scena finale
    sheet = Image.new("RGBA", (48 * 3, 48), (0, 0, 0, 0))
    for i in range(3):
        sheet.paste(pixels_image(sprout(i + 1), 48, 48), (i * 48, 0))
    sheet.save(out / "germoglio.png")
    sheet = Image.new("RGBA", (OAK_W * len(AGES), OAK_H), (0, 0, 0, 0))
    for i in range(len(AGES)):
        tree = pixels_image(oak(i), OAK_W, OAK_H)
        # la terza età si vede solo d'inverno (storia.json, "finale")
        sheet.paste(snow_cap(tree, C, 7) if i == 2 else tree, (i * OAK_W, 0))
    sheet.save(out / "quercia.png")
    ground = [path_tile(31), path_tile(32), path_tile(33), plaza_tile(34), plaza_tile(35)]
    atlas = Image.new("RGBA", (T * len(ground), T), (0, 0, 0, 0))
    for i, t in enumerate(ground):
        atlas.paste(t, (i * T, 0))
    atlas.save(out / "terreno.png")  # sentiero (3 varianti) e piazza (2)
    print("ok")


if __name__ == "__main__":
    main()
