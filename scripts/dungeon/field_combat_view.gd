class_name FieldCombatView
extends Node2D
## Grafica e input del combattimento dentro l'esplorazione (FieldCombat): barre della vita,
## numeri sopra le teste, il menu delle azioni del capo (Invio) con la mira sulla mappa, la
## squadra in basso a sinistra. La telecamera e gli sprite restano quelli dell'esplorazione.

signal chosen(action_id: String, center: Vector2i)

const TILE := 24
## Muffa, bolle e radici dei guardiani (tools/guardian_sprites.py): nella prima riga la muffa secondo
## i vicini, nella seconda il resto.
const GUARDIAN_TEX := preload("res://art/dungeon/guardians.png")
const BUBBLES := 0
const RIPPLE := 2
const SCORCHED := 6

var fc: FieldCombat
var run: DungeonRun
## Combatant -> PlayerAvatar
var avatars: Dictionary = {}

## idle (si esplora), menu (scelta dell'azione), aim (mira), busy (turno degli altri)
var mode := "idle"
var list_ids: Array[String] = []
var list_index := 0
var pending_action := ""
var cursor := Vector2i.ZERO
var aim_valid: Array[Vector2i] = []
## Caselle dove un nemico dello scontro può colpire al prossimo giro (un passo più la sua gittata
## più lunga): si vedono appena accennate mentre si sceglie l'azione (_update_danger).
var danger_cells: Array[Vector2i] = []
var banner := ""
var banner_t := 0.0
## Chi fa l'azione scritta nella targhetta in alto (per il nome e il ritratto), oppure null.
var banner_actor: Combatant = null
## Chi sta agendo adesso: una freccina sopra la testa, e la sua riga accesa nella squadra.
var acting: Combatant = null
## Barre della vita: la parte appena persa resta un attimo color miele, poi si svuota.
## Combatant -> {"v": quota mostrata, "hold": secondi prima di scendere}
var ghost := {}
var floating: Array[Dictionary] = []
var _time := 0.0
var _hud: Node2D
## Effetti animati e particelle, sopra gli sprite (coordinate del mondo).
var _fx_node: Node2D
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var _fx_rng := RandomNumberGenerator.new() # solo per la grafica, non tocca la logica
var _shake := 0.0
## Elenco del menu: "azioni" o "oggetti".
var list_kind := "azioni"
var pending_item := ""


## Chi ha qualcosa da spendere (id -> true) e quando si è controllato l'ultima volta (millisecondi).
var _to_spend := {}
var _spend_checked := -1000


func setup(combat: FieldCombat, dungeon_run: DungeonRun, hero_nodes: Dictionary) -> void:
	fc = combat
	run = dungeon_run
	avatars = hero_nodes


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud = Node2D.new()
	layer.add_child(_hud)
	_hud.draw.connect(_draw_hud)
	_fx_node = Node2D.new()
	_fx_node.z_index = 20
	add_child(_fx_node)
	_fx_node.draw.connect(_draw_fx)
	_fx_rng.seed = 4242


func _process(delta: float) -> void:
	_time += delta
	banner_t = maxf(0.0, banner_t - delta)
	for f in floating:
		f["t"] += delta
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < float(f.get("life", 1.0)))
	for c in ghost.keys():
		var g: Dictionary = ghost[c]
		g["hold"] = float(g["hold"]) - delta
		var real := float(c.hp) / maxf(1.0, c.max_hp)
		if g["hold"] <= 0.0:
			g["v"] = maxf(real, float(g["v"]) - delta * 0.8)
		if float(g["v"]) <= real:
			ghost.erase(c)
	for fx in effects:
		fx["t"] += delta
	effects = effects.filter(func(fx: Dictionary) -> bool: return fx["t"] < fx["delay"] + fx["dur"])
	for p in particles:
		p["life"] -= delta
		p["vel"].y += float(p.get("gravity", 260.0)) * delta
		p["pos"] += p["vel"] * delta
	particles = particles.filter(func(p: Dictionary) -> bool: return p["life"] > 0.0)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 14.0)
		run.camera.offset = Vector2(_fx_rng.randf_range(-_shake, _shake), _fx_rng.randf_range(-_shake, _shake)).round()
		if _shake == 0.0:
			run.camera.offset = Vector2.ZERO
	run.enemy_layer.bound.clear()
	if fc.rules.active() and fc.rules.foe.is_warded():
		run.enemy_layer.bound[fc.map_enemy(fc.rules.foe)] = true
	queue_redraw()
	_hud.queue_redraw()
	_fx_node.queue_redraw()


func leader() -> Combatant:
	for c in avatars:
		if avatars[c] == run.player:
			return c
	return fc.heroes[0]


# --- menu delle azioni ---------------------------------------------------------------------------

## Apre il menu del capo: Attacca, le sue abilità, Riparo, Passa.
func open_menu() -> void:
	var actor := leader()
	list_ids = ["attacca"]
	for id in actor.action_ids:
		if id not in ["attacca", "riparo", "usa_oggetto"]:
			list_ids.append(id)
	list_ids.append_array(["oggetti", "riparo", "passa"])
	if fc.heroes.size() > 1:
		list_ids.append("tattica")
	list_index = 0
	list_kind = "azioni"
	mode = "menu"
	_update_danger()
	run.talk.teach("menu", {"pericolo": fc.cells.get(actor, Vector2i(-1, -1)) in danger_cells})


func _update_danger() -> void:
	danger_cells.clear()
	if not fc.hot():
		return
	var seen: Dictionary = run.floor_view.visible_now
	var marked := {}
	for o in fc.engaged():
		if not fc.cells.has(o) or not seen.has(fc.cells[o]):
			continue
		var at: Vector2i = fc.cells[o]
		var reach := 1 + FieldAI._longest_range(fc, o)
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var c := at + Vector2i(x, y)
				if fc.distance(c, at) <= reach and fc.level.is_walkable(c) and seen.has(c):
					marked[c] = true
	danger_cells.assign(marked.keys())


## Apre direttamente gli oggetti dello zaino (durante uno scontro costano un turno).
func open_items() -> void:
	open_menu()
	_show_items()


