class_name BattleScreen
extends Control
## Schermata di battaglia. La logica sta tutta in BattleState: qui si mettono in scena gli eventi
## che restituisce e si legge l'input.
##
## In alto la linea dei turni e le Spore della squadra; al centro il sottobosco con la squadra a
## sinistra e i nemici a destra; in basso comandi, elenco di abilità o oggetti e descrizione.
## Comandi: su/giù per scegliere, Invio o Spazio per confermare, Esc per tornare indietro,
## sinistra/destra per cambiare bersaglio.

signal finished(outcome: String, xp: int)
signal _choice_made(move: Dictionary)
## Invio premuto mentre si legge (azione nemica, fine battaglia, riepilogo).
signal _confirmed

const SPRITE := 24
const SCALE := 3
const TIMELINE_SLOTS := 9
const HERO_X := [150, 245]
## Con tre eroi la squadra si stringe.
const HERO_X_3 := [88, 172, 256]
const ENEMY_X := [415, 500, 585]
const GROUND_Y := 226
const PANEL_Y := 282
const ROOT_COMMANDS := ["Attacca", "Abilità", "Oggetti", "Riparo"]
const ITEMS_TEX := preload("res://art/items/items.png")
## Effetti animati (tools/fx_sprites.py): 4 fotogrammi da 32px per riga, nell'ordine di FX_ROWS.
const FX_TEX := preload("res://art/fx/fx.png")
const FX_SIZE := 32
const FX_ROWS := ["fendente", "colpo", "fuoco", "spore", "cura", "difesa", "potenzia", "rallenta", "terra", "acqua", "globo"]
const STATUS_LABELS := {"veleno": "Veleno", "brucia": "Brucia", "difesa": "Difesa+", "lento": "Lento", "forza_su": "Forza+", "ifa_su": "Ifa+", "esca": "Esca", "anticipo": "Anticipo"}

## Se vero gli eroi scelgono da soli (per le registrazioni di prova).
var autoplay := false

var state: BattleState
var textures := {}
var positions := {}
var lunge := {}
var hop := {}
var blink := {}
var hp_shown := {}
var fade := {}
var floating: Array[Dictionary] = []
var particles: Array[Dictionary] = []
## Effetti animati in corso: {row, pos, t, dur, delay, flip, tint, to (solo i proiettili)}.
var effects: Array[Dictionary] = []
## Schiacciamento dello sprite (positivo = schiacciato, negativo = allungato), per la carica.
var squash := {}
var fireflies: Array[Dictionary] = []
var log_lines: Array[String] = []
var mode := "wait" # wait, root, skills, items, target, read, end, summary, swap
## Riepilogo di fine battaglia (livelli, abilità imparate) e abilità da scambiare.
var summary_lines: Array[String] = []
var swap_hero := ""
var swap_skill := ""
var swap_index := 0
var current: Combatant
var root_index := 0
var list_index := 0
var target_index := 0
var targets: Array[Combatant] = []
var pending := {}
var banner := ""
var action_banner := ""
var action_banner_t := 0.0
var shake := 0.0
var intro := 1.0
var _time := 0.0
var _fx_rng := RandomNumberGenerator.new() # solo per gli effetti grafici, non tocca la logica


func setup(battle: BattleState) -> void:
	state = battle
	var hi := 0
	var ei := 0
	# un guardiano sta nel posto centrale, la scorta ai lati
	var enemy_slots := [0, 1, 2]
	var foes := state.combatants.filter(func(c: Combatant) -> bool: return c.side == Combatant.Side.ENEMIES)
	if not foes.is_empty() and foes[0].rank != "":
		enemy_slots = [1, 0, 2]
	var hero_count := state.combatants.filter(func(c: Combatant) -> bool: return c.side == Combatant.Side.HEROES).size()
	var hero_x: Array = HERO_X_3 if hero_count > 2 else HERO_X
	for c in state.combatants:
		if not textures.has(c.sprite_path):
			textures[c.sprite_path] = load(c.sprite_path)
		if c.side == Combatant.Side.HEROES:
			positions[c] = Vector2(hero_x[hi], GROUND_Y)
			hi += 1
		else:
			positions[c] = Vector2(ENEMY_X[enemy_slots[ei]], GROUND_Y)
			ei += 1
		lunge[c] = 0.0
		squash[c] = 0.0
		hop[c] = 0.0
		blink[c] = 0.0
		hp_shown[c] = float(c.hp)
		fade[c] = 1.0 if c.is_alive() else 0.35
	_fx_rng.seed = 12345
	for i in 14:
		fireflies.append({"pos": Vector2(_fx_rng.randf_range(0, 640), _fx_rng.randf_range(60, 230)), "phase": _fx_rng.randf() * TAU})


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var leader: Combatant = null
	for c in state.combatants:
		if c.rank != "":
			leader = c
	if leader == null:
		_say("Uno scontro nel sottobosco!")
	elif leader.rank == "boss":
		_say("%s vi sbarra la strada!" % leader.name)
	else:
		_say("Un guardiano: %s!" % leader.name)
	_run.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	intro = maxf(0.0, intro - delta * 2.2)
	shake = maxf(0.0, shake - delta * 18.0)
	action_banner_t = maxf(0.0, action_banner_t - delta)
	for c in blink:
		blink[c] = maxf(0.0, blink[c] - delta)
		hp_shown[c] = move_toward(hp_shown[c], float(c.hp), delta * 30.0)
		if not c.is_alive() and c.side == Combatant.Side.ENEMIES:
			fade[c] = maxf(0.0, fade[c] - delta * 1.5)
	for f in floating:
		f["t"] += delta
	floating = floating.filter(func(f: Dictionary) -> bool: return f["t"] < 1.0)
	for p in particles:
		p["life"] -= delta
		p["vel"] += Vector2(0, p.get("gravity", 120.0)) * delta
		p["pos"] += p["vel"] * delta
	particles = particles.filter(func(p: Dictionary) -> bool: return p["life"] > 0.0)
	for fx in effects:
		fx["t"] += delta
	effects = effects.filter(func(fx: Dictionary) -> bool: return fx["t"] < fx["delay"] + fx["dur"])
	for f in fireflies:
		f["pos"] += Vector2(sin(_time * 0.7 + f["phase"]) * 8.0, cos(_time * 0.5 + f["phase"]) * 5.0) * delta
	queue_redraw()


