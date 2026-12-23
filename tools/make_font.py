#!/usr/bin/env python3
"""I caratteri di Funghesca, disegnati a mano un pixel alla volta come gli sprite.

Due tagli, come scritti con lo stesso pennino a punta larga:
- `Sottobosco.ttf` (testo e dialoghi): asta spessa due pixel, tratti di ritorno da uno;
- `SottoboscoPiccolo.ttf` (etichette e suggerimenti): tratto da un pixel.

Ogni lettera qui sotto è un disegno: `#` inchiostro, `.` carta. La riga con `_` davanti è quella
su cui poggia la lettera (tutto quello che sta sotto scende: g, p, q, y). Gli accenti si
compongono da soli (ACCENTED). Un pixel del disegno è un pixel logico del gioco: i font si usano
solo alla loro grandezza (UiFont.pick) o a multipli interi, senza antialiasing.

Uso: python3 tools/make_font.py [anteprima.png]   (serve fontTools; Pillow per l'anteprima)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "fonts")
EM = 16  # pixel logici per em: il font si disegna a grandezza 16
UNIT = 64  # unità del font per pixel


def parse(text):
    """Blocchi separati da righe vuote: prima riga il carattere, poi il disegno."""
    glyphs = {}
    for block in text.strip("\n").split("\n\n"):
        lines = block.split("\n")
        name, rows = lines[0], lines[1:]
        base = next((i for i, r in enumerate(rows) if r.startswith("_")), len(rows) - 1)
        rows = [r.lstrip("_") for r in rows]
        width = max(len(r) for r in rows)
        pixels = {(x, base - i) for i, r in enumerate(rows) for x, ch in enumerate(r) if ch == "#"}
        glyphs[name] = (pixels, width)
    return glyphs


BIG = r"""
a
.####.
##..##
...###
.##.##
##..##
_.##.##

b
##....
##....
##....
##.##.
###..#
##...#
##...#
##...#
_#.###.

c
.###.
##..#
##...
##...
##..#
_.###.

d
...##.
....##
....##
.##.##
#..###
#...##
#...##
#..###
_.##.##

e
.###.
##..#
#####
##...
##..#
_.###.

f
..##
.##.
.##.
####
.##.
.##.
.##.
.##.
_.##.

g
.##.##
#..###
#...##
#...##
#..###
_.##.##
....##
#..##.
.###..

h
##....
##....
##....
##.##.
###..#
##...#
##...#
##...#
_##...#

i
##.
##.
...
##.
##.
##.
##.
##.
_.##

j
..##
..##
....
..##
..##
..##
..##
..##
_..##
..##
.##.
##..

k
##....
##....
##....
##..##
##.#..
###...
##.#..
##..#.
_##..##

l
##.
##.
##.
##.
##.
##.
##.
##.
_.##

m
##.##.##.
###.###.#
##..##..#
##..##..#
##..##..#
_##..##..#

n
##.##.
###..#
##...#
##...#
##...#
_##...#

o
.####.
##...#
##...#
##...#
##...#
_.####.

p
##.##.
###..#
##...#
##...#
###..#
_##.##.
##....
##....
##....

q
.##.##
#..###
#...##
#...##
#..###
_.##.##
....##
....##
....##

r
##.##
###.#
##...
##...
##...
_##...

s
.####
##...
.###.
...##
#..##
_####.

t
.##.
.##.
####
.##.
.##.
.##.
.##.
_..##

u
##...#
##...#
##...#
##...#
##..##
_.##.##

v
##...#
##...#
##...#
.##.#.
.##.#.
_..##..

w
##..##..#
##..##..#
##..##..#
##..##..#
.##.###.#
_..##..##.

x
##..#
##..#
.###.
.###.
#..##
_#..##

y
##...#
##...#
##...#
##...#
##..##
_.##.##
....##
#..##.
.###..

z
#####
#..##
..##.
.##..
##..#
_#####

A
...##...
...##...
..#.##..
..#.##..
.#...##.
.######.
.#...##.
_##...###

B
######.
.##...#
.##...#
.#####.
.##...#
.##...#
.##...#
_######.

C
..####.
.##...#
##....#
##.....
##.....
##....#
.##...#
_..####.

