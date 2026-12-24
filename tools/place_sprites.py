"""Le cose dei luoghi dei piani (FloorPlace): mucchi di foglie, soffioni, la dispensa delle formiche,
le lucine, la foglia barchetta, lo spaventapasseri, il fuoco fatuo, le buche delle talpe, il nido degli
scambi, il ghiaccio e i dormienti nei lacci. Riquadri 24x24.

I disegni sono dizionari {(x, y): nome colore} senza contorno (lo aggiunge make_art); il
ghiaccio riempie tutta la casella, quindi il contorno non ha posto e la pozza è continua.
"""
import math

from season_sprites import blob


def leaf_pile(spent=False):
    """Un mucchio di foglie secche; frugato, le foglie sono sparse e in mezzo si vede la terra."""
    p = {}
    colors = ("miele_scuro", "ruggine", "nocciola", "rosa_canina", "ambra", "corteccia")
    if spent:
        blob(p, 12, 16, 6, 3, lambda dx, dy: "humus")
        for i, (x, y) in enumerate(((3, 15), (6, 19), (17, 19), (19, 14), (8, 12), (14, 12), (12, 20))):
            c = colors[i % 6]
            for dx, dy in ((0, 0), (1, 0), (2, 0), (1, -1), (2, -1)):
                p[(x + dx, y + dy)] = c
        return p
    blob(p, 12, 15, 9.5, 5.5, lambda dx, dy: "corteccia" if dy > 0.45 else "ambra")
    blob(p, 12, 11, 6, 5, lambda dx, dy: "ambra")
    # le foglie, una sopra l'altra: chiare in alto a sinistra
    for i, (x, y) in enumerate(((10, 6), (14, 8), (7, 9), (11, 10), (16, 12), (4, 13), (8, 13), (12, 14),
                                (17, 16), (5, 17), (9, 17), (13, 18))):
        c = colors[i % 5]
        for dx, dy in ((0, 0), (1, 0), (2, 0), (3, 0), (1, -1), (2, -1), (1, 1), (2, 1)):
            if (x + dx, y + dy) in p or y < 9:
                p[(x + dx, y + dy)] = c
        p[(x + 1, y)] = "miele" if x + y < 24 else "corteccia"
        p[(x + 2, y)] = "miele" if x + y < 20 else "corteccia"
    return p


def dandelion(spent=False):
    """Un soffione: la palla di semi sul gambo; soffiato, resta il bottone e qualche seme in volo."""
    p = {}
    for y in range(11, 22):
        p[(12, y)] = "felce"
        p[(13, y)] = "muschio"
    for (x, y) in ((9, 20), (8, 19), (7, 19), (10, 21), (11, 21), (15, 20), (16, 19), (17, 19), (14, 21)):
        p[(x, y)] = "felce" if x < 12 else "muschio"
    if spent:
        blob(p, 12.5, 10, 2, 1.6, lambda dx, dy: "nocciola" if dx < 0 else "corteccia")
        for (x, y) in ((4, 5), (18, 3), (20, 9)):
            p[(x, y)] = "panna"
            p[(x - 1, y - 1)] = p[(x + 1, y - 1)] = "avena"
            p[(x, y + 1)] = "nocciola"
        return p
    blob(p, 12.5, 7.5, 6.5, 6.5, lambda dx, dy: "panna" if dx + dy < -0.5 else ("avena" if dx + dy < 0.6 else "lilla_grigio"))
    for k in range(9):  # i semi: puntini scuri a raggiera
        a = math.tau * k / 9
        p[(round(12.5 + math.cos(a) * 3.4), round(7.5 + math.sin(a) * 3.4))] = "corteccia_chiara"
    blob(p, 12.5, 7.5, 1.3, 1.3, lambda dx, dy: "nocciola")
    return p


def pantry_leaf():
    """La foglia su cui le formiche appoggiano la scorta."""
    p = {}
    blob(p, 12, 17, 9.5, 4, lambda dx, dy: "germoglio" if dy < -0.35 else ("felce" if dy < 0.45 else "muschio"))
    for x in range(4, 21):
        p[(x, 17)] = "muschio"
    p[(21, 16)] = p[(22, 15)] = "muschio"
    return p