# ------------------------------------------------------------------ flusso

func _run() -> void:
	await get_tree().create_timer(0.7).timeout
	while state.outcome() == "":
		current = state.next_actor()
		await _show_events(state.start_turn(current))
		if not current.is_alive() or state.outcome() != "":
			continue
		var move: Dictionary
		if current.side == Combatant.Side.HEROES:
			move = await _hero_choice()
		else:
			await get_tree().create_timer(0.4).timeout
			var m := state.choose_enemy_move(current)
			move = {"kind": "action", "id": m["action"], "target": m["target"]}
		await _play(move)
		if current.side == Combatant.Side.ENEMIES:
			await _confirm()
	current = null
	mode = "end"
	var outcome := state.outcome()
	banner = "Vittoria!" if outcome == "win" else "La squadra si ritira..."
	if outcome == "win":
		_say("Avete guadagnato %d punti esperienza e %d ghiande." % [state.total_xp(), state.total_ghiande()])
		_burst(Vector2(320, 150), [Palette.LUCCIOLA, Palette.MIELE, Palette.PANNA], 40, 160.0)
	await get_tree().create_timer(0.8).timeout
	await _confirm("end")
	finished.emit(outcome, state.total_xp() if outcome == "win" else 0)


## Aspetta Invio prima di andare avanti, così si legge cosa è successo (non nelle registrazioni).
func _confirm(read_mode := "read") -> void:
	if autoplay:
		await get_tree().create_timer(0.5).timeout
		return
	mode = read_mode
	await _confirmed
	mode = "wait" if read_mode == "read" else read_mode


## Dopo la vittoria: riepilogo (livelli, abilità imparate) e, per ogni abilità nuova che non
## ci sta, la scelta di quale vecchia togliere. `swaps` sono coppie [eroe, abilità].
func show_summary(lines: Array[String], swaps: Array) -> void:
	banner = ""
	if lines.is_empty() and swaps.is_empty():
		return
	summary_lines = lines
	await _confirm("summary")
	for pair in swaps:
		swap_hero = pair[0]
		swap_skill = pair[1]
		swap_index = 0
		if autoplay:
			continue
		mode = "swap"
		await _confirmed
		var options := _swap_options()
		if swap_index < options.size() - 1:
			var data: Dictionary = GameData.combatants()["heroes"][swap_hero]
			Progression.replace_equip(data, GameState.hero_progress(swap_hero), options[swap_index], swap_skill)
	mode = "end"


## Le abilità equipaggiate dell'eroe, più "tieni quelle che ho" in fondo.
func _swap_options() -> Array[String]:
	var data: Dictionary = GameData.combatants()["heroes"][swap_hero]
	var options := Progression.equipped(data, GameState.hero_progress(swap_hero))
	options.append("")
	return options


func _hero_choice() -> Dictionary:
	if autoplay:
		await get_tree().create_timer(0.55).timeout
		return _auto_move(current)
	root_index = 0
	pending = {}
	mode = "root"
	var move: Dictionary = await _choice_made
	mode = "wait"
	return move


## Scelte automatiche degli eroi, solo per le registrazioni: mostrano un po' di tutto.
func _auto_move(hero: Combatant) -> Dictionary:
	var foes := state.alive(Combatant.Side.ENEMIES)
	var allies := state.alive(Combatant.Side.HEROES)
	var weakest := allies[0]
	for a in allies:
		if a.hp * weakest.max_hp < weakest.hp * a.max_hp:
			weakest = a
	var ready := func(id: String) -> bool: return id in hero.action_ids and state.can_use(hero, id)
	if weakest.hp * 3 < weakest.max_hp and int(state.inventory.get("rugiada", 0)) > 0:
		return {"kind": "item", "id": "rugiada", "target": weakest}
	var poisoned: Combatant = null
	var clean: Combatant = null
	for f in foes:
		if f.statuses.has("veleno"):
			poisoned = f
		elif clean == null:
			clean = f
	if hero.id == "amanita":
		if ready.call("ardore") and not hero.statuses.has("forza_su"):
			return {"kind": "action", "id": "ardore", "target": hero}
		if ready.call("infestazione") and foes.size() > 1 and clean != null:
			return {"kind": "action", "id": "infestazione", "target": null}
		if ready.call("pioggia_di_spore") and foes.size() > 1:
			return {"kind": "action", "id": "pioggia_di_spore", "target": null}
		if ready.call("fioritura_tossica") and poisoned != null:
			return {"kind": "action", "id": "fioritura_tossica", "target": poisoned}
		if ready.call("spore_velenose") and clean != null:
			return {"kind": "action", "id": "spore_velenose", "target": clean}
	elif hero.id in ["chiodino", "esca"]:
		var options: Array[String] = []
		for id in hero.action_ids:
			if ready.call(id):
				options.append(id)
		if not options.is_empty() and _fx_rng.randf() < 0.65:
			var id: String = options[_fx_rng.randi_range(0, options.size() - 1)]
			var kind: String = state.actions[id]["bersaglio"]
			var target: Combatant = foes[0] if kind == "nemico" else (weakest if kind == "alleato" else hero)
			return {"kind": "action", "id": id, "target": target}
	else:
		if ready.call("rete_micelica") and weakest.hp * 2 < weakest.max_hp:
			return {"kind": "action", "id": "rete_micelica", "target": null}
		if ready.call("micelio_curativo") and weakest.hp * 2 < weakest.max_hp:
			return {"kind": "action", "id": "micelio_curativo", "target": weakest}
		if ready.call("odore_di_tartufo") and not hero.statuses.has("esca") and weakest != hero:
			return {"kind": "action", "id": "odore_di_tartufo", "target": hero}
		if ready.call("cappello_largo") and not hero.statuses.has("difesa"):
			return {"kind": "action", "id": "cappello_largo", "target": null}
		if ready.call("terra_smossa") and foes.size() > 1:
			return {"kind": "action", "id": "terra_smossa", "target": null}
		if ready.call("radici"):
			var fastest := foes[0]
			for f in foes:
				if f.ifa > fastest.ifa:
					fastest = f
			return {"kind": "action", "id": "radici", "target": fastest}
	return {"kind": "action", "id": "attacca", "target": foes[0]}


