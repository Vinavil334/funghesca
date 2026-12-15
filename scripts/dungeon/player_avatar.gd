class_name PlayerAvatar
extends Node2D
## Il funghetto sulla mappa: ombra, direzione e passi animati.
## Foglio art/characters/funghetto.png: righe giù, su, sinistra, destra; colonne fermo, passo A, passo B.

const SIZE := 24
## Foglio dello sprite: il funghetto di default, Porcino per il compagno che segue.
@export var sheet: Texture2D = preload("res://art/characters/funghetto.png")
const ROWS := {Vector2i.DOWN: 0, Vector2i.UP: 1, Vector2i.LEFT: 2, Vector2i.RIGHT: 3}

var facing := Vector2i.DOWN
var frame := 0
var _step_count := 0


func set_walking(walking: bool) -> void:
	if walking:
		_step_count += 1
		frame = 1 + _step_count % 2
	else:
		frame = 0
	queue_redraw()


func face(dir: Vector2i) -> void:
	facing = dir
	queue_redraw()


func _draw() -> void:
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.45
	# ombra: tre righe di pixel a forma di ellisse sotto i piedi
	draw_rect(Rect2(-7, 8, 14, 1), shadow)
	draw_rect(Rect2(-9, 9, 18, 2), shadow)
	draw_rect(Rect2(-7, 11, 14, 1), shadow)
	var region := Rect2(frame * SIZE, ROWS[facing] * SIZE, SIZE, SIZE)
	draw_texture_rect_region(sheet, Rect2(-SIZE / 2.0, -SIZE / 2.0 - 2, SIZE, SIZE), region)
