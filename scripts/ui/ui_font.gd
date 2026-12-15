class_name UiFont
extends RefCounted
## I font del gioco, pixel art e liberi (licenza OFL, in art/fonts). Ogni font è nitido solo a
## certe dimensioni (quelle della sua griglia di pixel), quindi le dimensioni chieste si
## arrotondano a quelle buone:
## - fino a 11: Pixelify Sans a 10 (etichette piccole, suggerimenti);
## - da 12 a 17: Jersey 15 a 16 (testo, elenchi, dialoghi);
## - da 18 a 25: Jersey 10 a 19 (titoli, nomi, targhette);
## - oltre: Jersey 10 a 28 (banner).
## Senza antialiasing, come gli sprite. Tutto il testo si disegna da qui.

const SMALL_PATH := "res://art/fonts/PixelifySans.ttf"
const TEXT_PATH := "res://art/fonts/Jersey15.ttf"
const TITLE_PATH := "res://art/fonts/Jersey10.ttf"

static var _fonts := {}


static func _load(path: String) -> Font:
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


## Pixelify a 10 ha gli spazi troppo stretti: un pixel in più tra le parole.
static func _small() -> Font:
	if not _fonts.has("small"):
		var v := FontVariation.new()
		v.base_font = _load(SMALL_PATH)
		v.set_spacing(TextServer.SPACING_SPACE, 2)
		_fonts["small"] = v
	return _fonts["small"]


## Font e dimensione nitida per una dimensione chiesta.
static func pick(size: int) -> Array:
	if size <= 11:
		return [_small(), 10]
	if size <= 17:
		return [_load(TEXT_PATH), 16]
	if size <= 25:
		return [_load(TITLE_PATH), 19]
	return [_load(TITLE_PATH), 28]


static func text() -> Font:
	return _load(TEXT_PATH)


static func title() -> Font:
	return _load(TITLE_PATH)


static func width(s: String, size: int) -> float:
	var f: Array = pick(size)
	return f[0].get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, f[1]).x


static func draw(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f: Array = pick(size)
	ci.draw_string(f[0], pos.round(), s, align, w, f[1], color)


static func draw_multiline(ci: CanvasItem, pos: Vector2, s: String, w: float, size: int, color: Color, max_lines := -1) -> void:
	var f: Array = pick(size)
	ci.draw_multiline_string(f[0], pos.round(), s, HORIZONTAL_ALIGNMENT_LEFT, w, f[1], max_lines, color)
