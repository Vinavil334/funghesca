#!/usr/bin/env python3
"""Genera la grafica provvisoria del dungeon (tile 24px e funghetto) dalla palette ufficiale.

Uso: python3 tools/make_art.py   (richiede Pillow)
Mette insieme i disegni degli altri file di tools/ e scrive i fogli in art/.
Tutti i colori vengono da art/palette/funghesca.hex: niente colori fuori palette.
Grafica segnaposto ma originale, da sostituire con quella disegnata a mano.
"""
from pathlib import Path
import math

from mushroom_sprites import SPECIES
from item_sprites import ICONS as ITEM_ICONS
from forest_sprites import ENEMIES as FOREST_ENEMIES
from winter_sprites import ENEMIES as WINTER_ENEMIES
from season_sprites import (AGES, KEEPSAKES, OAK_H, OAK_W, TRAPS as WINTER_TRAPS, UPGRADES as WINTER_UPGRADES, oak, snow_cap, sprout)
from terrain_tiles import atlas as terrain_atlas, village_ground
import ui_sprites
import micelio_sprites
from battle_sprites import save_all as save_battle_scenes
from place_sprites import sheet as place_sheet
from guardian_sprites import save_sheet as save_guardian_sheet
from village_sprites import burrow_entrance, mushroom_house, mycelium_node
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

def stairs_tile():
    """Ceppo cavo con gradini di radice che scendono al piano di sotto (sotto si vede il pavimento
    del dungeon, lo disegna FloorView)."""
    p = {}
    for y in range(T):
        for x in range(T):
            d = ((x - 11.5) / 10.5) ** 2 + ((y - 11) / 8.5) ** 2
            if d <= 1:  # il legno tagliato, con gli anelli
                p[(x, y)] = "corteccia_chiara" if d > 0.86 and y < 11 else "nocciola" if d > 0.72 else "corteccia"
            elif ((x - 11.5) / 10.5) ** 2 + ((y - 14) / 8.5) ** 2 <= 1:  # il fianco di corteccia
                p[(x, y)] = "humus" if x % 4 == 1 else "corteccia"
            hole = ((x - 11.5) / 7.6) ** 2 + ((y - 11) / 5.8) ** 2
            if hole <= 1:
                p[(x, y)] = "humus" if hole > 0.8 and y < 11 else "inchiostro_profondo"
    for i, (y, x0, x1) in enumerate(((13, 6, 17), (10, 8, 15), (8, 10, 13))):  # gradini, sempre più in ombra
        for x in range(x0, x1 + 1):
            p[(x, y)] = ("nocciola", "corteccia", "humus")[i]
            p[(x, y + 1)] = ("corteccia", "humus", "prugna_notte")[i]
    for (x, y) in ((3, 14), (4, 15), (3, 15), (19, 15), (20, 14), (20, 15), (18, 16)):  # muschio sull'orlo
        p[(x, y)] = "felce" if y == 14 else "muschio"
    return outlined(p)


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


