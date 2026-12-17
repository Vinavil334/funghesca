class_name Village
extends Node2D
## Il villaggio: zona sicura disegnata a mano (data/village.json). Si cammina come nel dungeon,
## con il compagno che segue. Una piazza con l'Anello delle fate al centro, due vie con case e
## botteghe e i vicoli che le uniscono. Nonna Morchella racconta la storia e gli abitanti
## (data/abitanti.json) dicono la loro. Si interagisce con Invio (o Spazio, o E) guardando
## qualcuno o un edificio, o stando su una casella speciale (porta, Anello, ingresso).
## Frecce o WASD per muoversi (Maiusc per correre), I per lo zaino, Tab per la squadra.

const TILE := FloorView.TILE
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
## Quante caselle copre il disegno dell'Anello delle fate attorno al centro.
const RING_REACH := 2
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
## La scena in corso: chi è di passaggio e dopo quale battuta se ne va.
var _scene_walkers := {}
var _scene_leaving := {}
var party_panel: PartyPanel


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
	village_layer.map_size = Vector2(level.width, level.height) * TILE
	village_layer.setup(building_cells, places, npcs, ground)
	if not GameState.story_pending.is_empty():
		_stand_by_morchella()
	player.position = _center(cell)
	followers = DungeonRun.make_followers(self, partner)
	_place_trail()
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
	dialogue.line_started.connect(_on_scene_line)
	party_panel = PartyPanel.new()
	$Hud.add_child(party_panel)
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


## Caselle dove nelle scene non si mette nessuno: sopra l'Anello delle fate (il disegno è largo
## cinque caselle) e sulla casella sopra un abitante, dove c'è il suo cartello.
func _scene_clutter() -> Dictionary:
	var result := {}
	if building_cells.has("anello"):
		var ring: Vector2i = building_cells["anello"]
		for dy in range(-RING_REACH, RING_REACH + 1):
			for dx in range(-RING_REACH, RING_REACH + 1):
				result[ring + Vector2i(dx, dy)] = true
	for c: Vector2i in npcs:
		result[c + Vector2i.UP] = true
	return result


## Mette i compagni dietro al capo, lontano dall'Anello e dai cartelli se si può.
func _place_trail(extra: Dictionary = {}) -> void:
	var avoid := blocked.merged(extra)
	trail.place(level, cell, followers.size(), avoid.merged(_scene_clutter()))
	if cell in trail.cells:
		trail.place(level, cell, followers.size(), avoid)


## Con una storia da raccontare si comincia accanto a Nonna Morchella, girati verso di lei.
func _stand_by_morchella() -> void:
	var clutter := _scene_clutter()
	for c: Vector2i in npcs:
		if npcs[c] != "morchella":
			continue
		for d in [Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP]:
			if level.is_walkable(c + d) and not blocked.has(c + d) and not places.has(c + d) and not clutter.has(c + d):
				cell = c + d
				player.face(-d)
				return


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


## Secondi reali per un giorno intero al villaggio.
const DAY_SECONDS := 480.0


