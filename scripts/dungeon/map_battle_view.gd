class_name MapBattleView
extends Node2D
## Scontro sulla mappa (prototipo): disegna sulla mappa caselle raggiungibili, gittata e area,
## e sopra lo schermo la barra dei turni e i comandi; legge l'input. La logica sta in MapBattle.
## Questo nodo sta nel mondo (sotto gli sprite); l'interfaccia si disegna su un CanvasLayer figlio.

signal finished(outcome: String, xp: int)
signal _hero_done
signal _confirmed

const TILE := 24
const COMMANDS := ["Muovi", "Attacca", "Abilità", "Oggetti", "Riparo", "Passa"]
const COMMAND_HINTS := [
	"Cammina fino al numero di caselle indicato, poi puoi ancora agire.",
	"Un colpo in mischia a un nemico accanto. Fa guadagnare 1 spora alla squadra.",
	"Le abilità, ognuna con la sua gittata e la sua area.",
	"Usa un oggetto su di te o su un compagno vicino.",
	"Ti ripari: il prossimo colpo fa metà danno. Turno rapido.",
	"Chiudi il turno senza agire: il prossimo arriva un po' prima.",
]
const ENEMY_PAUSE := 0.6
const STEP_TIME := 0.12
const PANEL_SHIFT := 30.0

var mb: MapBattle
var run: DungeonRun
## Combatant -> PlayerAvatar (eroi) / FloorEnemies.MapEnemy (nemici)
var avatars: Dictionary = {}
var map_enemies: Dictionary = {}
var autoplay := false

var mode := "busy"
var command_index := 0
var list_index := 0
var list_ids: Array = []
var pending_action := ""
var pending_item := ""
var cursor := Vector2i.ZERO
var reach: Dictionary = {}
var aim_valid: Array[Vector2i] = []
var banner := ""
var banner_t := 0.0
var floating: Array[Dictionary] = []
var summary_lines: Array[String] = []
var center := Vector2.ZERO
var textures: Dictionary = {}
var _time := 0.0
var _hud: Node2D
var _limits: Array[int] = []


func setup(battle: MapBattle, owner_run: DungeonRun, hero_nodes: Dictionary, enemy_nodes: Dictionary) -> void:
	mb = battle
	run = owner_run
	avatars = hero_nodes
	map_enemies = enemy_nodes
	for c in mb.cells:
		var combatant := c as Combatant
		if not textures.has(combatant.sprite_path):
			textures[combatant.sprite_path] = load(combatant.sprite_path)


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud = Node2D.new()
	layer.add_child(_hud)
	_hud.draw.connect(_draw_hud)
	# la telecamera si allarga per vedere tutto lo scontro
	var sum := Vector2.ZERO
	for c in mb.cells:
		sum += Vector2(mb.cells[c] * TILE)
	center = sum / mb.cells.size() + Vector2(TILE, TILE) / 2.0
	run.camera.zoom = Vector2.ONE
	# senza limiti, così lo scontro sta al centro anche vicino al bordo del piano
	_limits = [run.camera.limit_left, run.camera.limit_top, run.camera.limit_right, run.camera.limit_bottom]
	run.camera.limit_left = -100000
	run.camera.limit_top = -100000
	run.camera.limit_right = 100000
	run.camera.limit_bottom = 100000
	_refresh_view()
	_run.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	banner_t = maxf(0.0, banner_t - delta)
	for f in floating:
		f["t"] += delta
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < 1.1)
	# un po' più in basso del centro: sopra c'è la barra dei turni, sotto il pannello
	run.camera.offset = center + Vector2(0, PANEL_SHIFT) - run.player.position
	queue_redraw()
	_hud.queue_redraw()


# --- flusso ---------------------------------------------------------------------------------

func _run() -> void:
	_banner("Scontro!")
	await _pause(0.7)
	while mb.state.outcome() == "":
		var events := mb.begin_turn()
		await _show_events(events)
		var actor := mb.current
		if not actor.is_alive() or mb.state.outcome() != "":
			continue
		if actor.side == Combatant.Side.HEROES and not autoplay:
			command_index = 0
			mode = "menu"
			await _hero_done
			mode = "busy"
		else:
			await _pause(0.25)
			var plan := mb.auto_plan(actor)
			var from: Vector2i = mb.cells[actor]
			var result := mb.run_plan(actor, plan)
			await _walk(actor, from, plan.get("path", []))
			await _show_events(result)
			await _pause(ENEMY_PAUSE)
	var outcome := mb.state.outcome()
	_banner("Vittoria!" if outcome == "win" else "La squadra si ritira...")
	await _pause(1.0)
	run.camera.zoom = Vector2(2, 2)
	run.camera.offset = Vector2.ZERO
	run.camera.limit_left = _limits[0]
	run.camera.limit_top = _limits[1]
	run.camera.limit_right = _limits[2]
	run.camera.limit_bottom = _limits[3]
	run.camera.reset_smoothing()
	finished.emit(outcome, mb.state.total_xp() if outcome == "win" else 0)