func _play(move: Dictionary) -> void:
	var actor := current
	var events: Array[Dictionary]
	var offensive := false
	if move["kind"] == "item":
		var item: Dictionary = GameData.items()[move["id"]]
		action_banner = item["name"]
		offensive = item.has("danno")
	else:
		var action: Dictionary = state.actions[move["id"]]
		action_banner = action["name"]
		offensive = float(action.get("potenza", 0.0)) > 0.0
	action_banner_t = 1.1
	_say("%s: %s" % [actor.name, action_banner])
	var anim := "cura" if move["kind"] == "item" else _anim_of(state.actions[move["id"]])
	var ranged := anim in ["spore", "fuoco", "acqua"]
	var dir := 1.0 if actor.side == Combatant.Side.HEROES else -1.0
	var tween := create_tween()
	if offensive and not ranged:
		# carica: si tira indietro schiacciandosi, poi scatta allungandosi
		tween.tween_method(func(v: float) -> void: lunge[actor] = v * dir; squash[actor] = -v / 40.0, 0.0, -6.0, 0.09)
		tween.tween_method(func(v: float) -> void: lunge[actor] = v * dir; squash[actor] = -v / 120.0, -6.0, 22.0, 0.11)
	else:
		tween.tween_method(func(v: float) -> void: hop[actor] = v; squash[actor] = -v / 60.0, 0.0, 10.0, 0.12)
	await tween.finished
	if move["kind"] == "item":
		events = state.use_item(actor, move["id"], move["target"])
	else:
		events = state.perform(actor, move["id"], move["target"])
		var used: Dictionary = state.actions[move["id"]]
		if int(used.get("spore", 0)) > 0 or used.get("scala", "") == "spora" or used.get("effetti", {}).has("veleno"):
			_spore_cloud(actor, events)
	if offensive and ranged:
		# un globo di spore, brace o acqua vola verso ogni bersaglio colpito
		var tint: Color = {"spore": Palette.ROSA_PALLIDO, "fuoco": Palette.MIELE, "acqua": Palette.RUGIADA}[anim]
		var hit := {}
		for e in events:
			if e["type"] == "damage" and not hit.has(e["target"]):
				hit[e["target"]] = true
				_fx("globo", positions[actor] + Vector2(18 * dir, -40), 0.22, 0.0, false, tint, positions[e["target"]] + Vector2(0, -36))
		if not hit.is_empty():
			await get_tree().create_timer(0.22).timeout
	tween = create_tween()
	if offensive and not ranged:
		tween.tween_method(func(v: float) -> void: lunge[actor] = v * dir; squash[actor] = 0.0, 22.0, 0.0, 0.16)
	else:
		tween.tween_method(func(v: float) -> void: hop[actor] = v; squash[actor] = v / 80.0, 10.0, 0.0, 0.14)
	await _show_events(events, anim, actor)
	if tween.is_running():
		await tween.finished
	await get_tree().create_timer(0.3).timeout


## L'animazione di un'azione: "animazione" in actions.json se c'è, altrimenti dedotta da cosa fa.
static func _anim_of(action: Dictionary) -> String:
	if action.has("animazione"):
		return String(action["animazione"])
	var effects: Dictionary = action.get("effetti", {})
	if action.get("elemento", "") == "fuoco":
		return "fuoco"
	if float(action.get("potenza", 0.0)) > 0.0:
		if action.get("scala", "") == "spora" or effects.has("veleno"):
			return "spore"
		return "fendente"
	if effects.has("cura") or effects.has("linfa_rec") or effects.has("cura_veleno"):
		return "cura"
	if effects.has("forza_su") or effects.has("ifa_su") or effects.has("anticipo"):
		return "potenzia"
	if effects.has("riparo") or effects.has("esca") or int(effects.get("difesa", {}).get("valore", 0)) > 0:
		return "difesa"
	if effects.has("ritardo") or effects.has("difesa"):
		return "rallenta"
	return "potenzia"


