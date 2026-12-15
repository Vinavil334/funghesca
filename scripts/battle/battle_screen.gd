class_name BattleScreen
extends Control
## Schermata di battaglia: linea dei turni in alto, squadra a sinistra, nemici a destra,
## menu delle azioni in basso. La logica sta tutta in BattleState; qui si disegna e si legge l'input.
## Comandi: su/giù per scegliere, Invio o Spazio per confermare, Esc per tornare indietro,
## sinistra/destra per cambiare bersaglio.

signal finished(outcome: String, xp: int)
signal _choice_made(move: Dictionary)

const SPRITE := 24
const SCALE := 3
const TIMELINE_SLOTS := 8
const HERO_X := [150, 235]
const ENEMY_X := [420, 505, 590]
const GROUND_Y := 236

## Se vero gli eroi scelgono da soli (per le registrazioni di prova).
var autoplay := false

var state: BattleState
var textures := {}
var positions := {}
var lunge := {}
var blink := {}
var floating: Array[Dictionary] = []
var log_lines: Array[String] = []
var mode := "wait" # wait, menu, target, end
var current: Combatant
var menu_index := 0
var target_index := 0
var banner := ""
var _time := 0.0


func setup(battle: BattleState) -> void:
	state = battle
	var hi := 0
	var ei := 0
	for c in state.combatants:
		if not textures.has(c.sprite_path):
			textures[c.sprite_path] = load(c.sprite_path)
		if c.side == Combatant.Side.HEROES:
			positions[c] = Vector2(HERO_X[hi], GROUND_Y)
			hi += 1
		else:
			positions[c] = Vector2(ENEMY_X[ei], GROUND_Y)
			ei += 1
		lunge[c] = 0.0
		blink[c] = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_say("Uno scontro nel sottobosco!")
	_run.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	for c in blink:
		blink[c] = maxf(0.0, blink[c] - delta)
	for f in floating:
		f["t"] += delta
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < 0.9)
	queue_redraw()


# ------------------------------------------------------------------ flusso

func _run() -> void:
	await get_tree().create_timer(0.6).timeout
	while state.outcome() == "":
		current = state.next_actor()
		var move: Dictionary
		if current.side == Combatant.Side.HEROES:
			move = await _hero_choice()
		else:
			await get_tree().create_timer(0.45).timeout
			move = state.choose_enemy_move(current)
		await _play(move)
	current = null
	mode = "end"
	var outcome := state.outcome()
	banner = "Vittoria!" if outcome == "win" else "La squadra si ritira..."
	if outcome == "win":
		_say("Avete guadagnato %d punti esperienza." % state.total_xp())
	await get_tree().create_timer(1.6).timeout
	finished.emit(outcome, state.total_xp() if outcome == "win" else 0)


func _hero_choice() -> Dictionary:
	if autoplay:
		await get_tree().create_timer(0.5).timeout
		var heavy := state.can_use(current, "colpo_pesante") and current.id == "amanita"
		return {"action": "colpo_pesante" if heavy else "attacca", "target": state.alive(Combatant.Side.ENEMIES)[0]}
	menu_index = 0
	mode = "menu"
	var move: Dictionary = await _choice_made
	mode = "wait"
	return move


func _play(move: Dictionary) -> void:
	var actor := current
	var action: Dictionary = state.actions[move["action"]]
	_say("%s: %s" % [actor.name, action["name"]])
	var dir := 1.0 if actor.side == Combatant.Side.HEROES else -1.0
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: lunge[actor] = v * dir, 0.0, 18.0, 0.12)
	await tween.finished
	var result := state.perform(actor, move["action"], move["target"])
	var target: Combatant = result["target"]
	if result["damage"] > 0:
		blink[target] = 0.35
		floating.append({"text": str(result["damage"]), "pos": positions[target] + Vector2(0, -80), "t": 0.0})
		if result["defeated"]:
			_say("%s è fuori combattimento." % target.name)
	elif action.get("riparo", false):
		floating.append({"text": "Riparo", "pos": positions[target] + Vector2(0, -80), "t": 0.0})
	tween = create_tween()
	tween.tween_method(func(v: float) -> void: lunge[actor] = v * dir, 18.0, 0.0, 0.15)
	await tween.finished
	await get_tree().create_timer(0.25).timeout