D
#####..
.##..#.
.##...#
.##...#
.##...#
.##...#
.##..#.
_#####..

E
#######
.##...#
.##....
.#####.
.##....
.##....
.##...#
_#######

F
#######
.##...#
.##....
.#####.
.##....
.##....
.##....
_####...

G
..####.
.##...#
##....#
##.....
##..###
##...##
.##..##
_..###.#

H
###..###
.##...#.
.##...#.
.######.
.##...#.
.##...#.
.##...#.
_###..###

I
####
.##.
.##.
.##.
.##.
.##.
.##.
_####

J
..####
...##.
...##.
...##.
...##.
#..##.
#..##.
_.###..

K
###..##
.##..#.
.##.#..
.###...
.####..
.##.##.
.##..##
_###..##

L
####...
.##....
.##....
.##....
.##....
.##....
.##...#
_#######

M
##.....##
.##...##.
.###.###.
.#.###.#.
.#.###.#.
.#..#..#.
.#..#..#.
_###...###

N
##...###
.##...#.
.###..#.
.#.##.#.
.#..###.
.#...##.
.#...##.
_###...#.

O
..####..
.##...#.
##.....#
##.....#
##.....#
##.....#
.##...#.
_..####..

P
######.
.##...#
.##...#
.##...#
.#####.
.##....
.##....
_####...

Q
..####..
.##...#.
##.....#
##.....#
##.....#
##..#..#
.##..##.
_..####..
.....###

R
######..
.##...#.
.##...#.
.##...#.
.#####..
.##.##..
.##..##.
_####..##

S
.####.
##...#
##....
.###..
..####
....##
#...##
_.####.

T
########
#..##..#
...##...
...##...
...##...
...##...
...##...
_..####..

U
####.###
.##...#.
.##...#.
.##...#.
.##...#.
.##...#.
.##...#.
_..####..

V
####.###
.##...#.
.##...#.
.##...#.
..##.#..
..##.#..
...##...
_...##...

W
###.##.###
.##.##..#.
.##.##..#.
.##.##..#.
.##.##..#.
.##.##..#.
..###.##..
_..##..#...

X
###..##
.##..#.
..###..
..###..
..###..
..#.##.
.#..##.
_##..###

Y
###..###
.##...#.
..##.#..
...##...
...##...
...##...
...##...
_..####..

Z
#######
#...##.
...##..
..###..
..##...
.##....
##....#
_#######

0
.####.
##...#
##...#
##...#
##...#
##...#
##...#
_.####.

1
..##
.###
#.##
..##
..##
..##
..##
_.####

2
.####.
##..##
....##
...##.
..##..
.##...
##...#
_######

3
.####.
#...##
....##
..###.
....##
....##
#...##
_.####.

4
...##.
..###.
.#.##.
#..##.
######
...##.
...##.
_..####

5
######
##....
##....
#####.
....##
....##
#...##
_.####.

6
..###.
.##...
##....
##.##.
###..#
##...#
##...#
_.####.

7
######
#...##
....##
...##.
...##.
..##..
..##..
_..##..

8
.####.
##...#
##...#
.####.
##...#
##...#
##...#
_.####.

9
.####.
#...##
#...##
#..###
.##.##
....##
...##.
_.###..

.
##
_##

,
##
_##
.#
#.

:
##
##
..
..
##
_##

;
##
##
..
..
##
_##
.#
#.

!
##
##
##
##
#.
..
##
_##

?
.####.
##..##
#...##
...##.
..##..
......
..##..
_..##..

'
##
##
.#
#.
..
..
..
_..

"
##.##
##.##
.#..#
#..#.
.....
.....
.....
_.....

(
..#
.##
##.
##.
##.
##.
##.
_.##
..#

)
#..
##.
.##
.##
.##
.##
.##
_##.
#..

[
###
##.
##.
##.
##.
##.
##.
##.
_###

]
###
.##
.##
.##
.##
.##
.##
.##
_###

-
####
....
....
_....

+
..#..
..#..
#####
..#..
..#..
_.....

=
#####
.....
#####
.....
_.....

/
....#
....#
...#.
...#.
..#..
.#...
.#...
_#....

