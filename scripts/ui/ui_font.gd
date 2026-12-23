class_name UiFont
extends RefCounted
## I font del gioco, liberi (licenza OFL, in art/fonts).
## Il gioco si disegna alla risoluzione della finestra (stretch "canvas_items"): gli sprite restano
## pixel art ingranditi, il testo invece si disegna con tutti i pixel dello schermo, così si legge bene.
## - fino a 11: Fredoka a 11 (etichette piccole, suggerimenti);
## - da 12 a 16: Fredoka a 13 (testo, elenchi);
## - 17: Fredoka a 15 (dialoghi);
## - da 18 a 25: Jersey 10 a 19 (titoli, nomi, targhette, in stile pixel);
## - da 26 a 40: Jersey 10 a 28 (banner);
## - oltre: Jersey 10 a 56 (il titolo del gioco).
## Fredoka ha l'antialiasing, Jersey no (è disegnato su una griglia di pixel).
## Tutto il testo si disegna da qui, ed è qui che si traduce (Lang.t): le frasi fisse del codice
## arrivano in italiano e si mostrano nella lingua scelta.

const BODY_PATH := "res://art/fonts/Fredoka.ttf"
const TITLE_PATH := "res://art/fonts/Jersey10.ttf"

static var _fonts := {}
## Testo grande (opzione di accessibilità): il testo di Fredoka si disegna due punti più grande
## (uno solo per le etichette piccole, che stanno in righe strette come i suggerimenti dei tasti).
## I titoli in Jersey 10 sono già grandi e restano uguali.
static var large := false


static func _load(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


## Fredoka è un font variabile: peso medio, più pieno del normale sui fondi scuri.
static func _body() -> Font:
	if not _fonts.has("body"):
		var v := FontVariation.new()
		v.base_font = _load(BODY_PATH)
		v.variation_opentype = {"wght": 500}
		_fonts["body"] = v
	return _fonts["body"]


## Font e dimensione per una dimensione chiesta.
static func pick(size: int) -> Array:
	var extra := 2 if large else 0
	if size <= 11:
		return [_body(), 11 + extra / 2]
	if size <= 16:
		return [_body(), 13 + extra]
	if size == 17:
		return [_body(), 15 + extra]
	if size <= 25:
		return [_load(TITLE_PATH), 19]
	if size <= 40:
		return [_load(TITLE_PATH), 28]
	return [_load(TITLE_PATH), 56]


static func text() -> Font:
	return _body()


static func title() -> Font:
	return _load(TITLE_PATH)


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
static func draw_typed(ci: CanvasItem, pos: Vector2, s: String, w: float, size: int, color: Color, count: int) -> void:
	var f: Array = pick(size)
	var font: Font = f[0]
	var line_h := font.get_height(f[1])
	var left := count
	var y := 0.0
	for line in wrap_lines(s, w, size):
		if left <= 0:
			break
		ci.draw_string(font, (pos + Vector2(0, y)).round(), line.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], color)
		left -= line.length() + 1
		y += line_h