func _say(line: String) -> void:
	log_lines.append(line)
	if log_lines.size() > 3:
		log_lines.pop_front()


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if mode == "menu":
		var ids := current.action_ids
		if event.is_action_pressed("ui_down"):
			menu_index = (menu_index + 1) % ids.size()
		elif event.is_action_pressed("ui_up"):
			menu_index = (menu_index - 1 + ids.size()) % ids.size()
		elif event.is_action_pressed("ui_accept"):
			var action_id := ids[menu_index]
			if not state.can_use(current, action_id):
				_say("Non hai abbastanza linfa.")
			elif state.actions[action_id].get("bersaglio") == "sé":
				_choice_made.emit({"action": action_id, "target": current})
			elif state.alive(Combatant.Side.ENEMIES).size() == 1:
				_choice_made.emit({"action": action_id, "target": state.alive(Combatant.Side.ENEMIES)[0]})
			else:
				target_index = 0
				mode = "target"
		else:
			return
		get_viewport().set_input_as_handled()
	elif mode == "target":
		var foes := state.alive(Combatant.Side.ENEMIES)
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			target_index = (target_index + 1) % foes.size()
		elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			target_index = (target_index - 1 + foes.size()) % foes.size()
		elif event.is_action_pressed("ui_accept"):
			_choice_made.emit({"action": current.action_ids[menu_index], "target": foes[target_index]})
		elif event.is_action_pressed("ui_cancel"):
			mode = "menu"
		else:
			return
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ disegno

func _draw() -> void:
	var font := ThemeDB.fallback_font
	# fondo: sottobosco a bande, terreno ellittico
	draw_rect(Rect2(0, 0, 640, 360), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(0, 60, 640, 70), Palette.INCHIOSTRO)
	draw_rect(Rect2(0, 130, 640, 60), Palette.MUSCHIO_PROFONDO)
	draw_rect(Rect2(0, 190, 640, 90), Palette.MUSCHIO_SCURO)
	for i in 40:
		var x := (i * 53) % 640
		var y := 196 + (i * 29) % 80
		draw_rect(Rect2(x, y, 3, 1), Palette.MUSCHIO)
	for i in 7: # tronchi sullo sfondo
		var x := 20 + i * 96 + (i % 2) * 30
		draw_rect(Rect2(x, 52, 18 + (i % 3) * 6, 140), Palette.HUMUS)
		draw_rect(Rect2(x, 52, 2, 140), Palette.CORTECCIA)

	_draw_timeline(font)

	for c in state.combatants:
		if not c.is_alive() and c.side == Combatant.Side.ENEMIES:
			continue
		_draw_combatant(c, font)

	for f in floating:
		var p: Vector2 = f["pos"] - Vector2(0, f["t"] * 30)
		_draw_text_outlined(font, p, f["text"], 16, Palette.LUCCIOLA, HORIZONTAL_ALIGNMENT_CENTER, 60)

	_draw_bottom_panel(font)

	if banner != "":
		draw_rect(Rect2(0, 140, 640, 44), Palette.INCHIOSTRO_PROFONDO)
		_draw_text_outlined(font, Vector2(0, 170), banner, 24, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, 640)


func _draw_timeline(font: Font) -> void:
	draw_rect(Rect2(0, 0, 640, 46), Palette.INCHIOSTRO_PROFONDO)
	_draw_text_outlined(font, Vector2(12, 28), "Turni", 14, Palette.AVENA)
	# chi sta agendo ha attesa zero, quindi la previsione lo mette già al primo posto
	var order := state.preview_order(TIMELINE_SLOTS)
	for i in order.size():
		var c := order[i]
		var r := Rect2(64 + i * 36, 7, 32, 32)
		var fill := Palette.MUSCHIO_SCURO if c.side == Combatant.Side.HEROES else Palette.AMANITA_SCURA
		draw_rect(r, fill)
		draw_rect(r, Palette.MIELE if i == 0 else Palette.PRUGNA, false, 2.0)
		_draw_frame(c, r.position + Vector2(4, 4), 1, 0)
	_draw_text_outlined(font, Vector2(64 + TIMELINE_SLOTS * 36 + 8, 28), "← chi agisce ora", 12, Palette.TOPINA)