# ---------------------------------------------------------------- nemici (guardano a sinistra); gli altri in forest_sprites e winter_sprites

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
    # pavimenti, pareti e bordi: un blocco per terreno (tools/terrain_tiles.py)
    out = ROOT / "art/dungeon"; out.mkdir(parents=True, exist_ok=True)
    terrain_atlas(C).save(out / "tiles.png")
    save_battle_scenes(ROOT / "art/battle", C)  # sfondi della battaglia classica (tools/battle_sprites.py)

    # personaggi: ogni fungo ha la sua forma (tools/mushroom_sprites.py)
    out = ROOT / "art/characters"; out.mkdir(parents=True, exist_ok=True)
    for name, species in SPECIES.items():
        sheet = Image.new("RGBA", (T * 3, T * 4), (0, 0, 0, 0))
        for row, direction in enumerate(("down", "up", "left", "right")):
            for frame in range(3):
                sheet.paste(outlined(species(direction, frame)), (frame * T, row * T))
        sheet.save(out / f"{name}.png")
    save_portraits(out)

    for name, fn in (("muffina", mold_pixels), ("madre_muffa", mother_mold_pixels), ("formica", ant_pixels),
                     ("capitana_formica", lambda f: ant_pixels(f, "amanita_scura", "ruggine", crown=True)),
                     ("millepiedi", millipede_pixels), ("tarlo", larva_pixels),
                     ("tarlo_antico", lambda f: larva_pixels(f, "corteccia_chiara", "topina", "corteccia", spots="prugna_chiara")),
                     ("grigiore", gray_heart_pixels), ("falena", moth_pixels),
                     ("falena_regina", lambda f: moth_pixels(f, "prugna", "lilla_grigio", "lucciola", big=True)),
                     *FOREST_ENEMIES.items(), *WINTER_ENEMIES.items()):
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
             *[outlined(fn()) for fn in WINTER_TRAPS], *[outlined(fn(True)) for fn in WINTER_TRAPS],
             stairs_tile(),  # 22: la scala
             # le cose dei luoghi (tools/place_sprites.py, dalla 23)
             *[outlined(p) for p in place_sheet()]]
    sheet = Image.new("RGBA", (T * len(feats), T), (0, 0, 0, 0))
    for i, f in enumerate(feats):
        sheet.paste(f, (i * T, 0))
    sheet.save(ROOT / "art/dungeon/features.png")
    # muffa, bolle e radici dei guardiani (tools/guardian_sprites.py)
    save_guardian_sheet(ROOT / "art/dungeon/guardians.png", C)

    decos = deco_tiles()
    sheet = Image.new("RGBA", (T * len(decos), T), (0, 0, 0, 0))
    for i, d in enumerate(decos):
        sheet.paste(d, (i * T, 0))
    sheet.save(ROOT / "art/dungeon/decorations.png")

    out = ROOT / "art/village"; out.mkdir(parents=True, exist_ok=True)
    stump_house().save(out / "bottega.png")
    burrow, node, house = (pixels_image(fn(), 48, 48) for fn in (burrow_entrance, mycelium_node, mushroom_house))
    burrow.save(out / "ingresso.png")
    node.save(out / "nodo.png")
    village_upgrades().save(out / "migliorie.png")
    house.save(out / "casa.png")
    fairy_ring().save(out / "anello.png")
    # inverno: neve sui tetti
    for name, img in (("bottega", stump_house()), ("ingresso", burrow), ("nodo", node), ("casa", house)):
        snow_cap(img, C).save(out / f"{name}_neve.png")
    # il germoglio della Quercia (tre momenti) e la Quercia che cresce, per la scena finale
    sheet = Image.new("RGBA", (48 * 3, 48), (0, 0, 0, 0))
    for i in range(3):
        sheet.paste(pixels_image(sprout(i + 1), 48, 48), (i * 48, 0))
    sheet.save(out / "germoglio.png")
    # quello che si lascia accanto al germoglio: sopra nuovo, sotto dopo tanti anni
    sheet = Image.new("RGBA", (48 * len(KEEPSAKES), 96), (0, 0, 0, 0))
    for i, thing in enumerate(KEEPSAKES):
        for row in range(2):
            sheet.paste(pixels_image(thing(row == 1), 48, 48), (i * 48, row * 48))
    sheet.save(out / "accanto.png")
    sheet = Image.new("RGBA", (OAK_W * len(AGES), OAK_H), (0, 0, 0, 0))
    for i in range(len(AGES)):
        tree = pixels_image(oak(i), OAK_W, OAK_H)
        # la terza età si vede solo d'inverno (storia.json, "finale")
        sheet.paste(snow_cap(tree, C, 7) if i == 2 else tree, (i * OAK_W, 0))
    sheet.save(out / "quercia.png")
    village_ground(C).save(out / "terreno.png")  # la toppa del sentiero e quella della piazza
    print("ok")


if __name__ == "__main__":
    main()