func _show_items() -> void:
	list_ids = []
	for id in fc.state.inventory:
		var item: Dictionary = GameData.items()[id]
		if not item.get("solo_mappa", false) and not item.has("missione") and not item.has("fuga"):
			list_ids.append(id)
	list_ids.sort()
	list_index = 0
	list_kind = "oggetti"


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or mode in ["idle", "busy"]:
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
	var accept := event.is_action_pressed("ui_accept")
	var back := event.is_action_pressed("ui_cancel")
	if dir == Vector2i.ZERO and not accept and not back:
		return
	get_viewport().set_input_as_handled()
	Sound.menu(event)
	var actor := leader()
	match mode:
		"menu":
			if dir.y != 0 and not list_ids.is_empty():
				list_index = (list_index + dir.y + list_ids.size()) % list_ids.size()
			elif back:
				if list_kind == "oggetti":
					open_menu()
					list_index = list_ids.find("oggetti")
				else:
					mode = "idle"
			elif accept and not list_ids.is_empty():
				var id := list_ids[list_index]
				if list_kind == "oggetti":
					_start_item_aim(id)
				elif id == "oggetti":
					_show_items()
				elif id == "tattica":
					# non costa un turno: cambia come combattono i compagni
					GameState.companion_tactic = "vicini" if GameState.companion_tactic == "liberi" else "liberi"
					fc.tactic = GameState.companion_tactic
					run.toast.show_message("I compagni restano vicini a te." if fc.tactic == "vicini" else "I compagni vanno incontro ai nemici.")
				elif id == "passa" or id == "riparo":
					_choose(id, fc.cells[actor])
				elif fc.state.can_use(actor, id):
					_start_aim(id)
		"aim":
			if dir != Vector2i.ZERO:
				cursor += dir
			elif back:
				mode = "menu"
			elif accept and pending_item != "" and cursor in aim_valid:
				_choose("oggetto:" + pending_item, cursor)
			elif accept and pending_item == "" and fc.can_aim(actor, pending_action, cursor):
				_choose(pending_action, cursor)


func _choose(action_id: String, center: Vector2i) -> void:
	mode = "busy"
	chosen.emit(action_id, center)


func _start_item_aim(item_id: String) -> void:
	pending_item = item_id
	pending_action = ""
	var actor := leader()
	var here: Vector2i = fc.cells[actor]
	aim_valid = fc.item_targets(actor, item_id)
	cursor = here if here in aim_valid or aim_valid.is_empty() else aim_valid[0]
	var foes := String(GameData.items()[item_id].get("bersaglio", "alleato")) in ["nemico", "tutti_nemici"]
	if foes:
		var best := 1 << 20
		for c in aim_valid:
			if fc.distance(c, here) < best:
				best = fc.distance(c, here)
				cursor = c
	mode = "aim"


func _start_aim(action_id: String) -> void:
	pending_item = ""
	pending_action = action_id
	var actor := leader()
	var here: Vector2i = fc.cells[actor]
	var action: Dictionary = fc.state.actions[action_id]
	if MapBattle.range_of(action) == 0:
		_choose(action_id, here)
		return
	aim_valid = fc.aim_cells(here, action)
	# il cursore parte sul bersaglio valido più vicino
	cursor = here
	var best := 1 << 20
	for c in aim_valid:
		if not fc.can_aim(actor, action_id, c):
			continue
		# prima chi si può colpire, poi la muffa da bruciare
		var far := fc.distance(c, here) + (1000 if fc.affected(actor, action, c).is_empty() else 0)
		if far < best:
			best = far
			cursor = c
	mode = "aim"
	run.talk.teach("mira")


# --- animazioni ----------------------------------------------------------------------------------

## Dove è disegnato un combattente adesso (centro, in coordinate del mondo).
func pos_of(c: Combatant) -> Vector2:
	if avatars.has(c):
		return (avatars[c] as PlayerAvatar).position
	var e := fc.map_enemy(c)
	if e != null:
		return run.enemy_layer.shown_at(e)
	return Vector2(fc.cells.get(c, Vector2i.ZERO) * TILE) + Vector2(TILE, TILE) / 2.0


## Mette in scena un'azione già risolta dalla logica: scatto o salto di chi agisce, globo che vola
## per i colpi a distanza, poi gli eventi (colpi, cure, stati, chi cade).
func play_action(actor: Combatant, action_id: String, center: Vector2i, events: Array[Dictionary]) -> void:
	if events.is_empty():
		return
	if String(events[0]["type"]) == "dive":
		await show_events(events)
		return
	acting = actor
	var action: Dictionary = fc.state.actions.get(action_id, {})
	var anim := BattleScreen._anim_of(action) if not action.is_empty() else "cura"
	var offensive := not action.is_empty() and MapBattle.is_offensive(action)
	var ranged := MapBattle.range_of(action) > 1
	if action_id.begins_with("oggetto:"):
		var item: Dictionary = GameData.items()[action_id.substr(8)]
		offensive = item.has("danno")
		ranged = true
		anim = "fuoco" if offensive else "cura"
	_face(actor, center)
	if offensive and not ranged:
		await _lunge(actor, center)
	elif offensive:
		await _hop(actor)
		var tint: Color = {"spore": Palette.ROSA_PALLIDO, "fuoco": Palette.MIELE, "acqua": Palette.RUGIADA}.get(anim, Palette.PANNA)
		var hit := {}
		for e in events:
			if e["type"] == "damage" and not hit.has(e["target"]):
				hit[e["target"]] = true
				_fx("globo", pos_of(actor) + Vector2(0, -6), 0.22, 0.0, false, tint, pos_of(e["target"]) + Vector2(0, -4))
		if not hit.is_empty():
			await get_tree().create_timer(0.22).timeout
	else:
		await _hop(actor)
	await show_events(events, anim)
	acting = null


