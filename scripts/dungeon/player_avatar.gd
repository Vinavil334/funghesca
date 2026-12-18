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
## Lampo chiaro quando un colpo arriva (secondi rimasti).
var flash := 0.0


func set_walking(walking: bool) -> void:
	if walking:
		_step_count += 1
		frame = 1 + _step_count % 2
	else:
		frame = 0
	queue_redraw()


func face(dir: Vector2i) -> void:
	# solo le quattro direzioni: un passo nullo o in diagonale non cambia dove si guarda
	if not ROWS.has(dir):
		if dir == Vector2i.ZERO:
			return
		dir = Vector2i(signi(dir.x), 0) if absi(dir.x) >= absi(dir.y) else Vector2i(0, signi(dir.y))
	facing = dir
	queue_redraw()


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta)
		queue_redraw()


func _draw() -> void:
	# ombra ovale sotto i piedi, la stessa di nemici e oggetti
	EnemyLayer.draw_shadow(self, Vector2(0, 10), 18)
	var region := Rect2(frame * SIZE, ROWS[facing] * SIZE, SIZE, SIZE)
	draw_texture_rect_region(sheet, Rect2(-SIZE / 2.0, -SIZE / 2.0 - 2, SIZE, SIZE), region, Color(3, 3, 3) if flash > 0.0 else Color.WHITE)
