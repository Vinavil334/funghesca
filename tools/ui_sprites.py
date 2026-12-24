#!/usr/bin/env python3
"""I pezzi dell'interfaccia, fatti con le cose del bosco: rami, carta strappata, fette di ceppo,
tavolette, muschio. Ogni pezzo è pixel art come gli sprite e nel gioco si disegna a scala 2
(UiDraw), così i suoi pixel sono grandi quanto quelli della mappa.

Scrive in art/ui/:
- dialogo.png   il foglio dei dialoghi appeso a un ramo (312x62)
- ceppo.png     la fetta di ceppo che incornicia il ritratto (48x48)
- pezzi.png     le cornici che si allungano (caselle di 48x48, angoli da 8 e il mezzo che si ripete): vedi PATCHES
- segni.png     i segni sopra la testa di chi parla (16x16 per fotogramma): vedi EMOTES
- simboli.png   foglia della scelta, freccia, spunta, stellina (8x8): vedi SYMBOLS

Uso: python3 tools/ui_sprites.py   (lo chiama anche make_art.py; serve Pillow)
"""
import math
import random
from pathlib import Path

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
OUTLINE = "prugna_notte"

PATCHES = ["pannello", "foglio", "tavoletta", "fumetto", "tasto", "nastro"]
EMOTES = ["normale", "felice", "arrabbiato", "preoccupato", "sorpreso"]
SYMBOLS = ["foglia", "destra", "giu", "spunta", "stella", "sinistra", "su"]


# ---------------------------------------------------------------- attrezzi

def paint(p, art, x, y, colors):
    """Un disegno a righe di testo: ogni lettera di `colors` è un colore, il resto è trasparente."""
    for j, row in enumerate(art):
        for i, ch in enumerate(row):
            if ch in colors:
                p[(x + i, y + j)] = colors[ch]


def outline(p, color=OUTLINE, corners=False):
    """Un contorno di un pixel attorno a tutto il disegno."""
    near = [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (-1, 1), (1, -1), (-1, -1)] if corners else [])
    for x, y in list(p):
        for dx, dy in near:
            p.setdefault((x + dx, y + dy), color)


