"""La grafica del Micelio (scripts/ui/micelio_panel.gd): la terra in sezione, i nodi e i loro segni.

    python3 tools/micelio_sprites.py   # rifà art/ui/micelio_terra.png, _nodi.png e _segni.png

- terra: l'erba in alto dove stanno i funghi, poi il terreno a strati fino in fondo, con sassi,
  radichette, gallerie e un paio di abitanti;
- nodi: per ogni colore dei fili (COLORS, una riga ciascuno) un nodulo da abilità e uno più piccolo
  da passivo; nella prima riga quelli ancora chiusi, nell'ultima il cuore (chiuso e aperto);
- segni: disegnini 11x11 bianchi, colorati dal gioco (nell'ordine di SIGNS).
"""
import math
import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art/ui"
W, H = 392, 292
GROUND = 42  # riga dell'erba

# colore del filo -> (scuro, base, chiaro); l'ordine è quello delle righe del foglio (vedi MicelioArt)
COLORS = [
    ("ROSA_CANINA", "amanita_scura", "rosa_canina", "corallo"),
    ("FELCE", "muschio", "felce", "germoglio"),
    ("MIELE", "miele_scuro", "miele", "lucciola"),
    ("CORTECCIA_CHIARA", "nocciola", "corteccia_chiara", "avena"),
    ("NOCCIOLA", "corteccia", "nocciola", "corteccia_chiara"),
    ("LICHENE", "germoglio", "lichene", "panna"),
    ("MIELE_SCURO", "ambra", "miele_scuro", "miele"),
    ("RUGIADA", "stagno", "rugiada", "lichene"),
    ("LUCCIOLA", "miele_scuro", "lucciola", "panna"),
    ("CORALLO", "rosa_canina", "corallo", "rosa_pallido"),
    ("BIGLIETTO", "nocciola", "biglietto", "panna"),
    ("LILLA_GRIGIO", "prugna_chiara", "lilla_grigio", "avena"),
]

SIGNS = {
    "fendente": """
.........##
........###
.......###.
......###..
.....###...
#...###....
##.###.....
.####......
..##.......
.####......
##..##.....""",
    "colpi": """
#...#...#..
##..##..##.
.##..##..##
..#...#...#
...........
#...#...#..
##..##..##.
.##..##..##
..#...#...#
...........
...........""",
    "veleno": """
.....#.....
.....#.....
....###....
...#####...
..#######..
..##.#.##..
..##.#.##..
..#######..
...#####...
....#.#....
...........""",
    "spore": """
.....#.....
.#.......#.
....###....
...#####...
#..#####..#
...#####...
....###....
.#.......#.
.....#.....
..#.....#..
...........""",
    "fuoco": """
.....#.....
.....##....
....###....
..#.####...
..#######..
.####.####.
.###...###.
.###...###.
..##...##..
...#####...
...........""",
    "terra": """
...........
.....#.....
....###....
...##.##...
...#...#.#.
..##...###.
.##.....###
##.......##
###########
.#..#..#.#.
...#....#..""",
    "scudo": """
...........
...#####...
.#########.
###########
##..###..##
###########
...........
....###....
....###....
....###....
...........""",
    "cura": """
...........
.##.....##.
####...####
#####.#####
###########
###########
.#########.
..#######..
...#####...
....###....
.....#.....""",
    "linfa": """
.....#.....
.....#.....
....###....
....###....
...#####...
..#.#####..
..#.#####..
..##.####..
...#####...
....###....
...........""",
    "fretta": """
...........
##...##....
.##...##...
..##...##..
...##...##.
....##...##
...##...##.
..##...##..
.##...##...
##...##....
...........""",
    "lento": """
...........
...#####...
..#.....#..
.#..###..#.
.#.#...#.#.
.#.#.#.#.#.
.#.#..##.#.
.#..#....#.
..#..####.#
#..########
.########..""",
    "luce": """
.....#.....
.#...#...#.
..#.....#..
....###....
...#####...
##.#####.##
...#####...
....###....
..#.....#..
.#...#...#.
.....#.....""",
    "forza": """
.....#.....
....###....
...#####...
..#######..
.####.####.
###..#..###
#...###...#
...#####...
..###.###..
.###...###.
.#.......#.""",
    "bersaglio": """
....###....
..##...##..
.#.......#.
.#..###..#.
#..#####..#
#..#####..#
#..#####..#
.#..###..#.
.#.......#.
..##...##..
....###....""",
    "corpo": """
...#####...
.#########.
###.####.##
###########
###########
...#...#...
...#...#...
...#...#...
..##...##..
..#######..
...........""",
}


