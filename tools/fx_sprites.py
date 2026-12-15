"""Effetti di battaglia: fotogrammi 32x32, 4 per riga (una riga per effetto).

Ogni effetto è una funzione (fotogramma 0-3) -> {(x, y): nome colore}. Niente contorno: sono luci,
schizzi e polveri sopra gli sprite. L'ordine delle righe è FX_ROWS e va tenuto uguale a
BattleScreen.FX_ROWS.
"""
import math

S = 32
FRAMES = 4


def _arc(p, cx, cy, r, a0, a1, width, color, step=0.04):
    a = a0
    while a <= a1:
        for w in range(width):
            x = int(round(cx + math.cos(a) * (r - w)))
            y = int(round(cy + math.sin(a) * (r - w)))
            if 0 <= x < S and 0 <= y < S:
                p[(x, y)] = color
        a += step


def slash(f):
    """Fendente: un arco bianco che si apre e si assottiglia."""
    p = {}
    span = [0.9, 1.9, 2.4, 2.4][f]
    width = [2, 3, 2, 1][f]
    colors = ["panna", "panna", "avena", "lilla_grigio"]
    _arc(p, 10, 22, 16, -1.4, -1.4 + span, width, colors[f])
    if f in (1, 2):
        _arc(p, 10, 22, 13, -1.2, -1.4 + span - 0.3, 1, "lucciola")
    return p


def impact(f):
    """Colpo: stella che esplode e si disperde in schegge."""
    p = {}
    r = [3, 7, 11, 13][f]
    for k in range(8):
        a = k * math.pi / 4 + (0.2 if f % 2 else 0)
        length = r if k % 2 == 0 else r * 0.6
        start = 0 if f < 2 else r * 0.5
        steps = int(length - start) + 1
        for i in range(steps):
            d = start + i
            x, y = int(round(16 + math.cos(a) * d)), int(round(16 + math.sin(a) * d))
            if 0 <= x < S and 0 <= y < S:
                p[(x, y)] = "panna" if d < r * 0.5 else ("lucciola" if f < 3 else "miele")
    if f < 2:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                p[(16 + dx, 16 + dy)] = "panna"
    return p


def flame(f):
    """Fiamma: lingue di fuoco che salgono e tremano."""
    p = {}
    h = [10, 18, 22, 16][f]
    for x in range(6, 26):
        local = h * (1 - abs(x - 16) / 11) + math.sin(x * 1.3 + f * 2) * 3
        for y in range(int(30 - max(0, local)), 31):
            t = (30 - y) / max(1, local)
            p[(x, y)] = "lucciola" if t < 0.3 else ("miele" if t < 0.6 else ("corallo" if t < 0.85 else "rosa_canina"))
    for k in range(3):
        x, y = 8 + k * 7 + f, 30 - h - 3 - k * 2 - f * 2
        if 0 <= y < S:
            p[(x % S, y)] = "lucciola"
    return p


def spores(f):
    """Spore: nuvoletta che si gonfia, puntini che si allargano."""
    p = {}
    r = [5, 9, 12, 14][f]
    for k in range(26):
        a = k * 2.4
        d = r * (0.3 + (k % 5) / 5)
        x, y = int(16 + math.cos(a) * d), int(16 + math.sin(a) * d * 0.8)
        color = ["rosa_pallido", "lilla_grigio", "corallo", "prugna_chiara"][k % 4]
        if f == 3 and k % 2:
            continue
        if 0 <= x < S and 0 <= y < S:
            p[(x, y)] = color
            if f < 2 and k % 3 == 0 and x + 1 < S:
                p[(x + 1, y)] = color
    return p


def heal(f):
    """Cura: croci e foglioline verdi che salgono brillando."""
    p = {}
    for k, (x, y0) in enumerate(((9, 26), (17, 22), (24, 27), (13, 18))):
        y = y0 - f * 4 - (k % 2) * 2
        if y < 2 or (f == 3 and k % 2):
            continue
        color = ["germoglio", "rugiada", "panna", "lichene"][(k + f) % 4]
        for d in (-1, 0, 1):
            p[(x + d, y)] = color
            p[(x, y + d)] = color
        if f >= 1:
            p[(x, y)] = "panna"
    return p


