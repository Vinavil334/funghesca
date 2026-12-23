#!/usr/bin/env python3
"""Icona del gioco e immagine di avvio (boot splash) dagli sprite degli eroi.

Uso: python3 tools/make_icon.py   (dopo tools/make_art.py; richiede Pillow)
Scrive art/icon/icon.png (256px, icona della finestra), art/icon/icon.ico (Windows, più misure)
e art/icon/splash.png (640x360, la schermata che si vede mentre il gioco si avvia).
Solo colori della palette ufficiale.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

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


def frame(name, row=0, col=0):
    sheet = Image.open(ROOT / f"art/characters/{name}.png").convert("RGBA")
    return sheet.crop((col * T, row * T, col * T + T, row * T + T))


def icon_base():
    """32x32: tondo di sottobosco con l'Amanita al centro e due funghetti di muschio."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, 31, 31), fill=C["prugna_notte"])
    d.ellipse((1, 1, 30, 30), fill=C["muschio_profondo"])
    d.ellipse((2, 2, 29, 29), fill=C["muschio_scuro"])
    d.ellipse((4, 18, 27, 29), fill=C["muschio"])  # prato sotto i piedi
    for (x, y) in ((7, 22), (24, 21), (12, 26), (20, 25), (5, 13), (26, 10)):
        img.putpixel((x, y), C["germoglio"])
    for (x, y) in ((8, 6), (23, 5), (27, 16)):  # lucciole
        img.putpixel((x, y), C["lucciola"])
    hero = frame("funghetto")
    img.alpha_composite(hero, (4, 3))
    return img


def make_icon(out):
    base = icon_base()
    big = base.resize((256, 256), Image.NEAREST)
    big.save(out / "icon.png")
    big.save(out / "icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])


def make_splash(out):
    """320x180 disegnati a pixel e ingranditi 2x: titolo, tre eroi sul sentiero, lucciole."""
    W, H = 320, 180
    img = Image.new("RGBA", (W, H), C["inchiostro_profondo"])
    d = ImageDraw.Draw(img)
    d.rectangle((0, 128, W, H), fill=C["muschio_profondo"])
    d.rectangle((0, 128, W, 129), fill=C["muschio_scuro"])
    d.rectangle((0, 140, W, 150), fill=C["humus"])  # sentiero
    d.rectangle((0, 140, W, 140), fill=C["corteccia"])
    for i, (x, y) in enumerate(((30, 30), (60, 90), (110, 20), (200, 40), (260, 95), (290, 25), (160, 105), (240, 15))):
        img.putpixel((x, y), C["lucciola" if i % 2 else "miele"])
    font = ImageFont.truetype(str(ROOT / "art/fonts/Sottobosco.ttf"), 48)
    title = "Funghesca"
    box = d.textbbox((0, 0), title, font=font)
    tx = (W - (box[2] - box[0])) // 2
    d.text((tx + 1, 42 + 2), title, font=font, fill=C["prugna"])
    d.text((tx, 42), title, font=font, fill=C["miele"])
    small = ImageFont.truetype(str(ROOT / "art/fonts/SottoboscoPiccolo.ttf"), 16)
    sub = "un gioco di funghi e sottobosco"
    box = d.textbbox((0, 0), sub, font=small)
    d.text(((W - (box[2] - box[0])) // 2, 88), sub, font=small, fill=C["lilla_grigio"])
    for k, name in enumerate(("ovolo", "porcino", "funghetto")):
        img.alpha_composite(frame(name, row=3, col=k % 3), (120 + k * 28, 120))
    # la scritta è antialiasata: riportiamo ogni pixel al colore di palette più vicino
    pal = list(C.values())
    px = img.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            px[x, y] = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
    img.resize((W * 2, H * 2), Image.NEAREST).save(out / "splash.png")


def main():
    out = ROOT / "art/icon"
    out.mkdir(parents=True, exist_ok=True)
    make_icon(out)
    make_splash(out)
    print("ok")


if __name__ == "__main__":
    main()
