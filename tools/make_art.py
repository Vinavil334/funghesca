#!/usr/bin/env python3
"""Genera la grafica provvisoria del dungeon (tile 24px e funghetto) dalla palette ufficiale.

Uso: python3 tools/make_art.py   (richiede Pillow)
Scrive art/dungeon/tiles.png e art/characters/funghetto.png.
Tutti i colori vengono da art/palette/funghesca.hex: niente colori fuori palette.
Grafica segnaposto ma originale, da sostituire con quella disegnata a mano.
"""
from pathlib import Path
import math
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

AMANITA = {"cap": "rosa_canina", "shade": "amanita_scura", "light": "corallo", "dots": "panna"}
PORCINO = {"cap": "corteccia", "shade": "humus", "light": "nocciola", "dots": None}


def body_pixels(direction, frame, look=AMANITA):
    """Restituisce {(x, y): colore} del funghetto 24x24, senza contorno."""
    if direction == "right":
        # il profilo destro è lo specchio di quello sinistro
        return {(T - 1 - x, y): c for (x, y), c in body_pixels("left", frame, look).items()}
    p = {}
    bob = 1 if frame != 0 else 0
    cx = 11.5
    # cappello: semiellisse con orlo
    for y in range(3, 13):
        for x in range(T):
            dx, dy = (x - cx) / 10.5, (y - 11.5) / 8.5
            if dx * dx + dy * dy <= 1 and y <= 11:
                color = look["cap"]
                if y >= 10:
                    color = look["shade"]
                elif dx * dx + dy * dy > 0.72 and dx > 0:
                    color = look["shade"]
                elif dx < -0.3 and dy < -0.45:
                    color = look["light"]
                p[(x, y + bob)] = color
    dots = {"down": [(6, 6), (13, 5), (17, 8), (9, 9)],
            "up": [(8, 5), (14, 7), (5, 9), (11, 9), (17, 6)],
            "left": [(5, 7), (11, 5), (15, 8)]}[direction]
    if look["dots"] is None:
        dots = []
    for (x, y) in dots:
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            if (x + dx, y + dy + bob) in p:
                p[(x + dx, y + dy + bob)] = look["dots"]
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


# ---------------------------------------------------------------- oggetti (icone 24x24, disegno al centro)

def drop_pixels(main, light, dark):
    """Goccia: punta in alto, pancia tonda."""
    p = {}
    for y in range(5, 20):
        for x in range(4, 20):
            dx, dy = (x - 11.5) / 6, (y - 14) / 5.5
            tip = y < 11 and abs(x - 11.5) <= (y - 5) * 0.6
            if dx * dx + dy * dy <= 1 or tip:
                p[(x, y)] = main
                if dx > 0.35 and dy > -0.2:
                    p[(x, y)] = dark
    for (x, y) in ((9, 12), (9, 13), (10, 11), (9, 14)):
        p[(x, y)] = light
    return p


def seed_pixels():
    p = {}
    for y in range(7, 19):
        for x in range(6, 18):
            dx, dy = (x - 11.5) / 5, (y - 13) / 6
            if dx * dx + dy * dy <= 1:
                p[(x, y)] = "nocciola" if dx < 0.3 else "corteccia"
    for y in range(8, 18):
        p[(11, y)] = "humus"
    for (x, y) in ((16, 4), (18, 6), (15, 3), (19, 4)):
        p[(x, y)] = "lucciola"
    p[(17, 5)] = "miele"
    return p


def moss_pixels():
    p = {}
    for y in range(10, 19):
        for x in range(4, 20):
            dx, dy = (x - 11.5) / 8, (y - 17) / 7
            if dx * dx + dy * dy <= 1 and y <= 18:
                p[(x, y)] = "felce" if (x + y) % 3 else "germoglio"
                if y >= 16:
                    p[(x, y)] = "muschio"
    for x in (6, 10, 14, 17):
        p[(x, 9 + x % 2)] = "germoglio"
    return p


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

    sheet = Image.new("RGBA", (T * 3, T * 4), (0, 0, 0, 0))
    for row, direction in enumerate(("down", "up", "left", "right")):
        for frame in range(3):
            sheet.paste(sprite(direction, frame, PORCINO), (frame * T, row * T))
    sheet.save(out / "porcino.png")

    for name, fn in (("lumachino", snail_pixels), ("coleottero", beetle_pixels)):
        sheet = Image.new("RGBA", (T * 2, T), (0, 0, 0, 0))
        for frame in range(2):
            sheet.paste(outlined(fn(frame)), (frame * T, 0))
        sheet.save(out / f"{name}.png")
    icons = [drop_pixels("rugiada", "panna", "stagno"), drop_pixels("miele", "lucciola", "miele_scuro"),
             seed_pixels(), moss_pixels()]
    sheet = Image.new("RGBA", (T * len(icons), T), (0, 0, 0, 0))
    for i, p in enumerate(icons):
        sheet.paste(outlined(p), (i * T, 0))
    out = ROOT / "art/items"; out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / "items.png")
    print("ok")


if __name__ == "__main__":
    main()
