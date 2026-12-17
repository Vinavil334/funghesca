class_name DungeonRun
extends Node2D
## Una spedizione nel dungeon: piano generato, funghetto che cammina a caselle,
## telecamera ravvicinata, minimappa che si scopre, scala verso il piano successivo.
## I nemici si muovono a ogni passo; se ti raggiungono (o li urti) si apre la battaglia.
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
## Il piano disegnato a mano, se questo lo è.
var special: SpecialFloor
var battle: BattleScreen
## Scontro sulla mappa in corso (opzione di prova), oppure null.
var map_battle: MapBattleView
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
	floor_view.features = features
	minimap.features = features
	enemy_layer.foes = foes
	enemy_layer.loot = loot
	minimap.loot = loot
	enemy_layer.floor_view = floor_view
	enemy_layer.reset()
	_look_around()
	floor_label.text = Lang.t("%s · P%d") % [dungeon["name"], GameState.floor_number]
	if special != null:
		floor_label.text += " · " + String(dungeon["piano_speciale"]["nome"])
		toast.show_message(String(dungeon["piano_speciale"]["annuncio"]))
	floor_changed.emit(GameState.floor_number)
	var reached := GameState.mission_floor(GameState.dungeon_id, GameState.floor_number)
	if not reached.is_empty():
		toast.show_message("   ".join(reached))
	if not guardian_info.is_empty():
		toast.show_message(String(guardian_info.get("annuncio", "")))


func _process(_delta: float) -> void:
	_update_speaker()
	if moving or Transition.busy or talking or in_battle() or inventory_panel.visible or field_panel.visible or pause_menu.visible or party_panel.visible:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		try_step(dir)


func _unhandled_input(event: InputEvent) -> void:
	if talking or in_battle() or inventory_panel.visible or field_panel.visible or pause_menu.visible or party_panel.visible:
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
	if bumped != null:
		start_battle(bumped)
		return true
	if features != null and features.is_roots(target):
		toast.show_message("Radici grigie sbarrano il passaggio. Solo il fuoco le scioglie.")
		return false
	if not level.is_walkable(target):
		return false
	moving = true
	var previous := cell
	cell = target
	var before := trail.cells.duplicate()
	trail.advance(previous, cell)
	turns += 1
	player.set_walking(true)
	var touching := foes.take_turn(cell, trail.cells)
	_enemy_events()
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", _cell_center(cell), step_time())
	walk_followers(followers, before, trail.cells, cell, tween, _cell_center)
	await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)
	_look_around()
	_check_feature()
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
	stepped.emit(cell)
	moving = false
	if level.get_tile(cell) == DungeonFloor.STAIRS:
		if GameState.is_last_floor():
			finish("completata")
			return true
		GameState.floor_number += 1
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
	elif touching != null:
		start_battle(touching)
	return true


func in_battle() -> bool:
	return battle != null or map_battle != null


## Lo scontro si combatte sulla mappa? Solo con l'opzione di prova, nella Lettiera, e mai con i guardiani.
func _fights_on_map(touched: FloorEnemies.MapEnemy) -> bool:
	return Options.battle_mode == 1 and GameState.dungeon_id == "lettiera" and not touched.is_guardian() and special == null


## Apre la battaglia con il nemico toccato e quelli vicini (al massimo 3, o max_gruppo): nella
## schermata di battaglia, oppure direttamente sulla mappa (MapBattleView, opzione di prova).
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
		for e in foes.near(touched.cell, 4 if _fights_on_map(touched) else 3):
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
	# chi mostra lo scontro: la schermata di battaglia o la mappa (stessi segnali e riepilogo)
	var host
	if _fights_on_map(touched):
		host = _start_map_battle(state, group)
	else:
		battle = BATTLE_SCENE.instantiate()
		battle.autoplay = autoplay_battles
		battle.setup(state)
		$BattleLayer.add_child(battle)
		host = battle
	battle_started.emit()
	var result: Array = await host.finished
	var outcome: String = result[0]
	if outcome == "win":
		var messages := GameState.reward(int(result[1]), state.total_ghiande())
		var summary: Array[String] = [Lang.t("+%d esperienza   +%d ghiande") % [int(result[1]), state.total_ghiande()]]
		summary.append_array(messages)
		for c in state.combatants:
			if c.side == Combatant.Side.ENEMIES:
				summary.append_array(GameState.mission_defeat(c.id))
		GameState.note_defeated(kinds)
		for e in group:
			# i nemici rari lasciano il loro bottino
			var dropped: Dictionary = GameData.combatants()["enemies"][e.kind].get("bottino", {})
			for item_id in dropped:
				GameState.add_item(item_id, int(dropped[item_id]))
				summary.append(Lang.t("Bottino raro: %s x%d") % [GameData.items()[item_id]["name"], int(dropped[item_id])])
		if touched.is_guardian():
			var loot_given: Dictionary = touched.guardian.get("bottino", {})
			for item_id in loot_given:
				GameState.add_item(item_id, int(loot_given[item_id]))
				summary.append(Lang.t("Bottino: %s x%d") % [GameData.items()[item_id]["name"], int(loot_given[item_id])])
			if GameState.in_endless():
				var found_piece := GameState.endless_gear()
				if found_piece != "":
					summary.append(Lang.t("Equipaggiamento: %s, indossato subito!") % Equipment.piece(found_piece)["name"])
			var piece := GameState.guardian_gear(touched.kind)
			if piece != "":
				summary.append(Lang.t("Equipaggiamento: %s! Si indossa all'Anello.") % Equipment.piece(piece)["name"])
			if touched.guardian.get("sulla_scala", false):
				summary.append("La scala è libera!")
		# riepilogo prima di tornare sulla mappa, con Invio; le abilità nuove si possono scambiare
		await host.show_summary(summary)
		for e in group:
			foes.remove(e)
		# chi è finito a terra si rialza con 1 punto vita
		GameState.store_party(state.combatants.filter(
			func(c: Combatant) -> bool: return c.side == Combatant.Side.HEROES))
	host.queue_free()
	battle = null
	if map_battle != null:
		map_battle = null
		_after_map_battle()
	battle_ended.emit(outcome)
	if outcome != "win":
		finish("sconfitta")