def image(p, w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for (x, y), color in p.items():
        if 0 <= x < w and 0 <= y < h:
            img.putpixel((x, y), C[color])
    return img


def wander(rnd, n, low, high, calm=0.6):
    """Un margine irregolare: n valori tra low e high che cambiano di uno alla volta."""
    v, out = rnd.randint(low, high), []
    for _ in range(n):
        if rnd.random() > calm:
            v = max(low, min(high, v + rnd.choice((-1, 1))))
        out.append(v)
    return out


MUSHROOM = ["..rrr..", ".rprrr.", "rrrrprr", "dddddds", "..aab..", "..aab.."]
RED = {"r": "rosa_canina", "p": "panna", "d": "amanita_scura", "s": "amanita_scura", "a": "avena", "b": "corteccia_chiara"}
HONEY = {"r": "miele", "p": "lucciola", "d": "miele_scuro", "s": "ambra", "a": "avena", "b": "corteccia_chiara"}
SMALL = [".rr.", "rprr", "dddd", ".ab."]
LEAF = ["..gg.", ".gll.", "ggld.", "gld..", "d...."]
GREEN = {"g": "felce", "l": "germoglio", "d": "muschio"}
AUTUMN = {"g": "miele_scuro", "l": "miele", "d": "ruggine"}


def moss(p, rnd, x0, x1, y, depth=3):
    """Un cuscino di muschio appoggiato su y, più alto al centro."""
    n = x1 - x0
    for i in range(n):
        top = round(math.sin((i + 0.5) / n * math.pi) * depth + rnd.random() * 0.9)
        for k in range(-1, top):
            color = "muschio" if k < top - 1 else ("felce" if rnd.random() < 0.7 else "germoglio")
            p[(x0 + i, y - k)] = "muschio_scuro" if k < 0 else color


# ---------------------------------------------------------------- il dialogo

def branch(rnd, w, x0, x1, y):
    """Un ramo orizzontale con i nodi: luce sopra, ombra sotto, venature nella corteccia."""
    p = {}
    bend = wander(rnd, w, -1, 1, 0.94)
    fat = wander(rnd, w, 5, 6, 0.9)
    knots = [k for k in range(x0 + 40, x1 - 20, 61)]
    for x in range(x0, x1):
        thick = fat[x] + (1 if any(abs(x - k) < 4 for k in knots) else 0)
        end = min(x - x0, x1 - 1 - x)
        if end < 3:
            thick = max(2, thick - (3 - end))
        top = y + bend[x] - thick // 2
        for k in range(thick):
            color = "nocciola" if k == 0 else "humus" if k == thick - 1 else "corteccia"
            if 0 < k < thick - 1 and (x * 3 + k * 17 + bend[x]) % 13 < 2:
                color = "humus"
            if k == 1 and rnd.random() < 0.25:
                color = "nocciola"
            p[(x, top + k)] = color
    for k in knots:  # il nodo: un occhio più scuro
        for dx, dy, color in ((0, 0, "prugna_notte"), (-1, 0, "humus"), (1, 0, "humus"), (0, -1, "nocciola"), (0, 1, "humus")):
            p[(k + dx, y + dy)] = color
    # le punte tagliate mostrano il legno chiaro
    for x in (x0, x1 - 1):
        for yy in range(y - 1, y + 2):
            if (x, yy) in p:
                p[(x, yy)] = "corteccia_chiara"
    return p


def dialogue():
    """Il foglio dei dialoghi: carta strappata cucita a un ramo, col muschio e i funghetti."""
    rnd = random.Random(41)
    w, h = 312, 62
    paper = {}
    left, right = wander(rnd, h, 7, 8, 0.7), wander(rnd, h, w - 10, w - 9, 0.7)
    bottom = wander(rnd, w, h - 7, h - 5, 0.72)
    for y in range(10, h - 4):
        for x in range(left[y], right[y] + 1):
            if y <= bottom[x]:
                paper[(x, y)] = "biglietto"
    # gli angoli sotto sono consumati
    for cx, side in ((7, 1), (w - 9, -1)):
        for i in range(5):
            for j in range(5 - i):
                paper.pop((cx + side * i, h - 5 - j), None)
    # il bordo della carta è più scuro e sporco, sotto il ramo c'è la sua ombra
    edge = {q for q in paper if any((q[0] + dx, q[1] + dy) not in paper for dx, dy in ((1, 0), (-1, 0), (0, 1)))}
    for q in edge:
        paper[q] = "corteccia_chiara"
    for x, y in list(paper):
        if y < 13:
            paper[(x, y)] = "nocciola"
        elif y == 13 and (x + rnd.randrange(3)) % 3:
            paper[(x, y)] = "corteccia_chiara"
        elif (x, y) not in edge and any((x + dx, y + dy) in edge for dx, dy in ((1, 0), (-1, 0), (0, 1))) and rnd.random() < 0.3:
            paper[(x, y)] = "corteccia_chiara"
    # fibre, rade e solo dove non si scrive
    for _ in range(16):
        x, y = rnd.randrange(60, w - 14), rnd.choice((h - 9, h - 10, h - 11, 15))
        for k in range(rnd.randint(2, 5)):
            if paper.get((x + k, y)) == "biglietto":
                paper[(x + k, y)] = "corteccia_chiara"
    outline(paper, "corteccia")
    p = {}
    for (x, y), color in paper.items():  # ombra a terra
        p.setdefault((x + 1, y + 2), "prugna_notte")
    p.update(paper)
    wood = branch(rnd, w, 2, w - 2, 8)
    outline(wood)
    p.update(wood)
    # la carta è cucita al ramo con lo spago
    for x in (74, 128, 182, 236, 290):
        for y in range(4, 15):
            p[(x + (1 if y > 9 else 0), y)] = "avena" if y % 3 else "corteccia_chiara"
        p[(x - 1, 14)] = p[(x + 2, 14)] = "avena"
        p[(x, 3)] = OUTLINE
    grow = {}
    moss(grow, rnd, 196, 222, 5, 3)
    moss(grow, rnd, 262, 274, 5, 2)
    moss(grow, rnd, 294, 308, 6, 3)
    paint(grow, SMALL, 200, 0, HONEY)
    paint(grow, MUSHROOM, 207, -1, RED)
    paint(grow, SMALL, 298, 0, RED)
    paint(grow, LEAF, 150, 1, GREEN)
    paint(grow, [r[::-1] for r in LEAF], 145, 0, GREEN)
    paint(grow, LEAF, 278, 11, AUTUMN)
    outline(grow)
    p.update(grow)
    # in fondo a destra il muschio sale sulla carta
    low = {}
    moss(low, rnd, 268, 302, h - 6, 3)
    paint(low, SMALL, 288, h - 11, RED)
    outline(low)
    p.update({q: c for q, c in low.items() if q[1] < h})
    return image(p, w, h)


def stump():
    """Una fetta di ceppo con gli anelli: dentro ci sta il ritratto, sull'erba della sera."""
    rnd = random.Random(9)
    n, p = 48, {}
    mid = (n - 1) / 2.0
    for y in range(n):
        for x in range(n):
            dx, dy = abs(x - mid), abs(y - mid)
            a = math.atan2(y - mid, x - mid)
            r = (dx ** 3.2 + dy ** 3.2) ** (1 / 3.2) + 0.5 * math.sin(a * 5 + 1) + 0.35 * math.sin(a * 11)
            if r > 22.6:
                continue
            light = (x - mid) + (y - mid) < -4
            if r > 21.2:
                p[(x, y)] = "nocciola" if light and rnd.random() < 0.8 else "corteccia"
            elif r > 20.2:
                p[(x, y)] = "humus"
            elif r > 18.6:
                p[(x, y)] = "biglietto" if light else "corteccia_chiara"
            elif r > 17.9:
                p[(x, y)] = "nocciola"
            else:
                p[(x, y)] = "muschio_scuro"
    # crepe negli anelli
    for a in (0.4, 2.3, 4.1, 5.4):
        for k in range(4):
            q = (round(mid + math.cos(a) * (18.5 + k * 0.7)), round(mid + math.sin(a) * (18.5 + k * 0.7)))
            if p.get(q) in ("biglietto", "corteccia_chiara"):
                p[q] = "nocciola"
    # dentro: il fondo del bosco, più scuro in alto, erba in basso
    for (x, y), color in list(p.items()):
        if color != "muschio_scuro":
            continue
        if y < 16 or (y < 20 and (x + y) % 2):
            p[(x, y)] = "muschio_profondo"
        elif y > 37 or (y > 35 and (x * 7) % 5 < 2):
            p[(x, y)] = "muschio"
        if y > 35 and rnd.random() < 0.14:
            p[(x, y)] = "felce"
    outline(p)
    grow = {}
    moss(grow, rnd, 2, 17, 44, 4)
    paint(grow, MUSHROOM, 3, 35, HONEY)
    paint(grow, SMALL, 11, 38, HONEY)
    outline(grow)
    p.update(grow)
    return image(p, n, n)


# ---------------------------------------------------------------- cornici che si allungano

N = 48  # lato di un pezzo; gli angoli sono di 8 pixel, il mezzo si ripete


def sheet_of_paper(rnd, cut):
    """Carta coi margini irregolari: `cut` = quanto sono tagliati gli angoli."""
    p = {}
    sides = []
    for _ in range(4):  # strappi solo vicino agli angoli; il mezzo, che si ripete, ondeggia appena
        side = wander(rnd, N, 1, 2, 0.75)
        side[8:N - 8] = [2 if 14 <= k < 26 else 1 for k in range(N - 16)]
        sides.append(side)
    for y in range(N - 1):
        for x in range(N - 1):
            to_edge = (x - sides[0][y], N - 2 - sides[1][y] - x), (y - sides[2][x], N - 2 - sides[3][x] - y)
            dx, dy = min(to_edge[0]), min(to_edge[1])
            if dx >= 0 and dy >= 0 and dx + dy >= cut:
                p[(x, y)] = "biglietto"
    for x, y in list(p):
        if (x, y + 1) not in p or (x + 1, y) not in p:
            p[(x, y)] = "corteccia_chiara"
    outline(p, "corteccia")
    return p


def patch_panel(rnd):
    """Pannello: cornice di corteccia, dentro il buio del sottobosco."""
    p = {}
    for y in range(N):
        for x in range(N):
            d = min(x, y, N - 1 - x, N - 1 - y)
            corner = min(x, N - 1 - x) + min(y, N - 1 - y)
            if corner < 2:
                continue
            if d == 0 or corner == 2 or d == 4:
                color = "prugna_notte"
            elif d == 1:
                color = "nocciola" if min(x, y) == 1 else "corteccia"
            elif d == 2:
                color = "humus" if rnd.random() < 0.18 else "corteccia"
            else:
                color = "inchiostro" if d > 3 else "humus"
            p[(x, y)] = color
    for x in range(6, N - 6):  # muschio cresciuto sul bordo in basso
        if (x * 5) % 13 < 6:
            p[(x, N - 5)] = "muschio_scuro"
            if (x * 5) % 13 < 2:
                p[(x, N - 6)] = "muschio_scuro"
                p[(x, N - 5)] = "muschio"
    return p


def patch_paper(rnd):
    """Foglietto: titoli dei pannelli, bigliettini, targhetta delle azioni."""
    p = sheet_of_paper(rnd, 1)
    shadow = {(x + 1, y + 1): "prugna_notte" for x, y in p}
    shadow.update(p)
    return shadow


def patch_plank(rnd):
    """Tavoletta di legno: cartelli e nome di chi parla."""
    p = {}
    for y in range(1, N - 1):
        for x in range(1, N - 1):
            if min(x - 1, N - 2 - x) + min(y - 1, N - 2 - y) >= 1:
                p[(x, y)] = "corteccia"
    for x, y in list(p):
        if (x, y - 1) not in p:
            p[(x, y)] = "nocciola"
        elif (x, y + 1) not in p or (x + 1, y) not in p:
            p[(x, y)] = "humus"
    for y in range(4, N - 4, 5):  # venature
        x = rnd.randrange(5, 14)
        while x < N - 8:
            for k in range(rnd.randint(3, 6)):
                p[(x + k, y)] = "humus"
            x += rnd.randint(20, 30)
    for x in (3, N - 4):  # i chiodi
        p[(x, 3)] = "corteccia_chiara"
    outline(p)
    return p


def patch_bubble(rnd):
    """Fumetto: carta con gli angoli tondi."""
    p = sheet_of_paper(rnd, 3)
    shadow = {(x, y + 1): "prugna_notte" for x, y in p}
    shadow.update(p)
    return shadow


def patch_key(rnd):
    """Tasto: un tassello di legno, bordo chiaro sopra e spessore sotto. Si disegna a scala 1."""
    p = {}
    for y in range(N):
        for x in range(N):
            if min(x, N - 1 - x) + min(y, N - 1 - y) < 1:
                continue
            edge = x in (0, N - 1) or y in (0, N - 1)
            p[(x, y)] = "prugna_notte" if edge else "nocciola" if y == 1 else "humus" if y >= N - 3 else "corteccia"
    return p


def patch_ribbon(rnd):
    """Striscia di corteccia scura degli avvisi, strappata ai lati."""
    p = {}
    left, right = wander(rnd, N, 1, 4, 0.35), wander(rnd, N, 1, 4, 0.35)
    for y in range(1, N - 1):
        for x in range(left[y], N - right[y]):
            p[(x, y)] = "inchiostro" if 2 < y < N - 3 else "humus" if (x * 7 + y) % 11 < 4 else "corteccia"
    outline(p)
    return p


# ---------------------------------------------------------------- segni e simboli

BUBBLE = ["..#########..", ".#aaaaaaaaa#.", "#aaaaaaaaaaa#", "#aaaaaaaaaaa#", "#aaaaaaaaaaa#", "#aaaaaaaaaaa#",
          "#aaaaaaaaaaa#", "#aaaaaaaaaaa#", "#bbbbbbbbbbb#", ".####bbb####.", "....#bb#.....", "....#b#......", ".....#......."]
SIGNS = {
    "felice": [["...m...", "..mlm..", "mmlllmm", ".mlllm.", ".mm.mm."], [".......", "...m...", "..mlm..", ".mlllm.", "..m.m.."]],
    "arrabbiato": [["r.r.r.r", ".r...r.", ".......", ".r...r.", "r.r.r.r"], ["..r.r..", "rr...rr", ".......", "rr...rr", "..r.r.."]],
    "preoccupato": [["...s...", "..sws..", "..sss..", "...s...", "......."], [".......", "...s...", "..sws..", "..sss..", "...s..."]],
    "sorpreso": [["..rr...", "..rr...", "..rr...", ".......", "..rr..."], ["..rr...", "..rr...", "..rr...", ".......", "..rr..."]],
}


def emotes():
    """Una riga per espressione, tre fotogrammi."""
    img = Image.new("RGBA", (48, 16 * len(EMOTES)), (0, 0, 0, 0))
    colors = {"m": "miele_scuro", "l": "miele", "r": "rosa_canina", "s": "stagno", "w": "rugiada"}
    for row, name in enumerate(EMOTES):
        for frame in range(3):
            p = {}
            paint(p, BUBBLE, 1, 2, {"#": "corteccia", "a": "biglietto", "b": "corteccia_chiara"})
            if name == "normale":  # tre puntini che si accendono uno alla volta
                for k in range(3):
                    up = 1 if k == frame else 0
                    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                        p[(3 + k * 3 + dx, 6 + dy - up)] = "humus" if up else "nocciola"
            else:
                paint(p, SIGNS[name][frame % 2], 4, 5, colors)
            outline(p)
            img.paste(image(p, 16, 16), (frame * 16, row * 16))
    return img


SYMBOL_ART = {
    "foglia": [".gg.....", "gllgg...", "dgllllg.", "ddggllll", "ddddgg..", ".dd....."],
    "destra": ["x.......", "xx......", "xxx.....", "xxxx....", "xxx.....", "xx......", "x......."],
    "giu": ["xxxxxxx.", ".xxxxx..", "..xxx...", "...x...."],
    "spunta": ["......xx", ".....xx.", "x...xx..", "xx.xx...", ".xxx....", "..x....."],
    "stella": ["...x....", "...x....", "..xxx...", "xxxxxxx.", "..xxx...", "...x....", "...x...."],
    "sinistra": ["...x....", "..xx....", ".xxx....", "xxxx....", ".xxx....", "..xx....", "...x...."],
    "su": ["...x....", "..xxx...", ".xxxxx..", "xxxxxxx."],
}


def symbols():
    """Simboli bianchi da tingere (la foglia ha già i suoi colori)."""
    img = Image.new("RGBA", (8 * len(SYMBOLS), 8), (0, 0, 0, 0))
    for i, name in enumerate(SYMBOLS):
        cell = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
        for y, row in enumerate(SYMBOL_ART[name]):
            for x, ch in enumerate(row):
                if ch == "x":
                    cell.putpixel((x, y), (255, 255, 255, 255))
                elif ch in "gld":
                    cell.putpixel((x, y), C[{"g": "miele", "l": "lucciola", "d": "miele_scuro"}[ch]])
        img.paste(cell, (i * 8, 0))
    return img


def main():
    out = ROOT / "art/ui"
    out.mkdir(parents=True, exist_ok=True)
    dialogue().save(out / "dialogo.png")
    stump().save(out / "ceppo.png")
    makers = {"pannello": patch_panel, "foglio": patch_paper, "tavoletta": patch_plank, "fumetto": patch_bubble,
              "tasto": patch_key, "nastro": patch_ribbon}
    sheet = Image.new("RGBA", (N * len(PATCHES), N), (0, 0, 0, 0))
    for i, name in enumerate(PATCHES):
        sheet.paste(image(makers[name](random.Random(i + 5)), N, N), (i * N, 0))
    sheet.save(out / "pezzi.png")
    emotes().save(out / "segni.png")
    symbols().save(out / "simboli.png")


if __name__ == "__main__":
    main()