## Numeri, lampeggi, effetti e particelle per gli eventi della logica.
func show_events(events: Array[Dictionary], anim := "") -> void:
	if events.is_empty():
		return
	var shown := false
	for e in events:
		if e["type"] == "action" and String(e.get("action", "")) not in ["attacca", ""]:
			banner = String(e["name"])
			banner_actor = e.get("actor")
			banner_t = 1.2
		if e["type"] == "mold_burnt":
			Sound.play("colpo_fuoco")
			for c in e["cells"]:
				_fx("fuoco", _center(c), 0.4)
			shown = true
		if not e.has("target"):
			continue
		Sound.play(SoundBank.event_sound(e, anim))
		var t: Combatant = e["target"]
		var body := pos_of(t) + Vector2(0, -2)
		match String(e["type"]):
			"damage":
				var source := String(e.get("source", ""))
				var poison := source in ["veleno", "brucia"]
				var amount := int(e["amount"])
				var mult := float(e.get("mult", 1.0))
				# un colpo grosso: sulla debolezza, che abbatte o che porta via un terzo della vita
				var big := mult > 1.01 or not t.is_alive() or amount * 3 >= t.max_hp
				_hurt(t, amount)
				if poison:
					_fx("spore" if source == "veleno" else "fuoco", body, 0.4)
				else:
					var kind := anim if anim in ["fendente", "fuoco", "spore", "terra", "acqua"] else "fendente"
					_fx(kind, body, 0.26, 0.0, t.side == Combatant.Side.HEROES)
					_fx("colpo", body + Vector2(_fx_rng.randf_range(-3, 3), _fx_rng.randf_range(-3, 3)), 0.22, 0.05)
					_recoil(t, e.get("actor"))
					_flash(t)
				_blink(t)
				_shake = maxf(_shake, 1.0 if poison else (3.0 if big else 2.0))
				var colors := [Palette.PANNA, Palette.CORALLO, Palette.ROSA_CANINA]
				if poison:
					colors = [Palette.LICHENE, Palette.LILLA_GRIGIO, Palette.ROSA_PALLIDO] if source == "veleno" else [Palette.AMBRA, Palette.MIELE, Palette.CORALLO]
				_burst(body, colors, 14 if big else 8, 90.0 if big else 70.0)
				# i numeri: chiari sui nemici, corallo sugli eroi, color miele sulle debolezze
				var col := Palette.PANNA if t.side == Combatant.Side.ENEMIES else Palette.CORALLO
				var tag := ""
				if poison:
					col = Palette.LICHENE if source == "veleno" else Palette.AMBRA
				elif mult > 1.01:
					col = Palette.MIELE
					tag = "Debole!"
				elif mult < 0.99:
					col = Palette.LILLA_GRIGIO
					tag = "Resiste"
				_float_number(t, str(amount), col, big, tag)
				shown = true
				if big and not poison:
					# un attimo di fermo sul colpo, perché si senta
					await get_tree().create_timer(0.07).timeout
			"heal":
				_fx("cura", body, 0.5)
				_burst(body + Vector2(0, 6), [Palette.GERMOGLIO, Palette.LICHENE, Palette.PANNA], 6, 40.0)
				_float_number(t, "+%d" % int(e["amount"]), Palette.GERMOGLIO, false, "")
				shown = true
			"linfa":
				_float(t, Lang.t("+%d linfa") % int(e["amount"]), Palette.RUGIADA)
				shown = true
			"status":
				_float(t, BattleScreen.STATUS_LABELS.get(String(e["status"]), String(e["status"])), Palette.ROSA_PALLIDO if e["status"] == "veleno" else Palette.MIELE)
				if e["status"] in ["difesa", "esca"]:
					_fx("difesa", body, 0.45)
				elif e["status"] in ["forza_su", "ifa_su", "anticipo"]:
					_fx("potenzia", body, 0.45)
				shown = true
			"delay":
				_fx("rallenta", body, 0.45)
				_float(t, "Rallentato", Palette.NOCCIOLA)
				shown = true
			"guard":
				_fx("difesa", body, 0.45)
				_float(t, "Riparo", Palette.NOCCIOLA)
				shown = true
			"defeated":
				_burst(body, [Palette.TOPINA, Palette.LILLA_GRIGIO, Palette.AVENA], 18, 80.0)
				if t.side == Combatant.Side.HEROES:
					_float(t, Lang.t("%s è a terra") % t.name, Palette.ROSA_CANINA)
				if avatars.has(t):
					(avatars[t] as PlayerAvatar).visible = false
				shown = true
			"warded":
				_fx("difesa", body, 0.45)
				_float(t, "Protetta", Palette.NOCCIOLA)
				shown = true
			"exposed":
				_burst(body, [Palette.NOCCIOLA, Palette.CORTECCIA, Palette.AVENA], 20, 90.0)
				_float(t, "Scoperta!", Palette.MIELE)
				shown = true
			"sprout":
				poof(_center(fc.cells[t]))
				_float(t, "Nuove radici!", Palette.ROSA_PALLIDO)
				shown = true
			"dive":
				_splash(_center(e["cell"]))
				run.talk.warn("bolle")
				shown = true
			"surface":
				run.enemy_layer.snap(fc.map_enemy(t))
				for c in fc.cells_near(e["cell"], 1):
					_splash(_center(c))
				_shake = maxf(_shake, 3.0)
				await get_tree().create_timer(0.12).timeout
			"phase":
				banner = "Seconda fase!"
				banner_actor = t
				banner_t = 1.6
				_shake = 4.0
				_blink(t)
				_burst(body, [Palette.LILLA_GRIGIO, Palette.CORALLO, Palette.LUCCIOLA], 30, 120.0)
				toast_line(String(e["text"]))
				await get_tree().create_timer(0.6).timeout
			"expired":
				if e["status"] == "veleno":
					_float(t, "Veleno finito", Palette.TOPINA)
	if shown:
		await get_tree().create_timer(0.38).timeout


## Il recupero di ogni turno mentre si cammina: solo il numero, senza pause né effetti, così la
## corsa resta fluida. Se quello di prima è ancora in aria i due si sommano, invece di fare una pila.
func show_recovery(events: Array[Dictionary]) -> void:
	for e in events:
		var kind := String(e["type"])
		var t: Combatant = e["target"]
		if kind == "expired":
			if e["status"] == "veleno":
				_float(t, "Veleno finito", Palette.TOPINA)
			continue
		var pattern := "+%d" if kind == "heal" else Lang.t("+%d linfa")
		var amount := int(e["amount"])
		var merged := false
		for f in floating:
			# per id: a ogni passo la squadra viene ricostruita e il combattente è un oggetto nuovo
			if f.get("recovery", "") == kind and (f["who"] as Combatant).id == t.id:
				f["amount"] = int(f["amount"]) + amount
				f["text"] = pattern % int(f["amount"])
				merged = true
		if merged or not fc.cells.has(t):
			continue
		if kind == "heal":
			_float_number(t, pattern % amount, Palette.GERMOGLIO, false, "")
		else:
			_float(t, pattern % amount, Palette.RUGIADA)
		floating[-1]["recovery"] = kind
		floating[-1]["amount"] = amount


func toast_line(text: String) -> void:
	run.toast.show_message(text)


func _face(c: Combatant, toward: Vector2i) -> void:
	var d: Vector2i = toward - fc.cells.get(c, toward)
	if d == Vector2i.ZERO:
		return
	var dir := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if avatars.has(c):
		(avatars[c] as PlayerAvatar).face(dir)
	else:
		var e := fc.map_enemy(c)
		if e != null and dir.x != 0:
			e.facing = dir