func _draw_combatant(c: Combatant, font: Font) -> void:
	var base: Vector2 = positions[c] + Vector2(lunge[c], 0)
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.5
	draw_rect(Rect2(base.x - 27, base.y - 3, 54, 6), shadow)
	var shown: bool = blink[c] <= 0.0 or int(blink[c] * 20) % 2 == 0
	var size := SPRITE * SCALE
	var top_left := base - Vector2(size / 2.0, size - 6)
	if not c.is_alive():
		var faded := Palette.TOPINA
		faded.a = 0.5
		_draw_frame(c, top_left, SCALE, 0, faded)
	elif shown:
		var frame := int(_time * 2.0 + positions[c].x) % 2
		_draw_frame(c, top_left, SCALE, frame)
	if c == current and mode != "end":
		var tip := base + Vector2(0, -size - 2)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -8), tip + Vector2(6, -8), tip]), Palette.MIELE)
	if mode == "target" and c == state.alive(Combatant.Side.ENEMIES)[target_index]:
		var tip := base + Vector2(0, -size - 2)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -10), tip + Vector2(7, -10), tip]), Palette.ROSA_CANINA)
	# nome e barre
	var bx := base.x - 34
	_draw_text_outlined(font, Vector2(bx, base.y + 16), c.name, 12, Palette.AVENA)
	_draw_bar(Rect2(bx, base.y + 21, 68, 5), float(c.hp) / c.max_hp, Palette.GERMOGLIO if c.hp * 3 > c.max_hp else Palette.CORALLO)
	_draw_text_outlined(font, Vector2(bx, base.y + 37), "PV %d/%d" % [c.hp, c.max_hp], 11, Palette.LILLA_GRIGIO)
	if c.side == Combatant.Side.HEROES and c.max_linfa > 0:
		_draw_bar(Rect2(bx, base.y + 41, 68, 3), float(c.linfa) / c.max_linfa, Palette.RUGIADA)


func _draw_bottom_panel(font: Font) -> void:
	var panel := Rect2(0, 290, 640, 70)
	draw_rect(panel, Palette.INCHIOSTRO_PROFONDO)
	draw_rect(Rect2(0, 290, 640, 2), Palette.PRUGNA)
	if mode in ["menu", "target"]:
		var ids := current.action_ids
		for i in ids.size():
			var action: Dictionary = state.actions[ids[i]]
			var color := Palette.AVENA if state.can_use(current, ids[i]) else Palette.PRUGNA_CHIARA
			var label: String = action["name"]
			if int(action.get("linfa", 0)) > 0:
				label += "  (%d linfa)" % int(action["linfa"])
			if i == menu_index:
				draw_rect(Rect2(10, 297 + i * 20, 190, 18), Palette.PRUGNA)
				label = "▶ " + label
			_draw_text_outlined(font, Vector2(16, 311 + i * 20), label, 13, color)
	for i in log_lines.size():
		_draw_text_outlined(font, Vector2(230, 311 + i * 18), log_lines[i], 13, Palette.LILLA_GRIGIO if i < log_lines.size() - 1 else Palette.AVENA)


func _draw_frame(c: Combatant, top_left: Vector2, scale: int, frame: int, tint: Color = Color.WHITE) -> void:
	var tex: Texture2D = textures[c.sprite_path]
	var region: Rect2
	if c.side == Combatant.Side.HEROES:
		region = Rect2(frame * SPRITE, 3 * SPRITE, SPRITE, SPRITE) # riga "destra": guardano i nemici
	else:
		region = Rect2(frame * SPRITE, 0, SPRITE, SPRITE)
	draw_texture_rect_region(tex, Rect2(top_left, Vector2(SPRITE, SPRITE) * scale), region, tint)


func _draw_bar(r: Rect2, ratio: float, color: Color) -> void:
	draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	draw_rect(r, Palette.PRUGNA)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), color)


func _draw_text_outlined(font: Font, pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var p := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER and width > 0:
		p.x -= width / 2.0 if pos.x > 0 else 0.0
	draw_string_outline(font, p, text, align, width, size, 4, Palette.PRUGNA_NOTTE)
	draw_string(font, p, text, align, width, size, color)