## Dopo la vittoria: riepilogo (esperienza, ghiande, livelli), chiuso con Invio.
func show_summary(lines: Array[String]) -> void:
	if lines.is_empty():
		return
	summary_lines = lines
	if autoplay:
		await _pause(0.8)
	else:
		mode = "summary"
		await _confirmed
	summary_lines = []
	mode = "busy"


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _banner(text: String) -> void:
	banner = text
	banner_t = 1.2


## Fa camminare uno sprite lungo il percorso già deciso dalla logica.
func _walk(c: Combatant, from: Vector2i, path: Array) -> void:
	var prev := from
	for step in path:
		var cell: Vector2i = step
		var dir := cell - prev
		if avatars.has(c):
			var avatar: PlayerAvatar = avatars[c]
			avatar.face(dir)
			avatar.set_walking(true)
			var tween := create_tween()
			tween.tween_property(avatar, "position", Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0, STEP_TIME)
			await tween.finished
		else:
			var e: FloorEnemies.MapEnemy = map_enemies[c]
			e.cell = cell
			if dir.x != 0:
				e.facing = Vector2i(dir.x, 0)
			await _pause(STEP_TIME)
		prev = cell
	if avatars.has(c):
		(avatars[c] as PlayerAvatar).set_walking(false)
	_refresh_view()


## Si vedono le caselle viste da tutti gli eroi in piedi.
func _refresh_view() -> void:
	var seen: Array[Vector2i] = []
	for c in mb.cells:
		var combatant := c as Combatant
		if not combatant.is_alive():
			continue
		# chi combatte si vede sempre, anche in corridoio: gli eroi vedono come camminando
		var cells_seen := mb.level.visible_cells(mb.cells[combatant], 2 if combatant.side == Combatant.Side.HEROES else 1)
		for v in cells_seen:
			mb.level.explored[v.y * mb.level.width + v.x] = 1
		seen.append_array(cells_seen)
	run.floor_view.set_visible_cells(seen)


## Numeri sopra le teste, stati e chi cade.
func _show_events(events: Array[Dictionary]) -> void:
	if events.is_empty():
		return
	for e in events:
		match String(e["type"]):
			"action":
				if String(e["action"]) not in ["attacca"]:
					_banner(String(e["name"]))
			"damage":
				_float(e["target"], str(e["amount"]), Palette.LUCCIOLA)
			"heal":
				_float(e["target"], "+%d" % int(e["amount"]), Palette.GERMOGLIO)
			"status":
				_float(e["target"], String(e.get("status", "")).capitalize(), Palette.RUGIADA)
			"defeated":
				var t: Combatant = e["target"]
				if map_enemies.has(t):
					(map_enemies[t] as FloorEnemies.MapEnemy).hidden = true
				elif avatars.has(t):
					(avatars[t] as PlayerAvatar).modulate = Color(1, 1, 1, 0.45)
	await _pause(0.45)


func _float(t: Combatant, text: String, color: Color) -> void:
	floating.append({"cell": mb.cells[t], "text": text, "color": color, "t": 0.0, "row": floating.size() % 2})


# --- input ----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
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
	match mode:
		"summary":
			if accept:
				_confirmed.emit()
		"menu":
			if dir.x != 0:
				command_index = (command_index + dir.x + COMMANDS.size()) % COMMANDS.size()
			elif dir.y != 0:
				command_index = (command_index + dir.y * 3 + COMMANDS.size()) % COMMANDS.size()
			elif accept:
				_choose_command()
		"move":
			if dir != Vector2i.ZERO:
				cursor += dir
			elif back or (accept and cursor == mb.cells[mb.current]):
				mode = "menu"
			elif accept and reach.has(cursor):
				_do_move()
		"skills", "items":
			if dir.y != 0 and not list_ids.is_empty():
				list_index = (list_index + dir.y + list_ids.size()) % list_ids.size()
			elif back:
				mode = "menu"
			elif accept and not list_ids.is_empty():
				if mode == "skills":
					if mb.state.can_use(mb.current, list_ids[list_index]):
						_start_aim(list_ids[list_index], "")
				else:
					_start_aim("", list_ids[list_index])
		"aim":
			if dir != Vector2i.ZERO:
				cursor += dir
			elif back:
				mode = "menu" if pending_item == "" and pending_action in ["attacca", "riparo"] else ("items" if pending_item != "" else "skills")
			elif accept:
				_try_aim()