def little_light():
    """Una lucciola smarrita: il corpicino scuro e la luce."""
    p = {}
    blob(p, 12, 12, 4.5, 4.5, lambda dx, dy: "lucciola" if dx * dx + dy * dy < 0.55 else "miele")
    blob(p, 12, 12, 1.8, 1.8, lambda dx, dy: "panna")
    for (x, y) in ((11, 7), (12, 7), (13, 7), (11, 6), (12, 6)):
        p[(x, y)] = "corteccia"
    for (x, y) in ((8, 6), (9, 7), (8, 7), (15, 7), (16, 6), (16, 7)):
        p[(x, y)] = "rugiada"
    return p


def leaf_boat():
    """Una foglia arrotolata a barchetta, con lo stelo per albero, sulla sua pozza."""
    p = {}
    blob(p, 12, 17, 11, 5, lambda dx, dy: "stagno" if dy < 0.2 else "stagno_notte")
    for x in (4, 5, 6, 17, 18, 19):
        p[(x, 20)] = "rugiada"
    for y in range(13, 19):
        inset = max(0, y - 13)
        for x in range(2 + inset, 22 - inset):
            p[(x, y)] = "germoglio" if y == 13 else ("felce" if x < 13 else "muschio")
    for x in range(6, 18):
        p[(x, 14)] = "muschio_scuro"
    for y in range(3, 14):
        p[(12, y)] = "nocciola"
    for i in range(7):  # la vela, un petalo
        for x in range(13, 14 + min(i, 6)):
            p[(x, 4 + i)] = "panna" if x < 16 else "avena"
    return p


def scarecrow(turned=False):
    """Uno spaventapasseri: cappotto e cappello su un palo; girato, mostra la faccia cattiva."""
    p = {}
    for y in range(9, 23):
        p[(11, y)] = "nocciola"
        p[(12, y)] = "corteccia"
    for x in range(3, 21):
        p[(x, 12)] = "nocciola"
    blob(p, 11.5, 15, 4.5, 4.5, lambda dx, dy: "stagno" if dx < 0.1 else "stagno_notte")
    for (x, y) in ((4, 13), (5, 13), (6, 12), (7, 12), (7, 13), (6, 13), (16, 12), (17, 12), (16, 13), (17, 13), (18, 13)):
        p[(x, y)] = "stagno" if x < 12 else "stagno_notte"
    for (x, y) in ((2, 13), (3, 14), (4, 14), (19, 14), (20, 14), (21, 13)):
        p[(x, y)] = "miele"
    blob(p, 11.5, 7.5, 3.6, 3.4, lambda dx, dy: "corteccia_chiara" if dx < 0.3 else "nocciola")
    for x in range(6, 18):
        p[(x, 5)] = "corteccia"
    for y in (2, 3, 4):
        for x in range(9, 15):
            p[(x, y)] = "nocciola" if x < 12 else "corteccia"
    p[(12, 15)] = p[(12, 18)] = "miele"
    if turned:
        for (x, y) in ((9, 7), (10, 8), (14, 7), (13, 8)):
            p[(x, y)] = "amanita_scura"
        for x in range(9, 15):
            p[(x, 10)] = "prugna_notte" if x % 2 else "panna"
    return p


def wisp():
    """Fuoco fatuo: una fiammella azzurra che non scalda."""
    p = {}
    for y in range(4, 19):
        t = (y - 4) / 14
        half = round(math.sin(t * math.pi * 0.78 + 0.1) * 4.6)
        lean = round(math.sin(y * 0.6) * (1 - t) * 1.6)
        for x in range(-half, half + 1):
            d = abs(x) / max(1, half)
            p[(12 + x + lean, y)] = "panna" if d < 0.45 and t > 0.5 else ("lichene" if d < 0.7 and t > 0.3 else "rugiada")
    p[(10, 13)] = p[(14, 13)] = "stagno_notte"
    return p


def mole_hole():
    """Una buca di talpa: il mucchietto di terra e il buio."""
    p = {}
    blob(p, 12, 14.5, 10, 6.5, lambda dx, dy: "nocciola" if dy < -0.4 else ("corteccia" if dy < 0.4 else "humus"))
    blob(p, 12, 14.5, 6, 3.6, lambda dx, dy: "inchiostro_profondo" if dy > -0.4 else "humus")
    for (x, y) in ((3, 10), (20, 11), (5, 20), (19, 20), (15, 8)):
        p[(x, y)] = p[(x + 1, y)] = "corteccia"
    return p