## Mette in scena gli eventi della logica: numeri, lampeggi, particelle, scuotimento.
func _show_events(events: Array[Dictionary], anim := "", actor: Combatant = null) -> void:
	var hits := 0
	var shown_status := {}
	for e in events:
		if not e.has("target"):
			continue
		var t: Combatant = e["target"]
		var head: Vector2 = positions[t] + Vector2(0, -SPRITE * _scale_of(t) - 12)
		var body: Vector2 = positions[t] + Vector2(0, -SPRITE * _scale_of(t) / 2.0 - 4)
		var flip := t.side == Combatant.Side.HEROES
		match e["type"]:
			"damage":
				blink[t] = 0.35
				var poison: bool = e.get("source", "") in ["veleno", "brucia"]
				if poison:
					_fx("spore" if e["source"] == "veleno" else "fuoco", body, 0.4)
				else:
					var kind := anim if anim in ["fendente", "fuoco", "spore", "terra", "acqua"] else "fendente"
					_fx(kind, body, 0.28, 0.0, flip != (hits % 2 == 1))
					_fx("colpo", body + Vector2(_fx_rng.randf_range(-6, 6), _fx_rng.randf_range(-6, 6)), 0.24, 0.05)
					_recoil(t)
					hits += 1
				shake = 2.0 if poison else 5.0
				var colors := [Palette.PANNA, Palette.CORALLO, Palette.ROSA_CANINA]
				if poison:
					colors = [Palette.PRUGNA_CHIARA, Palette.LILLA_GRIGIO, Palette.ROSA_PALLIDO]
					if e["source"] == "brucia":
						colors = [Palette.MIELE, Palette.CORALLO, Palette.LUCCIOLA]
					_say("%s %s." % [t.name, "soffre per il veleno" if e["source"] == "veleno" else "brucia"])
				_burst(positions[t] + Vector2(0, -36), colors, 14, 120.0)
				_float(head, str(e["amount"]), Palette.LUCCIOLA, 20)
			"heal":
				_fx("cura", body, 0.5)
				_sparkle(t, [Palette.RUGIADA, Palette.GERMOGLIO, Palette.PANNA])
				_float(head, "+%d" % int(e["amount"]), Palette.GERMOGLIO, 18)
			"linfa":
				_sparkle(t, [Palette.RUGIADA, Palette.STAGNO])
				_float(head, "+%d linfa" % int(e["amount"]), Palette.RUGIADA, 14)
			"status":
				var color := Palette.ROSA_PALLIDO if e["status"] == "veleno" else Palette.MIELE
				_float(head + Vector2(0, 18), _status_label(t, e["status"]), color, 13)
				if e["status"] == "brucia":
					_burst(positions[t] + Vector2(0, -30), [Palette.MIELE, Palette.CORALLO, Palette.LUCCIOLA], 18, 110.0)
				if e["status"] in ["ifa_su", "anticipo", "forza_su"] and not shown_status.has([t, "su"]):
					shown_status[[t, "su"]] = true
					_fx("potenzia", body, 0.5)
					_sparkle(t, [Palette.RUGIADA, Palette.LICHENE])
				if e["status"] in ["difesa", "esca"] and not shown_status.has([t, "difesa"]):
					shown_status[[t, "difesa"]] = true
					var lowered: bool = e["status"] == "difesa" and int(t.statuses.get("difesa", {}).get("valore", 0)) < 0
					_fx("rallenta" if lowered else "difesa", body, 0.45)
					_sparkle(t, [Palette.MIELE, Palette.LUCCIOLA])
			"delay":
				if anim == "terra":
					_roots(t)
				_fx("rallenta", body, 0.45)
				_float(head + Vector2(0, 18), "Rallentato", Palette.NOCCIOLA, 13)
			"guard":
				_fx("difesa", body, 0.45)
				_float(head, "Riparo", Palette.NOCCIOLA, 14)
			"defeated":
				_say("%s è fuori combattimento." % t.name)
				_burst(positions[t] + Vector2(0, -30), [Palette.TOPINA, Palette.LILLA_GRIGIO, Palette.AVENA], 22, 90.0)
			"phase":
				_say(String(e["text"]))
				shake = 8.0
				blink[t] = 0.6
				action_banner = "Seconda fase!"
				action_banner_t = 1.4
				_burst(positions[t] + Vector2(0, -48), [Palette.LILLA_GRIGIO, Palette.CORALLO, Palette.LUCCIOLA], 40, 170.0)
				await get_tree().create_timer(0.6).timeout
			"expired":
				if e["status"] == "veleno":
					_float(head + Vector2(0, 18), "Veleno finito", Palette.TOPINA, 12)
		await get_tree().create_timer(0.12).timeout


func _say(line: String) -> void:
	log_lines.append(line)
	if log_lines.size() > 3:
		log_lines.pop_front()


# ------------------------------------------------------------------ effetti

## Avvia un effetto animato centrato in `pos`. Con `to` è un proiettile che vola fino a lì.
func _fx(kind: String, pos: Vector2, dur: float, delay := 0.0, flip := false, tint := Color.WHITE, to = null) -> void:
	effects.append({"row": FX_ROWS.find(kind), "pos": pos, "t": 0.0, "dur": dur, "delay": delay, "flip": flip, "tint": tint, "to": to})


## Chi viene colpito arretra di qualche pixel e torna al suo posto.
func _recoil(t: Combatant) -> void:
	var back := -1.0 if t.side == Combatant.Side.HEROES else 1.0
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: lunge[t] = v * back; squash[t] = v / 50.0, 0.0, 7.0, 0.06)
	tween.tween_method(func(v: float) -> void: lunge[t] = v * back; squash[t] = v / 50.0, 7.0, 0.0, 0.18)


func _draw_effects() -> void:
	for fx in effects:
		var local: float = fx["t"] - fx["delay"]
		if local < 0.0:
			continue
		var progress: float = clampf(local / fx["dur"], 0.0, 0.999)
		var frame := int(progress * 4.0)
		var pos: Vector2 = fx["pos"]
		if fx["to"] != null:
			pos = pos.lerp(fx["to"], progress) + Vector2(0, -sin(progress * PI) * 14.0)
		var size := Vector2(FX_SIZE, FX_SIZE) * 2.0
		var rect := Rect2((pos - size / 2.0).round(), size)
		if fx["flip"]:
			rect = Rect2(rect.position + Vector2(size.x, 0), Vector2(-size.x, size.y))
		draw_texture_rect_region(FX_TEX, rect, Rect2(frame * FX_SIZE, int(fx["row"]) * FX_SIZE, FX_SIZE, FX_SIZE), fx["tint"])


func _float(pos: Vector2, text: String, color: Color, size: int) -> void:
	floating.append({"text": text, "pos": pos, "t": 0.0, "color": color, "size": size})


func _burst(at: Vector2, colors: Array, count: int, speed: float) -> void:
	for i in count:
		var angle := _fx_rng.randf_range(-PI, 0.0)
		particles.append({"pos": at, "vel": Vector2(cos(angle), sin(angle)) * _fx_rng.randf_range(speed * 0.4, speed),
			"life": _fx_rng.randf_range(0.35, 0.75), "color": colors[i % colors.size()], "size": 2.0 + float(i % 2)})


func _sparkle(t: Combatant, colors: Array) -> void:
	for i in 16:
		var p: Vector2 = positions[t] + Vector2(_fx_rng.randf_range(-26, 26), _fx_rng.randf_range(-20, 0))
		particles.append({"pos": p, "vel": Vector2(0, _fx_rng.randf_range(-60, -25)), "gravity": 0.0,
			"life": _fx_rng.randf_range(0.5, 0.9), "color": colors[i % colors.size()], "size": 2.0})


func _roots(t: Combatant) -> void:
	var colors := [Palette.CORTECCIA, Palette.NOCCIOLA, Palette.HUMUS]
	for i in 18:
		var p: Vector2 = positions[t] + Vector2(_fx_rng.randf_range(-24, 24), 2)
		particles.append({"pos": p, "vel": Vector2(_fx_rng.randf_range(-10, 10), _fx_rng.randf_range(-80, -40)), "gravity": 90.0,
			"life": 0.6, "color": colors[i % 3], "size": 3.0})


