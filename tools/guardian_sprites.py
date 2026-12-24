"""Le regole dei guardiani sulla mappa (GuardianRules), in riquadri 24x24 per art/dungeon/guardians.png.

Prima riga: la muffa del Grigiore, 16 disegni secondo i vicini che ce l'hanno (somma di 1 sopra,
2 destra, 4 sotto, 8 sinistra), così le caselle accanto si uniscono in una macchia sola.
Seconda riga: bolle (2 fotogrammi), acqua mossa attorno (2), radici che stringono (2), bruciato.
I disegni sono dizionari {(x, y): nome colore}, senza contorno: stanno sul pavimento.
"""
import math

T = 24


def _near(mask, x, y):
    """Quanto il punto è dentro la macchia: a gobbe sui lati senza vicino, tonda negli angoli liberi."""
    up, right, down, left = (bool(mask & b) for b in (1, 2, 4, 8))
    free = []
    for open_side, gap, along in ((up, y, x), (right, T - 1 - x, y), (down, T - 1 - y, x), (left, x, y)):
        # tre gobbe per lato, che a metà e agli estremi tornano uguali: le caselle accanto combaciano
        free.append(99.0 if open_side else gap - 2.2 + 1.3 * abs(math.sin(math.pi * (along + 0.5) / 8)))
    depth = min(free)
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        if free[a] < 9 and free[b] < 9:
            depth = min(depth, 9 - math.hypot(9 - free[a], 9 - free[b]))
    return depth


def mold(mask):
    p = {}
    for y in range(T):
        for x in range(T):
            depth = _near(mask, x, y)
            if depth >= 0:
                p[(x, y)] = "inchiostro" if depth < 1 else ("prugna" if depth < 2.4 else "prugna_chiara")
    # macchie più scure e ciuffi pelosi con la luce dall'alto a sinistra
    for (x, y, w) in ((9, 4, 3), (19, 8, 2), (3, 12, 3), (14, 16, 4), (8, 21, 3), (21, 20, 2)):
        for dx in range(w):
            if _near(mask, x + dx, y) > 2.4:
                p[(x + dx, y)] = "prugna"
    for (x, y) in ((6, 7), (16, 4), (12, 11), (19, 13), (5, 16), (15, 20)):
        if _near(mask, x, y) < 3:
            continue
        for dx, dy, c in ((0, -1, "topina"), (-1, 0, "topina"), (0, 0, "lilla_grigio"), (1, 0, "topina"),
                          (0, 1, "topina"), (1, 1, "prugna"), (0, 2, "prugna"), (2, 0, "prugna")):
            if 0 <= x + dx < T and 0 <= y + dy < T:
                p[(x + dx, y + dy)] = c
    return p


def _ring(p, cx, cy, rx, ry, top, bottom):
    steps = 60
    for k in range(steps):
        a = math.tau * k / steps
        x, y = round(cx + math.cos(a) * rx), round(cy + math.sin(a) * ry)
        if 0 <= x < T and 0 <= y < T:
            p[(x, y)] = top if math.sin(a) < 0 else bottom


def _bubble(p, x, y, r):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r + 0.6:
                edge = dx * dx + dy * dy > (r - 1) * (r - 1) + 0.6
                p[(x + dx, y + dy)] = "panna" if edge else "rugiada"
    p[(x - r // 2, y - r // 2)] = "panna"


def bubbles(frame):
    """Il punto da cui esce: la pozza scura e le bolle che salgono."""
    p = {}
    for y in range(T):
        for x in range(T):
            d = math.hypot((x - 11.5) / 11, (y - 12.5) / 9.5)
            if d <= 1:
                p[(x, y)] = "stagno_notte" if d < 0.72 else "stagno"
    _ring(p, 11.5, 12.5, 10.5, 9, "rugiada", "stagno")
    for (x, y, r) in (((7, 9, 2), (15, 7, 3), (12, 15, 3), (18, 15, 1), (5, 15, 1)) if frame == 0
                      else ((7, 7, 3), (16, 10, 2), (11, 13, 2), (17, 16, 2), (6, 16, 2))):
        _bubble(p, x, y, r)
    return p


def ripple(frame):
    """L'acqua che si muove attorno alle bolle: chi resta qui viene travolto."""
    p = {}
    grow = frame * 1.5
    _ring(p, 11.5, 12, 6 + grow, 4.5 + grow, "rugiada", "stagno")
    _ring(p, 11.5, 12, 9 + grow, 7.5 + grow * 0.8, "stagno", "stagno_notte")
    for (x, y) in (((8, 10), (15, 14)) if frame == 0 else ((14, 9), (9, 14))):
        _bubble(p, x, y, 1)
    return p


def bindings(frame):
    """Le radici che tengono stretta la Radice Madre, davanti a lei: finché ci sono non sente i colpi."""
    p = {}
    sway = frame * 0.8
    # due radici che escono da terra ai lati, si incrociano sul tronco e si assottigliano in punta
    for (x0, x1, top, lean) in ((22, 1, 9, 1), (1, 22, 11, -1)):
        for k in range(49):
            t = k / 48
            x = x0 + (x1 - x0) * (t ** 0.85)
            y = 22 - (22 - top) * math.sin(t * math.pi * 0.62) + math.sin(t * 8 + sway + lean) * 0.9
            colors = ("nocciola", "corteccia_chiara", "corteccia", "humus") if t < 0.75 else ("nocciola", "corteccia")
            for w, c in enumerate(colors):
                q = (round(x), round(y) + w - 1)
                if 0 <= q[0] < T and 0 <= q[1] < T:
                    p[q] = c
            if k in (14, 27, 38) and round(y) > 2:
                p[(round(x), round(y) - 2)] = "avena"
    return p


def scorched():
    """Dove è passato il fuoco: cenere e due braci. La muffa qui per un po' non torna."""
    p = {}
    for (x, y) in ((6, 8), (7, 8), (8, 9), (14, 6), (15, 6), (16, 7), (10, 14), (11, 14), (12, 15), (17, 15), (18, 15), (5, 17), (6, 17), (14, 19)):
        p[(x, y)] = "inchiostro"
        p[(x, y + 1)] = "prugna"
    for (x, y) in ((7, 8), (12, 14), (16, 7)):
        p[(x, y)] = "ambra"
    p[(17, 15)] = "miele"
    return p


def save_sheet(path, palette):
    from PIL import Image
    rows = [[mold(m) for m in range(16)],
            [bubbles(0), bubbles(1), ripple(0), ripple(1), bindings(0), bindings(1), scorched()]]
    sheet = Image.new("RGBA", (T * 16, T * len(rows)), (0, 0, 0, 0))
    for row, tiles in enumerate(rows):
        for i, tile in enumerate(tiles):
            for (x, y), c in tile.items():
                sheet.putpixel((i * T + x, row * T + y), palette[c])
    sheet.save(path)