func _process(delta: float) -> void:
	# l'ora del giorno scorre (non durante i pannelli e la pausa) e chi parla ha il suo segno
	if not (pause_menu.visible or panel.visible):
		GameState.day_time = fmod(GameState.day_time + delta / DAY_SECONDS, 1.0)
	village_layer.day_time = GameState.day_time
	var speaker := dialogue.speaker()
	village_layer.speaker_at = speaker_position(speaker) if speaker != "" else Vector2.INF
	village_layer.in_scene = dialogue.visible
	var lights: Array[Vector2] = [player.position]
	for f in followers:
		if f.visible:
			lights.append(f.position)
	village_layer.party_at = lights
	village_layer.speaker_expr = dialogue.expression()
	village_layer.speaker_line_time = dialogue.line_time()
	if _panel_was_open and not panel.visible:
		# appena chiuso un pannello: arrivi al villaggio e storia da raccontare (consegne al Nodo)
		_panel_was_open = false
		_refresh_npcs()
		GameState.save_game()
		_tell_pending_story()
	_panel_was_open = panel.visible
	if moving or Transition.busy or panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible:
		village_layer.prompt = ""
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()
	village_layer.prompt = prompt_text()
	village_layer.prompt_at = player.position + Vector2(0, -14)


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("diario"):
		pause_menu.open_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("zaino"):
		inventory_panel.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("squadra"):
		party_panel.open()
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
	tween.tween_property(player, "position", _center(cell), DungeonRun.step_time())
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
## Con "scena" (data/storia.json) i personaggi arrivano camminando prima di parlare e gli ospiti
## se ne vanno alla fine (o dopo la battuta indicata in "escono").
func _tell_pending_story() -> void:
	var moment := GameState.next_story()
	if moment.is_empty():
		return
	var scene: Dictionary = moment.get("scena", {})
	moving = true
	var walkers := {}  # nome -> PlayerAvatar
	var hidden: Array[PlayerAvatar] = []
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in scene.get("arrivano", []):
		var path: String = heroes[id]["sprite"]
		for f in followers:
			if f.sheet != null and f.sheet.resource_path == path:
				f.visible = false
				hidden.append(f)
		walkers[id] = _spawn_walker(path)
	for id in scene.get("ospiti", []):
		if npcs.values().has(id):
			continue  # abita già qui: non si duplica
		walkers[id] = _spawn_walker("res://art/characters/%s.png" % id)
	if not walkers.is_empty():
		var spots := _free_spots_near(cell, walkers.size())
		var k := 0
		for id in walkers:
			_walk(walkers[id], _path_to(_entrance(), spots[k]), 0.08 * k)
			k += 1
		while _anyone_walking(walkers):
			await get_tree().process_frame
		for id in walkers:
			walkers[id].face(_toward(walkers[id], player.position))
		player.face(_toward(player, walkers.values()[0].position))
	moving = false
	_scene_walkers = walkers
	_scene_leaving = scene.get("escono", {})
	dialogue.play(moment["battute"])
	await dialogue.finished
	_scene_leaving = {}
	_scene_walkers = {}
	for id in walkers:
		if not is_instance_valid(walkers[id]):
			continue  # se n'è già andato
		if id in scene.get("arrivano", []):
			walkers[id].queue_free()
		elif not walkers[id].has_meta("leaving"):
			_leave(walkers[id])
	for f in hidden:
		if is_instance_valid(f):
			f.visible = true
	GameState.save_game()
	_refresh_followers()
	if moment.has("unisce"):
		var hero: Dictionary = heroes[moment["unisce"]]
		toast.show_message(Lang.t("%s si unisce alla squadra (livello %d)!") % [hero["name"], int(hero.get("livello_iniziale", 1))])
	_tell_pending_story()


func _anyone_walking(walkers: Dictionary) -> bool:
	for id in walkers:
		if is_instance_valid(walkers[id]) and walkers[id].has_meta("walking"):
			return true
	return false


## Durante una scena, a ogni battuta: chi deve andarsene (campo "escono") se ne va.
func _on_scene_line(i: int) -> void:
	for id in _scene_leaving:
		if int(_scene_leaving[id]) == i and _scene_walkers.has(id) and is_instance_valid(_scene_walkers[id]) and not _scene_walkers[id].has_meta("leaving"):
			_leave(_scene_walkers[id])


## Un personaggio di passaggio, sulla tana delle spedizioni.
func _spawn_walker(sheet_path: String) -> PlayerAvatar:
	var w := PlayerAvatar.new()
	w.sheet = load(sheet_path)
	add_child(w)
	move_child(w, player.get_index())
	w.position = _center(_entrance())
	return w


## La casella davanti alla tana delle spedizioni: di lì arriva e se ne va chi è di passaggio.
func _entrance() -> Vector2i:
	for c: Vector2i in places:
		if places[c] == "partenza":
			return c
	return cell


## Cammina lungo `path` una casella alla volta; finché cammina ha il metadato "walking".
func _walk(w: PlayerAvatar, path: Array[Vector2i], delay := 0.0) -> void:
	w.set_meta("walking", true)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for c in path:
		if not is_instance_valid(w):
			return
		w.face(_toward(w, _center(c)))
		w.set_walking(true)
		var tween := create_tween()
		tween.tween_property(w, "position", _center(c), 0.16)
		await tween.finished
		w.set_walking(false)
	if is_instance_valid(w):
		w.remove_meta("walking")


## Se ne va verso la tana e sparisce.
func _leave(w: PlayerAvatar) -> void:
	w.set_meta("leaving", true)
	var start := Vector2i((w.position / TILE).floor())
	await _walk(w, _path_to(start, _entrance()))
	if is_instance_valid(w):
		var tween := create_tween()
		tween.tween_property(w, "modulate:a", 0.0, 0.3)
		await tween.finished
		w.queue_free()


func _toward(w: Node2D, target: Vector2) -> Vector2i:
	var d := target - w.position
	if absf(d.x) > absf(d.y):
		return Vector2i.RIGHT if d.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if d.y > 0 else Vector2i.UP