func _spore_cloud(actor: Combatant, events: Array[Dictionary]) -> void:
	var from: Vector2 = positions[actor] + Vector2(10, -50)
	var colors := [Palette.ROSA_PALLIDO, Palette.LILLA_GRIGIO, Palette.CORALLO]
	for e in events:
		if e["type"] != "damage" and e["type"] != "heal":
			continue
		var to: Vector2 = positions[e["target"]] + Vector2(0, -40)
		for i in 14:
			var p := from + Vector2(_fx_rng.randf_range(-8, 8), _fx_rng.randf_range(-8, 8))
			particles.append({"pos": p, "vel": (to - from) * _fx_rng.randf_range(1.6, 2.4) + Vector2(0, -40), "gravity": 60.0,
				"life": 0.45, "color": colors[i % 3], "size": 2.0})


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if mode == "wait":
		return
	var up := event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("ui_down")
	var accept := event.is_action_pressed("ui_accept")
	var cancel := event.is_action_pressed("ui_cancel")
	match mode:
		"read", "end", "summary":
			if accept:
				_confirmed.emit()
			else:
				return
		"swap":
			var n := _swap_options().size()
			if up or down:
				swap_index = (swap_index + (1 if down else -1) + n) % n
			elif accept:
				_confirmed.emit()
			else:
				return
		"root":
			if up or down:
				root_index = (root_index + (1 if down else -1) + ROOT_COMMANDS.size()) % ROOT_COMMANDS.size()
			elif accept:
				_root_accept()
			else:
				return
		"skills", "items":
			var n := _list_ids().size()
			if (up or down) and n > 0:
				list_index = (list_index + (1 if down else -1) + n) % n
			elif accept and n > 0:
				_list_accept()
			elif cancel:
				mode = "root"
			else:
				return
		"target":
			if event.is_action_pressed("ui_right") or down:
				target_index = (target_index + 1) % targets.size()
			elif event.is_action_pressed("ui_left") or up:
				target_index = (target_index - 1 + targets.size()) % targets.size()
			elif accept:
				pending["target"] = targets[target_index]
				_choice_made.emit(pending)
			elif cancel:
				mode = pending.get("back", "root")
			else:
				return
	get_viewport().set_input_as_handled()


func _root_accept() -> void:
	match root_index:
		0:
			_choose_target({"kind": "action", "id": "attacca", "back": "root"}, "nemico")
		1:
			list_index = 0
			pending = {"back": "skills"}
			mode = "skills"
		2:
			if _battle_items().is_empty():
				_say("Lo zaino è vuoto.")
			else:
				list_index = 0
				pending = {"back": "items"}
				mode = "items"
		3:
			_choice_made.emit({"kind": "action", "id": "riparo", "target": current})


func _list_accept() -> void:
	var id: String = _list_ids()[list_index]
	if mode == "skills":
		if not state.can_use(current, id):
			_say("Non basta: servono più linfa o spore.")
			return
		_choose_target({"kind": "action", "id": id, "back": "skills"}, state.actions[id]["bersaglio"])
	else:
		_choose_target({"kind": "item", "id": id, "back": "items"}, GameData.items()[id]["bersaglio"])


func _choose_target(move: Dictionary, target_kind: String) -> void:
	pending = move
	if target_kind in ["sé", "tutti_nemici", "tutti_alleati"]:
		pending["target"] = current
		_choice_made.emit(pending)
		return
	targets = state.valid_targets(current, target_kind)
	if targets.size() == 1:
		pending["target"] = targets[0]
		_choice_made.emit(pending)
		return
	target_index = 0
	mode = "target"


## Abilità o oggetti, secondo il sottomenu aperto (anche mentre si sceglie il bersaglio).
func _list_ids() -> Array:
	if pending.get("back", "") == "items":
		return _battle_items()
	return current.action_ids


## Oggetti dello zaino utilizzabili in battaglia (il Seme di ritorno no).
func _battle_items() -> Array:
	var ids := []
	for id in state.inventory:
		if not GameData.items()[id].get("solo_mappa", false):
			ids.append(id)
	ids.sort()
	return ids


# ------------------------------------------------------------------ disegno

func _draw() -> void:
	var font := UiFont.text()
	var offset := Vector2.ZERO
	if shake > 0.5:
		offset = Vector2(_fx_rng.randf_range(-shake, shake), _fx_rng.randf_range(-shake, shake)).round()
	draw_set_transform(offset)
	_draw_background()
	for c in state.combatants:
		if fade[c] > 0.0:
			_draw_combatant(c, font)
	_draw_foreground()
	_draw_effects()
	for p in particles:
		draw_rect(Rect2(p["pos"].round(), Vector2(p["size"], p["size"])), p["color"])
	for f in floating:
		var rise: float = f["t"] * 26.0
		var pop: float = 1.0 + maxf(0.0, 0.25 - f["t"]) * 2.0
		_text(font, f["pos"] - Vector2(60, rise), f["text"], int(f["size"] * pop), f["color"], HORIZONTAL_ALIGNMENT_CENTER, 120)
	draw_set_transform(Vector2.ZERO)

	_draw_timeline(font)
	_draw_bottom_panel(font)
	if action_banner_t > 0.0:
		var w := UiFont.width(action_banner, 20) + 20
		UiDraw.title_tab(self, Vector2(roundf(320 - w / 2), 56), action_banner)
	if banner != "":
		draw_rect(Rect2(0, 126, 640, 50), Palette.INCHIOSTRO_PROFONDO)
		draw_rect(Rect2(0, 126, 640, 3), Palette.CORTECCIA)
		draw_rect(Rect2(0, 173, 640, 3), Palette.CORTECCIA)
		draw_rect(Rect2(0, 129, 640, 1), Palette.MIELE)
		draw_rect(Rect2(0, 172, 640, 1), Palette.MIELE)
		UiFont.draw(self, Vector2(0, 164), banner, 32, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, 640)
	if mode in ["read", "end"]:
		var blink_color := Palette.MIELE
		blink_color.a = 0.5 + 0.5 * sin(_time * 6.0)
		UiDraw.arrow(self, Vector2(620, 348), Vector2i.DOWN, blink_color)
	if mode == "summary":
		_draw_summary()
	elif mode == "swap":
		_draw_swap()
	if intro > 0.0:
		# tendine che si aprono all'inizio dello scontro
		for i in 12:
			var h := 30.0 * intro
			draw_rect(Rect2(0, i * 30 + (30 - h) / 2, 640, h), Palette.INCHIOSTRO_PROFONDO)