func _choose_command() -> void:
	var actor := mb.current
	match command_index:
		0:
			if mb.steps_left <= 0:
				return
			reach = mb.reachable(actor, mb.steps_left)
			cursor = mb.cells[actor]
			mode = "move"
		1:
			_start_aim("attacca", "")
		2:
			list_ids = actor.action_ids.filter(func(id: String) -> bool: return id not in ["attacca", "riparo", "usa_oggetto"])
			list_index = 0
			mode = "skills"
		3:
			list_ids = []
			for id in mb.state.inventory:
				if not GameData.items()[id].get("solo_mappa", false):
					list_ids.append(id)
			list_ids.sort()
			list_index = 0
			mode = "items"
		4:
			_finish_action(mb.act(actor, "riparo", mb.cells[actor]))
		5:
			mb.pass_turn(actor)
			_hero_done.emit()


func _do_move() -> void:
	var actor := mb.current
	var from: Vector2i = mb.cells[actor]
	var path := mb.move(actor, cursor)
	mode = "busy"
	await _walk(actor, from, path)
	command_index = 1
	mode = "menu"


func _start_aim(action_id: String, item_id: String) -> void:
	pending_action = action_id
	pending_item = item_id
	var actor := mb.current
	var here: Vector2i = mb.cells[actor]
	if item_id != "":
		aim_valid = mb.item_targets(actor, item_id)
	else:
		var action: Dictionary = mb.state.actions[action_id]
		aim_valid = [here] as Array[Vector2i] if MapBattle.range_of(action) == 0 else mb.aim_cells(here, action)
	# il cursore parte sul bersaglio valido più vicino
	cursor = here
	var best := 1 << 20
	for c in aim_valid:
		var ok := mb.item_targets(actor, item_id).has(c) if item_id != "" else mb.can_aim(actor, action_id, c)
		if ok and mb.distance(c, here) < best and (c != here or best == 1 << 20):
			best = mb.distance(c, here)
			cursor = c
	mode = "aim"


func _try_aim() -> void:
	var actor := mb.current
	if pending_item != "":
		if cursor in aim_valid:
			_finish_action(mb.use_item(actor, pending_item, cursor))
		return
	if mb.can_aim(actor, pending_action, cursor):
		_finish_action(mb.act(actor, pending_action, cursor))


func _finish_action(events: Array[Dictionary]) -> void:
	mode = "busy"
	await _show_events(events)
	_hero_done.emit()


# --- disegno sulla mappa --------------------------------------------------------------------

func _tint(c: Color, a: float) -> Color:
	c.a = a
	return c


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c * TILE), Vector2(TILE, TILE)).grow(-1)


func _draw() -> void:
	if mb == null or mb.current == null:
		return
	var actor := mb.current
	if actor.is_alive():
		draw_rect(_cell_rect(mb.cells[actor]), Palette.MIELE, false, 1.0)
	match mode:
		"move":
			for c in reach:
				draw_rect(_cell_rect(c), _tint(Palette.RUGIADA, 0.28))
				draw_rect(_cell_rect(c), _tint(Palette.RUGIADA, 0.55), false, 1.0)
			if reach.has(cursor):
				var path := mb.path_to(actor, cursor)
				var prev := Vector2(mb.cells[actor] * TILE) + Vector2(12, 12)
				for step in path:
					var p := Vector2(step * TILE) + Vector2(12, 12)
					draw_line(prev, p, Palette.PANNA, 2.0)
					prev = p
			_draw_cursor(reach.has(cursor))
		"aim":
			for c in aim_valid:
				draw_rect(_cell_rect(c), _tint(Palette.MIELE, 0.2))
				draw_rect(_cell_rect(c), _tint(Palette.MIELE, 0.45), false, 1.0)
			var ok := false
			if pending_item != "":
				ok = cursor in aim_valid
				if ok:
					draw_rect(_cell_rect(cursor), _tint(Palette.ROSA_CANINA, 0.42))
			else:
				var action: Dictionary = mb.state.actions[pending_action]
				ok = mb.can_aim(actor, pending_action, cursor)
				for c in mb.area_cells(action, mb.cells[actor], cursor):
					draw_rect(_cell_rect(c), _tint(Palette.ROSA_CANINA if MapBattle.is_offensive(action) else Palette.GERMOGLIO, 0.4))
					draw_rect(_cell_rect(c), Palette.CORALLO if MapBattle.is_offensive(action) else Palette.GERMOGLIO, false, 1.0)
			_draw_cursor(ok)