## Caselle libere vicine a `center` (non della squadra, non occupate), dalle più vicine.
func _free_spots_near(center: Vector2i, count: int) -> Array[Vector2i]:
	var taken := _scene_clutter()
	taken[center] = true
	for c in trail.cells:
		taken[c] = true
	# tutte le caselle raggiungibili lì vicino...
	var candidates: Array[Vector2i] = []
	var seen := {center: true}
	var queue: Array[Vector2i] = [center]
	var head := 0
	while head < queue.size() and candidates.size() < 40:
		var c := queue[head]
		head += 1
		if not taken.has(c) and not places.has(c):
			candidates.append(c)
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if not seen.has(n) and level.is_walkable(n) and not blocked.has(n):
				seen[n] = true
				queue.append(n)
	# ...meglio sulla stessa fila di chi parla (in vista, non sotto la finestra del dialogo)
	var score := func(c: Vector2i) -> int:
		var dy := c.y - center.y
		return absi(c.x - center.x) + (absi(dy) * 3 if dy <= 0 else dy * 6)
	candidates.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return score.call(p) < score.call(q) if score.call(p) != score.call(q) else p.x < q.x)
	var result: Array[Vector2i] = []
	for c in candidates:
		# mai subito sopra o sotto qualcuno: il cappello di chi sta sotto coprirebbe la faccia
		if result.size() < count and not _stacked(c, result, center):
			result.append(c)
	while result.size() < count:
		result.append(candidates[result.size()] if result.size() < candidates.size() else center)
	return result


## Vero se nella casella sopra o sotto `c` c'è già qualcuno (capo, compagni, abitanti, altri posti).
func _stacked(c: Vector2i, spots: Array[Vector2i], leader: Vector2i) -> bool:
	for n in [c + Vector2i.UP, c + Vector2i.DOWN]:
		if n == leader or n in spots or n in trail.cells or npcs.has(n):
			return true
	return false


## Strada più corta tra due caselle (senza la prima), girando attorno a case e abitanti.
func _path_to(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			break
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if not came.has(n) and level.is_walkable(n) and (not blocked.has(n) or n == to):
				came[n] = c
				queue.append(n)
	var path: Array[Vector2i] = []
	if not came.has(to):
		return path
	var c := to
	while c != from:
		path.push_front(c)
		c = came[c]
	return path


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
					_place_trail({c: true})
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
	_place_trail()
	for i in followers.size():
		followers[i].position = _center(trail.cells[i])


## Sopra la testa di chi parla in una scena (Vector2.INF se non è sulla mappa).
func speaker_position(speaker: String) -> Vector2:
	var shown := Lang.t(speaker)
	var heroes: Dictionary = GameData.combatants()["heroes"]
	# sopra il cappello, non sulla faccia
	var head := Vector2(0, -18)
	for id in _scene_walkers:
		var who: Dictionary = heroes.get(id, GameData.villagers().get(id, GameData.combatants()["enemies"].get(id, {})))
		if is_instance_valid(_scene_walkers[id]) and String(who.get("name", "")) == shown:
			return _scene_walkers[id].position + head
	for id in heroes:
		if String(heroes[id]["name"]) != shown:
			continue
		if player.sheet != null and player.sheet.resource_path == heroes[id]["sprite"]:
			return player.position + head
		for f in followers:
			if f.visible and f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
				return f.position + head
	for c in npcs:
		var id: String = npcs[c]
		var name := Lang.t("Nonna Morchella") if id == "morchella" else String(GameData.villagers()[id]["name"])
		if name == shown:
			return _center(c) + Vector2(0, -18 if id != "morchella" else -24)
	return Vector2.INF


func _depart(dungeon_id: String) -> void:
	GameState.start_expedition(-1, dungeon_id)
	Transition.change_scene(DUNGEON_SCENE, String(GameState.current_dungeon()["name"]), "Piano 1")


func _update_title() -> void:
	title_label.text = Lang.t("%s   ·   %d ghiande") % [GameData.village()["name"], GameState.ghiande]


func _center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0


func _held_direction() -> Vector2i:
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("sinistra"):
		return Vector2i.LEFT
	if Input.is_action_pressed("ui_right") or Input.is_action_pressed("destra"):
		return Vector2i.RIGHT
	if Input.is_action_pressed("ui_up") or Input.is_action_pressed("su"):
		return Vector2i.UP
	if Input.is_action_pressed("ui_down") or Input.is_action_pressed("giu"):
		return Vector2i.DOWN
	return Vector2i.ZERO