func _draw_summary() -> void:
	UiDraw.veil(self, 0.5)
	var h := 60 + summary_lines.size() * 18
	var r := Rect2(150, roundf(160 - h / 2.0), 340, h)
	UiDraw.panel(self, r, "Fine battaglia")
	for i in summary_lines.size():
		UiFont.draw(self, Vector2(r.position.x + 20, r.position.y + 34 + i * 18), summary_lines[i], 13, Palette.AVENA)
	UiDraw.hints(self, Vector2(r.position.x + 20, r.end.y - 10), [["Invio", "continua"]])


func _draw_swap() -> void:
	UiDraw.veil(self, 0.5)
	var data: Dictionary = GameData.combatants()["heroes"][swap_hero]
	var options := _swap_options()
	var r := Rect2(120, 60, 400, 230)
	UiDraw.panel(self, r, "Abilità nuova")
	var new_action: Dictionary = GameData.actions()[swap_skill]
	UiFont.draw(self, Vector2(r.position.x + 20, r.position.y + 34), "%s ha imparato %s, ma porta già %d abilità." % [data["name"], new_action["name"], Progression.MAX_EQUIPPED], 13, Palette.MIELE)
	UiFont.draw_multiline(self, Vector2(r.position.x + 20, r.position.y + 52), new_action["desc"], 360, 11, Palette.LILLA_GRIGIO, 2)
	UiFont.draw(self, Vector2(r.position.x + 20, r.position.y + 90), "Al posto di quale?", 13, Palette.AVENA)
	for i in options.size():
		var y := r.position.y + 98 + i * 20
		if i == swap_index:
			UiDraw.selection(self, Rect2(r.position.x + 16, y, 368, 18), _time)
		var label := "Nessuna: tengo quelle che ho (si cambia all'Anello)" if options[i] == "" else String(GameData.actions()[options[i]]["name"])
		UiFont.draw(self, Vector2(r.position.x + 28, y + 14), label, 13, Palette.AVENA if i == swap_index else Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(r.position.x + 20, r.end.y - 10), [["↑/↓", "scegli"], ["Invio", "conferma"]])


func _draw_background() -> void:
	_band(0, 120, Palette.PRUGNA_NOTTE)
	_dither(120, Palette.PRUGNA_NOTTE, Palette.INCHIOSTRO)
	_band(124, 54, Palette.INCHIOSTRO)
	_dither(178, Palette.INCHIOSTRO, Palette.MUSCHIO_PROFONDO)
	_band(182, 20, Palette.MUSCHIO_PROFONDO)
	# fasci di luce dall'alto
	var shaft := Palette.MIELE
	shaft.a = 0.06
	for x in [90, 300, 470]:
		draw_colored_polygon(PackedVector2Array([Vector2(x, 46), Vector2(x + 40, 46), Vector2(x + 110, 210), Vector2(x + 40, 210)]), shaft)
	# tronchi lontani
	for i in 8:
		var x := 8 + i * 84 + (i % 3) * 12
		var w := 16 + (i % 3) * 8
		draw_rect(Rect2(x, 46, w, 160), Palette.INCHIOSTRO)
		draw_rect(Rect2(x, 46, 2, 160), Palette.PRUGNA)
	# grandi funghi in controluce sullo sfondo
	for m in [[40.0, 150.0, 46.0], [560.0, 140.0, 58.0], [330.0, 168.0, 30.0]]:
		var cx: float = m[0]
		var top: float = m[1]
		var r: float = m[2]
		draw_rect(Rect2(cx - r * 0.18, top, r * 0.36, 206 - top), Palette.PRUGNA)
		var pts := PackedVector2Array()
		for k in 13:
			var a := PI + PI * k / 12.0
			pts.append(Vector2(cx + cos(a) * r, top + sin(a) * r * 0.55))
		draw_colored_polygon(pts, Palette.PRUGNA)
	# felci di mezzo
	for i in 9:
		_fern(Vector2(20 + i * 74, 206), 26 + (i % 3) * 8, Palette.MUSCHIO_PROFONDO, i % 2 == 0)
	# terreno
	_band(202, 80, Palette.MUSCHIO_SCURO)
	draw_rect(Rect2(0, 202, 640, 2), Palette.MUSCHIO)
	for i in 60:
		var x := (i * 67) % 640
		var y := 208 + (i * 37) % 70
		draw_rect(Rect2(x, y, 2 + i % 3, 1), Palette.MUSCHIO if i % 4 else Palette.FELCE)
		if i % 9 == 0:
			draw_rect(Rect2(x + 5, y + 2, 3, 2), Palette.HUMUS)
	# lucciole
	for f in fireflies:
		var glow := Palette.LUCCIOLA
		glow.a = 0.18 + 0.12 * sin(_time * 3.0 + f["phase"])
		draw_rect(Rect2(f["pos"].round() - Vector2(2, 2), Vector2(6, 6)), glow)
		draw_rect(Rect2(f["pos"].round(), Vector2(2, 2)), Palette.LUCCIOLA)


func _draw_foreground() -> void:
	_fern(Vector2(-6, PANEL_Y + 4), 46, Palette.MUSCHIO_PROFONDO, true)
	_fern(Vector2(646, PANEL_Y + 4), 52, Palette.MUSCHIO_PROFONDO, false)


func _band(y: float, h: float, color: Color) -> void:
	draw_rect(Rect2(0, y, 640, h), color)


## Passaggio a scacchiera tra due colori della palette: niente sfumature fuori palette.
func _dither(y: float, a: Color, b: Color) -> void:
	for row in 4:
		for x in range(0, 640, 2):
			var use_b := (x / 2 + row) % 2 == 0 if row < 2 else (x / 2 + row) % 4 != 0
			draw_rect(Rect2(x, y + row, 2, 1), b if use_b else a)


func _fern(base: Vector2, size: float, color: Color, lean_right: bool) -> void:
	var lean := 1.0 if lean_right else -1.0
	for k in 5:
		var angle := -PI / 2 + lean * (k - 2) * 0.32
		var tip := base + Vector2(cos(angle), sin(angle)) * size * (1.0 - absf(k - 2) * 0.15)
		var side := Vector2(-sin(angle), cos(angle)) * 4.0
		draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), color)


