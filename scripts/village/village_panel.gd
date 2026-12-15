class_name VillagePanel
extends Control
## Pannelli dei luoghi del villaggio:
## - "bottega": compra oggetti con le ghiande (Invio compra, Esc chiude);
## - "anello": squadra, livelli, punti Nutrienti e abilità (Q/E = eroe, T = in squadra o al villaggio,
##   sinistra/destra = colonna, su/giù = riga; Invio = spendi un punto o equipaggia/togli un'abilità,
##   R = ridistribuisci i punti);
## - "partenza": scelta del dungeon tra quelli aperti (su/giù), Invio parte, Esc resta;
## - "micelio": il Nodo del Micelio con le missioni (su/giù), Invio accetta o consegna.

signal depart_requested(dungeon_id: String)
signal party_changed

const ICON := 24
const ITEMS_TEX := preload("res://art/items/items.png")
const STAT_NAMES := {"vigore": "Vigore (PV)", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello (difesa)", "spora": "Spora (stati, cure)", "ifa": "Ifa (velocità)"}

var place := ""
var _index := 0
var _hero_index := 0
## Anello: 0 = colonna delle statistiche, 1 = colonna delle abilità.
var _column := 0
var _skill_index := 0
var _note := ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open(which: String) -> void:
	place = which
	_index = 0
	_hero_index = 0
	_column = 0
	_skill_index = 0
	_note = ""
	visible = true
	queue_redraw()


func _shop_ids() -> Array:
	var ids := []
	for id in GameData.items():
		if String(id).begins_with("_"):
			continue
		var item: Dictionary = GameData.items()[id]
		var gate := String(item.get("richiede_missione", ""))
		if item.has("prezzo") and (gate == "" or Missions.delivered(GameState.missions, gate)):
			ids.append(id)
	ids.sort()
	return ids


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var up := event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("ui_down")
	var accept := event.is_action_pressed("ui_accept")
	if event.is_action_pressed("ui_cancel"):
		visible = false
	elif place == "bottega":
		var ids := _shop_ids()
		if up or down:
			_index = (_index + (1 if down else -1) + ids.size()) % ids.size()
		elif accept:
			_buy(ids[_index])
		else:
			return
	elif place == "anello":
		if not _ring_input(event, up, down, accept):
			return
	elif place == "micelio":
		var board := Missions.board(GameState.missions, GameState.completed)
		if board.is_empty():
			return
		if up or down:
			_index = (_index + (1 if down else -1) + board.size()) % board.size()
		elif accept:
			var m: Dictionary = board[_index]
			if Missions.status(GameState.missions, m["id"]) == Missions.DONE:
				_note = GameState.deliver_mission(m["id"])
			elif Missions.status(GameState.missions, m["id"]) == "":
				_note = Missions.accept(GameState.missions, m["id"])
			else:
				_note = "Già in corso: %s" % Missions.progress_text(m, GameState.missions)
			_index = clampi(_index, 0, maxi(0, Missions.board(GameState.missions, GameState.completed).size() - 1))
		else:
			return
	elif place == "partenza":
		var ids := GameState.available_dungeons()
		if up or down:
			_index = (_index + (1 if down else -1) + ids.size()) % ids.size()
		elif accept:
			visible = false
			depart_requested.emit(ids[_index])
		else:
			return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _ring_input(event: InputEvent, up: bool, down: bool, accept: bool) -> bool:
	var party: Array = GameState.recruited
	var id: String = party[_hero_index]
	var data: Dictionary = GameData.combatants()["heroes"][id]
	var progress := GameState.hero_progress(id)
	var skills: Array = data["abilita"].keys()
	var key := event as InputEventKey
	var pressed := key != null and key.pressed and not key.echo
	if pressed and key.physical_keycode in [KEY_Q, KEY_E]:
		_hero_index = (_hero_index + (1 if key.physical_keycode == KEY_E else party.size() - 1)) % party.size()
		_skill_index = 0
		_note = ""
	elif pressed and key.physical_keycode == KEY_T:
		_note = GameState.toggle_party(id)
		party_changed.emit()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_column = 1 - _column
	elif up or down:
		var step := 1 if down else -1
		if _column == 0:
			_index = (_index + step + Progression.STATS.size()) % Progression.STATS.size()
		else:
			_skill_index = (_skill_index + step + skills.size()) % skills.size()
	elif accept and _column == 0:
		if Progression.spend_point(progress, Progression.STATS[_index]):
			_note = "Punto speso."
		else:
			_note = "Non ci sono punti Nutrienti da spendere."
	elif accept:
		var skill: String = skills[_skill_index]
		_note = "%s: %s" % [GameData.actions()[skill]["name"], Progression.toggle_equip(data, progress, skill)]
	elif pressed and key.physical_keycode == KEY_R:
		Progression.refund(progress)
		_note = "Punti ridistribuiti: spendili di nuovo come preferisci."
	else:
		return false
	return true


func _buy(id: String) -> void:
	var item: Dictionary = GameData.items()[id]
	var price := int(item["prezzo"])
	if GameState.ghiande < price:
		_note = "Non hai abbastanza ghiande."
		return
	GameState.ghiande -= price
	GameState.add_item(id)
	_note = "Comprato: %s." % item["name"]


func _draw() -> void:
	if not visible:
		return
	var font := ThemeDB.fallback_font
	var veil := Palette.INCHIOSTRO_PROFONDO
	veil.a = 0.7
	draw_rect(Rect2(0, 0, 640, 360), veil)
	var r := Rect2(40, 30, 560, 300)
	draw_rect(r, Palette.INCHIOSTRO)
	draw_rect(r, Palette.PRUGNA, false, 2.0)
	match place:
		"bottega":
			_draw_shop(font)
		"anello":
			_draw_ring(font)
		"partenza":
			_draw_depart(font)
		"micelio":
			_draw_board(font)
	if _note != "":
		_text(font, Vector2(56, 308), _note, 12, Palette.GERMOGLIO)


func _draw_shop(font: Font) -> void:
	_text(font, Vector2(56, 56), "Bottega", 18, Palette.MIELE)
	_text(font, Vector2(400, 56), "Ghiande: %d" % GameState.ghiande, 14, Palette.AVENA)
	var ids := _shop_ids()
	for i in ids.size():
		var item: Dictionary = GameData.items()[ids[i]]
		var y := 72 + i * 30
		if i == _index:
			draw_rect(Rect2(50, y - 2, 300, 28), Palette.PRUGNA)
		draw_texture_rect_region(ITEMS_TEX, Rect2(56, y, ICON, ICON), Rect2(int(item["icona"]) * ICON, 0, ICON, ICON))
		var affordable := GameState.ghiande >= int(item["prezzo"])
		_text(font, Vector2(88, y + 17), item["name"], 14, Palette.AVENA if affordable else Palette.PRUGNA_CHIARA)
		_text(font, Vector2(270, y + 17), "%d gh." % int(item["prezzo"]), 13, Palette.MIELE if affordable else Palette.PRUGNA_CHIARA)
		_text(font, Vector2(320, y + 17), "×%d" % int(GameState.inventory.get(ids[i], 0)), 11, Palette.TOPINA)
	var desc: String = GameData.items()[ids[_index]]["desc"]
	draw_multiline_string(font, Vector2(372, 90), desc, HORIZONTAL_ALIGNMENT_LEFT, 210, 13, -1, Palette.LILLA_GRIGIO)
	_text(font, Vector2(56, 318), "Invio: compra   Esc: esci", 11, Palette.TOPINA)


func _draw_ring(font: Font) -> void:
	_text(font, Vector2(56, 56), "Anello delle fate", 18, Palette.MIELE)
	var party: Array = GameState.recruited
	var id: String = party[_hero_index]
	var data: Dictionary = GameData.combatants()["heroes"][id]
	var progress := GameState.hero_progress(id)
	var level := int(progress["level"])
	for i in party.size():
		var name: String = GameData.combatants()["heroes"][party[i]]["name"]
		var x := 214 + i * 96
		if i == _hero_index:
			draw_rect(Rect2(x - 4, 40, 92, 22), Palette.PRUGNA)
		var in_party: bool = party[i] in GameState.party_ids()
		_text(font, Vector2(x, 56), ("● " if in_party else "○ ") + name, 11 if name.length() > 10 else 13, Palette.AVENA if in_party else Palette.TOPINA)
	_text(font, Vector2(56, 82), "Livello %d   ·   esperienza %d/%d" % [level, int(progress["xp"]), Progression.xp_to_next(level)], 13, Palette.LILLA_GRIGIO)
	_text(font, Vector2(56, 100), "Punti Nutrienti: %d" % int(progress["nutrienti"]), 13, Palette.ROSA_PALLIDO if int(progress["nutrienti"]) > 0 else Palette.TOPINA)
	# statistiche
	for i in Progression.STATS.size():
		var stat: String = Progression.STATS[i]
		var y := 112 + i * 26
		if _column == 0 and i == _index:
			draw_rect(Rect2(50, y - 1, 266, 24), Palette.PRUGNA)
		_text(font, Vector2(58, y + 16), STAT_NAMES[stat], 13, Palette.AVENA)
		_text(font, Vector2(186, y + 16), str(Progression.stat_value(data, progress, stat)), 14, Palette.AVENA)
		var spent := int(progress["bonus"].get(stat, 0))
		if spent > 0:
			_text(font, Vector2(214, y + 16), "+%d" % spent, 11, Palette.GERMOGLIO)
		_text(font, Vector2(246, y + 16), "+%d/punto" % int(Progression.POINT_VALUE[stat]), 10, Palette.TOPINA)
	# abilità
	var actions := GameData.actions()
	var table: Dictionary = data["abilita"]
	var skills: Array = table.keys()
	var equipped := Progression.equipped(data, progress)
	draw_rect(Rect2(326, 76, 2, 184), Palette.PRUGNA)
	_text(font, Vector2(340, 96), "Abilità in battaglia: %d su %d" % [equipped.size(), Progression.MAX_EQUIPPED], 13, Palette.MIELE)
	for i in skills.size():
		var skill: String = skills[i]
		var y := 112 + i * 24
		var known := int(table[skill]) <= level
		if _column == 1 and i == _skill_index:
			draw_rect(Rect2(334, y - 1, 258, 22), Palette.PRUGNA)
		var mark := "●" if skill in equipped else ("○" if known else "")
		_text(font, Vector2(342, y + 15), mark, 12, Palette.GERMOGLIO)
		_text(font, Vector2(358, y + 15), actions[skill]["name"], 13, Palette.AVENA if known else Palette.PRUGNA_CHIARA)
		var cost := "Lv %d" % int(table[skill])
		if known:
			cost = "%d spore" % int(actions[skill]["spore"]) if actions[skill].has("spore") else "%d linfa" % int(actions[skill].get("linfa", 0))
		_text(font, Vector2(522, y + 15), cost, 11, Palette.RUGIADA if known else Palette.PRUGNA_CHIARA)
	# descrizione della riga scelta
	var desc := ""
	if _column == 1:
		var skill: String = skills[_skill_index]
		desc = actions[skill]["desc"]
		if int(table[skill]) > level:
			desc = "Si impara al livello %d. %s" % [int(table[skill]), desc]
	else:
		desc = {"vigore": "Punti vita.", "linfa": "Energia per le abilità personali.", "forza": "Danno di Attacca e delle abilità fisiche.",
			"cappello": "Difesa: riduce i colpi ricevuti.", "spora": "Danno delle abilità di spore; rinforza veleno, cure, difese e rallentamenti.",
			"ifa": "Velocità: più è alta, più spesso tocca a te."}[Progression.STATS[_index]]
	draw_multiline_string(font, Vector2(56, 276), desc, HORIZONTAL_ALIGNMENT_LEFT, 530, 12, -1, Palette.LILLA_GRIGIO)
	_text(font, Vector2(56, 322), "Q/E: eroe   T: in squadra (max %d)   Sinistra/destra: colonna   Invio: spendi o equipaggia   R: ridistribuisci   Esc: esci" % int(GameData.combatants().get("max_squadra", 3)), 9, Palette.TOPINA)


func _draw_depart(font: Font) -> void:
	_text(font, Vector2(56, 56), "Spedizioni", 18, Palette.MIELE)
	var ids := GameState.available_dungeons()
	_index = clampi(_index, 0, ids.size() - 1)
	for i in ids.size():
		var d: Dictionary = GameData.dungeons()[ids[i]]
		var y := 74 + i * 30
		if i == _index:
			draw_rect(Rect2(50, y - 2, 200, 26), Palette.PRUGNA)
		_text(font, Vector2(58, y + 16), d["name"], 14, Palette.AVENA)
		if GameState.completed.has(ids[i]):
			_text(font, Vector2(214, y + 16), "✓", 13, Palette.GERMOGLIO)
	var locked := GameData.dungeon_ids().size() - ids.size()
	if locked > 0:
		_text(font, Vector2(58, 74 + ids.size() * 30 + 16), "%d ancora nascost%s..." % [locked, "o" if locked == 1 else "i"], 11, Palette.TOPINA)
	var dungeon: Dictionary = GameData.dungeons()[ids[_index]]
	draw_rect(Rect2(262, 70, 2, 200), Palette.PRUGNA)
	draw_multiline_string(font, Vector2(278, 88), String(dungeon.get("descrizione", "")), HORIZONTAL_ALIGNMENT_LEFT, 300, 13, -1, Palette.AVENA)
	var names := PackedStringArray(dungeon["nemici"].keys().map(func(e: String) -> String: return GameData.combatants()["enemies"][e]["name"]))
	var lines := [
		"%d piani · nemici dal livello %d al %d" % [int(dungeon["piani"]), Progression.enemy_level(dungeon, 1), Progression.enemy_level(dungeon, int(dungeon["piani"]))],
		"Ci vivono: %s." % ", ".join(names),
		"Premio in fondo: %d ghiande." % int(dungeon["premio"]),
		"Squadra: %s." % ", ".join(PackedStringArray(GameState.party_ids().map(func(h: String) -> String: return GameData.combatants()["heroes"][h]["name"]))),
	]
	var y := 150
	for line in lines:
		draw_multiline_string(font, Vector2(278, y), line, HORIZONTAL_ALIGNMENT_LEFT, 300, 12, -1, Palette.LILLA_GRIGIO)
		y += 34 if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > 300 else 20
	_text(font, Vector2(56, 300), "Se la squadra si ritira perdi metà delle ghiande trovate e metà dello zaino.", 11, Palette.TOPINA)
	_text(font, Vector2(56, 318), "Su/giù: scegli   Invio: parti   Esc: resta al villaggio", 11, Palette.TOPINA)


func _draw_board(font: Font) -> void:
	_text(font, Vector2(56, 56), "Nodo del Micelio", 18, Palette.MIELE)
	_text(font, Vector2(330, 56), "Missioni in corso: %d/%d" % [Missions.count_active(GameState.missions), Missions.max_active()], 12, Palette.LILLA_GRIGIO)
	var board := Missions.board(GameState.missions, GameState.completed)
	if board.is_empty():
		draw_multiline_string(font, Vector2(56, 100), "Il Micelio tace, per ora. Tornate dopo la prossima spedizione: qualcuno avrà bisogno di voi.", HORIZONTAL_ALIGNMENT_LEFT, 520, 13, -1, Palette.LILLA_GRIGIO)
		return
	_index = clampi(_index, 0, board.size() - 1)
	for i in mini(board.size(), 8):
		var m: Dictionary = board[i]
		var y := 70 + i * 26
		if i == _index:
			draw_rect(Rect2(50, y - 2, 232, 23), Palette.PRUGNA)
		var st := Missions.status(GameState.missions, m["id"])
		var tag_color := Palette.GERMOGLIO if st == Missions.DONE else (Palette.RUGIADA if st == Missions.ACTIVE else Palette.MIELE)
		draw_rect(Rect2(56, y + 5, 6, 6), tag_color)
		_text(font, Vector2(68, y + 14), m["titolo"], 12, Palette.AVENA)
	var sel: Dictionary = board[_index]
	draw_rect(Rect2(292, 70, 2, 214), Palette.PRUGNA)
	_text(font, Vector2(304, 86), "Da: %s" % sel["mittente"], 12, Palette.MIELE)
	draw_multiline_string(font, Vector2(304, 106), String(sel["testo"]), HORIZONTAL_ALIGNMENT_LEFT, 286, 12, -1, Palette.AVENA)
	var y := 200
	var where := Missions.where(sel)
	if where != "":
		_text(font, Vector2(304, y), "Dove: " + where, 11, Palette.LILLA_GRIGIO)
		y += 16
	_text(font, Vector2(304, y), "Stato: " + Missions.progress_text(sel, GameState.missions), 11, Palette.LILLA_GRIGIO)
	y += 16
	var prize: Dictionary = sel.get("premio", {})
	var parts := ["%d ghiande" % int(prize.get("ghiande", 0))]
	for item_id in prize.get("oggetti", {}):
		parts.append("%s ×%d" % [GameData.items()[item_id]["name"], int(prize["oggetti"][item_id])])
	if sel.get("sblocca", {}).has("dungeon"):
		parts.append("una strada nuova")
	if sel.get("sblocca", {}).has("abitante"):
		parts.append("un nuovo vicino")
	draw_multiline_string(font, Vector2(304, y + 4), "Premio: " + ", ".join(PackedStringArray(parts)), HORIZONTAL_ALIGNMENT_LEFT, 286, 11, -1, Palette.LILLA_GRIGIO)
	var hint := "Invio: accetta"
	match Missions.status(GameState.missions, sel["id"]):
		Missions.DONE:
			hint = "Invio: consegna"
		Missions.ACTIVE:
			hint = "In corso"
	_text(font, Vector2(56, 318), "Su/giù: scegli   %s   Esc: esci" % hint, 11, Palette.TOPINA)


func _text(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
