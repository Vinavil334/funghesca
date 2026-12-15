class_name Minimap
extends Control
## Minimappa del piano: mostra solo ciò che il giocatore ha già esplorato.
## Piccola in alto a destra; con M diventa grande al centro dello schermo.

const SMALL_CELL := 3
const BIG_CELL := 7

var level: DungeonFloor
var player := Vector2i.ZERO
var big := false
var _blink := 0.0


func _process(delta: float) -> void:
	_blink = fmod(_blink + delta, 0.8)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		big = not big
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if level == null:
		return
	var cell_size := BIG_CELL if big else SMALL_CELL
	var map_size := Vector2(level.width, level.height) * cell_size
	var screen := get_viewport_rect().size
	var origin := (screen - map_size) / 2 if big else Vector2(screen.x - map_size.x - 8, 8)
	origin = origin.floor()

	var panel := Palette.INCHIOSTRO_PROFONDO
	panel.a = 0.55 if big else 0.4
	draw_rect(Rect2(origin - Vector2(3, 3), map_size + Vector2(6, 6)), panel)

	var ground := Palette.AVENA
	ground.a = 0.75
	for y in level.height:
		for x in level.width:
			var cell := Vector2i(x, y)
			if not level.is_explored(cell) or not level.is_walkable(cell):
				continue
			var r := Rect2(origin + Vector2(cell) * cell_size, Vector2(cell_size, cell_size))
			if level.get_tile(cell) == DungeonFloor.STAIRS:
				draw_rect(r.grow(1), Palette.ROSA_CANINA)
			else:
				draw_rect(r, ground)

	if _blink < 0.55:
		var p := Rect2(origin + Vector2(player) * cell_size, Vector2(cell_size, cell_size)).grow(1)
		draw_rect(p, Palette.LUCCIOLA)
