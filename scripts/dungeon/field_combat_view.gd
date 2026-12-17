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
var banner := ""
var banner_t := 0.0
var floating: Array[Dictionary] = []
var _time := 0.0
var _hud: Node2D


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


func _process(delta: float) -> void:
	_time += delta
	banner_t = maxf(0.0, banner_t - delta)
	for f in floating:
		f["t"] += delta
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < 1.0)
	queue_redraw()
	_hud.queue_redraw()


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
	list_ids.append_array(["riparo", "passa"])
	list_index = 0
	mode = "menu"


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
			if dir.y != 0:
				list_index = (list_index + dir.y + list_ids.size()) % list_ids.size()
			elif back:
				mode = "idle"
			elif accept:
				var id := list_ids[list_index]
				if id == "passa" or id == "riparo":
					_choose(id, fc.cells[actor])
				elif fc.state.can_use(actor, id):
					_start_aim(id)
		"aim":
			if dir != Vector2i.ZERO:
				cursor += dir
			elif back:
				mode = "menu"
			elif accept and fc.can_aim(actor, pending_action, cursor):
				_choose(pending_action, cursor)


func _choose(action_id: String, center: Vector2i) -> void:
	mode = "busy"
	chosen.emit(action_id, center)


func _start_aim(action_id: String) -> void:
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


# --- eventi -------------------------------------------------------------------------------------

## Numeri sopra le teste e nomi delle abilità; chi cade sparisce (o si fa trasparente).
func show_events(events: Array[Dictionary]) -> void:
	if events.is_empty():
		return
	for e in events:
		match String(e["type"]):
			"action":
				if String(e["action"]) != "attacca":
					banner = String(e["name"])
					banner_t = 1.0
			"damage":
				_float(e["target"], str(e["amount"]), Palette.LUCCIOLA)
			"heal":
				_float(e["target"], "+%d" % int(e["amount"]), Palette.GERMOGLIO)
			"status":
				_float(e["target"], String(e.get("status", "")).capitalize(), Palette.RUGIADA)
			"defeated":
				var t: Combatant = e["target"]
				if avatars.has(t):
					(avatars[t] as PlayerAvatar).visible = false
	await get_tree().create_timer(0.35).timeout


## Lo scatto in avanti di chi attacca (solo gli eroi: i nemici scivolano già da soli).
func lunge(c: Combatant, toward: Vector2i) -> void:
	if not avatars.has(c):
		return
	var avatar: PlayerAvatar = avatars[c]
	var home := avatar.position
	var dir := Vector2(toward - fc.cells[c]).normalized()
	if dir != Vector2.ZERO:
		avatar.face(Vector2i(signi(roundi(dir.x * 2.0)), 0) if absf(dir.x) >= absf(dir.y) else Vector2i(0, signi(roundi(dir.y * 2.0))))
	var tween := create_tween()
	tween.tween_property(avatar, "position", (home + dir * 6.0).round(), 0.07)
	tween.tween_property(avatar, "position", home, 0.09)
	await tween.finished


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


func flash_banner(text: String) -> void:
	banner = text
	banner_t = 1.0


func _float(t: Combatant, text: String, color: Color) -> void:
	if not fc.cells.has(t):
		return
	floating.append({"cell": fc.cells[t], "text": text, "color": color, "t": 0.0, "row": floating.size() % 2})


# --- disegno sulla mappa ---------------------------------------------------------------------------

func _tint(c: Color, a: float) -> Color:
	c.a = a
	return c


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c * TILE), Vector2(TILE, TILE)).grow(-1)


func _draw() -> void:
	if fc == null or mode != "aim":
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

func _screen(cell: Vector2i) -> Vector2:
	return (get_viewport().get_canvas_transform() * (Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0)).round()


func _draw_hud() -> void:
	if fc == null:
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
		var at := _screen(fc.cells[who]) + Vector2(-12, 22)
		ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(26, 5)), Palette.PRUGNA_NOTTE)
		ci.draw_rect(Rect2(at, Vector2(24, 3)), Palette.PRUGNA)
		ci.draw_rect(Rect2(at, Vector2(roundf(24.0 * who.hp / maxf(1.0, who.max_hp)), 3)), Palette.GERMOGLIO if hero else Palette.CORALLO)
	for f in floating:
		var p := _screen(f["cell"]) + Vector2(-30, -26 - float(f["t"]) * 16.0 - int(f["row"]) * 10)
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
		UiDraw.panel(ci, box, String(fc.state.actions[pending_action]["name"]))
		var any := aim_valid.any(func(c: Vector2i) -> bool: return fc.can_aim(actor, pending_action, c))
		var text := "Scegli dove mirare, poi conferma." if any else "Nessun bersaglio a portata."
		UiFont.draw_multiline(ci, box.position + Vector2(12, 28), text, box.size.x - 24, 10, Palette.LILLA_GRIGIO, 2)
		UiDraw.hints(ci, Vector2(box.position.x + 40, box.end.y + 14), [["Invio", "Conferma"], ["Esc", "Indietro"]], 10)
		return
	var rows := mini(6, list_ids.size())
	var h := 30.0 + rows * 16.0
	var r := Rect2(410, 344 - h - 40, 224, h)
	UiDraw.panel(ci, r, actor.name)
	var first := clampi(list_index - rows / 2, 0, maxi(0, list_ids.size() - rows))
	var desc := ""
	for k in rows:
		var i := first + k
		var id := list_ids[i]
		var y := r.position.y + 20 + k * 16
		if i == list_index:
			UiDraw.selection(ci, Rect2(r.position.x + 8, y, r.size.x - 16, 15), _time)
		var is_pass := id == "passa"
		var label: String = "Passa" if is_pass else String(fc.state.actions[id]["name"])
		var usable := is_pass or fc.state.can_use(actor, id)
		UiFont.draw(ci, Vector2(r.position.x + 16, y + 12), label, 12, (Palette.AVENA if i == list_index else Palette.LILLA_GRIGIO) if usable else Palette.PRUGNA_CHIARA)
		if id != "passa":
			var action: Dictionary = fc.state.actions[id]
			UiFont.draw(ci, Vector2(r.position.x + 118, y + 12), _range_label(action), 10, Palette.RUGIADA)
			UiFont.draw(ci, Vector2(r.position.x + 172, y + 12), _area_label(action), 10, Palette.CORALLO)
		if i == list_index:
			if id == "passa":
				desc = "Resta fermo per un turno."
			else:
				var action: Dictionary = fc.state.actions[id]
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
