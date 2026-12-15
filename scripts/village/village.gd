class_name Village
extends Node2D
## Il villaggio: zona sicura disegnata a mano (data/village.json). Si cammina come nel dungeon,
## con il compagno che segue; passando sui luoghi si aprono Bottega, Anello delle fate e partenza.
## Frecce o WASD per muoversi, I o Tab per lo zaino.

const TILE := FloorView.TILE
const STEP_TIME := 0.16
const DUNGEON_SCENE := "res://scenes/dungeon_run.tscn"

@onready var floor_view: FloorView = $FloorView
@onready var village_layer: VillageLayer = $VillageLayer
@onready var player: PlayerAvatar = $Player
@onready var partner: PlayerAvatar = $Partner
@onready var camera: Camera2D = $Player/Camera2D
@onready var title_label: Label = $Hud/Title
@onready var toast: Toast = $Hud/Toast
@onready var inventory_panel: InventoryPanel = $Hud/InventoryPanel
@onready var panel: VillagePanel = $Hud/VillagePanel

var level: DungeonFloor
## Caselle occupate dagli edifici: non si attraversano.
var blocked := {}
## Caselle speciali: casella -> "bottega", "anello", "partenza".
var places := {}
var building_cells := {}
var cell := Vector2i.ZERO
var partner_cell := Vector2i.ZERO
var moving := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Palette.MUSCHIO_PROFONDO)
	GameState.ensure_started()
	_build()
	floor_view.use_village_look()
	floor_view.show_floor(level)
	var all: Array[Vector2i] = []
	for y in level.height:
		for x in level.width:
			all.append(Vector2i(x, y))
	floor_view.set_visible_cells(all)
	village_layer.setup(building_cells, places)
	player.position = _center(cell)
	partner.position = _center(partner_cell)
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	inventory_panel.in_village = true
	panel.depart_requested.connect(_depart)
	for l in [title_label]:
		l.add_theme_color_override("font_color", Palette.AVENA)
		l.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	_update_title()
	if GameState.return_message != "":
		toast.show_message(GameState.return_message)
		GameState.return_message = ""


## Costruisce la griglia dal disegno in data/village.json.
func _build() -> void:
	var data := GameData.village()
	var rows: Array = data["layout"]
	level = DungeonFloor.new(String(rows[0]).length(), rows.size())
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			var c := Vector2i(x, y)
			var ch := row[x]
			if ch != "#":
				level.set_tile(c, DungeonFloor.FLOOR)
			match ch:
				"B":
					blocked[c] = true
					if not building_cells.has("bottega"):
						building_cells["bottega"] = c
				"E":
					blocked[c] = true
					if not building_cells.has("ingresso"):
						building_cells["ingresso"] = c
				"b":
					places[c] = "bottega"
				"A":
					places[c] = "anello"
					building_cells["anello"] = c
				"e":
					places[c] = "partenza"
				"S":
					cell = c
	level.explored.fill(1)
	partner_cell = cell + Vector2i.LEFT


func _process(_delta: float) -> void:
	if moving or panel.visible or inventory_panel.visible:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or inventory_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_TAB]:
		inventory_panel.open()
		get_viewport().set_input_as_handled()


func _step(dir: Vector2i) -> void:
	player.face(dir)
	var target := cell + dir
	if not level.is_walkable(target) or blocked.has(target):
		return
	moving = true
	var previous := cell
	if target == partner_cell:
		partner_cell = cell
	cell = target
	if partner_cell != cell and partner_cell != previous:
		var pdir := previous - partner_cell
		if absi(pdir.x) + absi(pdir.y) == 1:
			partner.face(pdir)
		partner_cell = previous
	player.set_walking(true)
	partner.set_walking(true)
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", _center(cell), STEP_TIME)
	tween.tween_property(partner, "position", _center(partner_cell), STEP_TIME)
	await tween.finished
	player.set_walking(false)
	partner.set_walking(false)
	moving = false
	if places.has(cell):
		panel.open(places[cell])


func _depart() -> void:
	GameState.start_expedition()
	get_tree().change_scene_to_file(DUNGEON_SCENE)


func _update_title() -> void:
	title_label.text = "%s   ·   %d ghiande" % [GameData.village()["name"], GameState.ghiande]


func _center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0


func _held_direction() -> Vector2i:
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		return Vector2i.LEFT
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		return Vector2i.RIGHT
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		return Vector2i.UP
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		return Vector2i.DOWN
	return Vector2i.ZERO