\
#....
#....
.#...
.#...
..#..
...#.
...#.
_....#

%
##...#
##..#.
...#..
..#...
.#....
#..##.
_...##.

*
#.#.#
.###.
#####
.###.
#.#.#
.....
.....
_.....

#
.#.#.
#####
.#.#.
.#.#.
#####
_.#.#.

&
.###...
##.#...
##.#...
.##....
###.##.
##.##..
##..##.
_.###.##

@
..####.
.#....#
#..##.#
#.#.#.#
#.#.#.#
#..###.
.#.....
_..####.

<
..##
.##.
##..
.##.
..##
_....

>
##..
.##.
..##
.##.
##..
_....

_
_.....
#####

|
#
#
#
#
#
#
#
#
_#

·
##
##
..
..
_..

×
#...#
.#.#.
..#..
.#.#.
#...#
_.....

—
#######
.......
.......
_.......

«
..#..#
.#..#.
#..#..
.#..#.
..#..#
_......

»
#..#..
.#..#.
..#..#
.#..#.
#..#..
_......

²
##.
..#
.#.
###
...
...
...
_...

ı
##.
##.
##.
##.
##.
_.##
"""

SMALL = r"""
a
.##.
...#
.###
#..#
_.###

b
#...
#...
###.
#..#
#..#
#..#
_###.

c
.##
#..
#..
#..
_.##

d
...#
...#
.###
#..#
#..#
#..#
_.###

e
.##.
#..#
####
#...
_.###

f
.##
#..
##.
#..
#..
#..
_#..

g
.###
#..#
#..#
#..#
_.###
...#
.##.

h
#...
#...
###.
#..#
#..#
#..#
_#..#

i
#.
..
#.
#.
#.
#.
_.#

j
.#
..
.#
.#
.#
.#
_.#
.#
#.

k
#...
#...
#..#
#.#.
##..
#.#.
_#..#

l
#.
#.
#.
#.
#.
#.
_.#

m
##.#.
#.#.#
#.#.#
#.#.#
_#.#.#

n
###.
#..#
#..#
#..#
_#..#

o
.##.
#..#
#..#
#..#
_.##.

p
###.
#..#
#..#
#..#
_###.
#...
#...

q
.###
#..#
#..#
#..#
_.###
...#
...#

r
#.#
##.
#..
#..
_#..

s
.###
#...
.##.
...#
_###.

t
#..
#..
##.
#..
#..
#..
_.##

u
#..#
#..#
#..#
#..#
_.###

v
#...#
#...#
.#.#.
.#.#.
_..#..

w
#.#.#
#.#.#
#.#.#
#.#.#
_.#.#.

x
#..#
#..#
.##.
#..#
_#..#

y
#..#
#..#
#..#
#..#
_.###
...#
.##.

z
####
..#.
.#..
#...
_####

A
.###.
#...#
#...#
#####
#...#
#...#
_#...#

B
####.
#...#
#...#
####.
#...#
#...#
_####.

C
.###.
#...#
#....
#....
#....
#...#
_.###.

D
####.
#...#
#...#
#...#
#...#
#...#
_####.

E
####
#...
#...
###.
#...
#...
_####

F
####
#...
#...
###.
#...
#...
_#...

G
.###.
#...#
#....
#..##
#...#
#...#
_.###.

H
#...#
#...#
#...#
#####
#...#
#...#
_#...#

I
###
.#.
.#.
.#.
.#.
.#.
_###

J
..##
...#
...#
...#
...#
#..#
_.##.

K
#...#
#..#.
#.#..
##...
#.#..
#..#.
_#...#

L
#...
#...
#...
#...
#...
#...
_####

M
#...#
##.##
#.#.#
#.#.#
#...#
#...#
_#...#

N
#...#
##..#
#.#.#
#.#.#
#..##
#...#
_#...#

O
.###.
#...#
#...#
#...#
#...#
#...#
_.###.

P
####.
#...#
#...#
####.
#....
#....
_#....

Q
.###.
#...#
#...#
#...#
#.#.#
#..#.
_.##.#

R
####.
#...#
#...#
####.
#.#..
#..#.
_#...#

S
.###
#...
#...
.##.
...#
...#
_###.

