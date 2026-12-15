class_name VillageLayer
extends Node2D
## Disegna gli edifici del villaggio sopra il prato: Bottega, ingresso del dungeon,
## Anello delle fate (funghetti in cerchio) e qualche lucciola. Cartelli con i nomi.

const TILE := FloorView.TILE
const BOTTEGA := preload("res://art/village/bottega.png")
const INGRESSO := preload("res://art/village/ingresso.png")
const DECOS := preload("res://art/dungeon/decorations.png")
const MORCHELLA := preload("res://art/characters/morchella.png")

var buildings := {}
var places := {}
var _time := 0.0


func setup(building_cells: Dictionary, place_cells: Dictionary) -> void:
	buildings = building_cells
	places = place_cells
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.4
	if buildings.has("anello"):
		var center := Vector2(buildings["anello"] * TILE) + Vector2(TILE, TILE) / 2.0
		var ring := Palette.MUSCHIO_SCURO
		ring.a = 0.6
		draw_circle(center, TILE * 1.6, ring)
		for k in 10:
			var a := TAU * k / 10.0
			var p := center + Vector2(cos(a), sin(a) * 0.8) * TILE * 1.7
			draw_rect(Rect2(p.round() + Vector2(-5, 6), Vector2(10, 2)), shadow)
			draw_texture_rect_region(DECOS, Rect2(p.round() - Vector2(12, 12), Vector2(TILE, TILE)), Rect2(5 * TILE, 0, TILE, TILE))
		var glow := Palette.LUCCIOLA
		glow.a = 0.25 + 0.15 * sin(_time * 2.0)
		draw_circle(center, 5.0, glow)
		_sign(font, center + Vector2(0, -TILE * 2.3), "Anello delle fate")
	if buildings.has("bottega"):
		var top_left := Vector2(buildings["bottega"] * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 66), Vector2(64, 6)), shadow)
		draw_texture(BOTTEGA, top_left)
		_sign(font, top_left + Vector2(36, -4), "Bottega")
	if buildings.has("ingresso"):
		var top_left := Vector2(buildings["ingresso"] * TILE)
		draw_texture(INGRESSO, top_left)
		_sign(font, top_left + Vector2(24, -2), "Spedizioni")
	if buildings.has("morchella"):
		var c := Vector2(buildings["morchella"] * TILE) + Vector2(TILE, TILE) / 2.0
		draw_rect(Rect2(c + Vector2(-9, 9), Vector2(18, 2)), shadow)
		var bob := roundf(sin(_time * 2.0) * 0.6)  # sta ferma, ma respira
		draw_texture_rect_region(MORCHELLA, Rect2(c + Vector2(-12, -14 + bob), Vector2(TILE, TILE)), Rect2(0, 0, TILE, TILE))
		_sign(font, c + Vector2(0, -16), "Nonna Morchella")
	# lucciole sopra la radura
	for i in 10:
		var p := Vector2(80 + (i * 137) % 480, 70 + (i * 71) % 220) + Vector2(sin(_time * 0.8 + i) * 10, cos(_time * 0.6 + i * 2) * 6)
		var g := Palette.LUCCIOLA
		g.a = 0.2 + 0.15 * sin(_time * 3.0 + i)
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(5, 5)), g)
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Palette.LUCCIOLA)


func _sign(font: Font, center: Vector2, text: String) -> void:
	var size := 8
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8
	var r := Rect2(center.x - w / 2.0, center.y - 10, w, 11)
	draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	draw_rect(r, Palette.BIGLIETTO)
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Palette.INCHIOSTRO)
