class_name DungeonRun
extends Node2D
## Una spedizione nel dungeon: piano generato, funghetto che cammina a caselle,
## telecamera ravvicinata, minimappa che si scopre, scala verso il piano successivo.
## I nemici si muovono a ogni passo; si combatte dentro l'esplorazione (FieldCombat), oppure, con
## l'opzione "Schermata", se ti raggiungono (o li urti) si apre la battaglia classica.
## Frecce o WASD per muoversi (tenendo premuto si continua a camminare), M per la mappa grande,
## I o Tab per lo zaino, F per le abilità di esplorazione. La scala dell'ultimo piano riporta al villaggio.

signal floor_changed(number: int)
signal stepped(cell: Vector2i)
signal battle_started
signal battle_ended(outcome: String)
signal expedition_finished(how: String)

const TILE := FloorView.TILE
## Durata di un passo: camminando è più lento, così non si finisce addosso ai nemici per sbaglio;
## tenendo premuto Maiusc si corre.
const STEP_TIME := 0.24
const RUN_STEP_TIME := 0.12
const BATTLE_SCENE := preload("res://scenes/battle.tscn")
const VILLAGE_SCENE := "res://scenes/village.tscn"
## Con la squadra così tanti livelli sopra i nemici del piano, i nemici scappano.
const OUTCLASS_LEVELS := 6
## Pausa tra la battuta sull'atmosfera del piano e l'inizio di una chiacchierata.
const CHAT_AFTER_NOTICE := 6.0

@onready var floor_view: FloorView = $FloorView
@onready var player: PlayerAvatar = $Player
@onready var partner: PlayerAvatar = $Partner
@onready var camera: Camera2D = $Player/Camera2D
@onready var minimap: Minimap = $Hud/Minimap
@onready var floor_label: Label = $Hud/FloorLabel
@onready var enemy_layer: EnemyLayer = $EnemyLayer
@onready var toast: Toast = $Hud/Toast
@onready var inventory_panel: InventoryPanel = $Hud/InventoryPanel

var generator := DungeonGenerator.new()
var level: DungeonFloor
var cell := Vector2i.ZERO
## I compagni che seguono il capo (il primo è il nodo Partner, gli altri si creano qui).
var trail := FollowerTrail.new()
var followers: Array[PlayerAvatar] = []
var turns := 0
var moving := false
var foes: FloorEnemies
var loot: FloorItems
var features: FloorFeatures
## Atmosfera, trappole e Gambasecca (FloorEvents).
var events: FloorEvents
## Fumetti sopra la testa (battute brevi dei personaggi) e la bisaccia di Gambasecca.
var bubbles := SpeechBubbles.new()
var merchant_panel := MerchantPanel.new()
## Il primo piano guidato: Porcino spiega il combattimento con i fumetti, i tasti sul bigliettino.
var tutorial: Tutorial
var note := TutorialNote.new()
## Esperienza del piano (il brulichio la aumenta).
var xp_bonus := 1.0
## Una buca ha ceduto: finito il passo si cade al piano dopo.
var _falling := false
## Il piano disegnato a mano, se questo lo è.
var special: SpecialFloor
var battle: BattleScreen
## Combattimento dentro l'esplorazione, oppure null se nelle opzioni c'è la schermata classica.
var field: FieldCombat
var field_view: FieldCombatView
var field_panel := FieldSkillPanel.new()
var pause_menu := PauseMenu.new()
var party_panel := PartyPanel.new()
## Le battute prima di un guardiano.
var dialogue := DialoguePanel.new()
## Vero mentre si parla con un guardiano: niente passi né menu.
var talking := false
## Se vero, le battaglie si giocano da sole (registrazioni di prova).
var autoplay_battles := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Palette.INCHIOSTRO_PROFONDO)
	floor_label.add_theme_color_override("font_color", Palette.AVENA)
	floor_label.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	if GameState.expedition_seed == 0:
		GameState.start_expedition()
	inventory_panel.escape_requested.connect(func() -> void: finish("fuga"))
	followers = make_followers(self, partner)
	$Hud.add_child(field_panel)
	pause_menu.in_village = false
	$Hud.add_child(party_panel)
	$Hud.add_child(bubbles)
	$Hud.add_child(note)
	tutorial = Tutorial.new(GameData.tutorial(), GameState.tutorial_seen)
	$Hud.add_child(merchant_panel)
	merchant_panel.closed.connect(_on_merchant_closed)
	$Hud.add_child(dialogue)
	$Hud.add_child(pause_menu)
	field_panel.used.connect(_on_field_skill)
	new_floor()


## Il piano disegnato a mano di questo dungeon, se è questo piano; altrimenti null.
func _special_floor() -> SpecialFloor:
	var info: Dictionary = GameState.current_dungeon().get("piano_speciale", {})
	if info.is_empty() or int(info["piano"]) != GameState.floor_number:
		return null
	return SpecialFloor.new(info["mappa"])