## Lo scatto in avanti di chi attacca in mischia.
func _lunge(c: Combatant, toward: Vector2i) -> void:
	var dir := Vector2(toward - fc.cells.get(c, toward)).normalized()
	await _nudge(c, dir * 7.0, 0.07, 0.1)


## Un saltello sul posto (abilità a distanza, cure, protezioni).
func _hop(c: Combatant) -> void:
	await _nudge(c, Vector2(0, -5), 0.08, 0.1)


## Chi viene colpito arretra di qualche pixel, lontano da chi colpisce.
func _recoil(t: Combatant, from) -> void:
	var dir := Vector2.ZERO
	if from is Combatant and fc.cells.has(from) and fc.cells.has(t):
		dir = Vector2(fc.cells[t] - fc.cells[from]).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(1 if t.side == Combatant.Side.ENEMIES else -1, 0)
	_nudge(t, dir * 4.0, 0.05, 0.16)


## Sposta uno sprite di `offset` pixel e lo riporta indietro.
func _nudge(c: Combatant, offset: Vector2, out_time: float, back_time: float) -> void:
	var tween := create_tween()
	if avatars.has(c):
		var avatar: PlayerAvatar = avatars[c]
		var home := Vector2(fc.cells[c] * TILE) + Vector2(TILE, TILE) / 2.0
		tween.tween_property(avatar, "position", (home + offset).round(), out_time)
		tween.tween_property(avatar, "position", home, back_time)
	else:
		var e := fc.map_enemy(c)
		if e == null:
			return
		var layer: EnemyLayer = run.enemy_layer
		tween.tween_method(func(v: float) -> void: layer.offsets[e] = (offset * v).round(), 0.0, 1.0, out_time)
		tween.tween_method(func(v: float) -> void: layer.offsets[e] = (offset * v).round(), 1.0, 0.0, back_time)
	await tween.finished


func _blink(t: Combatant) -> void:
	if avatars.has(t):
		var avatar: PlayerAvatar = avatars[t]
		var tween := create_tween()
		for i in 3:
			tween.tween_property(avatar, "modulate:a", 0.25, 0.05)
			tween.tween_property(avatar, "modulate:a", 1.0, 0.05)
	else:
		var e := fc.map_enemy(t)
		if e != null:
			run.enemy_layer.blink[e] = 0.3


## Un lampo chiaro sullo sprite di chi è colpito, prima del lampeggio.
func _flash(t: Combatant) -> void:
	if avatars.has(t):
		var avatar: PlayerAvatar = avatars[t]
		avatar.flash = 0.09
	else:
		var e := fc.map_enemy(t)
		if e != null:
			run.enemy_layer.flash[e] = 0.09


func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


## L'acqua che schizza dove qualcuno si immerge o esce.
func _splash(at: Vector2) -> void:
	Sound.play("colpo_acqua")
	_fx("acqua", at, 0.35)
	_burst(at, [Palette.RUGIADA, Palette.STAGNO, Palette.PANNA], 10, 80.0)


## La barra della vita ricorda quanto valeva prima del colpo, per svuotarsi piano.
func _hurt(t: Combatant, amount: int) -> void:
	var before := float(t.hp + amount) / maxf(1.0, t.max_hp)
	if ghost.has(t):
		before = maxf(before, float(ghost[t]["v"]))
	ghost[t] = {"v": minf(1.0, before), "hold": 0.35}


## Fa camminare un eroe lungo il percorso già deciso dalla logica.
func walk(c: Combatant, from: Vector2i, path: Array) -> void:
	if not avatars.has(c) or path.is_empty():
		return
	var avatar: PlayerAvatar = avatars[c]
	var prev := from
	avatar.set_walking(true)
	for step in path:
		var cell: Vector2i = step
		if cell != prev:
			avatar.face(cell - prev)
		var tween := create_tween()
		tween.tween_property(avatar, "position", Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0, DungeonRun.STEP_TIME * 0.6)
		await tween.finished
		prev = cell
	avatar.set_walking(false)


## Un nemico sconfitto si dissolve in una nuvola di polvere.
func poof(at: Vector2) -> void:
	_burst(at, [Palette.TOPINA, Palette.LILLA_GRIGIO, Palette.AVENA, Palette.PANNA], 22, 90.0)
	_fx("colpo", at, 0.3)


## Scuote la telecamera (una trappola, un urlo).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func flash_banner(text: String) -> void:
	banner = text
	banner_actor = null
	banner_t = 1.2


func _float(t: Combatant, text: String, color: Color) -> void:
	if not fc.cells.has(t):
		return
	_push_up(t)
	floating.append({"pos": pos_of(t), "who": t, "text": text, "color": color, "t": 0.0, "row": 0, "size": 12, "life": 1.1})


## Un numero (danno o cura) nel carattere dei titoli, con il bordo scuro: salta fuori, sale e si
## spegne. I colpi grossi sono più grandi; sotto, piccolo, "Debole!" o "Resiste".
func _float_number(t: Combatant, text: String, color: Color, big: bool, tag: String) -> void:
	if not fc.cells.has(t):
		return
	var jitter := Vector2(_fx_rng.randi_range(-3, 3), 0)
	_push_up(t)
	floating.append({"pos": pos_of(t) + jitter, "who": t, "text": text, "color": color, "t": 0.0, "row": 0,
		"size": 56 if big else 38, "life": 1.15 if big else 0.95, "tag": tag, "number": true})


## Due scritte sullo stesso combattente non si sovrappongono: quelle già in aria salgono di una riga.
func _push_up(t: Combatant) -> void:
	for f in floating:
		if f.get("who") == t:
			f["row"] = int(f["row"]) + 1


func _fx(kind: String, pos: Vector2, dur: float, delay := 0.0, flip := false, tint := Color.WHITE, to = null) -> void:
	effects.append({"row": BattleScreen.FX_ROWS.find(kind), "pos": pos, "t": 0.0, "dur": dur, "delay": delay, "flip": flip, "tint": tint, "to": to})


func _burst(at: Vector2, colors: Array, count: int, speed: float) -> void:
	for i in count:
		var angle := _fx_rng.randf_range(-PI, 0.0)
		particles.append({"pos": at, "vel": Vector2(cos(angle), sin(angle)) * _fx_rng.randf_range(speed * 0.4, speed),
			"life": _fx_rng.randf_range(0.3, 0.6), "color": colors[i % colors.size()], "gravity": 200.0})