def palette():
    names = [n.lower() for n in """INCHIOSTRO_PROFONDO PRUGNA_NOTTE INCHIOSTRO PRUGNA PRUGNA_CHIARA TOPINA LILLA_GRIGIO
CORTECCIA_CHIARA AVENA PANNA MUSCHIO_PROFONDO MUSCHIO_SCURO MUSCHIO FELCE GERMOGLIO LICHENE RUGGINE AMANITA_SCURA
ROSA_CANINA CORALLO ROSA_PALLIDO AMBRA MIELE_SCURO MIELE LUCCIOLA HUMUS CORTECCIA NOCCIOLA BIGLIETTO STAGNO_NOTTE
STAGNO RUGIADA""".split()]
    # i nomi e i colori come in scripts/autoload/palette.gd
    import re
    text = (ROOT / "scripts/autoload/palette.gd").read_text(encoding="utf-8")
    found = {n.lower(): h for n, h in re.findall(r"const (\w+) := Color\(\"#([0-9a-f]{6})\"\)", text)}
    return {n: tuple(int(found[n][k:k + 2], 16) for k in (0, 2, 4)) + (255,) for n in names}


C = palette()


def noise(rng, step):
    """Rumore morbido 2D: griglia casuale con interpolazione."""
    gw, gh = W // step + 3, H // step + 3
    grid = [[rng.random() for _ in range(gw)] for _ in range(gh)]

    def at(x, y):
        fx, fy = x / step, y / step
        ix, iy = int(fx), int(fy)
        tx, ty = fx - ix, fy - iy
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = grid[iy][ix] * (1 - tx) + grid[iy][ix + 1] * tx
        b = grid[iy + 1][ix] * (1 - tx) + grid[iy + 1][ix + 1] * tx
        return a * (1 - ty) + b * ty
    return at


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def soil():
    rng = random.Random(41)
    img = Image.new("RGBA", (W, H))
    px = img.load()
    wide, fine = noise(rng, 26), noise(rng, 7)
    # aria: sottobosco scuro con qualche tronco lontano
    trunks = [(rng.randrange(W), rng.randint(6, 15)) for _ in range(13)]
    for y in range(H):
        for x in range(W):
            if y < GROUND:
                far = any(abs(x - t - math.sin(y / 9 + t) * 1.5) < w / 2 for t, w in trunks)
                px[x, y] = C["muschio_profondo"] if far and y > 0 else C["inchiostro"]
                if y > GROUND - 12 + 5 * wide(x, 3) and (x * 7 + y * 3) % 5 < 3:
                    px[x, y] = C["muschio_profondo"]
                continue
            depth = (y - GROUND) / (H - GROUND)
            v = depth * 2.6 + (wide(x, y) - 0.5) * 0.9 + (fine(x, y) - 0.5) * 0.35
            v += (BAYER[y % 4][x % 4] / 16 - 0.5) * 0.22
            px[x, y] = C["corteccia" if v < 0.0 else "humus" if v < 1.05 else "inchiostro" if v < 1.95 else "prugna_notte"]
    # erba: ciuffi sopra, terra scura e radichette sotto
    for x in range(W):
        top = GROUND + round(math.sin(x / 23) * 1.2)
        for y in range(top - 1, top + 5):
            px[x, y] = C["muschio" if y < top + 1 else "muschio_scuro" if y < top + 3 else "muschio_profondo"]
        if rng.random() < 0.55:
            h = rng.choice([1, 2, 2, 3, 4])
            for k in range(h):
                px[x, top - 2 - k] = C["felce" if k == h - 1 else "muschio"]
        if rng.random() < 0.22:
            yy, xx = top + 5, x
            for _ in range(rng.randint(3, 13)):
                if 0 <= xx < W:
                    px[xx, yy] = C["corteccia"]
                yy += 1
                xx += rng.choice([-1, 0, 0, 0, 1])
    # sassi
    for _ in range(46):
        cx, cy = rng.randrange(6, W - 6), rng.randrange(GROUND + 18, H - 6)
        rx, ry = rng.randint(2, 7), rng.randint(1, 4)
        deep = (cy - GROUND) / (H - GROUND) > 0.55
        ramp = ["inchiostro", "prugna"] if deep else ["prugna_notte", "prugna_chiara"]
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                nx, ny = (x - cx) / (rx + .3), (y - cy) / (ry + .3)
                if nx * nx + ny * ny <= 1 and 0 <= x < W and GROUND + 8 < y < H:
                    px[x, y] = C["inchiostro_profondo"] if ny > 0.55 else C[ramp[1]] if nx + ny < -0.3 else C["prugna" if not deep else "inchiostro"]
    # una galleria con un lombrico, un guscio e una ghianda dimenticata
    for k in range(60):
        x = 14 + k
        y = 236 + round(math.sin(k / 9) * 4)
        for d in range(-4, 5):
            px[x, y + d] = C["inchiostro_profondo"]
        if 10 < k < 38:
            for d in (-1, 0, 1):
                px[x, y + d + 1] = C["corallo" if d == -1 and k % 5 else "rosa_canina" if d < 1 else "amanita_scura"]
    acorn = ["..#..", ".www.", "wwwww", "nnnnn", "nnmnn", ".nnn.", "..n.."]
    for j, row in enumerate(acorn):
        for i, ch in enumerate(row):
            if ch != ".":
                px[352 + i, 190 + j] = C[{"#": "corteccia", "w": "corteccia", "n": "nocciola", "m": "corteccia_chiara"}[ch]]
    # punti di luce piccolissimi in fondo: spore che dormono
    for _ in range(34):
        x, y = rng.randrange(4, W - 4), rng.randrange(GROUND + 120, H - 4)
        px[x, y] = C["prugna_chiara"]
    # bordi più scuri, così i fili stanno al centro
    for y in range(GROUND + 6, H):
        for x in range(W):
            edge = min(x, W - 1 - x, (H - 1 - y) * 1.4)
            if edge < 10 and BAYER[y % 4][x % 4] / 16 > edge / 10:
                px[x, y] = C["prugna_notte"]
    return img