func new_floor() -> void:
	# forma dei piani: i dungeon più avanti hanno stanze di misure e numero diversi
	generator.configure(GameState.current_dungeon().get("forma", {}))
	special = _special_floor()
	level = special.level if special != null else generator.generate(GameState.floor_seed())
	cell = level.start
	player.position = _cell_center(cell)
	trail.place(level, cell, followers.size())
	for i in followers.size():
		followers[i].position = _cell_center(trail.cells[i])
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	var look: Dictionary = GameState.current_dungeon().get("aspetto", {})
	floor_view.use_dungeon_look(look)
	RenderingServer.set_default_clear_color(Palette.named(String(look.get("sfondo", "INCHIOSTRO_PROFONDO"))))
	floor_view.show_floor(level)
	minimap.level = level
	minimap.loot = null
	minimap.reset_reveals()
	var dungeon := GameState.current_dungeon()
	var enemy_kinds := Progression.enemy_kinds(dungeon, GameState.floor_number)
	var behaviors := {}
	for kind in enemy_kinds:
		behaviors[kind] = String(GameData.combatants()["enemies"][kind].get("mappa", "insegue"))
	foes = FloorEnemies.new(level, hash([GameState.floor_seed(), "nemici"]), enemy_kinds,
			0 if special != null else int(dungeon["nemici_per_piano"]), behaviors)
	if special != null:
		# piano disegnato a mano: i nemici stanno dove li ha messi il disegno
		var pick := RandomNumberGenerator.new()
		pick.seed = hash([GameState.floor_seed(), "nemici_speciali"])
		for c in special.enemy_cells:
			var e := FloorEnemies.MapEnemy.new(enemy_kinds[pick.randi_range(0, enemy_kinds.size() - 1)], c)
			foes.enemies.append(e)
			foes.set_behavior(e, String(behaviors[e.kind]), pick)
	# chi è molto più forte dei nemici del piano li vede scappare
	foes.outclassed = _party_level() >= Progression.enemy_level(dungeon, GameState.floor_number) + OUTCLASS_LEVELS
	var item_ids: Array[String] = []
	item_ids.assign(dungeon["oggetti"])
	loot = FloorItems.new(level, hash([GameState.floor_seed(), "oggetti"]), item_ids, 0 if special != null else int(dungeon["oggetti_per_piano"]))
	if special != null:
		var pick_item := RandomNumberGenerator.new()
		pick_item.seed = hash([GameState.floor_seed(), "oggetti_speciali"])
		for c in special.item_cells:
			loot.items[c] = item_ids[pick_item.randi_range(0, item_ids.size() - 1)]
	var acorns := FloorItems.new(level, hash([GameState.floor_seed(), "ghiande"]), ["ghiande"] as Array[String], int(dungeon["ghiande_per_piano"]))
	for c in acorns.items:
		if not loot.items.has(c):
			loot.items[c] = "ghiande"
	level.dark = dungeon.get("buio", false)
	level.dark_radius = Upgrades.dark_radius(GameState.upgrades)
	_place_mission_targets()
	var guardian_info := Progression.guardian(dungeon, GameState.floor_number)
	if not guardian_info.is_empty():
		foes.place_guardian(guardian_info)
	var rare: Dictionary = dungeon.get("raro", {})
	if not rare.is_empty() and not GameState.is_last_floor():
		foes.add_rare(String(rare["nemico"]), float(rare["probabilita"]), hash([GameState.floor_seed(), "raro"]))
	var lair_info: Dictionary = dungeon.get("tana", {})
	if special != null or GameState.is_last_floor() or not guardian_info.is_empty():
		lair_info = {}
	var lair := foes.add_lair(enemy_kinds, int(lair_info.get("nemici", 0)), float(lair_info.get("probabilita", 0.0)), hash([GameState.floor_seed(), "tana"]))
	if lair.has_area():
		# il bottino della tana: oggetti in vista, per invogliare a entrare
		var pick_lair := RandomNumberGenerator.new()
		pick_lair.seed = hash([GameState.floor_seed(), "bottino_tana"])
		for i in int(lair_info.get("oggetti", 0)):
			var c := Vector2i(pick_lair.randi_range(lair.position.x, lair.end.x - 1), pick_lair.randi_range(lair.position.y, lair.end.y - 1))
			if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and foes.at(c) == null:
				loot.items[c] = item_ids[pick_lair.randi_range(0, item_ids.size() - 1)]
	var busy := loot.items.duplicate()
	busy[level.stairs] = true
	for e in foes.enemies:
		busy[e.cell] = true
	if special != null:
		features = FloorFeatures.new(level, 0, {}, busy)
		special.fill_features(features)
	else:
		features = FloorFeatures.new(level, hash([GameState.floor_seed(), "speciali"]), dungeon.get("speciali", {}), busy)
	_setup_events(dungeon, busy, guardian_info, enemy_kinds, behaviors, item_ids)
	floor_view.features = features
	minimap.features = features
	enemy_layer.foes = foes
	enemy_layer.loot = loot
	minimap.loot = loot
	enemy_layer.floor_view = floor_view
	enemy_layer.reset()
	_look_around()
	floor_label.text = Lang.t("%s · P%d") % [dungeon["name"], GameState.floor_number]
	if events.mood != "":
		floor_label.text += " · " + String(events.mood_info()["name"])
	if special != null:
		floor_label.text += " · " + String(dungeon["piano_speciale"]["nome"])
		toast.show_message(String(dungeon["piano_speciale"]["annuncio"]))
	if not Upgrades.effect(GameState.upgrades, "vedetta").is_empty() and not GameState.in_endless():
		# la Ghiandaia è volata avanti a guardare
		minimap.show_items = true
		features.reveal_hidden()
	_setup_field()
	if field != null and events.mood_info().get("effetto", "") == "recupero":
		field.regen_every = int(events.mood_info().get("ogni", FieldCombat.REGEN_EVERY))
	if field != null and bool(dungeon.get("freddo", false)) and events.mood_info().get("effetto", "") != "tepore":
		field.cold = true
		field.cold_every = Upgrades.cold_every(GameState.upgrades, FieldCombat.COLD_EVERY)
		floor_label.text += " · " + Lang.t("gelo")
	bubbles.clear()
	var teaching := _teach_arrival()
	_talk_on_arrival(teaching)
	floor_changed.emit(GameState.floor_number)
	var reached := GameState.mission_floor(GameState.dungeon_id, GameState.floor_number)
	if not reached.is_empty():
		toast.show_message("   ".join(reached))
	if not guardian_info.is_empty():
		toast.show_message(String(guardian_info.get("annuncio", "")))


## Atmosfera del piano, trappole e Gambasecca; l'atmosfera cambia il piano (nebbia, nemici o
## oggetti in più, esperienza).
func _setup_events(dungeon: Dictionary, busy: Dictionary, guardian_info: Dictionary, enemy_kinds: Array[String], behaviors: Dictionary, item_ids: Array[String]) -> void:
	var taken := busy.duplicate()
	for c in features.chests:
		taken[c] = true
	taken[features.key_cell] = true
	taken[features.spring] = true
	var config: Dictionary = {} if special != null else dungeon.get("eventi", {})
	events = FloorEvents.new(level, hash([GameState.floor_seed(), "eventi"]), config, dungeon,
			not guardian_info.is_empty(), GameState.is_last_floor(), taken)
	xp_bonus = 1.0
	var mood := events.mood_info()
	match String(mood.get("effetto", "")):
		"buio":
			level.dark = true
		"luce":
			level.dark = false
		"vista":
			minimap.show_rooms = true
			minimap.show_stairs = true
		"nemici":
			var avoid := taken.duplicate()
			for c in events.traps:
				avoid[c] = true
			avoid[events.merchant] = true
			foes.add_more(enemy_kinds, int(mood.get("quanti", 2)), hash([GameState.floor_seed(), "brulichio"]), behaviors, avoid)
			xp_bonus = float(mood.get("esperienza", 1.0))
		"oggetti":
			var pick := RandomNumberGenerator.new()
			pick.seed = hash([GameState.floor_seed(), "fioritura"])
			var start_room := level.room_at(level.start)
			var spots: Array[Vector2i] = []
			for room in level.rooms:
				if room == start_room or room == features.vault or room in features.secret_rooms:
					continue
				for y in range(room.position.y, room.end.y):
					for x in range(room.position.x, room.end.x):
						var c := Vector2i(x, y)
						if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and not taken.has(c) and not events.traps.has(c) and c != events.merchant and foes.at(c) == null:
							spots.append(c)
			for i in int(mood.get("quanti", 3)):
				if spots.is_empty():
					break
				loot.items[spots.pop_at(pick.randi_range(0, spots.size() - 1))] = item_ids[pick.randi_range(0, item_ids.size() - 1)]
	if events.has_merchant():
		level.set_tile(events.merchant, DungeonFloor.PROP)
	enemy_layer.merchant_cell = events.merchant
	floor_view.events = events


## Appena arrivati: qualcuno nota l'atmosfera del piano (o il gelo, la prima volta), poi a volte la
## squadra scambia due chiacchiere camminando.
func _talk_on_arrival(teaching: bool) -> void:
	var here := level
	await get_tree().create_timer(5.0 if teaching else 1.2).timeout
	if level != here:
		return
	var notice: Array = events.mood_info().get("voci", [])
	if notice.is_empty() and field != null and field.cold and GameState.floor_number == 1:
		notice = GameData.events()["gelo"]["arrivo"]
	if not notice.is_empty():
		say(notice)
	if teaching or GameState.in_endless() or GameState.is_last_floor():
		return
	if not notice.is_empty():
		await get_tree().create_timer(CHAT_AFTER_NOTICE).timeout
	_chat(here)


## Una chiacchierata, una battuta alla volta nei fumetti. Se comincia uno scontro o si cambia piano
## si interrompe; vale come sentita solo se è arrivata in fondo.
func _chat(here: DungeonFloor) -> void:
	var talk := Chatter.pick(Chatter.available(GameState.dungeon_id, GameState.party_ids(), GameState.chats_heard, GameState.condition_met),
			hash([GameState.floor_seed(), "chiacchiere"]))
	if talk.is_empty():
		return
	for line in talk["battute"]:
		while bubbles.muted and level == here:
			await get_tree().create_timer(0.5).timeout
		if level != here or (field != null and field.hot()):
			return
		var who := _avatar_of(String(line[0]))
		bubbles.say(String(line[1]), who if who != null else player)
		await get_tree().create_timer(SpeechBubbles.life_of(Lang.t(String(line[1]))) - 0.4).timeout
	GameState.chats_heard[talk["id"]] = true


