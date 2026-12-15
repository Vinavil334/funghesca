class_name Village
extends Node2D
## Il villaggio: zona sicura disegnata a mano (data/village.json). Si cammina come nel dungeon,
## con il compagno che segue. Una piazza con l'Anello delle fate al centro, due vie con case e
## botteghe e i vicoli che le uniscono. Nonna Morchella racconta la storia e gli abitanti
## (data/abitanti.json) dicono la loro. Si interagisce con Invio (o Spazio, o E) guardando
## qualcuno o un edificio, o stando su una casella speciale (porta, Anello, ingresso).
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
## Caselle degli edifici che si aprono guardandoli: casella -> luogo (come `places`).
var building_places := {}
## Sentieri e piazza: casella -> ":" o "+".
var ground := {}
var cell := Vector2i.ZERO
var trail := FollowerTrail.new()
var followers: Array[PlayerAvatar] = []
var moving := false
## Chi sta dove: casella -> "morchella" o id di un abitante.
var npcs := {}
var _panel_was_open := false
var dialogue: DialoguePanel
var pause_menu: PauseMenu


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
	village_layer.setup(building_cells, places, npcs, ground)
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
	pause_menu = PauseMenu.new()
	$Hud.add_child(pause_menu)
	for l in [title_label]:
		l.add_theme_color_override("font_color", Palette.AVENA)
		l.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	_update_title()
	if GameState.return_message != "":
		toast.show_message(GameState.return_message)
		GameState.return_message = ""
	GameState.save_game()
	_tell_pending_story()


## Chiudendo la finestra dal villaggio la partita si salva.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()


## Costruisce la griglia dal disegno in data/village.json.
func _build() -> void:
	var data := GameData.village()
	var rows: Array = data["layout"]
	level = DungeonFloor.new(String(rows[0]).length(), rows.size())
	var ground_rows: Array = data.get("terreno", [])
	for y in ground_rows.size():
		for x in String(ground_rows[y]).length():
			var g := String(ground_rows[y])[x]
			if g != ".":
				ground[Vector2i(x, y)] = g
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
					building_places[c] = "bottega"
					if not building_cells.has("bottega"):
						building_cells["bottega"] = c
				"E":
					blocked[c] = true
					building_places[c] = "partenza"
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
					npcs[c] = "morchella"
				"N":
					blocked[c] = true
					building_places[c] = "micelio"
					if not building_cells.has("nodo"):
						building_cells["nodo"] = c
				"n":
					places[c] = "micelio"
				"H":
					blocked[c] = true
					# angolo in alto a sinistra di una casetta 2x2
					if (x == 0 or row[x - 1] != "H") and (y == 0 or String(rows[y - 1])[x] != "H"):
						if not building_cells.has("case"):
							building_cells["case"] = []
						building_cells["case"].append(c)
				_:
					for id in GameState.present_villagers():
						if GameData.villagers()[id]["lettera"] == ch:
							blocked[c] = true
							npcs[c] = id
	level.explored.fill(1)


func _process(_delta: float) -> void:
	if _panel_was_open and not panel.visible:
		# appena chiuso un pannello: arrivi al villaggio e storia da raccontare (consegne al Nodo)
		_panel_was_open = false
		_refresh_npcs()
		GameState.save_game()
		_tell_pending_story()
	_panel_was_open = panel.visible
	if moving or panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible:
		village_layer.prompt = ""
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()
	village_layer.prompt = prompt_text()
	village_layer.prompt_at = player.position + Vector2(0, -14)


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_TAB]:
		inventory_panel.open()
		get_viewport().set_input_as_handled()
	elif not moving and (event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E)):
		if interact():
			get_viewport().set_input_as_handled()


## Con chi o con cosa si interagisce adesso: [tipo, id] con tipo "npc" o "luogo", oppure [].
## Prima chi o cosa si sta guardando, poi la casella su cui si sta.
func interaction_target() -> Array:
	var ahead := cell + player.facing
	if npcs.has(ahead):
		return ["npc", npcs[ahead]]
	if building_places.has(ahead):
		return ["luogo", building_places[ahead]]
	if places.has(ahead):
		return ["luogo", places[ahead]]
	if places.has(cell):
		return ["luogo", places[cell]]
	return []


## Interagisce con quello che c'è davanti (o sotto). Falso se non c'è niente.
func interact() -> bool:
	var target := interaction_target()
	if target.is_empty():
		return false
	if target[0] == "npc":
		talk(target[1])
	else:
		panel.open(target[1])
	return true


## Il suggerimento sopra la testa: cosa farebbe Invio adesso.
func prompt_text() -> String:
	var target := interaction_target()
	if target.is_empty():
		return ""
	if target[0] == "npc":
		return "parla"
	return {"bottega": "entra in Bottega", "anello": "Anello delle fate", "partenza": "parti", "micelio": "leggi le missioni"}.get(target[1], "guarda")


func _step(dir: Vector2i) -> void:
	player.face(dir)
	var target := cell + dir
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


## Parlare con qualcuno. Nonna Morchella racconta ciò che è successo, altrimenti dà un consiglio;
## gli abitanti dicono la loro battuta del momento.
func talk(who: String = "morchella") -> void:
	if who != "morchella":
		dialogue.play([[GameData.villagers()[who]["name"], GameState.villager_line(who)]])
	elif not GameState.story_pending.is_empty():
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
	GameState.save_game()
	_refresh_followers()
	if moment.has("unisce"):
		var hero: Dictionary = GameData.combatants()["heroes"][moment["unisce"]]
		toast.show_message("%s si unisce alla squadra (livello %d)!" % [hero["name"], int(hero.get("livello_iniziale", 1))])
	_tell_pending_story()


## Rimette gli abitanti (qualcuno può essere appena arrivato grazie a una missione).
func _refresh_npcs() -> void:
	var rows: Array = GameData.village()["layout"]
	for id in GameState.present_villagers():
		if npcs.values().has(id):
			continue
		for y in rows.size():
			var x := String(rows[y]).find(GameData.villagers()[id]["lettera"])
			if x >= 0:
				var c := Vector2i(x, y)
				if c in trail.cells:
					trail.place(level, cell, followers.size(), blocked.merged({c: true}))
					for i in followers.size():
						followers[i].position = _center(trail.cells[i])
				blocked[c] = true
				npcs[c] = id
	village_layer.npcs = npcs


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
	get_tree().change_scene_to_file.call_deferred(DUNGEON_SCENE)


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
