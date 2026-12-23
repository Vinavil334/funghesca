class_name UiFont
extends RefCounted
## I caratteri del gioco. Il testo è scritto con "Sottobosco", un font pixel disegnato per Funghesca
## (tools/make_font.py), in due tagli: normale e piccolo. Un suo pixel è un pixel logico, quindi si usa
## solo a 16 e ai multipli interi, sempre nitido:
## - fino a 11: Sottobosco piccolo (etichette, suggerimenti);
## - da 12 a 25: Sottobosco (testo, elenchi, dialoghi, nomi e titoli sulla carta);
## - da 26 a 40: Sottobosco a scala 2 (cartelli tra le scene);
## - oltre: Sottobosco a scala 4 (il titolo del gioco).
## Con "Testo grande" il testo passa a Fredoka (OFL), liscio e più grande, per chi fatica coi pixel.
## I numeri dei danni restano in Jersey 10 (OFL).
## Tutto il testo si disegna da qui, ed è qui che si traduce (Lang.t): le frasi fisse del codice
## arrivano in italiano e si mostrano nella lingua scelta.

const TEXT_PATH := "res://art/fonts/Sottobosco.ttf"
const SMALL_PATH := "res://art/fonts/SottoboscoPiccolo.ttf"
const SMOOTH_PATH := "res://art/fonts/Fredoka.ttf"
const NUMBER_PATH := "res://art/fonts/Jersey10.ttf"

static var _fonts := {}
## Testo grande (opzione di accessibilità): elenchi, dialoghi ed etichette in Fredoka. I titoli
## restano nel font del gioco.
static var large := false


static func _load(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


## Fredoka è un font variabile: peso medio, più pieno del normale sui fondi scuri.
static func _smooth() -> Font:
	if not _fonts.has("smooth"):
		var v := FontVariation.new()
		v.base_font = _load(SMOOTH_PATH)
		v.variation_opentype = {"wght": 500}
		_fonts["smooth"] = v
	return _fonts["smooth"]


## Font e dimensione per una dimensione chiesta.
static func pick(size: int) -> Array:
	if large and size <= 17:
		return [_smooth(), 12 if size <= 11 else 15 if size <= 16 else 17]
	if size <= 11:
		return [_load(SMALL_PATH), 16]
	if size <= 25:
		return [_load(TEXT_PATH), 16]
	return [_load(TEXT_PATH), 32 if size <= 40 else 64]


static func text() -> Font:
	return pick(13)[0]


static func title() -> Font:
	return _load(NUMBER_PATH)


static func width(s: String, size: int) -> float:
	var f: Array = pick(size)
	return f[0].get_string_size(Lang.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, f[1]).x


## `s` accorciato con un punto finché sta in `w` pixel (per i nomi nelle file strette).
static func clip(s: String, size: int, w: float) -> String:
	if width(s, size) <= w:
		return s
	var short := s
	while short.length() > 1 and width(short + ".", size) > w:
		short = short.left(short.length() - 1)
	return short + "."


static func draw(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f: Array = pick(size)
	ci.draw_string(f[0], pos.round(), Lang.t(s), align, w, f[1], color)


## Un numero nel carattere dei titoli (pixel) a una grandezza precisa: i danni e le cure che
## saltano fuori negli scontri. Jersey 10 resta nitido sui multipli della sua griglia (19, 28, 38).
static func draw_number(ci: CanvasItem, pos: Vector2, s: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	ci.draw_string(title(), pos.round(), s, align, w, px, color)


static func draw_multiline(ci: CanvasItem, pos: Vector2, s: String, w: float, size: int, color: Color, max_lines := -1) -> void:
	var f: Array = pick(size)
	ci.draw_multiline_string(f[0], pos.round(), Lang.t(s), HORIZONTAL_ALIGNMENT_LEFT, w, f[1], max_lines, color)


## Divide il testo in righe larghe al massimo `w` (a capo tra le parole).
static func wrap_lines(s: String, w: float, size: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in s.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var attempt := word if line == "" else line + " " + word
			if line != "" and width(attempt, size) > w:
				lines.append(line)
				line = word
			else:
				line = attempt
		lines.append(line)
	return lines


## Come draw_multiline, ma mostra solo i primi `count` caratteri: le righe sono già quelle
## finali, così le parole non saltano a capo mentre si scrivono.
static func draw_typed(ci: CanvasItem, pos: Vector2, s: String, w: float, size: int, color: Color, count: int, line_height := 0.0) -> void:
	var f: Array = pick(size)
	var font: Font = f[0]
	var line_h := maxf(line_height, font.get_height(f[1]))
	var left := count
	var y := 0.0
	for line in wrap_lines(s, w, size):
		if left <= 0:
			break
		ci.draw_string(font, (pos + Vector2(0, y)).round(), line.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], color)
		left -= line.length() + 1
		y += line_h
