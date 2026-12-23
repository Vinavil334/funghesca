class_name PlaceSign
extends Control
## La tavoletta in alto a sinistra: il nome del posto (o del piano) e, al villaggio, le ghiande.

const ITEMS := preload("res://art/items/items.png")
## L'icona della ghianda in items.png.
const ACORN := Rect2(5 * 24 + 3, 3, 18, 18)

## Il nome, già tradotto.
var text := "":
	set(value):
		if value != text:
			text = value
			queue_redraw()
## Quante ghiande mostrare (-1 = niente ghiande).
var acorns := -1:
	set(value):
		if value != acorns:
			acorns = value
			queue_redraw()


func _draw() -> void:
	if text == "":
		return
	var name_w := UiFont.width(text, 13)
	var w := name_w + 26
	var count := str(acorns)
	if acorns >= 0:
		w += 30 + UiFont.width(count, 13)
	UiDraw.patch(self, "tavoletta", Rect2(0, 0, roundf(w), 28))
	_carve(Vector2(13, 18), text, Palette.AVENA)
	if acorns >= 0:
		draw_texture_rect_region(ITEMS, Rect2(name_w + 21, 4, 18, 18), ACORN)
		_carve(Vector2(name_w + 41, 18), count, Palette.LUCCIOLA)


## Una scritta con l'ombra sotto, come incisa nel legno.
func _carve(at: Vector2, words: String, color: Color) -> void:
	UiFont.draw(self, at + Vector2(0, 1), words, 13, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, at, words, 13, color)
