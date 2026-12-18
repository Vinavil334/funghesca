class_name FieldCombatView
extends Node2D
## Grafica e input del combattimento dentro l'esplorazione (FieldCombat): barre della vita,
## numeri sopra le teste, il menu delle azioni del capo (Invio) con la mira sulla mappa, la
## squadra in basso a sinistra. La telecamera e gli sprite restano quelli dell'esplorazione.

signal chosen(action_id: String, center: Vector2i)

const TILE := 24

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
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < 1.0)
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
		if fc.can_aim(actor, action_id, c) and fc.distance(c, here) < best:
			best = fc.distance(c, here)
			cursor = c
	mode = "aim"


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


## Numeri, lampeggi, effetti e particelle per gli eventi della logica.
func show_events(events: Array[Dictionary], anim := "") -> void:
	if events.is_empty():
		return
	var shown := false
	for e in events:
		if e["type"] == "action" and String(e.get("action", "")) not in ["attacca", ""]:
			banner = String(e["name"])
			banner_t = 1.0
		if not e.has("target"):
			continue
		var t: Combatant = e["target"]
		var body := pos_of(t) + Vector2(0, -2)
		match String(e["type"]):
			"damage":
				var source := String(e.get("source", ""))
				var poison := source in ["veleno", "brucia"]
				if poison:
					_fx("spore" if source == "veleno" else "fuoco", body, 0.4)
				else:
					var kind := anim if anim in ["fendente", "fuoco", "spore", "terra", "acqua"] else "fendente"
					_fx(kind, body, 0.26, 0.0, t.side == Combatant.Side.HEROES)
					_fx("colpo", body + Vector2(_fx_rng.randf_range(-3, 3), _fx_rng.randf_range(-3, 3)), 0.22, 0.05)
					_recoil(t, e.get("actor"))
				_blink(t)
				_shake = maxf(_shake, 1.0 if poison else 2.0)
				var colors := [Palette.PANNA, Palette.CORALLO, Palette.ROSA_CANINA]
				if poison:
					colors = [Palette.PRUGNA_CHIARA, Palette.LILLA_GRIGIO, Palette.ROSA_PALLIDO]
				_burst(body, colors, 8, 70.0)
				_float(t, str(e["amount"]), Palette.LUCCIOLA)
				shown = true
			"heal":
				_fx("cura", body, 0.5)
				_float(t, "+%d" % int(e["amount"]), Palette.GERMOGLIO)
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
				if avatars.has(t):
					(avatars[t] as PlayerAvatar).visible = false
				shown = true
			"phase":
				banner = "Seconda fase!"
				banner_t = 1.4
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


func flash_banner(text: String) -> void:
	banner = text
	banner_t = 1.0


func _float(t: Combatant, text: String, color: Color) -> void:
	if not fc.cells.has(t):
		return
	floating.append({"pos": pos_of(t), "text": text, "color": color, "t": 0.0, "row": floating.size() % 2})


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
	for p in particles:
		var col: Color = p["color"]
		col.a = clampf(float(p["life"]) * 3.0, 0.0, 1.0)
		_fx_node.draw_rect(Rect2((p["pos"] as Vector2).round(), Vector2(1, 1)), col)


# --- disegno sulla mappa ---------------------------------------------------------------------------

func _tint(c: Color, a: float) -> Color:
	c.a = a
	return c


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c * TILE), Vector2(TILE, TILE)).grow(-1)


func _draw() -> void:
	if fc == null or not mode in ["menu", "aim"]:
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
	for c in fc.area_cells(action, fc.cells[actor], cursor):
		draw_rect(_cell_rect(c), _tint(Palette.ROSA_CANINA if offensive else Palette.GERMOGLIO, 0.4))
		draw_rect(_cell_rect(c), Palette.CORALLO if offensive else Palette.GERMOGLIO, false, 1.0)
	var r := Rect2(Vector2(cursor * TILE), Vector2(TILE, TILE))
	var col := Palette.MIELE if ok else Palette.PRUGNA_CHIARA
	var pulse := 1.0 + roundf(sin(_time * 6.0))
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
		ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(26, 5)), Palette.PRUGNA_NOTTE)
		ci.draw_rect(Rect2(at, Vector2(24, 3)), Palette.PRUGNA)
		ci.draw_rect(Rect2(at, Vector2(roundf(24.0 * who.hp / maxf(1.0, who.max_hp)), 3)), Palette.GERMOGLIO if hero else Palette.CORALLO)
	for f in floating:
		var p := _screen_pos(f["pos"]) + Vector2(-30, -26 - float(f["t"]) * 16.0 - int(f["row"]) * 10)
		UiFont.draw(ci, p, String(f["text"]), 14, f["color"], HORIZONTAL_ALIGNMENT_CENTER, 60)
	if banner_t > 0.0 and banner != "":
		var w := UiFont.width(Lang.t(banner), 16) + 30
		var r := Rect2(320 - w / 2.0, 40, w, 24)
		ci.draw_rect(r, Palette.INCHIOSTRO_PROFONDO)
		ci.draw_rect(r, Palette.MIELE, false, 1.0)
		UiFont.draw(ci, Vector2(r.position.x, 57), banner, 16, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, w)
	_draw_party(ci)
	if mode in ["menu", "aim"]:
		_draw_menu(ci)
	elif mode == "idle" and fc.hot():
		UiDraw.hints(ci, Vector2(470, 350), [["Invio", "Azioni"]], 10)


## La squadra in basso a sinistra: PV, linfa e spore.
func _draw_party(ci: Node2D) -> void:
	var y := 360.0 - 8.0 - fc.heroes.size() * 15.0
	ci.draw_rect(Rect2(4, y - 18, 132, fc.heroes.size() * 15 + 22), _tint(Palette.INCHIOSTRO_PROFONDO, 0.75))
	UiFont.draw(ci, Vector2(10, y - 5), "Spore", 10, Palette.TOPINA)
	for i in BattleState.MAX_SPORE:
		var p := Vector2(48 + i * 12, y - 15)
		var col := Palette.ROSA_PALLIDO if i < fc.state.spore else Palette.PRUGNA
		for d in [Vector2(0, 0), Vector2(4, 0), Vector2(2, 3), Vector2(2, -3)]:
			ci.draw_rect(Rect2(p + d + Vector2(1, 5), Vector2(2, 2)), col)
	for i in fc.heroes.size():
		var h := fc.heroes[i]
		var row := y + i * 15
		UiFont.draw(ci, Vector2(10, row + 9), h.name, 10, Palette.AVENA if h.is_alive() else Palette.PRUGNA_CHIARA)
		UiDraw.bar(ci, Rect2(64, row + 2, 64, 3), float(h.hp) / maxf(1.0, h.max_hp), Palette.GERMOGLIO)
		UiDraw.bar(ci, Rect2(64, row + 7, 64, 2), float(h.linfa) / maxf(1.0, h.max_linfa), Palette.RUGIADA)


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
		UiFont.draw(ci, Vector2(r.position.x + 172, y + 12), _area_label(action), 10, Palette.CORALLO)
		if selected:
			var raw: String = action["desc"]
			desc = Lang.t(raw)
			if int(action.get("linfa", 0)) > 0:
				desc = Lang.t("%d linfa.") % int(action["linfa"]) + " " + desc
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
