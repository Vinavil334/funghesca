#!/usr/bin/env python3
"""Genera la grafica provvisoria del dungeon (tile 24px e funghetto) dalla palette ufficiale.

Uso: python3 tools/make_art.py   (richiede Pillow)
Scrive art/dungeon/tiles.png e art/characters/funghetto.png.
Tutti i colori vengono da art/palette/funghesca.hex: niente colori fuori palette.
Grafica segnaposto ma originale, da sostituire con quella disegnata a mano.
"""
from pathlib import Path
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


def stairs_tile():
    """Ceppo cavo con gradini di radice che scendono al piano di sotto."""
    img = floor_tile(77)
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

def body_pixels(direction, frame):
    """Restituisce {(x, y): colore} del funghetto 24x24, senza contorno."""
    if direction == "right":
        # il profilo destro è lo specchio di quello sinistro
        return {(T - 1 - x, y): c for (x, y), c in body_pixels("left", frame).items()}
    p = {}
    bob = 1 if frame != 0 else 0
    cx = 11.5
    # cappello: semiellisse con orlo
    for y in range(3, 13):
        for x in range(T):
            dx, dy = (x - cx) / 10.5, (y - 11.5) / 8.5
            if dx * dx + dy * dy <= 1 and y <= 11:
                color = "rosa_canina"
                if y >= 10:
                    color = "amanita_scura"
                elif dx * dx + dy * dy > 0.72 and dx > 0:
                    color = "amanita_scura"
                elif dx < -0.3 and dy < -0.45:
                    color = "corallo"
                p[(x, y + bob)] = color
    dots = {"down": [(6, 6), (13, 5), (17, 8), (9, 9)],
            "up": [(8, 5), (14, 7), (5, 9), (11, 9), (17, 6)],
            "left": [(5, 7), (11, 5), (15, 8)]}[direction]
    for (x, y) in dots:
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            if (x + dx, y + dy + bob) in p:
                p[(x + dx, y + dy + bob)] = "panna"
    # gambo
    x0, x1 = 8, 15
    for y in range(12, 20):
        for x in range(x0, x1 + 1):
            color = "avena"
            if x == x1:
                color = "corteccia_chiara"
            p[(x, y + bob)] = color
    # faccia
    if direction == "down":
        for ex in (10, 13):
            p[(ex, 14 + bob)] = "prugna_notte"; p[(ex, 15 + bob)] = "prugna_notte"
        p[(9, 17 + bob)] = "rosa_pallido"; p[(14, 17 + bob)] = "rosa_pallido"
    elif direction == "left":
        p[(9, 14 + bob)] = "prugna_notte"; p[(9, 15 + bob)] = "prugna_notte"
        p[(10, 17 + bob)] = "rosa_pallido"
    # piedini: si alternano nei fotogrammi di camminata
    left_up = frame == 1
    right_up = frame == 2
    feet = [((8, 10), 0 if left_up else 1), ((13, 15), 0 if right_up else 1)]
    for (fx0, fx1), down in feet:
        for x in range(fx0, fx1 + 1):
            p[(x, 20 + down)] = "nocciola"
            p[(x, 19 + down)] = "nocciola"
    return p


def sprite(direction, frame):
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    p = body_pixels(direction, frame)
    for (x, y), color in p.items():
        px(img, x, y, color)
    # contorno automatico in prugna notte: ogni pixel vuoto accanto al corpo
    for y in range(T):
        for x in range(T):
            if (x, y) in p:
                continue
            if any((x + dx, y + dy) in p for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px(img, x, y, "prugna_notte")
    return img


def main():
    tiles = [floor_tile(1), floor_tile(2), floor_tile(3), floor_tile(4, mushroom=True),
             wall_top(5), wall_face(6), stairs_tile()]
    atlas = Image.new("RGBA", (T * len(tiles), T), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        atlas.paste(t, (i * T, 0))
    out = ROOT / "art/dungeon"; out.mkdir(parents=True, exist_ok=True)
    atlas.save(out / "tiles.png")

    sheet = Image.new("RGBA", (T * 3, T * 4), (0, 0, 0, 0))
    for row, direction in enumerate(("down", "up", "left", "right")):
        for frame in range(3):
            sheet.paste(sprite(direction, frame), (frame * T, row * T))
    out = ROOT / "art/characters"; out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / "funghetto.png")
    print("ok")


if __name__ == "__main__":
    main()