## Il primo piano guidato è acceso? Solo negli scontri sulla mappa, finché ci sono passi da vedere,
## e solo per chi ha cominciato a giocare con lui (un salvataggio vecchio, già avanti, non lo vede).
func _teaching() -> bool:
	if Options.battle_mode != Options.FIELD or GameState.in_endless() or tutorial.finished():
		return false
	return not GameState.tutorial_seen.is_empty() or GameState.completed.is_empty()


## Succede qualcosa che il primo piano guidato spiega: se tocca a un passo, Porcino lo dice e il
## bigliettino mostra i tasti. Vero se è partito un passo.
func teach(trigger: String, flags := {}) -> bool:
	if not _teaching():
		return false
	var step := tutorial.fire(trigger, flags)
	if step.is_empty():
		return false
	say(step.get("voci", []))
	note.show_keys(step.get("tasti", []))
	return true


func _teach_arrival() -> bool:
	if not _teaching() or GameState.tutorial_seen.has("arrivo"):
		return false
	_teach_later("arrivo", 0.8)
	return true


func _teach_later(trigger: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	teach(trigger)


## Una battuta da un elenco di [eroe, testo]: la dice in un fumetto il primo eroe dell'elenco che
## è in squadra.
func say(lines: Array) -> void:
	var line := FloorEvents.voice(lines, GameState.party_ids())
	if line.is_empty():
		return
	var who := _avatar_of(String(line[0]))
	bubbles.say(String(line[1]), who if who != null else player)


## Il nodo sulla mappa di un eroe della squadra (dallo sprite), o null.
func _avatar_of(hero_id: String) -> PlayerAvatar:
	var sprite := String(GameData.combatants()["heroes"][hero_id]["sprite"])
	var all: Array[PlayerAvatar] = [player]
	all.append_array(followers)
	for a in all:
		if a.visible and a.sheet != null and a.sheet.resource_path == sprite:
			return a
	return null


func _process(_delta: float) -> void:
	_update_speaker()
	bubbles.muted = talking or inventory_panel.visible or pause_menu.visible or party_panel.visible or merchant_panel.visible or battle != null
	note.muted = bubbles.muted
	if moving or Transition.busy or talking or in_battle() or inventory_panel.visible or field_panel.visible or pause_menu.visible or party_panel.visible or merchant_panel.visible:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		try_step(dir)


func _unhandled_input(event: InputEvent) -> void:
	if talking or in_battle() or inventory_panel.visible or field_panel.visible or pause_menu.visible or party_panel.visible or merchant_panel.visible:
		return
	if field_view != null and event.is_action_pressed("ui_accept") and not moving:
		field_view.open_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("diario"):
		pause_menu.open_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("zaino") and field_view != null and field.hot() and not moving:
		# durante uno scontro lo zaino costa un turno: si usa dal menu delle azioni
		field_view.open_items()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("zaino"):
		inventory_panel.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("squadra"):
		party_panel.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("abilita_mappa"):
		field_panel.open()
		get_viewport().set_input_as_handled()
		return


## Effetto sulla mappa di un'abilità di esplorazione (la linfa e la cura le gestisce FieldSkills).
func _on_field_skill(option: Dictionary) -> void:
	match String(option["effect"]):
		"rivela_oggetti":
			minimap.show_items = true
			if features != null and features.reveal_hidden() > 0:
				_extra_message("Il fiuto trova anche qualcosa di nascosto: uno scrigno!")
			if events != null and events.reveal_traps() > 0:
				say(GameData.events()["scoperta"])
		"rivela_scala":
			minimap.show_stairs = true
		"rivela_pianta":
			minimap.show_rooms = true
			if features != null and not features.secret_rooms.is_empty():
				_extra_message("Il riflesso rivela una stanzetta nascosta dietro le radici.")
		"luce":
			level.dark = false
			if features != null and features.burn_near(cell) > 0:
				_extra_message("La brace scioglie le radici grigie: il passaggio è libero!")
			if field != null and field.cold:
				field.cold = false
				say(GameData.events()["gelo"]["brace"])
			_look_around()
		"disfare":
			events.clear_traps()
			if features.rot_roots() > 0:
				_extra_message("Le radici secche sono terra: il passaggio è libero!")
			_look_around()
		"intimidire":
			foes.scared = int(option["steps"])


## Un messaggio in più dopo quello dell'abilità, appena il primo è stato letto.
func _extra_message(text: String) -> void:
	await get_tree().create_timer(1.6).timeout
	toast.show_message(text)


## Prova a fare un passo. Un passo è un turno: qui in futuro si muoveranno anche i nemici.
func try_step(dir: Vector2i) -> bool:
	if moving or talking or in_battle():
		return false
	player.face(dir)
	var target := cell + dir
	var bumped := foes.at(target)
	if bumped != null and field != null:
		_field_act("attacca", target)
		return true
	if bumped != null:
		start_battle(bumped)
		return true
	if events != null and target == events.merchant:
		_meet_merchant()
		return false
	if features != null and features.is_resin(target):
		var info: Dictionary = GameData.events()["stanza_dorata"]
		if features.open_vault(target):
			say(info["aperta"])
			_look_around()
		elif not moving:
			say(info["chiusa"])
		return false
	if features != null and features.is_roots(target):
		toast.show_message("Radici grigie sbarrano il passaggio. Solo il fuoco le scioglie.")
		return false
	if not level.is_walkable(target):
		return false
	moving = true
	var previous := cell
	cell = target
	var before := trail.cells.duplicate()
	turns += 1
	player.set_walking(true)
	var touching: FloorEnemies.MapEnemy = null
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", _cell_center(cell), step_time())
	if field == null:
		trail.advance(previous, cell)
		touching = foes.take_turn(cell, trail.cells)
		_enemy_events()
		walk_followers(followers, before, trail.cells, cell, tween, _cell_center)
	else:
		_refresh_field_heroes()
		_field_follow(previous, before, tween)
	await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)
	_look_around()
	_check_feature()
	await _check_trap()
	var found := loot.pick_up(cell)
	if found.begins_with("missione:"):
		var m := Missions.by_id(found.substr(9))
		GameState.mission_found(m["id"])
		if m["tipo"] == "soccorri":
			toast.show_message(Lang.t("Hai trovato %s! Missione compiuta: torna al Nodo del Micelio.") % GameData.villagers()[m["abitante"]]["name"])
		else:
			toast.show_message(Lang.t("Hai trovato: %s! Missione compiuta.") % GameData.items()[m["oggetto"]]["name"])
	elif found != "":
		var item: Dictionary = GameData.items()[found]
		if item.has("valuta"):
			GameState.ghiande += int(item["valuta"])
			GameState.expedition_ghiande += int(item["valuta"])
			toast.show_message(Lang.t("Hai trovato %d ghiande.") % int(item["valuta"]))
		else:
			GameState.add_item(found)
			toast.show_message(Lang.t("Hai raccolto: %s") % item["name"])
	if field != null and level.get_tile(cell) != DungeonFloor.STAIRS:
		field.place(_field_leader(), cell)
		field.leader_stepped()
		await _field_round()
		await _field_farewell()
	stepped.emit(cell)
	moving = false
	if field != null and not _field_leader().is_alive():
		return true
	if _falling:
		_falling = false
		_descend(false)
	elif level.get_tile(cell) == DungeonFloor.STAIRS:
		if GameState.is_last_floor():
			finish("completata")
			return true
		_descend(true)
	elif touching != null:
		start_battle(touching)
	return true


