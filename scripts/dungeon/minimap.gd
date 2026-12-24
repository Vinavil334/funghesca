class_name Minimap
extends Control
## Minimappa del piano: mostra solo ciò che il giocatore ha già esplorato.
## Piccola in alto a destra; con M diventa grande al centro dello schermo.

const SMALL_CELL := 3
const BIG_CELL := 7

var level: DungeonFloor
var player := Vector2i.ZERO
var big := false
## Rivelati dalle abilità di esplorazione: oggetti (dalle celle di loot), scala, stanze.
var loot: FloorItems
## Scrigni e radici grigie: si segnano quando si vedono o con le abilità.
var features: FloorFeatures
## Il luogo del piano: le sue cose si segnano quando si vedono, finché non si usano.
var place: FloorPlace
var show_items := false
var show_stairs := false
var show_rooms := false
var _blink := 0.0


func reset_reveals() -> void:
	show_items = false
	show_stairs = false
	show_rooms = false


func _process(delta: float) -> void:
	_blink = fmod(_blink + delta, 0.8)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mappa"):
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
			if not level.is_walkable(cell):
				continue
			var r := Rect2(origin + Vector2(cell) * cell_size, Vector2(cell_size, cell_size))
			if not level.is_explored(cell):
				if show_stairs and level.get_tile(cell) == DungeonFloor.STAIRS:
					draw_rect(r.grow(1), Palette.ROSA_CANINA)
				elif show_rooms and level.room_at(cell).has_area():
					var faint := Palette.TOPINA
					faint.a = 0.35
					draw_rect(r, faint)
				continue
			if level.get_tile(cell) == DungeonFloor.STAIRS:
				draw_rect(r.grow(1), Palette.ROSA_CANINA)
			else:
				draw_rect(r, ground)

	if show_items and loot != null:
		for c in loot.items:
			var r := Rect2(origin + Vector2(c) * cell_size, Vector2(cell_size, cell_size))
			draw_rect(r.grow(1 if big else 0), Palette.LUCCIOLA if String(loot.items[c]) != "ghiande" else Palette.MIELE_SCURO)
	if features != null:
		for c in features.chests:
			var chest: Dictionary = features.chests[c]
			var seen := features.revealed or (level.is_explored(c) and features.chest_visible(c, player))
			if chest["aperto"] or not seen:
				continue
			draw_rect(Rect2(origin + Vector2(c) * cell_size, Vector2(cell_size, cell_size)).grow(1), Palette.MIELE)
		for c in features.roots:
			if level.is_explored(c) or show_rooms:
				draw_rect(Rect2(origin + Vector2(c) * cell_size, Vector2(cell_size, cell_size)), Palette.LILLA_GRIGIO)
	if place != null:
		for c in place.things:
			if level.is_explored(c) and not place.things[c]:
				draw_rect(Rect2(origin + Vector2(c) * cell_size, Vector2(cell_size, cell_size)), Palette.CORALLO)
	if _blink < 0.55:
		var p := Rect2(origin + Vector2(player) * cell_size, Vector2(cell_size, cell_size)).grow(1)
		draw_rect(p, Palette.LUCCIOLA)
