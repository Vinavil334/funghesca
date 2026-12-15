class_name FloorView
extends Node2D
## Disegna il piano con le tile da 24px: solo le caselle esplorate, e più scure
## quelle che il giocatore non vede in questo momento. Disegna solo ciò che sta nell'inquadratura.

const TILE := 24
const ATLAS := preload("res://art/dungeon/tiles.png")
# Colonne dell'atlante art/dungeon/tiles.png (vedi tools/make_art.py)
const FLOOR_VARIANTS := [0, 1, 2]
const FLOOR_MUSHROOM := 3
const WALL_TOP := 4
const WALL_FACE := 5
const STAIRS := 6

var level: DungeonFloor
## Caselle visibili ora (chiave Vector2i -> true).
var visible_now: Dictionary = {}


func show_floor(new_level: DungeonFloor) -> void:
	level = new_level
	visible_now.clear()
	queue_redraw()


func set_visible_cells(cells: Array[Vector2i]) -> void:
	visible_now.clear()
	for c in cells:
		visible_now[c] = true
	queue_redraw()


func _process(_delta: float) -> void:
	# la telecamera si muove con morbidezza: ridisegniamo l'inquadratura a ogni fotogramma
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var view := _view_rect_in_cells()
	var shade := Palette.INCHIOSTRO_PROFONDO
	shade.a = 0.55
	for y in range(view.position.y, view.end.y):
		for x in range(view.position.x, view.end.x):
			var cell := Vector2i(x, y)
			if not level.is_explored(cell):
				continue
			var column := _atlas_column(cell)
			if column < 0:
				continue
			var dest := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE))
			draw_texture_rect_region(ATLAS, dest, Rect2(column * TILE, 0, TILE, TILE))
			if not visible_now.has(cell):
				draw_rect(dest, shade)


func _atlas_column(cell: Vector2i) -> int:
	match level.get_tile(cell):
		DungeonFloor.STAIRS:
			return STAIRS
		DungeonFloor.FLOOR:
			# variante stabile per casella, così il pavimento non "sfarfalla"
			var h := absi(hash(cell))
			if h % 23 == 0:
				return FLOOR_MUSHROOM
			return FLOOR_VARIANTS[h % FLOOR_VARIANTS.size()]
		_:
			if level.is_walkable(cell + Vector2i.DOWN):
				return WALL_FACE
			return WALL_TOP


func _view_rect_in_cells() -> Rect2i:
	var canvas := get_canvas_transform()
	var size := get_viewport_rect().size
	var top_left := canvas.affine_inverse() * Vector2.ZERO
	var bottom_right := canvas.affine_inverse() * size
	var from := Vector2i((top_left / TILE).floor()) - Vector2i.ONE
	var to := Vector2i((bottom_right / TILE).ceil()) + Vector2i.ONE
	from = from.clamp(Vector2i.ZERO, Vector2i(level.width, level.height))
	to = to.clamp(Vector2i.ZERO, Vector2i(level.width, level.height))
	return Rect2i(from, to - from)