func _draw_timeline(font: Font) -> void:
	draw_rect(Rect2(0, 0, 640, 46), Palette.INCHIOSTRO_PROFONDO)
	draw_rect(Rect2(0, 46, 640, 2), Palette.PRUGNA)
	_text(font, Vector2(10, 28), "Turni", 13, Palette.AVENA)
	var order := state.preview_order(TIMELINE_SLOTS)
	for i in order.size():
		var c := order[i]
		var size := 34 if i == 0 else 30
		var r := Rect2(54 + i * 34 + (0 if i == 0 else 4), 6 + (0 if i == 0 else 2), size, size)
		draw_rect(r, Palette.MUSCHIO_SCURO if c.side == Combatant.Side.HEROES else Palette.AMANITA_SCURA)
		draw_rect(r, Palette.MIELE if i == 0 else Palette.PRUGNA, false, 2.0)
		_draw_frame(c, r.position + (r.size - Vector2(24, 24)) / 2, 1, 0, Color.WHITE)
	# Spore della squadra: quattro puntini per spora
	_text(font, Vector2(408, 28), "Spore", 13, Palette.AVENA)
	for i in BattleState.MAX_SPORE:
		var p := Vector2(458 + i * 18, 16)
		var col := Palette.ROSA_PALLIDO if i < state.spore else Palette.PRUGNA
		for d in [Vector2(0, 0), Vector2(6, 0), Vector2(3, 5), Vector2(3, -5)]:
			draw_rect(Rect2(p + d + Vector2(1, 6), Vector2(4, 4)), col)


func _draw_combatant(c: Combatant, font: Font) -> void:
	var base: Vector2 = positions[c] + Vector2(lunge[c], -hop[c])
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.5 * fade[c]
	draw_rect(Rect2(positions[c].x - 26, positions[c].y - 3, 52, 6), shadow)
	if c == current and mode != "end":
		var glow := Palette.MIELE
		glow.a = 0.25 + 0.1 * sin(_time * 5.0)
		draw_rect(Rect2(positions[c].x - 32, positions[c].y - 5, 64, 10), glow)
	var shown: bool = blink[c] <= 0.0 or int(blink[c] * 20) % 2 == 0
	var size := SPRITE * _scale_of(c)
	var top_left := base - Vector2(size / 2.0, size - 6)
	if not c.is_alive():
		var faded := Color.WHITE
		faded.a = fade[c] * 0.6
		top_left.y += (1.0 - fade[c]) * 12.0
		_draw_frame(c, top_left, _scale_of(c), 0, faded)
		return
	if shown:
		var frame := int(_time * 2.0 + positions[c].x) % 2
		_draw_frame(c, top_left, _scale_of(c), frame, Color.WHITE)
	if mode == "target" and c == targets[target_index]:
		var tip := base + Vector2(0, -size - 4 + sin(_time * 8.0) * 2)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, -11), tip + Vector2(8, -11), tip]), Palette.ROSA_CANINA)
	# stati sotto i piedi, prima del nome
	var tag_x: float = positions[c].x - 34
	for name in c.statuses:
		var label := _status_label(c, name)
		var w := UiFont.width(label, 10) + 8
		var bg: Color = {"veleno": Palette.PRUGNA_CHIARA, "brucia": Palette.ROSA_CANINA, "difesa": Palette.MIELE_SCURO, "lento": Palette.STAGNO, "forza_su": Palette.CORALLO, "ifa_su": Palette.STAGNO, "esca": Palette.CORTECCIA}.get(name, Palette.PRUGNA)
		draw_rect(Rect2(tag_x, positions[c].y + 4, w, 12), bg)
		_text(font, Vector2(tag_x + 4, positions[c].y + 14), label, 10, Palette.PANNA)
		tag_x += w + 3
	if c.guarding:
		draw_rect(Rect2(tag_x, positions[c].y + 4, 40, 12), Palette.CORTECCIA)
		_text(font, Vector2(tag_x + 4, positions[c].y + 14), "Riparo", 10, Palette.PANNA)
	# nome e barre
	# gli eroi hanno anche la linfa: riga un po' più larga
	var bar_w := 80.0 if c.side == Combatant.Side.HEROES else 68.0
	var bx: float = positions[c].x - bar_w / 2.0
	# nomi lunghi più piccoli, per non invadere il vicino; il livello va sulla riga dei PV
	var name_size := 12 if UiFont.width(c.name, 12) <= 56 else 10
	_text(font, Vector2(bx, positions[c].y + 28), c.name, name_size, Palette.MIELE if c.rank != "" else Palette.AVENA)
	_text(font, Vector2(bx + UiFont.width(c.name, name_size) + 4, positions[c].y + 28), "Lv%d" % c.level, 10, Palette.MIELE)
	var ratio := float(c.hp) / c.max_hp
	var shown_ratio: float = hp_shown[c] / c.max_hp
	_draw_bar(Rect2(bx, positions[c].y + 31, bar_w, 4), ratio, shown_ratio, Palette.GERMOGLIO if c.hp * 3 > c.max_hp else Palette.CORALLO)
	var heroes_bar := c.side == Combatant.Side.HEROES and c.max_linfa > 0
	if heroes_bar:
		var lr := float(c.linfa) / c.max_linfa
		_draw_bar(Rect2(bx, positions[c].y + 36, bar_w, 3), lr, lr, Palette.RUGIADA)
	# con tre cifre il prefisso "PV" non ci sta accanto al livello
	var hp_text := ("%d/%d" if c.max_hp >= 100 else "PV %d/%d") % [c.hp, c.max_hp]
	_text(font, Vector2(bx, positions[c].y + 50), hp_text, 11, Palette.LILLA_GRIGIO)
	if heroes_bar:
		_text(font, Vector2(bx, positions[c].y + 50), "L %d" % c.linfa, 11, Palette.RUGIADA, HORIZONTAL_ALIGNMENT_RIGHT, bar_w)