func _draw_fx() -> void:
	for fx in effects:
		var local: float = fx["t"] - fx["delay"]
		if local < 0.0:
			continue
		var progress: float = clampf(local / fx["dur"], 0.0, 0.999)
		var frame := int(progress * 4.0)
		var pos: Vector2 = fx["pos"]
		if fx["to"] != null:
			pos = pos.lerp(fx["to"], progress) + Vector2(0, -sin(progress * PI) * 8.0)
		var size := Vector2(BattleScreen.FX_SIZE, BattleScreen.FX_SIZE)
		var rect := Rect2((pos - size / 2.0).round(), size)
		if fx["flip"]:
			rect = Rect2(rect.position + Vector2(size.x, 0), Vector2(-size.x, size.y))
		_fx_node.draw_texture_rect_region(BattleScreen.FX_TEX, rect, Rect2(frame * BattleScreen.FX_SIZE, int(fx["row"]) * BattleScreen.FX_SIZE, BattleScreen.FX_SIZE, BattleScreen.FX_SIZE), fx["tint"])
	# le bolle salgono anche davanti a chi sta lì sopra
	if fc.rules.active() and fc.rules.bubbles != GuardianRules.NOWHERE and run.floor_view.visible_now.has(fc.rules.bubbles):
		for k in 4:
			var up := fmod(_time * 0.9 + k * 0.27, 1.0)
			var at := (_center(fc.rules.bubbles) + Vector2(-7 + k * 5, 8.0 - up * 26.0)).round()
			var side := 3 if k % 2 == 0 else 2
			_fx_node.draw_rect(Rect2(at, Vector2(side, side)), _tint(Palette.RUGIADA, 1.0 - up * 0.6))
			_fx_node.draw_rect(Rect2(at, Vector2(1, 1)), Palette.PANNA)
	for p in particles:
		var col: Color = p["color"]
		col.a = clampf(float(p["life"]) * 3.0, 0.0, 1.0)
		_fx_node.draw_rect(Rect2((p["pos"] as Vector2).round(), Vector2(1, 1)), col)


# --- disegno sulla mappa ---------------------------------------------------------------------------

func _tint(c: Color, a: float) -> Color:
	c.a = a
	return c


## Quello che la regola del guardiano mette sul pavimento: la muffa, le caselle bruciate, le bolle.
func _draw_guardian_rules() -> void:
	var rules := fc.rules
	if not rules.active():
		return
	var seen: Dictionary = run.floor_view.visible_now
	for c in rules.burnt:
		if seen.has(c):
			_draw_piece(Vector2i(SCORCHED, 1), c)
	for c in rules.mold:
		if not seen.has(c):
			continue
		var mask := 0
		for i in 4:
			if rules.mold.has(c + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i]):
				mask |= 1 << i
		_draw_piece(Vector2i(mask, 0), c)
	var frame := int(_time * 4.0) % 2
	for c in rules.splash_cells(fc):
		if seen.has(c):
			draw_rect(_cell_rect(c), _tint(Palette.ROSA_CANINA, 0.16))
			_draw_piece(Vector2i((BUBBLES if c == rules.bubbles else RIPPLE) + frame, 1), c)


func _draw_piece(at: Vector2i, cell: Vector2i) -> void:
	draw_texture_rect_region(GUARDIAN_TEX, Rect2(Vector2(cell * TILE), Vector2(TILE, TILE)), Rect2(at * TILE, Vector2(TILE, TILE)))


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c * TILE), Vector2(TILE, TILE)).grow(-1)


func _draw() -> void:
	if fc == null:
		return
	_draw_guardian_rules()
	if acting != null and acting.is_alive() and fc.cells.has(acting):
		# chi sta agendo: quattro angolini sul suo pavimento, sotto lo sprite
		var r := Rect2(pos_of(acting) - Vector2(TILE, TILE) / 2.0, Vector2(TILE, TILE)).grow(-1)
		var col := Palette.MIELE if acting.side == Combatant.Side.HEROES else Palette.CORALLO
		draw_rect(r, _tint(col, 0.18))
		_corners(r, col, roundf(sin(_time * 8.0) * 0.5 + 0.5))
	if not mode in ["menu", "aim"]:
		return
	for c in danger_cells:
		draw_rect(_cell_rect(c), _tint(Palette.ROSA_CANINA, 0.16))
	if mode != "aim":
		return
	var actor := leader()
	for c in aim_valid:
		draw_rect(_cell_rect(c), _tint(Palette.MIELE, 0.2))
		draw_rect(_cell_rect(c), _tint(Palette.MIELE, 0.45), false, 1.0)
	var action: Dictionary = fc.state.actions[pending_action]
	var ok := fc.can_aim(actor, pending_action, cursor)
	var offensive := MapBattle.is_offensive(action)
	for c in fc.rules.burnable(fc, actor, action, cursor):
		draw_rect(_cell_rect(c), Palette.AMBRA, false, 1.0)
	for c in fc.area_cells(action, fc.cells[actor], cursor):
		draw_rect(_cell_rect(c), _tint(Palette.ROSA_CANINA if offensive else Palette.GERMOGLIO, 0.4))
		draw_rect(_cell_rect(c), Palette.CORALLO if offensive else Palette.GERMOGLIO, false, 1.0)
	var r := Rect2(Vector2(cursor * TILE), Vector2(TILE, TILE))
	_corners(r, Palette.MIELE if ok else Palette.PRUGNA_CHIARA, 1.0 + roundf(sin(_time * 6.0)))


## Quattro angolini attorno a una casella (il cursore della mira, chi sta agendo).
func _corners(r: Rect2, col: Color, pulse: float) -> void:
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		var at: Vector2 = corner - Vector2(sx, sy) * pulse
		draw_rect(Rect2(at.x if sx > 0 else at.x - 6, at.y if sy > 0 else at.y - 2, 6, 2), col)
		draw_rect(Rect2(at.x if sx > 0 else at.x - 2, at.y if sy > 0 else at.y - 6, 2, 6), col)


# --- interfaccia sopra lo schermo -----------------------------------------------------------------

func _screen_pos(world: Vector2) -> Vector2:
	return (get_viewport().get_canvas_transform() * world).round()


func _screen(cell: Vector2i) -> Vector2:
	return (get_viewport().get_canvas_transform() * (Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0)).round()


