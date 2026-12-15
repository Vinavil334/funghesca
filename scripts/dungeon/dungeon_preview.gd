extends Node2D
## Prototipo: mostra un piano generato e ci fa camminare un funghetto, un passo per turno.
## Frecce per muoversi, R per un nuovo piano, la scala porta al piano successivo.
## Grafica provvisoria disegnata con _draw(): verrà sostituita da TileMapLayer e sprite.

const TILE := 16
const MAP_W := 40
const MAP_H := 21

var generator := DungeonGenerator.new()
var level: DungeonFloor
var player := Vector2i.ZERO
var turns := 0


func _ready() -> void:
	generator.width = MAP_W
	generator.height = MAP_H
	GameState.start_expedition()
	_new_floor()


func _new_floor() -> void:
	level = generator.generate(GameState.floor_seed())
	player = level.start
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		GameState.start_expedition()
		_new_floor()
		return
	var dir := Vector2i.ZERO
	if event.is_action_pressed("ui_left"):
		dir = Vector2i.LEFT
	elif event.is_action_pressed("ui_right"):
		dir = Vector2i.RIGHT
	elif event.is_action_pressed("ui_up"):
		dir = Vector2i.UP
	elif event.is_action_pressed("ui_down"):
		dir = Vector2i.DOWN
	if dir != Vector2i.ZERO:
		_step(dir)


## Un passo è un turno: qui in futuro si muoveranno anche i nemici.
func _step(dir: Vector2i) -> void:
	var target := player + dir
	if not level.is_walkable(target):
		return
	player = target
	turns += 1
	if level.get_tile(player) == DungeonFloor.STAIRS:
		GameState.floor_number += 1
		_new_floor()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_W * TILE, 360)), Palette.INCHIOSTRO_PROFONDO)
	for y in level.height:
		for x in level.width:
			var cell := Vector2i(x, y)
			var r := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE))
			match level.get_tile(cell):
				DungeonFloor.FLOOR:
					draw_rect(r, Palette.MUSCHIO_SCURO)
					if (x * 7 + y * 13) % 5 == 0:
						draw_rect(Rect2(r.position + Vector2(5, 9), Vector2(2, 2)), Palette.MUSCHIO)
				DungeonFloor.STAIRS:
					draw_rect(r, Palette.HUMUS)
					for i in 3:
						draw_rect(Rect2(r.position + Vector2(3, 3 + i * 4), Vector2(10, 2)), Palette.NOCCIOLA)
				_:
					if _touches_floor(cell):
						draw_rect(r, Palette.CORTECCIA)
						draw_rect(Rect2(r.position, Vector2(TILE, 2)), Palette.NOCCIOLA)
	_draw_mushroom(Vector2(player * TILE))
	var hud := "Piano %d  ·  turni %d  ·  frecce per muoverti, R per un nuovo piano" % [GameState.floor_number, turns]
	draw_string(ThemeDB.fallback_font, Vector2(8, MAP_H * TILE + 16), hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AVENA)


func _touches_floor(cell: Vector2i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if level.is_walkable(cell + Vector2i(dx, dy)):
				return true
	return false


func _draw_mushroom(p: Vector2) -> void:
	# Funghetto provvisorio 16x16: contorno prugna, cappello rosa canina con puntini, gambo avena.
	draw_rect(Rect2(p + Vector2(2, 2), Vector2(12, 7)), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(10, 5)), Palette.ROSA_CANINA)
	draw_rect(Rect2(p + Vector2(5, 4), Vector2(2, 2)), Palette.PANNA)
	draw_rect(Rect2(p + Vector2(10, 5), Vector2(1, 1)), Palette.PANNA)
	draw_rect(Rect2(p + Vector2(4, 9), Vector2(8, 6)), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(p + Vector2(5, 9), Vector2(6, 5)), Palette.AVENA)
	draw_rect(Rect2(p + Vector2(6, 10), Vector2(1, 2)), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(p + Vector2(9, 10), Vector2(1, 2)), Palette.PRUGNA_NOTTE)