func _draw_bottom_panel(font: Font) -> void:
	draw_rect(Rect2(0, PANEL_Y, 640, 360 - PANEL_Y), Palette.INCHIOSTRO)
	# bordo di corteccia sopra il pannello, con le venature
	draw_rect(Rect2(0, PANEL_Y - 2, 640, 4), Palette.CORTECCIA)
	draw_rect(Rect2(0, PANEL_Y - 3, 640, 1), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(0, PANEL_Y + 2, 640, 1), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(0, PANEL_Y - 2, 640, 1), Palette.NOCCIOLA)
	for x in range(5, 640, 13):
		draw_rect(Rect2(x, PANEL_Y, 4, 1), Palette.HUMUS)
	var in_menu := mode in ["root", "skills", "items", "target"]
	if not in_menu:
		for i in log_lines.size():
			_text(font, Vector2(16, PANEL_Y + 22 + i * 18), log_lines[i], 13, Palette.AVENA if i == log_lines.size() - 1 else Palette.TOPINA)
		return
	# comandi principali
	for i in ROOT_COMMANDS.size():
		var y := PANEL_Y + 6 + i * 18
		var active := mode == "root" and i == root_index
		var chosen: bool = mode != "root" and ((pending.get("back", "") == "skills" and i == 1) or (pending.get("back", "") == "items" and i == 2) or (pending.get("id", "") == "attacca" and i == 0))
		if active:
			UiDraw.selection(self, Rect2(12, y, 114, 17), _time)
		elif chosen:
			draw_rect(Rect2(12, y, 114, 17), Palette.PRUGNA_NOTTE)
		_text(font, Vector2(20, y + 13), ROOT_COMMANDS[i], 13, Palette.AVENA if active or chosen else Palette.LILLA_GRIGIO)
	UiDraw.divider(self, 134, PANEL_Y + 8, PANEL_Y + 72)
	# elenco di abilità o oggetti
	var desc := ""
	var back: String = pending.get("back", "")
	if back in ["skills", "items"] and mode != "root":
		var ids := _list_ids()
		var showing_items := back == "items"
		for i in ids.size():
			var id: String = ids[i]
			var y := PANEL_Y + 6 + i * 18
			var label: String
			var cost := ""
			var usable := true
			if showing_items:
				var item: Dictionary = GameData.items()[id]
				label = item["name"]
				cost = "×%d" % int(state.inventory[id])
				draw_texture_rect_region(ITEMS_TEX, Rect2(146, y, 16, 16), Rect2(int(item["icona"]) * 24, 0, 24, 24))
			else:
				var action: Dictionary = state.actions[id]
				label = action["name"]
				usable = state.can_use(current, id)
				if int(action.get("linfa", 0)) > 0:
					cost = "%d linfa" % int(action["linfa"])
				if int(action.get("spore", 0)) > 0:
					cost = "%d spore" % int(action["spore"])
			if i == list_index:
				if mode != "target":
					UiDraw.selection(self, Rect2(144, y, 248, 17), _time)
				else:
					draw_rect(Rect2(144, y, 248, 17), Palette.PRUGNA_NOTTE)
				desc = GameData.items()[id]["desc"] if showing_items else state.actions[id]["desc"]
			var x := 166 if showing_items else 148
			_text(font, Vector2(x, y + 13), label, 13, Palette.AVENA if usable else Palette.PRUGNA_CHIARA)
			_text(font, Vector2(330, y + 13), cost, 11, Palette.RUGIADA if usable else Palette.PRUGNA_CHIARA)
	else:
		var hints := ["Un colpo semplice. Fa guadagnare 1 spora alla squadra.", "Le abilità di %s." % current.name,
			"Usa un oggetto dello zaino.", "Ti ripari: il prossimo colpo fa metà danno. Turno rapido."]
		desc = hints[root_index]
		_text(font, Vector2(148, PANEL_Y + 19), "Turno di %s" % current.name, 13, Palette.MIELE)
	UiDraw.divider(self, 400, PANEL_Y + 8, PANEL_Y + 72)
	if mode == "target":
		desc = "Scegli il bersaglio con le frecce, Invio per confermare, Esc per tornare."
	UiFont.draw_multiline(self, Vector2(412, PANEL_Y + 20), desc, 220, 12, Palette.LILLA_GRIGIO)


## Etichetta di uno stato: la difesa abbassata (Rosicchiare) si legge "Difesa-".
func _status_label(c: Combatant, status: String) -> String:
	if status == "difesa" and int(c.statuses.get("difesa", {}).get("valore", 0)) < 0:
		return "Difesa-"
	return STATUS_LABELS.get(status, status)


## I guardiani sono disegnati più grandi.
func _scale_of(c: Combatant) -> int:
	return SCALE + 1 if c.rank != "" else SCALE


func _draw_frame(c: Combatant, top_left: Vector2, scale: int, frame: int, tint: Color) -> void:
	var tex: Texture2D = textures[c.sprite_path]
	var region: Rect2
	if c.side == Combatant.Side.HEROES:
		region = Rect2(frame * SPRITE, 3 * SPRITE, SPRITE, SPRITE) # riga "destra": guardano i nemici
	else:
		region = Rect2(frame * SPRITE, 0, SPRITE, SPRITE)
	# schiacciamento: stessa base, più largo e basso (o più stretto e alto); a pixel interi
	var size := Vector2(SPRITE, SPRITE) * scale
	var sq: float = clampf(squash.get(c, 0.0), -0.2, 0.2)
	var squashed := Vector2(roundf(size.x * (1.0 + sq)), roundf(size.y * (1.0 - sq)))
	var corner := top_left + Vector2((size.x - squashed.x) / 2.0, size.y - squashed.y)
	draw_texture_rect_region(tex, Rect2(corner.round(), squashed), region, tint)


## Barra con la parte appena persa che resta visibile per un attimo in corallo.
func _draw_bar(r: Rect2, ratio: float, shown_ratio: float, color: Color) -> void:
	draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	draw_rect(r, Palette.PRUGNA)
	if shown_ratio > ratio:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(shown_ratio, 0.0, 1.0), r.size.y)), Palette.CORALLO)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(minf(ratio, shown_ratio), 0.0, 1.0), r.size.y)), color)


func _text(font: Font, pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f: Array = UiFont.pick(size)
	draw_string_outline(f[0], pos.round(), text, align, width, f[1], 4, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, pos, text, size, color, align, width)