def nodule(size, ramp, open_):
    """Un nodulo tondo: pieno e lucido se aperto, un incavo nella terra se chiuso."""
    img = Image.new("RGBA", (size, size))
    px = img.load()
    r = size / 2 - 1
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            nx, ny = (x - c) / r, (y - c) / r
            d = nx * nx + ny * ny
            if d > 1.0:
                continue
            if d > 0.74:
                px[x, y] = C["prugna_notte"]
            elif open_:
                light = -(nx * 0.6 + ny * 0.8)
                px[x, y] = C[ramp[2] if light > 0.42 else ramp[1] if light > -0.42 else ramp[0]]
            else:
                px[x, y] = C["inchiostro_profondo" if ny < 0.35 else "inchiostro"]
                if d > 0.5 and ny > 0.3:
                    px[x, y] = C["prugna"]
    return img


def nodes():
    big, small, cell = 23, 17, 34
    sheet = Image.new("RGBA", (cell * 2, cell * (len(COLORS) + 2)))

    def put(img, col, row):
        off = (cell - img.width) // 2
        sheet.alpha_composite(img, (col * cell + off, row * cell + off))
    put(nodule(big, None, False), 0, 0)
    put(nodule(small, None, False), 1, 0)
    for i, (_, *ramp) in enumerate(COLORS):
        put(nodule(big, ramp, True), 0, i + 1)
        put(nodule(small, ramp, True), 1, i + 1)
    last = len(COLORS) + 1
    put(nodule(31, None, False), 0, last)
    put(nodule(31, ["miele_scuro", "lucciola", "panna"], True), 1, last)
    return sheet


def signs():
    sheet = Image.new("RGBA", (11 * len(SIGNS), 11))
    for i, art in enumerate(SIGNS.values()):
        rows = art.strip("\n").split("\n")
        assert len(rows) == 11 and all(len(r) == 11 for r in rows), list(SIGNS)[i]
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "#":
                    sheet.putpixel((i * 11 + x, y), (255, 255, 255, 255))
    return sheet


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    soil().save(OUT / "micelio_terra.png")
    nodes().save(OUT / "micelio_nodi.png")
    signs().save(OUT / "micelio_segni.png")


if __name__ == "__main__":
    main()