func _draw_hud() -> void:
	if fc == null:
		return
	# sotto dialoghi e pannelli non si disegna niente
	if run.talking or run.inventory_panel.visible or run.pause_menu.visible or run.party_panel.visible or run.field_panel.visible or Transition.busy:
		return
	var ci := _hud
	var seen: Dictionary = run.floor_view.visible_now
	# barre della vita: gli eroi quando sono feriti o c'è uno scontro, i nemici nello scontro
	for c in fc.cells:
		var who := c as Combatant
		if not who.is_alive() or not seen.has(fc.cells[who]):
			continue
		var hero := who.side == Combatant.Side.HEROES
		if hero and not fc.hot() and who.hp >= who.max_hp:
			continue
		if not hero and not fc.is_engaged(who) and who.hp >= who.max_hp:
			continue
		var at := _screen_pos(pos_of(who)) + Vector2(-12, 22)
		_draw_life_bar(ci, who, at, hero)
		if who.rule_power() != 0:
			# quanto lo rinforza la muffa (o quanto lo legano le radici)
			_outlined(ci, at + Vector2(-28, 18), "%+d%%" % who.rule_power(), 10, Palette.CORALLO if who.rule_power() > 0 else Palette.LICHENE, Palette.PRUGNA_NOTTE, 80)
	for f in floating:
		_draw_floating(ci, f)
	if banner_t > 0.0 and banner != "":
		_draw_banner(ci)
	_draw_party(ci)
	if mode == "aim" and pending_action != "":
		_draw_aim_preview(ci)
	if mode in ["menu", "aim"]:
		_draw_menu(ci)
	elif mode == "idle" and fc.hot():
		UiDraw.hints(ci, Vector2(470, 350), [["Invio", "Azioni"]], 10)


## Mirando: sopra chi sta nell'area, quanto farà il colpo (da-a) o quanto curerà. Il numero è
## rosa se il colpo può bastare ad abbatterlo; sotto, "Debole!" o "Resiste".
func _draw_aim_preview(ci: Node2D) -> void:
	var actor := leader()
	var action: Dictionary = fc.state.actions[pending_action]
	if not fc.can_aim(actor, pending_action, cursor):
		return
	var seen: Dictionary = run.floor_view.visible_now
	var edge := Palette.PRUGNA_NOTTE
	for cell in fc.area_cells(action, fc.cells[actor], cursor):
		var t := fc.at(cell)
		if t == null or not t.is_alive() or not seen.has(cell):
			continue
		var head := _screen_pos(pos_of(t)) + Vector2(-40, -20 + roundf(sin(_time * 4.0)))
		if t.is_warded() and t.side != actor.side:
			_outlined(ci, head, "Protetta", 10, Palette.NOCCIOLA, edge, 80)
		elif float(action.get("potenza", 0.0)) > 0.0 and t.side != actor.side:
			var mean := FieldAI.expected_damage(actor, t, action)
			var low := maxi(1, floori(mean * 0.85))
			var high := maxi(1, ceili(mean * 1.15))
			var col := Palette.ROSA_CANINA if high >= t.hp else Palette.PANNA
			_outlined(ci, head, "%d-%d" % [low, high], 28, col, edge, 80, true)
			var mult := t.weakness(String(action.get("elemento", "")))
			if mult > 1.01:
				_outlined(ci, head + Vector2(0, 10), "Debole!", 10, Palette.MIELE, edge, 80)
			elif mult < 0.99:
				_outlined(ci, head + Vector2(0, 10), "Resiste", 10, Palette.LILLA_GRIGIO, edge, 80)
		elif t.side == actor.side and action.get("effetti", {}).has("cura"):
			var amount := mini(t.max_hp - t.hp, int(action["effetti"]["cura"]) + actor.spora / 2)
			_outlined(ci, head, "+%d" % amount, 28, Palette.GERMOGLIO, edge, 80, true)


## Colore del segnetto di ogni stato, sotto la barra della vita.
const STATUS_COLORS := {"veleno": Palette.LICHENE, "brucia": Palette.AMBRA, "difesa": Palette.RUGIADA,
	"forza_su": Palette.ROSA_CANINA, "ifa_su": Palette.LUCCIOLA, "esca": Palette.MIELE, "lento": Palette.STAGNO,
	"anticipo": Palette.PANNA}


## La barra sotto un combattente: vita, la parte appena persa in miele, e un segnetto per stato.
func _draw_life_bar(ci: Node2D, who: Combatant, at: Vector2, hero: bool) -> void:
	var ratio := float(who.hp) / maxf(1.0, who.max_hp)
	ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(26, 5)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at, Vector2(24, 3)), Palette.PRUGNA)
	if ghost.has(who):
		ci.draw_rect(Rect2(at, Vector2(roundf(24.0 * float(ghost[who]["v"])), 3)), Palette.MIELE)
	var fill := Palette.GERMOGLIO if hero else Palette.CORALLO
	if hero and ratio < 0.34:
		fill = Palette.AMBRA
	ci.draw_rect(Rect2(at, Vector2(roundf(24.0 * ratio), 3)), fill)
	var x := at.x
	for st in who.statuses:
		if not STATUS_COLORS.has(st):
			continue
		ci.draw_rect(Rect2(x - 1, at.y + 4, 5, 4), Palette.PRUGNA_NOTTE)
		ci.draw_rect(Rect2(x, at.y + 5, 3, 2), STATUS_COLORS[st])
		x += 5


## Una scritta che sale sopra un combattente. I numeri hanno il carattere dei titoli e il bordo scuro.
func _draw_floating(ci: Node2D, f: Dictionary) -> void:
	var t := float(f["t"])
	var life := float(f.get("life", 1.0))
	var size := int(f.get("size", 12))
	# esce di scatto, poi rallenta salendo
	var number: bool = f.get("number", false)
	var rise := 12.0 * (1.0 - pow(1.0 - minf(1.0, t / 0.5), 3.0))
	var pop := -5.0 * sin(minf(1.0, t / 0.18) * PI) if number else 0.0
	var base := _screen_pos(f["pos"]) + Vector2(-40, -14 - rise + pop - int(f["row"]) * 16)
	var col: Color = f["color"]
	col.a = clampf((life - t) / 0.3, 0.0, 1.0)
	var edge := Palette.PRUGNA_NOTTE
	edge.a = col.a
	_outlined(ci, base, String(f["text"]), size, col, edge, 80, number)
	var tag := String(f.get("tag", ""))
	if tag != "":
		_outlined(ci, base + Vector2(0, 10), tag, 10, col, edge, 80, false)