## Si scende al piano dopo: dalle scale (`rest`: si recupera un po') o cadendo in una buca.
func _descend(rest: bool) -> void:
	GameState.floor_number += 1
	if field != null:
		GameState.store_party(field.heroes, false)
	if rest:
		GameState.rest_between_floors()
	if get_tree() != null and get_tree().current_scene == self:
		# scendendo le scale lo schermo si scurisce e mostra il piano nuovo
		var subtitle := Lang.t("Piano %d") % GameState.floor_number
		var info: Dictionary = GameState.current_dungeon().get("piano_speciale", {})
		if not info.is_empty() and int(info["piano"]) == GameState.floor_number:
			subtitle = Lang.t("Piano %d: %s") % [GameState.floor_number, info["nome"]]
		Transition.cover(new_floor, String(GameState.current_dungeon()["name"]), subtitle)
	else:
		new_floor()


## Le trappole: sotto i piedi del capo scattano; accanto, a volte, qualcuno se ne accorge.
func _check_trap() -> void:
	if events == null:
		return
	var trap := events.step_on(cell)
	if trap.is_empty():
		if not events.notice_near(cell).is_empty():
			say(GameData.events()["scoperta"])
		return
	say(trap.get("voci", []))
	match String(trap.get("effetto", "")):
		"danno":
			await _trap_damage(float(trap.get("danno", 0.1)))
		"allarme":
			foes.alarm = events.alarm
			if field_view != null:
				field_view.shake(3.0)
		"buca":
			await _trap_damage(float(trap.get("danno", 0.08)))
			_falling = true
		"linfa":
			_trap_drain(float(trap.get("danno", 0.15)))
		"vento":
			await _trap_wind()


## Una trappola toglie a ogni eroe in piedi una parte della vita (mai l'ultimo punto).
func _trap_damage(share: float) -> void:
	if field != null:
		var shown: Array[Dictionary] = []
		for h in field.heroes:
			var lost := FloorEvents.trap_damage(h.hp, h.max_hp, share) if h.is_alive() else 0
			if lost > 0:
				h.hp -= lost
				shown.append({"type": "damage", "target": h, "amount": lost, "source": "veleno"})
		await field_view.show_events(shown)
		_store_field_heroes()
		return
	for c in GameState.build_party():
		var lost := FloorEvents.trap_damage(c.hp, c.max_hp, share)
		GameState.party_status[c.id] = {"hp": c.hp - lost, "linfa": c.linfa}


## Una trappola che beve la linfa: ogni eroe in piedi ne perde una parte del suo massimo.
func _trap_drain(share: float) -> void:
	if field != null:
		field_view.shake(2.0)
		for h in field.heroes:
			if h.is_alive():
				h.linfa = maxi(0, h.linfa - ceili(h.max_linfa * share))
		_store_field_heroes()
		return
	for c in GameState.build_party():
		GameState.party_status[c.id] = {"hp": c.hp, "linfa": maxi(0, c.linfa - ceili(c.max_linfa * share))}