T
#####
..#..
..#..
..#..
..#..
..#..
_..#..

U
#...#
#...#
#...#
#...#
#...#
#...#
_.###.

V
#...#
#...#
#...#
#...#
.#.#.
.#.#.
_..#..

W
#...#
#...#
#...#
#.#.#
#.#.#
##.##
_#...#

X
#...#
#...#
.#.#.
..#..
.#.#.
#...#
_#...#

Y
#...#
#...#
.#.#.
..#..
..#..
..#..
_..#..

Z
#####
....#
...#.
..#..
.#...
#....
_#####

0
.##.
#..#
#..#
#..#
#..#
#..#
_.##.

1
.#.
##.
.#.
.#.
.#.
.#.
_###

2
.##.
#..#
...#
..#.
.#..
#...
_####

3
###.
...#
...#
.##.
...#
...#
_###.

4
#..#
#..#
#..#
####
...#
...#
_...#

5
####
#...
###.
...#
...#
...#
_###.

6
.##.
#...
###.
#..#
#..#
#..#
_.##.

7
####
...#
...#
..#.
..#.
.#..
_.#..

8
.##.
#..#
#..#
.##.
#..#
#..#
_.##.

9
.##.
#..#
#..#
.###
...#
...#
_.##.

.
_#

,
_.#
#.

:
#
.
.
.
_#

;
.#
..
..
..
_.#
#.

!
#
#
#
#
#
.
_#

?
###.
...#
...#
.##.
.#..
....
_.#..

'
#
#
.
.
.
.
_.

"
#.#
#.#
...
...
...
...
_...

(
.#
#.
#.
#.
#.
#.
_#.
.#

)
#.
.#
.#
.#
.#
.#
_.#
#.

[
##
#.
#.
#.
#.
#.
_#.
##

]
##
.#
.#
.#
.#
.#
_.#
##

-
###
...
...
_...

+
..#..
..#..
#####
..#..
..#..
_.....

=
###
...
###
...
_...

/
...#
...#
..#.
..#.
.#..
.#..
_#...

\
#...
#...
.#..
.#..
..#.
..#.
_...#

%
#...#
...#.
...#.
..#..
.#...
.#...
_#...#

*
#.#
.#.
#.#
...
...
...
_...

#
.#.#.
#####
.#.#.
.#.#.
#####
_.#.#.

&
.#...
#.#..
#.#..
.#...
#.#.#
#..#.
_.##.#

@
.###.
#...#
#.###
#.#.#
#.###
#....
_.###.

<
..#
.#.
#..
.#.
..#
_...

>
#..
.#.
..#
.#.
#..
_...

_
_....
####

|
#
#
#
#
#
#
_#

·
#
.
.
_.

×
#...#
.#.#.
..#..
.#.#.
#...#
_.....

—
######
......
......
_......

«
..#.#
.#.#.
#.#..
.#.#.
..#.#
_.....

»
#.#..
.#.#.
..#.#
.#.#.
#.#..
_.....

²
##.
..#
.#.
###
...
...
_...