## Testo con un bordo di un pixel tutto attorno, che si legge su ogni pavimento.
func _outlined(ci: Node2D, pos: Vector2, text: String, size: int, color: Color, edge: Color, w: float, number := false) -> void:
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 2), Vector2(1, 2)]:
		if number:
			UiFont.draw_number(ci, pos + d, text, size, edge, HORIZONTAL_ALIGNMENT_CENTER, w)
		else:
			UiFont.draw(ci, pos + d, text, size, edge, HORIZONTAL_ALIGNMENT_CENTER, w)
	if number:
		UiFont.draw_number(ci, pos, text, size, color, HORIZONTAL_ALIGNMENT_CENTER, w)
	else:
		UiFont.draw(ci, pos, text, size, color, HORIZONTAL_ALIGNMENT_CENTER, w)


## La targhetta in alto con chi agisce e cosa fa: carta come i titoli dei pannelli, il ritratto
## di chi agisce a sinistra, un nastro color miele per gli eroi e rosa per i nemici.
func _draw_banner(ci: Node2D) -> void:
	var r := banner_rect()
	if not r.has_area():
		return
	var who := banner_actor
	var title := Lang.t(banner)
	var name := who.name if who != null else ""
	UiDraw.paper(ci, r.grow_individual(2, 2, 2, 2))
	var ribbon := Palette.MIELE_SCURO if who == null or who.side == Combatant.Side.HEROES else Palette.ROSA_CANINA
	ci.draw_rect(Rect2(r.position.x + 6, r.end.y - 4, r.size.x - 12, 2), ribbon)
	var x := r.position.x + 10
	if who != null:
		_draw_face(ci, who, Vector2(x, r.position.y + 4))
		x += 26
	if name != "":
		UiFont.draw(ci, Vector2(x, r.position.y + 10), name, 11, Palette.CORTECCIA)
		UiFont.draw(ci, Vector2(x, r.position.y + 23), title, 20, Palette.HUMUS)
	else:
		UiFont.draw(ci, Vector2(x, r.position.y + 21), title, 20, Palette.HUMUS)


## Dove sta la targhetta adesso (vuoto se non c'è): scende di qualche pixel quando compare, e
## sparisce in fretta. I fumetti le girano attorno.
func banner_rect() -> Rect2:
	if banner == "" or banner_t < 0.15:
		return Rect2()
	var name := banner_actor.name if banner_actor != null else ""
	var w := maxf(UiFont.width(Lang.t(banner), 20), UiFont.width(name, 11)) + 24 + (26 if banner_actor != null else 0)
	var slide := roundf(clampf((banner_t - 1.0) / 0.2, 0.0, 1.0) * -6.0)
	return Rect2(roundf(320 - w / 2.0), 34 + slide, roundf(w), 30)


## L'eroe può crescere? Si ricontrolla ogni mezzo secondo: i conti sul Micelio non sono gratis.
func _has_to_spend(c: Combatant) -> bool:
	var now := Time.get_ticks_msec()
	if now - _spend_checked > 500:
		_spend_checked = now
		_to_spend.clear()
		for h in fc.heroes:
			var progress := GameState.hero_progress(h.id)
			if Progression.can_feed(progress) or Progression.can_grow_node(GameData.combatants()["heroes"][h.id], progress):
				_to_spend[h.id] = true
	return _to_spend.has(c.id)


## Un germoglio di due foglie, che dondola piano.
func _draw_sprout(ci: Node2D, at: Vector2) -> void:
	var sway := 1 if Time.get_ticks_msec() / 600 % 2 == 0 else 0
	ci.draw_rect(Rect2(at + Vector2(0, 0), Vector2(9, 5)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(3, 3), Vector2(3, 6)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(1, 1 + sway), Vector2(3, 2)), Palette.LUCCIOLA)
	ci.draw_rect(Rect2(at + Vector2(5, 2 - sway), Vector2(3, 2)), Palette.MIELE)
	ci.draw_rect(Rect2(at + Vector2(4, 3), Vector2(1, 5)), Palette.GERMOGLIO)


## Il ritratto piccolo di un combattente (la testa del suo sprite, 22x20).
func _draw_face(ci: Node2D, who: Combatant, at: Vector2) -> void:
	var tex: Texture2D = null
	var region := Rect2(1, 1, 22, 20)
	if avatars.has(who):
		tex = (avatars[who] as PlayerAvatar).sheet
	else:
		var e := fc.map_enemy(who)
		if e != null:
			tex = run.enemy_layer.texture_for(e.kind)
	if tex == null:
		return
	ci.draw_texture_rect_region(tex, Rect2(at, region.size), region)


## La squadra in basso a sinistra, su una tavoletta di corteccia: spore, poi per ognuno il
## ritratto, la vita (anche in numero) e la linfa. Chi sta agendo ha la riga accesa.
## Un germoglio accanto al ritratto dice chi ha Nutrienti o punti Micelio da spendere.
func _draw_party(ci: Node2D) -> void:
	var row_h := 20.0
	var h := 22.0 + fc.heroes.size() * row_h
	var r := Rect2(6, 360.0 - 6.0 - h, 150, h)
	UiDraw.panel(ci, r, "", false)
	UiFont.draw(ci, Vector2(r.position.x + 10, r.position.y + 15), "Spore", 10, Palette.TOPINA)
	for i in BattleState.MAX_SPORE:
		var p := Vector2(r.position.x + 52 + i * 12, r.position.y + 5)
		var col := Palette.ROSA_PALLIDO if i < fc.state.spore else Palette.PRUGNA
		for d in [Vector2(0, 0), Vector2(4, 0), Vector2(2, 3), Vector2(2, -3)]:
			ci.draw_rect(Rect2(p + d + Vector2(1, 5), Vector2(2, 2)), col)
	for i in fc.heroes.size():
		var c := fc.heroes[i]
		var y := r.position.y + 20 + i * row_h
		if c == acting:
			ci.draw_rect(Rect2(r.position.x + 5, y, r.size.x - 10, row_h - 1), Palette.PRUGNA)
			ci.draw_rect(Rect2(r.position.x + 5, y, 2, row_h - 1), Palette.MIELE)
		var face := Vector2(r.position.x + 8, y - 1)
		if c.is_alive():
			_draw_face(ci, c, face)
			if _has_to_spend(c):
				_draw_sprout(ci, face + Vector2(17, 11))
		else:
			var dim := Palette.TOPINA
			dim.a = 0.5
			var tex: Texture2D = (avatars[c] as PlayerAvatar).sheet if avatars.has(c) else null
			if tex != null:
				ci.draw_texture_rect_region(tex, Rect2(face, Vector2(22, 20)), Rect2(1, 1, 22, 20), dim)
		var alive := c.is_alive()
		var hp_text := "%d/%d" % [c.hp, c.max_hp] if alive else Lang.t("a terra")
		var name := UiFont.clip(c.name, 10, r.size.x - 48 - UiFont.width(hp_text, 10))
		UiFont.draw(ci, Vector2(r.position.x + 34, y + 9), name, 10, Palette.AVENA if alive else Palette.PRUGNA_CHIARA)
		UiFont.draw(ci, Vector2(r.end.x - 70, y + 9), hp_text, 10, Palette.LILLA_GRIGIO if alive else Palette.ROSA_CANINA, HORIZONTAL_ALIGNMENT_RIGHT, 60)
		var ratio := float(c.hp) / maxf(1.0, c.max_hp)
		var bar := Rect2(r.position.x + 34, y + 12, r.size.x - 44, 3)
		if ghost.has(c):
			UiDraw.bar(ci, bar, float(ghost[c]["v"]), Palette.MIELE)
			ci.draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * ratio), bar.size.y)), Palette.GERMOGLIO if ratio >= 0.34 else Palette.AMBRA)
		else:
			UiDraw.bar(ci, bar, ratio, Palette.GERMOGLIO if ratio >= 0.34 else Palette.AMBRA)
		UiDraw.bar(ci, Rect2(bar.position.x, y + 16, bar.size.x, 2), float(c.linfa) / maxf(1.0, c.max_linfa), Palette.RUGIADA)