## Una folata solleva la squadra e la posa in un'altra stanza. In mezzo a uno scontro scuote soltanto.
func _trap_wind() -> void:
	if field != null and field.hot():
		field_view.shake(3.0)
		return
	var target := events.wind_target(cell, foes, features)
	if target == cell:
		return
	var party: Array[PlayerAvatar] = [player]
	party.append_array(followers)
	var up := create_tween().set_parallel()
	for a in party:
		up.tween_property(a, "position:y", a.position.y - 60.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		up.tween_property(a, "modulate:a", 0.0, 0.35)
	await up.finished
	cell = target
	trail.place(level, cell, followers.size())
	var spots: Array[Vector2i] = [cell]
	spots.append_array(trail.cells)
	for i in party.size():
		party[i].position = _cell_center(spots[i]) + Vector2(0, -60)
	if field != null:
		for c in field_view.avatars:
			field.place(c, spots[party.find(field_view.avatars[c])])
	camera.reset_smoothing()
	_look_around()
	var down := create_tween().set_parallel()
	for i in party.size():
		down.tween_property(party[i], "position", _cell_center(spots[i]), 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		down.tween_property(party[i], "modulate:a", 1.0, 0.2)
	await down.finished


## Si va addosso a Gambasecca: due parole, poi la bisaccia. Durante uno scontro si nasconde.
func _meet_merchant() -> void:
	var info: Dictionary = GameData.events()["mercante"]
	var at := _cell_center(events.merchant)
	if field != null and field.hot():
		bubbles.say(String(info["scontro"][1]), null, at)
		return
	if events.stock.is_empty():
		bubbles.say(String(info["vuota"][1]), null, at)
		return
	talking = true
	var greetings: Array = info["saluti"]
	dialogue.play([greetings[absi(GameState.floor_seed()) % greetings.size()]])
	await dialogue.finished
	talking = false
	merchant_panel.open(events)


func _on_merchant_closed() -> void:
	var info: Dictionary = GameData.events()["mercante"]
	bubbles.say(String(info["congedo"][1]), null, _cell_center(events.merchant))


func in_battle() -> bool:
	return battle != null or (field_view != null and field_view.mode != "idle")


## Si combatte dentro l'esplorazione (di base)? Con l'opzione "Schermata" si apre invece la
## schermata di battaglia classica.
func _field_mode() -> bool:
	return Options.battle_mode == Options.FIELD


## Apre la battaglia con il nemico toccato e quelli vicini (al massimo 3, o max_gruppo).
func start_battle(touched: FloorEnemies.MapEnemy) -> void:
	if touched.is_guardian():
		await _guardian_scene(touched)
	var group: Array[FloorEnemies.MapEnemy] = [touched]
	var kinds: Array = [touched.kind]
	var level_bonus := 0
	if touched.is_guardian():
		# il guardiano combatte con la sua scorta, più forte di un livello o due
		kinds.append_array(touched.guardian.get("scorta", []))
		level_bonus = int(touched.guardian.get("livelli_extra", 0))
	else:
		for e in foes.near(touched.cell, 3):
			if e != touched and group.size() < int(GameState.current_dungeon().get("max_gruppo", 3)):
				group.append(e)
				kinds.append(e.kind)
	GameState.note_seen(kinds)
	# nel pozzo (da soli) i nemici sono più deboli, e i guardiani a modo loro
	var soften: Dictionary = GameState.current_dungeon().get("nemici_ridotti", {})
	if touched.is_guardian():
		soften = GameState.current_dungeon().get("guardiani_ridotti", soften)
	var state := BattleState.with_party(GameState.build_party(), kinds, GameState.next_battle_seed(),
			Progression.enemy_level(GameState.current_dungeon(), GameState.floor_number), level_bonus, soften)
	state.inventory = GameState.inventory
	battle = BATTLE_SCENE.instantiate()
	battle.autoplay = autoplay_battles
	battle.setup(state)
	$BattleLayer.add_child(battle)
	var host := battle
	battle_started.emit()
	var result: Array = await host.finished
	var outcome: String = result[0]
	if outcome == "win":
		var xp := roundi(int(result[1]) * xp_bonus)
		var messages := GameState.reward(xp, state.total_ghiande())
		var summary: Array[String] = [Lang.t("+%d esperienza   +%d ghiande") % [xp, state.total_ghiande()]]
		summary.append_array(messages)
		for c in state.combatants:
			if c.side == Combatant.Side.ENEMIES:
				summary.append_array(GameState.mission_defeat(c.id))
		GameState.note_defeated(kinds)
		for e in group:
			summary.append_array(_rare_loot(e.kind))
		if touched.is_guardian():
			summary.append_array(_guardian_rewards(touched))
		# riepilogo prima di tornare sulla mappa, con Invio; le abilità nuove si possono scambiare
		await host.show_summary(summary)
		for e in group:
			foes.remove(e)
		# chi è finito a terra si rialza con 1 punto vita
		GameState.store_party(state.combatants.filter(
			func(c: Combatant) -> bool: return c.side == Combatant.Side.HEROES))
	host.queue_free()
	battle = null
	if field != null:
		_refresh_field_heroes()
		field.sync_enemies(foes.enemies)
	battle_ended.emit(outcome)
	if outcome != "win":
		finish("sconfitta")
	elif touched.is_guardian():
		await _guardian_farewell(touched)


# --- combattimento dentro l'esplorazione (di base; "Schermata" nelle opzioni apre la battaglia) ---

## Prepara FieldCombat per il piano nuovo: gli eroi dove stanno, i nemici del piano.
func _setup_field() -> void:
	if field_view != null:
		field_view.queue_free()
	field_view = null
	field = null
	player.visible = true
	for f in followers:
		f.visible = true
	if not _field_mode():
		return
	var dungeon := GameState.current_dungeon()
	var party := GameState.build_party()
	# chi guida torna Amanita (se era caduta, al piano prima guidava un compagno)
	var avatars: Array[PlayerAvatar] = [player]
	avatars.append_array(followers)
	for i in mini(party.size(), avatars.size()):
		avatars[i].sheet = load(party[i].sprite_path)
		avatars[i].queue_redraw()
	field = FieldCombat.new(party, level, hash([GameState.floor_seed(), "scontri"]),
			Progression.enemy_level(dungeon, GameState.floor_number), dungeon.get("nemici_ridotti", {}))
	field.guardian_soften = dungeon.get("guardiani_ridotti", dungeon.get("nemici_ridotti", {}))
	field.state.inventory = GameState.inventory
	field.tactic = GameState.companion_tactic
	var hero_nodes := _match_avatars(field.heroes)
	for c in field.heroes:
		var avatar: PlayerAvatar = hero_nodes.get(c)
		field.place(c, cell if avatar == player else Vector2i((avatar.position / TILE).floor()))
		avatar.visible = c.is_alive()
	field.sync_enemies(foes.enemies)
	field_view = FieldCombatView.new()
	field_view.setup(field, self, hero_nodes)
	field_view.chosen.connect(_field_act)
	add_child(field_view)
	# sopra il pavimento, sotto gli sprite
	move_child(field_view, floor_view.get_index() + 1)


## Eroe -> avatar sulla mappa (il capo e chi lo segue), dallo sprite.
func _match_avatars(heroes: Array[Combatant]) -> Dictionary:
	var result := {}
	var avatars: Array[PlayerAvatar] = [player]
	avatars.append_array(followers)
	for c in heroes:
		for a in avatars:
			if a.sheet != null and a.sheet.resource_path == c.sprite_path and not result.values().has(a):
				result[c] = a
				break
	return result


func _field_leader() -> Combatant:
	return field_view.leader()


## I compagni in piedi, nell'ordine della fila.
func _field_companions() -> Array[Combatant]:
	var result: Array[Combatant] = []
	for f in followers:
		for c in field_view.avatars:
			if field_view.avatars[c] == f and (c as Combatant).is_alive():
				result.append(c)
	return result


## PV, linfa, livelli ed equipaggiamento possono cambiare fuori dal combattimento (zaino, squadra,
## salita di livello): si rifanno gli eroi dallo stato della partita, tenendo posti e stati.
func _refresh_field_heroes() -> void:
	var fresh := GameState.build_party()
	var nodes := {}
	for i in fresh.size():
		var old: Combatant = null
		for h in field.heroes:
			if h.id == fresh[i].id:
				old = h
		if old != null:
			fresh[i].statuses = old.statuses
			fresh[i].guarding = old.guarding
			field.cells[fresh[i]] = field.cells[old]
			field.cells.erase(old)
			field.state.combatants.erase(old)
			nodes[fresh[i]] = field_view.avatars[old]
	field.heroes.assign(fresh)
	field.state.combatants = field.state.combatants.filter(func(c: Combatant) -> bool: return c.side == Combatant.Side.ENEMIES)
	field.state.combatants.append_array(fresh)
	field_view.avatars = nodes


## Scrive PV e linfa degli eroi nello stato della partita (senza rialzare chi è a terra).
func _store_field_heroes() -> void:
	for c in field.heroes:
		GameState.party_status[c.id] = {"hp": c.hp, "linfa": c.linfa}


## Il capo ha fatto un passo da `previous`: fuori dallo scontro la fila lo segue, una casella alla
## volta anche per chi è rimasto indietro; durante uno scontro i compagni si muovono da soli.
func _field_follow(previous: Vector2i, before: Array, tween: Tween) -> void:
	var leader := _field_leader()
	field.place(leader, cell)
	if field.hot():
		# il capo può scambiarsi di posto con un compagno
		for c in _field_companions():
			if field.cells[c] == cell:
				field.place(c, previous)
				var i := followers.find(field_view.avatars[c])
				if i >= 0:
					trail.cells[i] = previous
				tween.tween_property(field_view.avatars[c], "position", _cell_center(previous), step_time())
		return
	trail.advance(previous, cell)
	for i in followers.size():
		var was: Vector2i = before[i]
		var want: Vector2i = trail.cells[i]
		if absi(want.x - was.x) + absi(want.y - was.y) > 1:
			# rimasto indietro dopo uno scontro: un passo verso il capo
			var walk := level.walk_distances(want)
			var best := was
			for d in DungeonFloor.DIRECTIONS:
				var n: Vector2i = was + d
				if walk.has(n) and walk[n] < walk.get(best, 1 << 20) and n != cell and foes.at(n) == null:
					best = n
			trail.cells[i] = best
		# mai due sulla stessa casella (dopo uno scontro la fila è sparsa): chi la troverebbe
		# occupata resta dov'è
		if trail.cells[i] == cell or trail.cells.slice(0, i).has(trail.cells[i]):
			trail.cells[i] = was
	walk_followers(followers, before, trail.cells, cell, tween, _cell_center)
	for c in field_view.avatars:
		var i := followers.find(field_view.avatars[c])
		if i >= 0:
			field.place(c, trail.cells[i])


## Il capo agisce dal menu (o urtando un nemico): poi tocca agli altri. `action_id` può essere
## "passa", "riparo", un'abilità o "oggetto:<id>".
func _field_act(action_id: String, center: Vector2i) -> void:
	if moving:
		return
	moving = true
	_refresh_field_heroes()
	var leader := _field_leader()
	var fighting := field.hot()
	field_view.mode = "busy"
	# un guardiano urtato o colpito parla prima di combattere
	var struck := foes.at(center)
	if struck != null and struck.is_guardian() and action_id != "passa":
		await _field_wake_guardian(struck)
	var events: Array[Dictionary] = []
	if action_id.begins_with("oggetto:"):
		events = field.use_item(leader, action_id.substr(8), center)
		field.round_cost = float(GameData.actions()["usa_oggetto"]["costo"])
	elif action_id == "riparo" or (action_id != "passa" and field.can_aim(leader, action_id, center)):
		events = field.act(leader, action_id, center)
		field.round_cost = float(GameData.actions()[action_id].get("costo", 100))
	await field_view.play_action(leader, action_id, center, events)
	_field_collect()
	turns += 1
	await _field_round()
	await _field_farewell()
	# il capo ha abbattuto l'ultimo nemico: lo scontro è finito con la sua azione
	if fighting and not field.hot() and _field_party_standing():
		teach("vittoria")
	moving = false


## Un giro dopo l'azione del capo: i compagni (se c'è uno scontro), i nemici nello scontro, poi
## gli altri nemici per il piano. Ognuno agisce secondo il tempo che ha (FieldCombat.gain, turn_kind).
func _field_round() -> void:
	var leader := _field_leader()
	field_view.mode = "busy"
	field.sync_enemies(foes.enemies)
	var was_hot := field.hot()
	field.begin_round(leader)
	# un guardiano che vede la squadra da vicino la ferma e parla
	for e in foes.enemies:
		if e.is_guardian() and not field.is_engaged(field.combatant_for(e)) and _field_sees(e, 4) and floor_view.visible_now.has(e.cell):
			await _field_wake_guardian(e)
			break
	field.update_engagement(_field_engageable())
	if not was_hot and field.hot():
		field_view.flash_banner("In guardia!")
		teach("nemico")
	# i compagni
	if field.hot():
		for c in _field_companions():
			field.gain(c)
			for k in FieldCombat.MAX_TURNS:
				var kind := field.turn_kind(c)
				if kind == FieldCombat.Turn.NONE or not c.is_alive() or not field.hot():
					break
				if kind == FieldCombat.Turn.FULL:
					await field_view.show_events(field.start(c))
				if not c.is_alive():
					break
				var turn := field.auto_turn(c, kind == FieldCombat.Turn.STEP)
				if turn["waited"]:
					break
				await field_view.walk(c, turn["from"], turn["path"])
				var i := followers.find(field_view.avatars[c])
				if i >= 0:
					trail.cells[i] = field.cells[c]
				await field_view.play_action(c, turn["action"], turn["center"], turn["events"])
				_field_collect()
	# i nemici nello scontro
	var acted: Array = []
	for c in field.engaged():
		var e := field.map_enemy(c)
		if e == null:
			continue
		acted.append(e)
		field.gain(c)
		for k in FieldCombat.MAX_TURNS:
			var kind := field.turn_kind(c)
			if kind == FieldCombat.Turn.NONE or not c.is_alive() or not _field_party_standing():
				break
			if kind == FieldCombat.Turn.FULL:
				await field_view.show_events(field.start(c))
			if not c.is_alive():
				break
			var turn := field.auto_turn(c, kind == FieldCombat.Turn.STEP)
			if turn["waited"]:
				break
			for step in turn["path"]:
				var dir: Vector2i = step - e.cell
				e.cell = step
				if dir.x != 0:
					e.facing = Vector2i(dir.x, 0)
			if not (turn["path"] as Array).is_empty() and not (turn["events"] as Array).is_empty():
				await get_tree().create_timer(0.14).timeout
			await field_view.play_action(c, turn["action"], turn["center"], turn["events"])
		_field_collect()
		if not _field_party_standing():
			break
	if not leader.is_alive() and _field_party_standing():
		_field_swap_leader()
		leader = _field_leader()
	# gli altri girano per il piano come sempre (i guardiani restano fermi)
	if leader.is_alive():
		var occupied: Array[Vector2i] = []
		for h in field.heroes:
			if h.is_alive():
				occupied.append(field.cells[h])
		foes.take_turn(cell, occupied, acted)
		_enemy_events()
		field.sync_enemies(foes.enemies)
		# inizio del prossimo turno del capo: veleno e stati che scadono
		await field_view.show_events(field.start(leader))
	_field_collect()
	field.calm_turn()
	_store_field_heroes()
	_look_around()
	if not leader.is_alive() and _field_party_standing():
		_field_swap_leader()
	field_view.mode = "idle"
	if not _field_party_standing():
		_field_defeat()
	elif was_hot and not field.hot():
		field_view.flash_banner("Via libera!")
		teach("vittoria")
	elif field.hot() and leader.is_alive():
		teach("turno", {"vita_bassa": leader.hp * 5 < leader.max_hp * 2, "compagni": not _field_companions().is_empty()})


func _field_party_standing() -> bool:
	return not field.state.alive(Combatant.Side.HEROES).is_empty()


## Il capo è a terra ma un compagno no: ora guida lui. Si scambiano sprite e posto tra il nodo del
## capo (che porta la telecamera) e quello del compagno; al piano dopo torna tutto com'era.
func _field_swap_leader() -> void:
	var old := _field_leader()
	var next: Combatant = null
	for c in _field_companions():
		next = c
		break
	if next == null:
		return
	var mate: PlayerAvatar = field_view.avatars[next]
	var old_sheet := player.sheet
	player.sheet = mate.sheet
	mate.sheet = old_sheet
	var old_cell := cell
	cell = field.cells[next]
	player.position = _cell_center(cell)
	player.visible = true
	player.modulate = Color.WHITE
	mate.position = _cell_center(old_cell)
	mate.visible = false
	player.queue_redraw()
	mate.queue_redraw()
	field_view.avatars[next] = player
	field_view.avatars[old] = mate
	var i := followers.find(mate)
	if i >= 0:
		trail.cells[i] = old_cell
	camera.reset_smoothing()
	toast.show_message(Lang.t("%s è a terra: ora guida %s.") % [old.name, next.name])
	_look_around()


## Vero se il nemico vede un eroe entro `radius` caselle.
func _field_sees(e: FloorEnemies.MapEnemy, radius: int) -> bool:
	for h in field.heroes:
		if h.is_alive() and field.distance(field.cells[h], e.cell) <= radius and field.sees(field.cells[h], e.cell):
			return true
	return false


## Il guardiano si sveglia: la sua scena (la prima volta), poi entra nello scontro con la scorta,
## che salta fuori accanto a lui.
func _field_wake_guardian(e: FloorEnemies.MapEnemy) -> void:
	var c := field.combatant_for(e)
	if field.is_engaged(c):
		return
	field_view.mode = "busy"
	await _guardian_scene(e)
	field.forget(e)
	field.level_bonus[e] = int(e.guardian.get("livelli_extra", 0))
	c = field.combatant_for(e)
	field.state.combatants.append(c)
	var kinds: Array = [e.kind]
	var free: Array[Vector2i] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var spot: Vector2i = e.cell + d
		if level.get_tile(spot) == DungeonFloor.FLOOR and foes.at(spot) == null and field.at(spot) == null:
			free.append(spot)
	for kind in e.guardian.get("scorta", []):
		if free.is_empty():
			break
		var guard := FloorEnemies.MapEnemy.new(String(kind), free.pop_front())
		guard.alert = 2
		foes.enemies.append(guard)
		field.level_bonus[guard] = 0
		field.state.combatants.append(field.combatant_for(guard))
		field_view.poof(_cell_center(guard.cell))
		kinds.append(kind)
	GameState.note_seen(kinds)
	field_view.flash_banner(String(GameData.combatants()["enemies"][e.kind]["name"]))


## Chi può entrare nello scontro: nemici che il capo vede e che non scappano (rari, timidi,
## spaventati). Chi non si vede non attacca: lo scontro comincia solo con un nemico in vista.
## I guardiani entrano solo con la loro scena (_field_wake_guardian).
func _field_engageable() -> Array[FloorEnemies.MapEnemy]:
	var result: Array[FloorEnemies.MapEnemy] = []
	if foes.scared > 0 or foes.outclassed:
		return result
	for e in foes.enemies:
		if not e.hidden and not e.is_guardian() and not e.rare and e.behavior != "timido" and floor_view.visible_now.has(e.cell):
			result.append(e)
	return result


## Nemici sconfitti: esperienza, ghiande, missioni e bottino subito, poi spariscono dal piano.
func _field_collect() -> void:
	for e in field.fallen_enemies():
		var c: Combatant = field.enemy_of[e]
		var speaks: bool = e.is_guardian() and not GameState.boss_farewells.has(e.kind) and not (e.guardian.get("dialogo_dopo", []) as Array).is_empty()
		if speaks and not GameState.in_endless():
			_beaten_guardian = e
			_show_beaten(e)
		else:
			field_view.poof(enemy_layer.shown_at(e))
		var xp := roundi(c.xp * xp_bonus)
		var messages := GameState.reward(xp, c.ghiande)
		var lines: Array[String] = [Lang.t("%s sconfitto: +%d esperienza, +%d ghiande") % [c.name, xp, c.ghiande]]
		lines.append_array(GameState.mission_defeat(c.id))
		GameState.note_seen([e.kind])
		GameState.note_defeated([e.kind])
		lines.append_array(_rare_loot(e.kind))
		if e.is_guardian():
			lines.append_array(_guardian_rewards(e))
		toast.show_message("   ".join(lines))
		# salite di livello e abilità nuove: un messaggio a parte, che si legge meglio
		if not messages.is_empty():
			_extra_message("   ".join(messages))
		foes.remove(e)
		field.forget(e)


## I nemici rari lasciano il loro bottino: lo mette nello zaino e restituisce le righe da mostrare.
func _rare_loot(kind: String) -> Array[String]:
	var lines: Array[String] = []
	var dropped: Dictionary = GameData.combatants()["enemies"][kind].get("bottino", {})
	for item_id in dropped:
		GameState.add_item(item_id, int(dropped[item_id]))
		lines.append(Lang.t("Bottino raro: %s x%d") % [GameData.items()[item_id]["name"], int(dropped[item_id])])
	return lines


## Bottino, equipaggiamento, ambra e scala libera dopo un guardiano, in tutti e due i modi di combattere.
func _guardian_rewards(e: FloorEnemies.MapEnemy) -> Array[String]:
	var lines: Array[String] = []
	var loot_given: Dictionary = e.guardian.get("bottino", {})
	for item_id in loot_given:
		GameState.add_item(item_id, int(loot_given[item_id]))
		lines.append(Lang.t("Bottino: %s x%d") % [GameData.items()[item_id]["name"], int(loot_given[item_id])])
	if GameState.in_endless():
		var found_piece := GameState.endless_gear()
		if found_piece != "":
			lines.append(Lang.t("Equipaggiamento: %s, indossato subito!") % Equipment.piece(found_piece)["name"])
	var amber := GameState.guardian_amber(e.guardian)
	if amber > 0:
		lines.append(Lang.t("Ambra: %d, per Mastro Coprino") % amber)
	var piece := GameState.guardian_gear(e.kind)
	if piece != "":
		lines.append(Lang.t("Equipaggiamento: %s! Si indossa all'Anello.") % Equipment.piece(piece)["name"])
	if e.guardian.get("sulla_scala", false):
		lines.append(Lang.t("La scala è libera!"))
	return lines


## Il capo è a terra: la squadra si ritira, come dopo una battaglia persa.
func _field_defeat() -> void:
	GameState.store_party(field.heroes, false)
	battle_ended.emit("lose")
	toast.show_message("La squadra si ritira...")
	await get_tree().create_timer(1.0).timeout
	finish("sconfitta")


## Livello medio della squadra in spedizione.
func _party_level() -> int:
	var total := 0
	for id in GameState.party:
		total += int(GameState.hero_progress(id)["level"])
	return total / maxi(1, GameState.party.size())


## Avvisi dei nemici dopo il loro turno: agguati, nemici rari avvistati o fuggiti.
func _enemy_events() -> void:
	for ev in foes.events:
		var e: FloorEnemies.MapEnemy = ev["nemico"]
		var name := String(GameData.combatants()["enemies"][e.kind]["name"])
		match String(ev["tipo"]):
			"agguato":
				toast.show_message(Lang.t("Agguato! %s salta fuori.") % name)
			"tana":
				toast.show_message(Lang.t("Una tana! I nemici saltano fuori da ogni angolo."))
			"raro_visto":
				toast.show_message(Lang.t("%s! Scappa: prendilo prima che sparisca.") % name)
			"fuga_rara":
				toast.show_message(Lang.t("%s si è dileguato.") % name)


## Scrigni e fonte sotto i piedi del capo.
func _check_feature() -> void:
	if features == null:
		return
	var found := features.step_on(cell)
	match String(found.get("tipo", "")):
		"chiave":
			say(GameData.events()["stanza_dorata"]["chiave"])
		"scrigno":
			var amber := bool(found.get("ambra", false))
			var loot_given := FloorFeatures.chest_loot(GameState.current_dungeon(), bool(found["segreto"]), hash([GameState.floor_seed(), cell]), amber)
			var names: Array[String] = []
			for id in loot_given["oggetti"]:
				GameState.add_item(id, int(loot_given["oggetti"][id]))
				names.append("%s x%d" % [GameData.items()[id]["name"], int(loot_given["oggetti"][id])])
			GameState.ghiande += int(loot_given["ghiande"])
			GameState.expedition_ghiande += int(loot_given["ghiande"])
			names.append(Lang.t("%d ghiande") % int(loot_given["ghiande"]))
			if int(loot_given["ambra"]) > 0:
				GameState.ambra += int(loot_given["ambra"])
				names.append(Lang.t("%d ambra") % int(loot_given["ambra"]))
			var what := "Lo scrigno d'ambra!" if amber else ("Uno scrigno segreto!" if found["segreto"] else "Uno scrigno nascosto!")
			toast.show_message("%s %s" % [what, ", ".join(names)])
		"fonte":
			GameState.drink_spring()
			toast.show_message("Fonte di rugiada: la squadra beve e riprende forze.")


## Il guardiano della scena in corso (per il segno sopra chi parla).
var _scene_guardian: FloorEnemies.MapEnemy
## Il guardiano appena battuto che deve ancora parlare, e il suo disegno sul piano.
var _beaten_guardian: FloorEnemies.MapEnemy
var _beaten_sprite: Sprite2D
## Chi è comparso solo per la scena in corso (_play_scene).
var _extras: Array[PlayerAvatar] = []


## Nelle scene: la freccina e l'espressione sopra chi parla, guardiano o eroe.
func _update_speaker() -> void:
	enemy_layer.speaker_at = Vector2.INF
	var speaker := dialogue.speaker() if dialogue != null else ""
	if speaker == "" or _scene_guardian == null:
		return
	var head := Vector2(0, -16)
	var heroes: Dictionary = GameData.combatants()["heroes"]
	if speaker == String(GameData.combatants()["enemies"][_scene_guardian.kind]["name"]):
		enemy_layer.speaker_at = _cell_center(_scene_guardian.cell) + head
	else:
		for id in heroes:
			if String(heroes[id]["name"]) != speaker:
				continue
			if player.sheet != null and player.sheet.resource_path == heroes[id]["sprite"]:
				enemy_layer.speaker_at = player.position + head
			for f in followers + _extras:
				if f.visible and f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
					enemy_layer.speaker_at = f.position + head
	enemy_layer.speaker_expr = dialogue.expression()
	enemy_layer.speaker_line_time = dialogue.line_time()


## Prima di un guardiano: la telecamera scivola verso di lui, si parla, poi torna sulla squadra.
func _guardian_scene(guardian: FloorEnemies.MapEnemy) -> void:
	var lines := GameState.boss_scene_lines(guardian.guardian)
	if lines.is_empty():
		return
	talking = true
	_scene_guardian = guardian
	minimap.visible = false
	var toward := guardian.cell - cell
	player.face(Vector2i(signi(toward.x), 0) if absi(toward.x) >= absi(toward.y) else Vector2i(0, signi(toward.y)))
	var middle := ((_cell_center(guardian.cell) - _cell_center(cell)) / 2.0).round()
	var pan := create_tween()
	pan.tween_property(camera, "offset", middle, 0.45).set_trans(Tween.TRANS_SINE)
	await pan.finished
	await _play_scene(lines)
	var back := create_tween()
	back.tween_property(camera, "offset", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_SINE)
	await back.finished
	minimap.visible = true
	talking = false


## Le battute di una scena. Chi parla ma è rimasto al villaggio compare accanto al capo per il tempo
## della scena (ha seguito la squadra di nascosto: certe cose vuole dirle di persona).
func _play_scene(lines: Array) -> void:
	_extras = _call_extras(lines)
	dialogue.play(lines)
	if autoplay_battles:
		while dialogue.visible:
			await get_tree().create_timer(0.9).timeout
			dialogue.next()
	else:
		await dialogue.finished
	for a in _extras:
		var tween := create_tween()
		tween.tween_property(a, "modulate:a", 0.0, 0.3)
		tween.tween_callback(a.queue_free)
	_extras = []


## Gli eroi del gruppo che parlano in `lines` ma non sono in spedizione, sulle caselle libere vicine.
func _call_extras(lines: Array) -> Array[PlayerAvatar]:
	var result: Array[PlayerAvatar] = []
	var heroes: Dictionary = GameData.combatants()["heroes"]
	var spots: Array[Vector2i] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP, Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]:
		var c: Vector2i = cell + d
		if level.is_walkable(c) and foes.at(c) == null and not c in trail.cells and (field == null or field.at(c) == null):
			spots.append(c)
	for id in GameState.recruited:
		if id in GameState.party_ids() or spots.is_empty():
			continue
		if not lines.any(func(line: Array) -> bool: return line[0] == heroes[id]["name"]):
			continue
		var a := PlayerAvatar.new()
		a.sheet = load(heroes[id]["sprite"])
		a.position = _cell_center(spots.pop_front())
		a.modulate.a = 0.0
		a.face(player.facing)
		add_child(a)
		move_child(a, player.get_index())
		create_tween().tween_property(a, "modulate:a", 1.0, 0.3)
		result.append(a)
	return result


## Le battute dopo aver battuto un guardiano, la prima volta: lui è ancora lì, stordito, poi va via.
func _guardian_farewell(guardian: FloorEnemies.MapEnemy) -> void:
	var lines := GameState.boss_farewell(guardian.guardian)
	if lines.is_empty():
		return
	_show_beaten(guardian)
	talking = true
	_scene_guardian = guardian
	await get_tree().create_timer(0.7).timeout
	await _play_scene(lines)
	talking = false
	var gone := _beaten_sprite
	_beaten_sprite = null
	var tween := create_tween()
	tween.tween_property(gone, "modulate:a", 0.0, 0.5)
	tween.tween_callback(gone.queue_free)


## Nel combattimento sulla mappa le battute aspettano la fine del giro in cui il guardiano è caduto.
func _field_farewell() -> void:
	if _beaten_guardian == null:
		return
	var guardian := _beaten_guardian
	_beaten_guardian = null
	if _field_party_standing():
		await _guardian_farewell(guardian)


## Il guardiano battuto resta in piedi dov'era finché non ha detto la sua.
func _show_beaten(guardian: FloorEnemies.MapEnemy) -> void:
	if _beaten_sprite != null:
		return
	_beaten_sprite = Sprite2D.new()
	_beaten_sprite.texture = load(String(GameData.combatants()["enemies"][guardian.kind]["sprite"]))
	_beaten_sprite.region_enabled = true
	_beaten_sprite.region_rect = Rect2(0, 0, TILE, TILE)
	_beaten_sprite.position = _cell_center(guardian.cell) + Vector2(0, -2)
	add_child(_beaten_sprite)
	move_child(_beaten_sprite, enemy_layer.get_index() + 1)


## Chiude la spedizione e torna al villaggio.
func finish(how: String) -> void:
	GameState.end_expedition(how)
	expedition_finished.emit(how)
	if get_tree().current_scene == self:
		var subtitle := "spedizione completata" if how == "completata" else "di nuovo a casa"
		Transition.change_scene(VILLAGE_SCENE, "Valdombra", subtitle)


## Crea i compagni della squadra (dal secondo in poi): `first` è il nodo già nella scena.
## Statico perché lo usa anche il villaggio.
static func make_followers(owner: Node2D, first: PlayerAvatar) -> Array[PlayerAvatar]:
	var result: Array[PlayerAvatar] = []
	var heroes: Dictionary = GameData.combatants()["heroes"]
	var others: Array = GameState.party_ids().filter(func(id: String) -> bool: return not heroes[id].get("capo", false))
	if others.size() == GameState.party_ids().size() and not others.is_empty():
		# senza il capo (nel pozzo si scende da soli): il primo della squadra cammina davanti
		var lead: String = others.pop_front()
		var avatar := owner.get_node_or_null("Player") as PlayerAvatar
		if avatar != null:
			avatar.sheet = load(heroes[lead]["sprite"])
	for i in others.size():
		var f: PlayerAvatar = first if i == 0 else PlayerAvatar.new()
		f.sheet = load(heroes[others[i]]["sprite"])
		if i > 0:
			owner.add_child(f)
			owner.move_child(f, first.get_index())
		result.append(f)
	first.visible = not others.is_empty()
	return result


## Anima i compagni da `before` a `after`, girandoli nella direzione del passo.
static func walk_followers(list: Array[PlayerAvatar], before: Array[Vector2i], after: Array[Vector2i], leader: Vector2i, tween: Tween, to_pos: Callable) -> void:
	for i in list.size():
		var moved := after[i] - before[i]
		if absi(moved.x) + absi(moved.y) == 1:
			list[i].face(moved)
			list[i].set_walking(true)
		else:
			var look := (leader if i == 0 else after[i - 1]) - after[i]
			if absi(look.x) + absi(look.y) == 1:
				list[i].face(look)
		tween.tween_property(list[i], "position", to_pos.call(after[i]), step_time())


## Quanto dura un passo adesso: con Maiusc premuto si corre.
static func step_time() -> float:
	return RUN_STEP_TIME if Input.is_action_pressed("corri") else STEP_TIME


## Oggetti da recuperare e abitanti da soccorrere delle missioni attive: al centro della stanza
## più lontana dall'ingresso che non abbia già qualcosa.
func _place_mission_targets() -> void:
	var targets := Missions.floor_targets(GameState.missions, GameState.dungeon_id, GameState.floor_number)
	if targets.is_empty():
		return
	var distances := level.walk_distances(level.start)
	var rooms := level.rooms.duplicate()
	rooms.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return int(distances.get(a.get_center(), 0)) > int(distances.get(b.get_center(), 0)))
	for m in targets:
		for room in rooms:
			var c: Vector2i = (room as Rect2i).get_center()
			if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and foes.at(c) == null:
				loot.items[c] = "missione:" + String(m["id"])
				rooms.erase(room)
				break


func _look_around() -> void:
	floor_view.player_cell = cell
	level.reveal_from(cell)
	var seen := level.visible_cells(cell)
	if field != null and field_view != null:
		# combattendo sulla mappa la squadra vede insieme: anche quello che vedono i compagni
		for c in _field_companions():
			if field.cells.has(c) and field.cells[c] != cell:
				var more := level.visible_cells(field.cells[c])
				level.reveal_from(field.cells[c])
				seen.append_array(more)
	floor_view.set_visible_cells(seen)
	minimap.player = cell


func _cell_center(c: Vector2i) -> Vector2:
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