ı
#.
#.
#.
#.
_.#
"""

# gli stessi segni con un altro codice: apostrofi e virgolette tipografiche, trattino medio
ALIASES = {"\u2019": "'", "\u2018": "'", "\u201c": '"', "\u201d": '"', "\u2013": "-"}
# carattere: (lettera, segno)
ACCENTED = {
    "à": ("a", "grave"), "è": ("e", "grave"), "ì": ("ı", "grave"), "ò": ("o", "grave"), "ù": ("u", "grave"),
    "á": ("a", "acute"), "é": ("e", "acute"), "í": ("ı", "acute"), "ó": ("o", "acute"), "ú": ("u", "acute"),
    "À": ("A", "grave"), "È": ("E", "grave"), "Ì": ("I", "grave"), "Ò": ("O", "grave"), "Ù": ("U", "grave"),
    "É": ("E", "acute"),
}
MARKS = {
    "big": {"grave": ["##.", ".##"], "acute": [".##", "##."]},
    "small": {"grave": ["#.", ".#"], "acute": [".#", "#."]},
}


def build(cut):
    glyphs = parse(BIG if cut == "big" else SMALL)
    for new, old in ALIASES.items():
        glyphs[new] = glyphs[old]
    dot = 2 if cut == "big" else 1
    glyphs["…"] = ({(x + k * (dot + 1), y) for k in range(3) for x in range(dot) for y in range(dot)}, dot * 3 + 2)
    for ch, (letter, mark) in ACCENTED.items():
        pixels, width = glyphs[letter]
        rows = MARKS[cut][mark]
        top = max(y for _, y in pixels) + 2
        dx = (width - len(rows[0])) // 2
        accent = {(x + dx, top + len(rows) - 1 - i) for i, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
        glyphs[ch] = (pixels | accent, width)
    return glyphs


def write_font(cut, name, path, space, ascent, descent):
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen

    glyphs = build(cut)
    names = {c: "u%04X" % ord(c) for c in sorted(glyphs)}
    fb = FontBuilder(EM * UNIT, isTTF=True)
    fb.setupGlyphOrder([".notdef", "space"] + list(names.values()))
    cmap = {ord(c): n for c, n in names.items()}
    cmap[32] = cmap[160] = "space"
    fb.setupCharacterMap(cmap)
    empty = TTGlyphPen(None).glyph()
    shapes = {".notdef": empty, "space": empty}
    metrics = {".notdef": (4 * UNIT, 0), "space": (space * UNIT, 0)}
    for c, (pixels, width) in glyphs.items():
        pen = TTGlyphPen(None)
        # un rettangolo per ogni striscia orizzontale di pixel
        for x, y in sorted(pixels):
            if (x - 1, y) in pixels:
                continue
            end = x
            while (end, y) in pixels:
                end += 1
            pen.moveTo((x * UNIT, y * UNIT))
            pen.lineTo((x * UNIT, (y + 1) * UNIT))
            pen.lineTo((end * UNIT, (y + 1) * UNIT))
            pen.lineTo((end * UNIT, y * UNIT))
            pen.closePath()
        shapes[names[c]] = pen.glyph()
        metrics[names[c]] = ((width + 1) * UNIT, min(x for x, _ in pixels) * UNIT)
    fb.setupGlyf(shapes)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=ascent * UNIT, descent=-descent * UNIT)
    fb.setupNameTable({"familyName": name, "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=ascent * UNIT, sTypoDescender=-descent * UNIT, sTypoLineGap=0,
                usWinAscent=ascent * UNIT, usWinDescent=descent * UNIT)
    fb.setupPost()
    # data fissa: rigenerare senza cambiare i disegni dà lo stesso file
    fb.font["head"].created = fb.font["head"].modified = 3818448000
    fb.font.recalcTimestamp = False
    fb.save(path)


def preview(path):
    from PIL import Image, ImageDraw, ImageFont

    text = ["È quello che facciamo noi da sempre. Tu le dai da bere, lei ti dà un po' di sole.",
            "Perché cammini in punta di gambo? «Sono foglie secche!» Più giù c'è già la città: così è.",
            "Quick zebras jump; vex my wolf & hyenas. 0123456789 +12% (3/4) - x2 · Fatto!",
            "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz",
            "Nonna Morchella  Mastro Coprino  Zia Vescia  Gallinaccio  Jack Wood  Kiwi"]
    height = 40 * len(text)
    im = Image.new("RGB", (1300, height * 3), "#f6ddb0")
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.rectangle([0, height * 2, 1300, height * 3], fill="#2d2433")
    for block, (name, ink) in enumerate([("Sottobosco", "#3a2e2a"), ("SottoboscoPiccolo", "#3a2e2a"), ("Sottobosco", "#f4ecdd")]):
        font = ImageFont.truetype(os.path.join(OUT, name + ".ttf"), EM * 2)
        for i, line in enumerate(text):
            d.text((10, block * height + i * 38), line, font=font, fill=ink)
    im.save(path)


if __name__ == "__main__":
    write_font("big", "Sottobosco", os.path.join(OUT, "Sottobosco.ttf"), 3, 11, 4)
    write_font("small", "Sottobosco Piccolo", os.path.join(OUT, "SottoboscoPiccolo.ttf"), 3, 10, 3)
    if len(sys.argv) > 1:
        preview(sys.argv[1])
