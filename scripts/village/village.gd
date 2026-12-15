class_name Village
extends Node2D
## Il villaggio: zona sicura disegnata a mano (data/village.json). Si cammina come nel dungeon,
## con il compagno che segue; passando sui luoghi si aprono Bottega, Anello delle fate e partenza.
## Nonna Morchella racconta la storia: le si parla camminandole addosso.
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
var trail := FollowerTrail.new()
var followers: Array[PlayerAvatar] = []
var moving := false
var npc_cell := Vector2i(-1, -1)
var dialogue: DialoguePanel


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
	followers = DungeonRun.make_followers(self, partner)
	trail.place(level, cell, followers.size(), blocked)
	for i in followers.size():
		followers[i].position = _center(trail.cells[i])
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	inventory_panel.in_village = true
	panel.depart_requested.connect(_depart)
	panel.party_changed.connect(_refresh_followers)
	dialogue = DialoguePanel.new()
	$Hud.add_child(dialogue)
	for l in [title_label]:
		l.add_theme_color_override("font_color", Palette.AVENA)
		l.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	_update_title()
	if GameState.return_message != "":
		toast.show_message(GameState.return_message)
		GameState.return_message = ""
	_tell_pending_story()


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
				"M":
					blocked[c] = true
					npc_cell = c
					building_cells["morchella"] = c
	level.explored.fill(1)


func _process(_delta: float) -> void:
	if moving or panel.visible or inventory_panel.visible or dialogue.visible:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or inventory_panel.visible or dialogue.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_TAB]:
		inventory_panel.open()
		get_viewport().set_input_as_handled()


func _step(dir: Vector2i) -> void:
	player.face(dir)
	var target := cell + dir
	if target == npc_cell:
		talk()
		return
	if not level.is_walkable(target) or blocked.has(target):
		return
	moving = true
	var previous := cell
	cell = target
	var before := trail.cells.duplicate()
	trail.advance(previous, cell)
	player.set_walking(true)
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", _center(cell), STEP_TIME)
	DungeonRun.walk_followers(followers, before, trail.cells, cell, tween, _center)
	await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)
	moving = false
	if places.has(cell):
		panel.open(places[cell])


## Parlare con Nonna Morchella: racconta ciò che è successo, altrimenti dà un consiglio.
func talk() -> void:
	if not GameState.story_pending.is_empty():
		_tell_pending_story()
	else:
		dialogue.play([["Nonna Morchella", GameState.current_hint()]])


## Racconta i momenti della storia in attesa, uno dopo l'altro. Chi si unisce compare subito in fila.
func _tell_pending_story() -> void:
	var moment := GameState.next_story()
	if moment.is_empty():
		return
	dialogue.play(moment["battute"])
	await dialogue.finished
	_refresh_followers()
	if moment.has("unisce"):
		var hero: Dictionary = GameData.combatants()["heroes"][moment["unisce"]]
		toast.show_message("%s si unisce alla squadra (livello %d)!" % [hero["name"], int(hero.get("livello_iniziale", 1))])
	_tell_pending_story()


## Rifà la fila dei compagni (dopo un cambio di squadra o un nuovo arrivo).
func _refresh_followers() -> void:
	for f in followers:
		if f != partner:
			f.queue_free()
	followers = DungeonRun.make_followers(self, partner)
	trail.place(level, cell, followers.size(), blocked)
	for i in followers.size():
		followers[i].position = _center(trail.cells[i])


func _depart(dungeon_id: String) -> void:
	GameState.start_expedition(-1, dungeon_id)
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