func _draw_cursor(ok: bool) -> void:
	var r := Rect2(Vector2(cursor * TILE), Vector2(TILE, TILE))
	var col := Palette.MIELE if ok else Palette.PRUGNA_CHIARA
	var pulse := 1.0 + roundf(sin(_time * 6.0))
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		var at: Vector2 = corner - Vector2(sx, sy) * pulse
		draw_rect(Rect2(at.x if sx > 0 else at.x - 6, at.y if sy > 0 else at.y - 2, 6, 2), col)
		draw_rect(Rect2(at.x if sx > 0 else at.x - 2, at.y if sy > 0 else at.y - 6, 2, 6), col)


# --- interfaccia sopra lo schermo -----------------------------------------------------------

func _screen(cell: Vector2i) -> Vector2:
	return (get_viewport().get_canvas_transform() * (Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0)).round()


func _draw_hud() -> void:
	if mb == null:
		return
	var ci := _hud
	# barre della vita sotto ognuno
	for c in mb.cells:
		var who := c as Combatant
		if not who.is_alive():
			continue
		var at := _screen(mb.cells[who]) + Vector2(-9, 13)
		ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(20, 4)), Palette.PRUGNA_NOTTE)
		ci.draw_rect(Rect2(at, Vector2(18, 2)), Palette.PRUGNA)
		ci.draw_rect(Rect2(at, Vector2(roundf(18.0 * who.hp / maxf(1.0, who.max_hp)), 2)), Palette.GERMOGLIO if who.side == Combatant.Side.HEROES else Palette.CORALLO)
	for f in floating:
		var p := _screen(f["cell"]) + Vector2(-30, -22 - float(f["t"]) * 14.0 - int(f["row"]) * 9)
		UiFont.draw(ci, p, String(f["text"]), 13, f["color"], HORIZONTAL_ALIGNMENT_CENTER, 60)
	_draw_turn_bar(ci)
	if banner_t > 0.0 and banner != "":
		var w := UiFont.width(Lang.t(banner), 16) + 30
		var r := Rect2(320 - w / 2.0, 40, w, 24)
		ci.draw_rect(r, Palette.INCHIOSTRO_PROFONDO)
		ci.draw_rect(r, Palette.MIELE, false, 1.0)
		UiFont.draw(ci, Vector2(r.position.x, 57), banner, 16, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, w)
	if mode == "summary":
		var h := 40 + summary_lines.size() * 16
		var r := Rect2(150, 180 - h / 2.0, 340, h)
		UiDraw.panel(ci, r, "Vittoria!")
		for i in summary_lines.size():
			UiFont.draw(ci, Vector2(r.position.x + 20, r.position.y + 30 + i * 16), summary_lines[i], 12, Palette.AVENA)
		UiDraw.hints(ci, Vector2(r.end.x - 90, r.end.y + 16), [["Invio", "avanti"]], 10)
		return
	if mb.current != null and mb.current.side == Combatant.Side.HEROES and mode != "busy":
		_draw_panel(ci)


func _draw_turn_bar(ci: Node2D) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 30), Palette.INCHIOSTRO_PROFONDO)
	ci.draw_rect(Rect2(0, 30, 640, 2), Palette.PRUGNA)
	UiFont.draw(ci, Vector2(10, 20), "Turni", 12, Palette.AVENA)
	var order := mb.state.preview_order(8)
	if mb.current != null and mb.current.is_alive() and mode != "busy":
		order.push_front(mb.current)
		order.resize(8)
	for i in order.size():
		var c := order[i]
		if c == null:
			continue
		var big := i == 0
		var r := Rect2(48 + i * 28 + (0 if big else 3), 3 + (0 if big else 2), 26 if big else 22, 26 if big else 22)
		ci.draw_rect(r, Palette.MUSCHIO_SCURO if c.side == Combatant.Side.HEROES else Palette.AMANITA_SCURA)
		ci.draw_rect(r, Palette.MIELE if big else Palette.PRUGNA, false, 1.0)
		var row := 3 if c.side == Combatant.Side.HEROES else 0
		ci.draw_texture_rect_region(textures[c.sprite_path], Rect2(r.position + (r.size - Vector2(24, 24)) / 2, Vector2(24, 24)), Rect2(0, row * 24, 24, 24))
	UiFont.draw(ci, Vector2(300, 20), "Spore", 12, Palette.AVENA)
	for i in BattleState.MAX_SPORE:
		var p := Vector2(342 + i * 15, 9)
		var col := Palette.ROSA_PALLIDO if i < mb.state.spore else Palette.PRUGNA
		for d in [Vector2(0, 0), Vector2(5, 0), Vector2(2, 4), Vector2(2, -4)]:
			ci.draw_rect(Rect2(p + d + Vector2(1, 5), Vector2(3, 3)), col)