def swap_nest(spent=False):
    """Il nido degli scambi: rametti, un bottone, un guscio; dopo lo scambio dentro c'è la cosa nostra."""
    p = {}
    blob(p, 12, 15, 10, 6, lambda dx, dy: ("nocciola" if (int(dx * 10) + int(dy * 6)) % 3 else "corteccia_chiara") if dy < 0.3 else "corteccia")
    blob(p, 12, 12.5, 7, 3, lambda dx, dy: "humus")
    for (x, y) in ((1, 14), (2, 13), (21, 12), (22, 11), (20, 19), (4, 19)):
        p[(x, y)] = "nocciola"
    if spent:
        for (x, y) in ((11, 11), (12, 11), (12, 12), (11, 12)):
            p[(x, y)] = "lilla_grigio"
        return p
    blob(p, 8.5, 11, 1.8, 1.8, lambda dx, dy: "miele" if dx < 0.3 else "miele_scuro")
    blob(p, 12.5, 10, 2, 2, lambda dx, dy: "rugiada" if dx + dy < 0 else "stagno")
    blob(p, 16, 11, 1.6, 1.6, lambda dx, dy: "corallo" if dx < 0.3 else "rosa_canina")
    p[(8, 10)] = p[(12, 9)] = "panna"
    return p


def ice_tile():
    """Una casella di ghiaccio, senza bordi così la pozza è continua: riflessi in diagonale."""
    p = {(x, y): "rugiada" for x in range(24) for y in range(24)}
    for i in range(24):  # riflessi che si continuano da una casella all'altra
        for shift, width, color in ((0, 2, "lichene"), (9, 1, "panna"), (15, 1, "lichene")):
            if (i // 6 + shift) % 4 != 3:
                for k in range(width):
                    p[((i + shift + k) % 24, 23 - i)] = color
    for (x, y) in ((4, 15), (5, 15), (6, 16), (7, 16), (8, 17), (17, 5), (18, 6), (19, 6)):
        p[(x, y)] = "stagno"
    return p


def bound_sleeper(freed=False):
    """Un funghetto addormentato avvolto nei lacci neri; liberato, restano i fili per terra."""
    p = {}
    if freed:
        for i in range(17):
            p[(3 + i, 17 + round(math.sin(i * 0.7) * 1.8))] = "prugna_chiara" if i % 4 == 0 else "prugna"
            if i < 9:
                p[(9 + i, 21 - round(math.sin(i * 0.9) * 1.4))] = "prugna"
        return p
    blob(p, 12, 17, 4.6, 5, lambda dx, dy: "avena" if dx < 0.2 else "corteccia_chiara")
    blob(p, 12, 9, 8, 5.5, lambda dx, dy: "miele" if dx + dy < -0.5 else ("miele_scuro" if dy < 0.55 else "nocciola"))
    for (x, y) in ((9, 16), (10, 17), (11, 16), (13, 16), (14, 17), (15, 16)):  # occhi chiusi
        p[(x, y)] = "prugna_notte"
    for (y0, x0, x1) in ((8, 4, 20), (12, 5, 19), (19, 7, 17), (21, 8, 16)):  # i giri di filo
        for x in range(x0, x1 + 1):
            p[(x, y0 + round(math.sin(x * 0.55)))] = "prugna_notte" if x % 5 else "prugna_chiara"
    for i in range(5):
        p[(19 + i // 2, 13 + i)] = p[(4 - i // 2, 13 + i)] = "prugna_notte"
    return p


# Le colonne di features.png dopo la scala, nell'ordine di FloorView.PLACE_COLUMNS (dalla 23).
def sheet():
    return [leaf_pile(), leaf_pile(True), dandelion(), dandelion(True), pantry_leaf(), little_light(), leaf_boat(),
            scarecrow(), scarecrow(True), wisp(), mole_hole(), swap_nest(), swap_nest(True), ice_tile(),
            bound_sleeper(), bound_sleeper(True)]