def shield(f):
    """Difesa: un anello dorato che si chiude attorno e brilla."""
    p = {}
    r = [14, 12, 11, 11][f]
    color = ["miele_scuro", "miele", "lucciola", "miele"][f]
    span = [2.0, 4.0, 6.3, 6.3][f]
    _arc(p, 16, 17, r, -math.pi / 2, -math.pi / 2 + span, 1 if f != 2 else 2, color, step=0.03)
    if f >= 2:
        for k in range(6):
            a = k * math.pi / 3 + f
            p[(int(16 + math.cos(a) * r), int(17 + math.sin(a) * r))] = "panna"
    return p


def buff(f):
    """Potenziamento: frecce che salgono con una scia calda."""
    p = {}
    for k, x in enumerate((8, 16, 24)):
        y = 24 - f * 5 - (k % 2) * 3
        if y < 3:
            continue
        color = ["corallo", "miele", "lucciola"][(k + f) % 3]
        for d in range(4):
            p[(x - d, y + d)] = color
            p[(x + d, y + d)] = color
        for d in range(4, 8):
            if y + d < S:
                p[(x, y + d)] = "rosa_pallido" if f < 3 else "corallo"
    return p


def slow(f):
    """Rallentamento: una spirale lilla che gira e si stringe."""
    p = {}
    turns = 1.6
    rot = f * 1.2
    for i in range(70):
        t = i / 70
        a = rot + t * turns * 2 * math.pi
        r = 13 * (1 - t) * [0.7, 1.0, 0.9, 0.6][f]
        x, y = int(round(16 + math.cos(a) * r)), int(round(16 + math.sin(a) * r * 0.6))
        p[(x, y)] = "lilla_grigio" if i % 3 else "rugiada"
    return p


def earth(f):
    """Terra: zolle e radici che spuntano dal basso."""
    p = {}
    h = [6, 14, 18, 10][f]
    for k, x0 in enumerate((7, 15, 23)):
        top = 31 - h + (k % 2) * 3
        for y in range(max(0, top), 32):
            x = x0 + int(math.sin(y / 3 + k) * 1.5)
            p[(x, y)] = "corteccia"; p[(x + 1, y)] = "humus"
    for k in range(6):
        x = 4 + k * 5
        y = 30 - [2, 8, 12, 14][f] + (k % 2) * 3
        if 0 <= y < S:
            p[(x, y)] = "nocciola"; p[(x + 1, y)] = "nocciola"; p[(x, y + 1)] = "corteccia"
    return p


def water(f):
    """Acqua: uno spruzzo che sale e ricade in gocce."""
    p = {}
    h = [8, 16, 14, 8][f]
    for x in range(8, 25):
        top = 30 - h * (1 - ((x - 16) / 9) ** 2)
        for y in range(int(top), 31):
            p[(x, y)] = "rugiada" if y < top + 2 else ("stagno" if (x + y) % 3 else "panna")
    for k in range(6):
        a = -math.pi / 2 + (k - 2.5) * 0.45
        d = [4, 10, 14, 16][f]
        x, y = int(16 + math.cos(a) * d), int(24 + math.sin(a) * d + f * f)
        if 0 <= x < S and 0 <= y < S:
            p[(x, y)] = "panna"; p[(x, min(S - 1, y + 1))] = "rugiada"
    return p


def orb(f):
    """Proiettile: un globo che pulsa (spore o brace, ricolorato in gioco con la tinta)."""
    p = {}
    r = [3.5, 4.5, 4, 5][f]
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - 16, y - 16)
            if d <= r:
                p[(x, y)] = "panna" if d < r * 0.5 else "lilla_grigio"
            elif d <= r + 2 and (x + y + f) % 2 == 0:
                p[(x, y)] = "topina"
    return p


FX_ROWS = [("fendente", slash), ("colpo", impact), ("fuoco", flame), ("spore", spores), ("cura", heal),
           ("difesa", shield), ("potenzia", buff), ("rallenta", slow), ("terra", earth), ("acqua", water),
           ("globo", orb)]