func _draw_panel(ci: Node2D) -> void:
	var actor := mb.current
	var y0 := 292.0
	UiDraw.panel(ci, Rect2(6, y0, 628, 62))
	UiFont.draw(ci, Vector2(18, y0 + 18), actor.name, 13, Palette.MIELE)
	UiFont.draw(ci, Vector2(18, y0 + 33), "PV", 10, Palette.TOPINA)
	UiDraw.bar(ci, Rect2(46, y0 + 27, 60, 4), float(actor.hp) / maxf(1.0, actor.max_hp), Palette.GERMOGLIO)
	UiFont.draw(ci, Vector2(18, y0 + 47), "Linfa", 10, Palette.TOPINA)
	UiDraw.bar(ci, Rect2(46, y0 + 41, 60, 4), float(actor.linfa) / maxf(1.0, actor.max_linfa), Palette.RUGIADA)
	UiDraw.divider(ci, 118, y0 + 8, y0 + 54)
	var desc := ""
	if mode in ["menu", "move"]:
		for i in COMMANDS.size():
			var x := 130 + (i % 3) * 82
			var y := y0 + 8 + (i / 3) * 20
			var label: String = Lang.t(COMMANDS[i])
			if i == 0:
				label = Lang.t("Muovi %d") % mb.steps_left
			var usable := i != 0 or mb.steps_left > 0
			if i == command_index and mode == "menu":
				UiDraw.selection(ci, Rect2(x, y, 76, 17), _time)
			UiFont.draw(ci, Vector2(x + 8, y + 13), label, 12, (Palette.AVENA if i == command_index else Palette.LILLA_GRIGIO) if usable else Palette.PRUGNA_CHIARA)
		desc = COMMAND_HINTS[command_index] if mode == "menu" else "Scegli la casella dove andare, poi conferma per camminare."
	elif mode in ["skills", "items"] or (mode == "aim" and (pending_item != "" or pending_action not in ["attacca"])):
		var showing_items := pending_item != "" or mode == "items"
		var first := clampi(list_index - 2, 0, maxi(0, list_ids.size() - 3))
		for k in mini(3, list_ids.size()):
			var i := first + k
			var id: String = list_ids[i]
			var y := y0 + 7 + k * 16
			if i == list_index:
				UiDraw.selection(ci, Rect2(130, y, 244, 15), _time)
			if showing_items:
				var item: Dictionary = GameData.items()[id]
				UiFont.draw(ci, Vector2(138, y + 12), item["name"], 12, Palette.AVENA if i == list_index else Palette.LILLA_GRIGIO)
				UiFont.draw(ci, Vector2(300, y + 12), "x%d" % int(mb.state.inventory.get(id, 0)), 10, Palette.RUGIADA)
				if i == list_index:
					desc = item["desc"]
			else:
				var action: Dictionary = mb.state.actions[id]
				var usable := mb.state.can_use(actor, id)
				UiFont.draw(ci, Vector2(138, y + 12), action["name"], 12, (Palette.AVENA if i == list_index else Palette.LILLA_GRIGIO) if usable else Palette.PRUGNA_CHIARA)
				UiFont.draw(ci, Vector2(250, y + 12), _range_label(action), 10, Palette.RUGIADA)
				UiFont.draw(ci, Vector2(318, y + 12), _area_label(action), 10, Palette.CORALLO)
				if i == list_index:
					desc = action["desc"]
					if int(action.get("linfa", 0)) > 0:
						desc = Lang.t("%d linfa.") % int(action["linfa"]) + " " + Lang.t(desc)
	if mode == "aim":
		desc = "Scegli dove mirare, poi conferma."
		if pending_action == "attacca":
			desc = "Attacca: scegli un nemico accanto a te, poi conferma per colpire."
	UiDraw.divider(ci, 380, y0 + 8, y0 + 54)
	UiFont.draw_multiline(ci, Vector2(392, y0 + 19), desc, 234, 11, Palette.LILLA_GRIGIO, 3)
	UiDraw.hints(ci, Vector2(372, y0 - 6), [["Invio", "Conferma"], ["Esc", "Indietro"]], 10)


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