## Mette in piedi lo scontro sulla mappa: gli eroi dove stanno (il capo e chi lo segue), i nemici
## dove sono. Restituisce il nodo che lo mostra.
func _start_map_battle(state: BattleState, group: Array[FloorEnemies.MapEnemy]) -> MapBattleView:
	var placement := {}
	var hero_nodes := {}
	var enemy_nodes := {}
	var avatars: Array[PlayerAvatar] = [player]
	avatars.append_array(followers)
	var spots: Array[Vector2i] = [cell]
	spots.append_array(trail.cells)
	var heroes := state.alive(Combatant.Side.HEROES)
	for c in state.combatants:
		if c.side != Combatant.Side.HEROES:
			continue
		for i in avatars.size():
			if avatars[i].sheet != null and avatars[i].sheet.resource_path == c.sprite_path and not hero_nodes.values().has(avatars[i]):
				hero_nodes[c] = avatars[i]
				placement[c] = spots[mini(i, spots.size() - 1)]
				break
	var k := 0
	for c in state.combatants:
		if c.side == Combatant.Side.ENEMIES:
			enemy_nodes[c] = group[k]
			placement[c] = group[k].cell
			group[k].hidden = false
			k += 1
	# chi è già a terra non sta in campo; due eroi sulla stessa casella: il secondo si sposta accanto
	for c in heroes:
		for other in placement:
			if other != c and placement[other] == placement[c]:
				for d in DungeonFloor.DIRECTIONS:
					var free: Vector2i = placement[c] + d
					if level.is_walkable(free) and not placement.values().has(free):
						placement[c] = free
						(hero_nodes[c] as PlayerAvatar).position = _cell_center(free)
						break
	map_battle = MapBattleView.new()
	map_battle.autoplay = autoplay_battles
	map_battle.setup(MapBattle.new(state, level, placement), self, hero_nodes, enemy_nodes)
	add_child(map_battle)
	# sotto gli sprite, sopra il pavimento
	move_child(map_battle, floor_view.get_index() + 1)
	return map_battle


## Dopo uno scontro sulla mappa il capo resta dove è finito e la fila si ricompone dietro di lui.
func _after_map_battle() -> void:
	cell = Vector2i((player.position / TILE).floor())
	player.modulate = Color.WHITE
	trail.place(level, cell, followers.size())
	for i in followers.size():
		followers[i].modulate = Color.WHITE
		followers[i].position = _cell_center(trail.cells[i])
	_look_around()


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
		"scrigno":
			var loot_given := FloorFeatures.chest_loot(GameState.current_dungeon(), bool(found["segreto"]), hash([GameState.floor_seed(), cell]))
			var names: Array[String] = []
			for id in loot_given["oggetti"]:
				GameState.add_item(id, int(loot_given["oggetti"][id]))
				names.append("%s x%d" % [GameData.items()[id]["name"], int(loot_given["oggetti"][id])])
			GameState.ghiande += int(loot_given["ghiande"])
			GameState.expedition_ghiande += int(loot_given["ghiande"])
			names.append(Lang.t("%d ghiande") % int(loot_given["ghiande"]))
			var what := "Uno scrigno segreto!" if found["segreto"] else "Uno scrigno nascosto!"
			toast.show_message("%s %s" % [what, ", ".join(names)])
		"fonte":
			GameState.drink_spring()
			toast.show_message("Fonte di rugiada: la squadra beve e riprende forze.")


## Il guardiano della scena in corso (per il segno sopra chi parla).
var _scene_guardian: FloorEnemies.MapEnemy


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
			for f in followers:
				if f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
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
	dialogue.play(lines)
	if autoplay_battles:
		while dialogue.visible:
			await get_tree().create_timer(0.9).timeout
			dialogue.next()
	else:
		await dialogue.finished
	var back := create_tween()
	back.tween_property(camera, "offset", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_SINE)
	await back.finished
	minimap.visible = true
	talking = false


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
	floor_view.set_visible_cells(level.visible_cells(cell))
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