func _draw_menu(ci: Node2D) -> void:
	var actor := leader()
	if mode == "aim":
		# mirando resta solo il nome dell'azione e cosa fare, per vedere la mappa
		var box := Rect2(410, 280, 224, 50)
		var title: String = GameData.items()[pending_item]["name"] if pending_item != "" else String(fc.state.actions[pending_action]["name"])
		UiDraw.panel(ci, box, title)
		var any := not aim_valid.is_empty() if pending_item != "" else aim_valid.any(func(c: Vector2i) -> bool: return fc.can_aim(actor, pending_action, c))
		var text := "Scegli dove mirare, poi conferma." if any else "Nessun bersaglio a portata."
		UiFont.draw_multiline(ci, box.position + Vector2(12, 28), text, box.size.x - 24, 10, Palette.LILLA_GRIGIO, 2)
		UiDraw.hints(ci, Vector2(box.position.x + 40, box.end.y + 14), [["Invio", "Conferma"], ["Esc", "Indietro"]], 10)
		return
	var rows := clampi(list_ids.size(), 1, 6)
	var h := 30.0 + rows * 16.0
	var r := Rect2(410, 344 - h - 40, 224, h)
	UiDraw.panel(ci, r, "Zaino" if list_kind == "oggetti" else actor.name)
	var first := clampi(list_index - rows / 2, 0, maxi(0, list_ids.size() - rows))
	var desc := ""
	if list_ids.is_empty():
		UiFont.draw(ci, Vector2(r.position.x + 16, r.position.y + 32), "Lo zaino è vuoto.", 12, Palette.PRUGNA_CHIARA)
	for k in mini(rows, list_ids.size()):
		var i := first + k
		var id := list_ids[i]
		var y := r.position.y + 20 + k * 16
		var selected := i == list_index
		if selected:
			UiDraw.selection(ci, Rect2(r.position.x + 8, y, r.size.x - 16, 15), _time)
		if list_kind == "oggetti":
			var item: Dictionary = GameData.items()[id]
			UiFont.draw(ci, Vector2(r.position.x + 16, y + 12), item["name"], 12, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
			UiFont.draw(ci, Vector2(r.position.x + 180, y + 12), "x%d" % int(fc.state.inventory.get(id, 0)), 10, Palette.RUGIADA)
			if selected:
				var raw_item: String = item["desc"]
				desc = Lang.t(raw_item)
			continue
		if id == "passa" or id == "oggetti":
			UiFont.draw(ci, Vector2(r.position.x + 16, y + 12), "Passa" if id == "passa" else "Oggetti", 12, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
			if selected:
				desc = "Resta fermo per un turno." if id == "passa" else "Usa un oggetto su di te, su un compagno o su un nemico vicino. Costa un turno."
			continue
		if id == "tattica":
			UiFont.draw(ci, Vector2(r.position.x + 16, y + 12), "Compagni: vicini" if fc.tactic == "vicini" else "Compagni: liberi", 12, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
			if selected:
				desc = "Liberi: i compagni vanno incontro ai nemici. Vicini: restano accanto a te e colpiscono chi arriva. Non costa un turno."
			continue
		var action: Dictionary = fc.state.actions[id]
		var usable := fc.state.can_use(actor, id)
		UiFont.draw(ci, Vector2(r.position.x + 16, y + 12), action["name"], 12, (Palette.AVENA if selected else Palette.LILLA_GRIGIO) if usable else Palette.PRUGNA_CHIARA)
		UiFont.draw(ci, Vector2(r.position.x + 118, y + 12), _range_label(action), 10, Palette.RUGIADA)
		UiFont.draw(ci, Vector2(r.position.x + 168, y + 12), _area_label(action), 10, Palette.CORALLO)
		if selected:
			var raw: String = action["desc"]
			desc = Lang.t(raw)
			if int(action.get("linfa", 0)) > 0:
				desc = Lang.t("%d linfa.") % BattleState.linfa_cost(actor, action) + " " + desc
	var d := Rect2(r.position.x, r.end.y + 4, r.size.x, 34)
	ci.draw_rect(d, _tint(Palette.INCHIOSTRO_PROFONDO, 0.85))
	UiFont.draw_multiline(ci, d.position + Vector2(8, 13), desc, d.size.x - 16, 10, Palette.LILLA_GRIGIO, 2)
	UiDraw.hints(ci, Vector2(r.position.x + 40, d.end.y + 6), [["Invio", "Conferma"], ["Esc", "Indietro"]], 10)


func _range_label(action: Dictionary) -> String:
	var r := MapBattle.range_of(action)
	if r == 0:
		return Lang.t("su di te")
	if r == 1:
		return Lang.t("mischia")
	return Lang.t("gittata %d") % r


func _area_label(action: Dictionary) -> String:
	var area := MapBattle.area_of(action)
	var r := int(area.get("raggio", 0))
	match String(area.get("forma", "singolo")):
		"quadrato":
			return "area %dx%d" % [r * 2 + 1, r * 2 + 1]
		"croce":
			return Lang.t("croce")
		"cerchio":
			return Lang.t("raggio %d") % r
		"linea":
			return Lang.t("linea")
	return Lang.t("uno solo")
