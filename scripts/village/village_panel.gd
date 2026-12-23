class_name VillagePanel
extends Control
## Pannelli dei luoghi del villaggio:
## - "bottega": compra oggetti con le ghiande (Invio compra, Esc chiude);
## - "anello": squadra, livelli, punti Nutrienti e abilità (Q/E = eroe, T = in squadra o al villaggio,
##   sinistra/destra = colonna, su/giù = riga; Invio = spendi un punto o equipaggia/togli un'abilità,
##   R = ridistribuisci i punti, M = apre il Micelio delle abilità per sbloccarne di nuove);
## - "partenza": scelta del dungeon tra quelli aperti (su/giù), Invio parte, Esc resta;
## - "micelio": il Nodo del Micelio con le missioni (su/giù), Invio accetta o consegna;
## - "cantiere": le migliorie di Mastro Coprino (su/giù), Invio costruisce con ghiande e ambra.

signal depart_requested(dungeon_id: String)
signal party_changed
## Mastro Coprino ha finito una miglioria: il villaggio la mostra subito.
signal upgrade_built(id: String)

const ICON := 24
const ITEMS_TEX := preload("res://art/items/items.png")
const GEAR_TEX := preload("res://art/items/gear.png")
const UPGRADES_TEX := preload("res://art/village/migliorie.png")
const STAT_NAMES := {"vigore": "Vigore (PV)", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello (difesa)", "spora": "Spora (stati, cure)", "ifa": "Ifa (velocità)"}

var place := ""
var _index := 0
var _hero_index := 0
## Anello: 0 = colonna delle statistiche, 1 = abilità, 2 = equipaggiamento.
var _column := 0
var _gear_index := 0
## Sprite degli eroi già caricati (per il pozzo).
var _faces_cache := {}
var _skill_index := 0
var _note := ""
var _time := 0.0
var _textures := {}
var _micelio: MicelioPanel


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_micelio = MicelioPanel.new()
	add_child(_micelio)
	_micelio.closed.connect(_on_micelio_closed)


func _on_micelio_closed() -> void:
	_skill_index = 0
	_note = ""
	queue_redraw()


func open(which: String) -> void:
	place = which
	_index = 0
	_hero_index = 0
	_column = 0
	_skill_index = 0
	_note = ""
	visible = true
	queue_redraw()


## Quello che vende la Bottega: prima gli oggetti dello zaino, poi l'equipaggiamento.
## Ogni voce è {"id", "gear": bool}.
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
	var entries := []
	for id in ids:
		entries.append({"id": id, "gear": false})
	for id in Equipment.shop_ids(GameState.completed, GameState.gear):
		entries.append({"id": id, "gear": true})
	return entries


## I dati di una voce della Bottega (oggetto o pezzo di equipaggiamento).
func _shop_entry(entry: Dictionary) -> Dictionary:
	return Equipment.piece(entry["id"]) if entry["gear"] else GameData.items()[entry["id"]]


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _micelio.visible:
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
	elif place == "cantiere":
		var all := GameState.available_upgrades()
		if up or down:
			_index = (_index + (1 if down else -1) + all.size()) % all.size()
		elif accept:
			var id := String(all[_index]["id"])
			match Upgrades.blocker(GameState.upgrades, id, GameState.ghiande, GameState.ambra):
				"":
					GameState.build_upgrade(id)
					visible = false
					get_viewport().set_input_as_handled()
					upgrade_built.emit(id)
					return
				"costruita":
					_note = "Questa è già fatta. Guardate fuori!"
				"richiede":
					_note = Lang.t("Prima serve: %s.") % Upgrades.info(String(all[_index]["richiede"]))["name"]
				"ghiande":
					_note = "Non bastano le ghiande."
				_:
					_note = "Serve più ambra: cercatela dietro le porte di resina."
		else:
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
				_note = Lang.t("Già in corso: %s") % Missions.progress_text(m, GameState.missions)
			_index = clampi(_index, 0, maxi(0, Missions.board(GameState.missions, GameState.completed).size() - 1))
		else:
			return
	elif place == "partenza":
		var ids := GameState.available_dungeons()
		var side := -1 if event.is_action_pressed("ui_left") else (1 if event.is_action_pressed("ui_right") else 0)
		if up or down:
			_index = (_index + (1 if down else -1) + ids.size()) % ids.size()
		elif side != 0 and Endless.is_endless(GameData.dungeons()[ids[_index]]):
			# nel pozzo si scende da soli: sinistra/destra sceglie chi
			var heroes: Array = GameState.recruited
			var at := heroes.find(GameState.endless_hero_id())
			GameState.endless_hero = String(heroes[(at + side + heroes.size()) % heroes.size()])
		elif accept:
			# l'input va segnato prima: partendo si cambia scena e il pannello esce dall'albero
			visible = false
			get_viewport().set_input_as_handled()
			depart_requested.emit.call_deferred(ids[_index])
			return
		else:
			return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _ring_input(event: InputEvent, up: bool, down: bool, accept: bool) -> bool:
	var party: Array = GameState.recruited
	var id: String = party[_hero_index]
	var data: Dictionary = GameData.combatants()["heroes"][id]
	var progress := GameState.hero_progress(id)
	var skills: Array = Progression.learned(data, progress)
	if event.is_action_pressed("eroe_prec") or event.is_action_pressed("eroe_succ"):
		_hero_index = (_hero_index + (1 if event.is_action_pressed("eroe_succ") else party.size() - 1)) % party.size()
		_skill_index = 0
		_note = ""
	elif event.is_action_pressed("micelio"):
		_micelio.open(_hero_index)
	elif event.is_action_pressed("scegli_squadra"):
		_note = GameState.toggle_party(id)
		party_changed.emit()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_column = (_column + (1 if event.is_action_pressed("ui_right") else 2)) % 3
	elif up or down:
		var step := 1 if down else -1
		if _column == 0:
			_index = (_index + step + Progression.STATS.size()) % Progression.STATS.size()
		elif _column == 2:
			_gear_index = (_gear_index + step + Equipment.SLOTS.size()) % Equipment.SLOTS.size()
		else:
			_skill_index = (_skill_index + step + skills.size()) % skills.size()
	elif accept and _column == 0:
		if Progression.spend_point(progress, Progression.STATS[_index]):
			_note = "Punto speso."
		else:
			_note = "Non ci sono punti Nutrienti da spendere."
	elif accept and _column == 2:
		var slot: String = Equipment.SLOTS[_gear_index]
		var piece := Equipment.cycle(GameState.gear, GameState.progress, progress, slot)
		_note = "%s: %s" % [Lang.t(Equipment.SLOT_NAMES[slot]), Equipment.piece(piece)["name"] if piece != "" else Lang.t("niente")]
	elif accept:
		var skill: String = skills[_skill_index]
		_note = "%s: %s" % [GameData.actions()[skill]["name"], Progression.toggle_equip(data, progress, skill)]
	elif event.is_action_pressed("ridistribuisci"):
		Progression.refund(progress)
		_note = "Punti ridistribuiti: spendili di nuovo come preferisci."
	else:
		return false
	return true


func _buy(entry: Dictionary) -> void:
	var item := _shop_entry(entry)
	var price := Upgrades.price(GameState.upgrades, int(item["prezzo"]))
	if GameState.ghiande < price:
		_note = "Non hai abbastanza ghiande."
		return
	GameState.ghiande -= price
	if entry["gear"]:
		GameState.add_gear(entry["id"])
		_index = clampi(_index, 0, _shop_ids().size() - 1)
		_note = Lang.t("Comprato: %s. Si indossa all'Anello delle fate.") % item["name"]
		return
	GameState.add_item(entry["id"])
	_note = Lang.t("Comprato: %s.") % item["name"]


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var font := UiFont.text()
	UiDraw.veil(self)
	var titles := {"bottega": "Bottega di Zia Vescia", "anello": "Anello delle fate", "partenza": "Spedizioni", "micelio": "Nodo del Micelio", "cantiere": "I progetti di Mastro Coprino"}
	UiDraw.panel(self, Rect2(28, 26, 584, 314), titles.get(place, ""))
	match place:
		"bottega":
			_draw_shop(font)
		"anello":
			_draw_ring(font)
		"partenza":
			_draw_depart(font)
		"micelio":
			_draw_board(font)
		"cantiere":
			_draw_works(font)
	if _note != "":
		_text(font, Vector2(46, 304), _note, 12, Palette.GERMOGLIO)


## Ghiande in alto a destra, con la ghianda disegnata.
func _draw_acorns(font: Font) -> void:
	var text := "%d" % GameState.ghiande
	var w := UiFont.width(text, 14)
	var x := 588 - w
	draw_texture_rect_region(ITEMS_TEX, Rect2(x - 22, 34, 20, 20), Rect2(5 * ICON, 0, ICON, ICON))
	_text(font, Vector2(x, 49), text, 14, Palette.MIELE)


## Una goccia d'ambra disegnata (non c'è un'icona: l'ambra non sta nello zaino).
static func draw_amber(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_rect(Rect2(at + Vector2(1, 0), Vector2(5, 9)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(0, 2), Vector2(7, 6)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(2, 1), Vector2(3, 7)), Palette.MIELE_SCURO)
	ci.draw_rect(Rect2(at + Vector2(1, 3), Vector2(5, 4)), Palette.MIELE_SCURO)
	ci.draw_rect(Rect2(at + Vector2(4, 4), Vector2(2, 3)), Palette.AMBRA)
	ci.draw_rect(Rect2(at + Vector2(2, 2), Vector2(1, 2)), Palette.LUCCIOLA)


## I progetti di Coprino: a sinistra l'elenco con i costi, a destra il disegno e cosa cambia.
func _draw_works(font: Font) -> void:
	_draw_acorns(font)
	var amber := "%d" % GameState.ambra
	var aw := UiFont.width(amber, 14)
	var acorn_w := UiFont.width("%d" % GameState.ghiande, 14)
	draw_amber(self, Vector2(588 - acorn_w - 36 - aw - 12, 39))
	_text(font, Vector2(588 - acorn_w - 36 - aw, 49), amber, 14, Palette.MIELE_SCURO)
	var all := GameState.available_upgrades()
	var first := _scroll_from(_index, WORK_ROWS, all.size())
	_scroll_arrows(first, WORK_ROWS, all.size())
	for row in mini(WORK_ROWS, all.size()):
		var i := first + row
		var u: Dictionary = all[i]
		var id := String(u["id"])
		var y := 60 + row * 38
		if i == _index:
			UiDraw.selection(self, Rect2(44, y - 2, 312, 36), _time)
		var why := Upgrades.blocker(GameState.upgrades, id, GameState.ghiande, GameState.ambra)
		var done := why == "costruita"
		_text(font, Vector2(56, y + 14), u["name"], 13, Palette.AVENA if why == "" or done else Palette.LILLA_GRIGIO)
		if done:
			UiDraw.check(self, Vector2(334, y + 10), Palette.GERMOGLIO)
			_text(font, Vector2(56, y + 30), "Costruita", 11, Palette.GERMOGLIO)
			continue
		if why == "richiede":
			_text(font, Vector2(56, y + 30), Lang.t("dopo: %s") % Upgrades.info(String(u["richiede"]))["name"], 11, Palette.TOPINA)
			continue
		var cost: Dictionary = u["costo"]
		var gh := int(cost.get("ghiande", 0))
		var am := int(cost.get("ambra", 0))
		_text(font, Vector2(56, y + 30), Lang.t("%d gh.") % gh, 11, Palette.MIELE if GameState.ghiande >= gh else Palette.PRUGNA_CHIARA)
		draw_amber(self, Vector2(112, y + 21))
		_text(font, Vector2(124, y + 30), "%d" % am, 11, Palette.MIELE_SCURO if GameState.ambra >= am else Palette.PRUGNA_CHIARA)
	UiDraw.divider(self, 368, 58, 290)
	var sel: Dictionary = all[_index]
	# il disegno su un foglio, come un progetto
	var sheet := Rect2(384, 62, 104, 104)
	UiDraw.paper(self, sheet)
	draw_texture_rect_region(UPGRADES_TEX, Rect2(sheet.position + Vector2(4, 2), Vector2(96, 96)), Rect2(Upgrades.all().find(sel) * 48, 0, 48, 48),
			Color(1, 1, 1, 1.0 if GameState.upgrades.has(String(sel["id"])) else 0.55))
	UiFont.draw(self, Vector2(384, 188), sel["name"], 15, Palette.MIELE, HORIZONTAL_ALIGNMENT_LEFT, 214)
	UiFont.draw_multiline(self, Vector2(384, 206), sel["descrizione"], 214, 11, Palette.LILLA_GRIGIO, 6)
	UiDraw.hints(self, Vector2(46, 326), [["Invio", "costruisci"], ["Esc", "esci"]])


const SHOP_ROWS := 8
const WORK_ROWS := 6
const DUNGEON_ROWS := 9


## Da quale riga si comincia a disegnare un elenco di `count` voci che ne mostra `rows`: quella
## scelta si vede sempre, con quella dopo.
static func _scroll_from(index: int, rows: int, count: int) -> int:
	return clampi(index - rows + 2, 0, maxi(0, count - rows))


## Le frecce sopra e sotto un elenco che continua.
func _scroll_arrows(first: int, rows: int, count: int) -> void:
	if first > 0:
		UiDraw.arrow(self, Vector2(200, 52), Vector2i.UP, Palette.TOPINA)
	if first + rows < count:
		UiDraw.arrow(self, Vector2(200, 290), Vector2i.DOWN, Palette.TOPINA)


func _draw_shop(font: Font) -> void:
	_draw_acorns(font)
	var ids := _shop_ids()
	var first := _scroll_from(_index, SHOP_ROWS, ids.size())
	_scroll_arrows(first, SHOP_ROWS, ids.size())
	for row in mini(SHOP_ROWS, ids.size()):
		var i := first + row
		var entry: Dictionary = ids[i]
		var item := _shop_entry(entry)
		var y := 58 + row * 28
		if i == _index:
			UiDraw.selection(self, Rect2(44, y - 2, 312, 26), _time)
		draw_texture_rect_region(GEAR_TEX if entry["gear"] else ITEMS_TEX, Rect2(52, y, ICON, ICON), Rect2(int(item["icona"]) * ICON, 0, ICON, ICON))
		var affordable := GameState.ghiande >= Upgrades.price(GameState.upgrades, int(item["prezzo"]))
		_text(font, Vector2(84, y + 16), item["name"], 13, Palette.AVENA if affordable else Palette.PRUGNA_CHIARA)
		_text(font, Vector2(250, y + 16), Lang.t("%d gh.") % Upgrades.price(GameState.upgrades, int(item["prezzo"])), 12, Palette.MIELE if affordable else Palette.PRUGNA_CHIARA)
		if entry["gear"]:
			_text(font, Vector2(310, y + 16), Lang.t(Equipment.SLOT_NAMES[String(item["posto"])]).left(4) + ".", 10, Palette.TOPINA)
		else:
			_text(font, Vector2(310, y + 16), "x%d" % int(GameState.inventory.get(entry["id"], 0)), 11, Palette.TOPINA)
	UiDraw.divider(self, 368, 58, 290)
	var sel_entry: Dictionary = ids[_index]
	var sel := _shop_entry(sel_entry)
	draw_texture_rect_region(GEAR_TEX if sel_entry["gear"] else ITEMS_TEX, Rect2(384, 58, ICON * 2, ICON * 2), Rect2(int(sel["icona"]) * ICON, 0, ICON, ICON))
	UiFont.draw(self, Vector2(440, 88), sel["name"], 20, Palette.MIELE, HORIZONTAL_ALIGNMENT_LEFT, 160)
	var y_desc := 124
	if sel_entry["gear"]:
		_text(font, Vector2(440, 106), Equipment.SLOT_NAMES[String(sel["posto"])], 11, Palette.TOPINA)
		UiFont.draw_multiline(self, Vector2(384, 124), Equipment.describe(sel_entry["id"]), 210, 12, Palette.GERMOGLIO)
		y_desc = 160
	UiFont.draw_multiline(self, Vector2(384, y_desc), sel["desc"], 210, 12, Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(46, 326), [["Invio", "compra"], ["Esc", "esci"]])


func _draw_ring(font: Font) -> void:
	var party: Array = GameState.recruited
	var id: String = party[_hero_index]
	var data: Dictionary = GameData.combatants()["heroes"][id]
	var progress := GameState.hero_progress(id)
	var level := int(progress["level"])
	# eroi: ritratti in fila, la squadra con il cerchietto pieno
	var slot_w := 78 if party.size() <= 5 else 390 / party.size()
	for i in party.size():
		var hero: Dictionary = GameData.combatants()["heroes"][party[i]]
		var x := 208 + i * slot_w
		var in_party: bool = party[i] in GameState.party_ids()
		if i == _hero_index:
			draw_rect(Rect2(x - 2, 30, slot_w - 2, 26), Palette.PRUGNA)
			draw_rect(Rect2(x - 2, 55, slot_w - 2, 1), Palette.MIELE)
		if not _textures.has(hero["sprite"]):
			_textures[hero["sprite"]] = load(hero["sprite"])
		draw_texture_rect_region(_textures[hero["sprite"]], Rect2(x, 32, 24, 24), Rect2(0, 0, 24, 24), Color.WHITE if in_party else Color(1, 1, 1, 0.45))
		var name: String = hero["name"]
		_text(font, Vector2(x + 25, 48), UiFont.clip(name, 10, slot_w - 28), 10, Palette.AVENA if in_party else Palette.TOPINA)
	UiFont.draw(self, Vector2(46, 80), Lang.t("%s · livello %d") % [data["name"], level], 20, Palette.MIELE)
	UiDraw.bar(self, Rect2(46, 88, 150, 4), float(progress["xp"]) / Progression.xp_to_next(level), Palette.RUGIADA)
	_text(font, Vector2(202, 93), Lang.t("esp. %d/%d") % [int(progress["xp"]), Progression.xp_to_next(level)], 10, Palette.TOPINA)
	var points := int(progress["nutrienti"])
	_text(font, Vector2(46, 110), Lang.t("Punti Nutrienti: %d") % points, 12, Palette.ROSA_PALLIDO if points > 0 else Palette.TOPINA)
	# statistiche
	for i in Progression.STATS.size():
		var stat: String = Progression.STATS[i]
		var y := 118 + i * 22
		if _column == 0 and i == _index:
			UiDraw.selection(self, Rect2(44, y - 1, 270, 21), _time)
		_text(font, Vector2(52, y + 14), STAT_NAMES[stat], 12, Palette.AVENA)
		_text(font, Vector2(184, y + 14), str(Progression.stat_value(data, progress, stat)), 13, Palette.AVENA)
		var spent := int(progress["bonus"].get(stat, 0))
		if spent > 0:
			_text(font, Vector2(212, y + 14), "+%d" % spent, 11, Palette.GERMOGLIO)
		_text(font, Vector2(244, y + 14), Lang.t("+%d/punto") % int(Progression.POINT_VALUE[stat]), 10, Palette.TOPINA)
	if _column == 2:
		_draw_gear(font, progress)
		return
	# abilità
	var actions := GameData.actions()
	var skills: Array = Progression.learned(data, progress)
	_skill_index = clampi(_skill_index, 0, maxi(0, skills.size() - 1))
	var free := Progression.micelio_free(data, progress)
	var equipped := Progression.equipped(data, progress)
	UiDraw.divider(self, 324, 66, 262)
	_text(font, Vector2(336, 80), Lang.t("In battaglia: %d su %d") % [equipped.size(), Progression.MAX_EQUIPPED], 12, Palette.MIELE)
	_text(font, Vector2(506, 80), Lang.t("Micelio: %d punti") % free, 11, Palette.ROSA_PALLIDO if free > 0 else Palette.TOPINA)
	var row_h := mini(20, 160 / maxi(1, skills.size()))
	for i in skills.size():
		var skill: String = skills[i]
		var y := 88 + i * row_h
		var known := true
		if _column == 1 and i == _skill_index:
			UiDraw.selection(self, Rect2(332, y - 1, 266, row_h - 1), _time)
		if skill in equipped:
			draw_rect(Rect2(338, y + 5, 7, 7), Palette.GERMOGLIO)
		elif known:
			draw_rect(Rect2(338, y + 5, 7, 7), Palette.GERMOGLIO, false, 1.0)
		var name: String = actions[skill]["name"]
		var name_color := Palette.AVENA if known else Palette.PRUGNA_CHIARA
		_text(font, Vector2(352, y + 13), name, 12, name_color)
		if actions[skill].has("esplorazione"):
			UiDraw.sparkle(self, Vector2(358 + UiFont.width(name, 12), y + 8), name_color)
		var cost := ""
		if known:
			cost = Lang.t("%d spore") % int(actions[skill]["spore"]) if actions[skill].has("spore") else Lang.t("%d linfa") % int(actions[skill].get("linfa", 0))
		_text(font, Vector2(534, y + 13), cost, 10, Palette.RUGIADA if known else Palette.PRUGNA_CHIARA)
	# descrizione della riga scelta
	var desc := ""
	if _column == 1 and not skills.is_empty():
		var skill: String = skills[_skill_index]
		desc = actions[skill]["desc"]
		if actions[skill].has("desc_esplorazione"):
			desc += " " + String(actions[skill]["desc_esplorazione"])
	else:
		desc = {"vigore": "Punti vita.", "linfa": "Energia per le abilità personali, anche quelle da usare sulla mappa.", "forza": "Danno di Attacca e delle abilità fisiche.",
			"cappello": "Difesa: riduce i colpi ricevuti.", "spora": "Danno delle abilità di spore; rinforza veleno, cure, difese e rallentamenti.",
			"ifa": "Velocità: più è alta, più spesso tocca a te."}[Progression.STATS[_index]]
	draw_rect(Rect2(40, 268, 560, 1), Palette.PRUGNA)
	UiFont.draw_multiline(self, Vector2(46, 286), desc, 548, 12, Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(46, 326), [["Q/E", "eroe"], ["T", "squadra"], ["←/→", "colonna"], ["Invio", "scegli"], [Options.key("micelio"), "Micelio"], ["R", "ridai Nutrienti"], ["Esc", "esci"]], 9)


## Anello, terza colonna: i tre posti dell'equipaggiamento. Invio passa al pezzo dopo.
func _draw_gear(font: Font, progress: Dictionary) -> void:
	UiDraw.divider(self, 324, 66, 262)
	_text(font, Vector2(336, 80), "Equipaggiamento", 12, Palette.MIELE)
	var owned := 0
	for id in GameState.gear:
		owned += Equipment.free_count(GameState.gear, GameState.progress, id)
	_text(font, Vector2(506, 80), Lang.t("Liberi: %d") % owned, 11, Palette.TOPINA)
	var worn := Equipment.worn(progress)
	for i in Equipment.SLOTS.size():
		var slot: String = Equipment.SLOTS[i]
		var y := 90 + i * 56
		if i == _gear_index:
			UiDraw.selection(self, Rect2(332, y - 1, 266, 52), _time)
		_text(font, Vector2(340, y + 12), Equipment.SLOT_NAMES[slot], 10, Palette.TOPINA)
		var id := String(worn.get(slot, ""))
		var choices := Equipment.options(GameState.gear, GameState.progress, progress, slot).size() - 1
		if id == "":
			draw_rect(Rect2(342, y + 18, 24, 24), Palette.PRUGNA, false, 1.0)
			_text(font, Vector2(376, y + 34), Lang.t("niente"), 12, Palette.PRUGNA_CHIARA)
		else:
			var piece := Equipment.piece(id)
			draw_texture_rect_region(GEAR_TEX, Rect2(342, y + 18, ICON, ICON), Rect2(int(piece["icona"]) * ICON, 0, ICON, ICON))
			_text(font, Vector2(376, y + 30), piece["name"], 12, Palette.AVENA)
			_text(font, Vector2(376, y + 45), Equipment.describe(id), 10, Palette.GERMOGLIO)
		var others := choices - (0 if id == "" else 1)
		if others > 0:
			_text(font, Vector2(540, y + 12), Lang.t("altri %d") % others, 10, Palette.RUGIADA)
	var slot_now: String = Equipment.SLOTS[_gear_index]
	var current := String(worn.get(slot_now, ""))
	var desc := Lang.t("Invio cambia pezzo. Copricapi, amuleti e radici si comprano alla Bottega o li lasciano i guardiani.")
	if current != "":
		desc = String(Equipment.piece(current)["desc"])
	draw_rect(Rect2(40, 268, 560, 1), Palette.PRUGNA)
	UiFont.draw_multiline(self, Vector2(46, 286), desc, 548, 12, Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(46, 326), [["Q/E", "eroe"], ["T", "squadra"], ["←/→", "colonna"], ["Invio", "cambia"], [Options.key("micelio"), "Micelio"], ["R", "ridai Nutrienti"], ["Esc", "esci"]], 9)


func _draw_depart(font: Font) -> void:
	var ids := GameState.available_dungeons()
	_index = clampi(_index, 0, ids.size() - 1)
	var first := _scroll_from(_index, DUNGEON_ROWS, ids.size())
	_scroll_arrows(first, DUNGEON_ROWS, ids.size())
	var shown := mini(DUNGEON_ROWS, ids.size())
	for row in shown:
		var i := first + row
		var d: Dictionary = GameData.dungeons()[ids[i]]
		var y := 58 + row * 25
		if i == _index:
			UiDraw.selection(self, Rect2(44, y - 2, 212, 24), _time)
		_text(font, Vector2(52, y + 14), d["name"], 13, Palette.AVENA)
		if GameState.completed.has(ids[i]):
			UiDraw.check(self, Vector2(236, y + 12), Palette.GERMOGLIO)
	var locked := GameData.dungeon_ids().size() - ids.size()
	if locked > 0 and shown == ids.size():
		_text(font, Vector2(52, 58 + shown * 25 + 14), (Lang.t("1 ancora nascosto...") if locked == 1 else Lang.t("%d ancora nascosti...") % locked), 11, Palette.TOPINA)
	var dungeon: Dictionary = GameData.dungeons()[ids[_index]]
	UiDraw.divider(self, 266, 58, 290)
	UiFont.draw(self, Vector2(280, 72), dungeon["name"], 20, Palette.MIELE, HORIZONTAL_ALIGNMENT_LEFT, 310)
	UiFont.draw_multiline(self, Vector2(280, 92), String(dungeon.get("descrizione", "")), 310, 12, Palette.AVENA)
	if Endless.is_endless(dungeon):
		_draw_endless(dungeon)
		return
	var names := PackedStringArray(dungeon["nemici"].keys().map(func(e: String) -> String: return GameData.combatants()["enemies"][e]["name"]))
	var lines := [
		Lang.t("%d piani · nemici dal livello %d al %d%s") % [int(dungeon["piani"]), Progression.enemy_level(dungeon, 1), Progression.enemy_level(dungeon, int(dungeon["piani"])), (" · " + Lang.t("buio")) if dungeon.get("buio", false) else ""],
		Lang.t("Ci vivono: %s.") % ", ".join(names),
		Lang.t("Premio in fondo: %d ghiande.") % int(dungeon["premio"]),
		Lang.t("Squadra: %s.") % ", ".join(PackedStringArray(GameState.party_ids().map(func(h: String) -> String: return GameData.combatants()["heroes"][h]["name"]))),
	]
	var y := 156
	for line in lines:
		UiFont.draw_multiline(self, Vector2(280, y), line, 310, 12, Palette.LILLA_GRIGIO)
		y += 34 if UiFont.width(line, 12) > 310 else 18
	var risk := "Modalità facile: se la squadra si ritira non perdi niente." if BattleState.easy else "Se la squadra si ritira perdi metà delle ghiande trovate e metà dello zaino."
	_text(font, Vector2(46, 304), risk, 10, Palette.TOPINA)
	UiDraw.hints(self, Vector2(46, 326), [["↑/↓", "scegli"], ["Invio", "parti"], ["Esc", "resta al villaggio"]])


## Il Pozzo delle ife: chi scende (sinistra/destra), record e regole della discesa.
func _draw_endless(dungeon: Dictionary) -> void:
	var hero_id := GameState.endless_hero_id()
	var hero: Dictionary = GameData.combatants()["heroes"][hero_id]
	var box := Rect2(280, 160, 310, 40)
	draw_rect(box, Palette.INCHIOSTRO)
	draw_rect(box, Palette.PRUGNA, false, 1.0)
	if not _faces_cache.has(hero_id):
		_faces_cache[hero_id] = load(String(hero["sprite"]))
	draw_texture_rect_region(_faces_cache[hero_id], Rect2(box.position + Vector2(8, 8), Vector2(24, 24)), Rect2(0, 0, 24, 24))
	UiFont.draw(self, box.position + Vector2(40, 17), "Scende:", 11, Palette.TOPINA)
	UiFont.draw(self, box.position + Vector2(40, 33), hero["name"], 13, Palette.AVENA)
	if GameState.recruited.size() > 1:
		UiDraw.arrow(self, Vector2(box.end.x - 44, box.position.y + 20), Vector2i.LEFT, Palette.MIELE)
		UiDraw.arrow(self, Vector2(box.end.x - 16, box.position.y + 20), Vector2i.RIGHT, Palette.MIELE)
	var lines := [
		"Piani senza fine, e nemici sempre più forti.",
		"Ogni cinque piani cambia il bosco e un guardiano lascia un pezzo di equipaggiamento.",
		(Lang.t("Record: piano %d.") % GameState.endless_best) if GameState.endless_best > 0 else "Record: nessuno, per ora.",
	]
	var y := 218
	for line in lines:
		UiFont.draw_multiline(self, Vector2(280, y), line, 310, 12, Palette.LILLA_GRIGIO)
		y += 34 if UiFont.width(line, 12) > 310 else 18
	_text(UiFont.text(), Vector2(46, 304), "Nel pozzo la crescita non resta: si tengono solo le ghiande trovate.", 10, Palette.TOPINA)
	var pairs: Array = [["↑/↓", "scegli"]]
	if GameState.recruited.size() > 1:
		pairs.append(["←/→", "eroe"])
	pairs.append_array([["Invio", "parti"], ["Esc", "resta al villaggio"]])
	UiDraw.hints(self, Vector2(46, 326), pairs)


## La bacheca: bigliettini appuntati a sinistra, la lettera scelta a destra con il timbro.
func _draw_board(font: Font) -> void:
	_text(font, Vector2(430, 48), Lang.t("In corso: %d/%d") % [Missions.count_active(GameState.missions), Missions.max_active()], 12, Palette.LILLA_GRIGIO)
	var board := Missions.board(GameState.missions, GameState.completed)
	if board.is_empty():
		UiFont.draw_multiline(self, Vector2(52, 100), "Il Micelio tace, per ora. Tornate dopo la prossima spedizione: qualcuno avrà bisogno di voi.", 520, 13, Palette.LILLA_GRIGIO)
		return
	_index = clampi(_index, 0, board.size() - 1)
	var first := clampi(_index - 7, 0, maxi(0, board.size() - 8))
	for row in mini(board.size(), 8):
		var i := first + row
		var m: Dictionary = board[i]
		var y := 58 + row * 29
		var st := Missions.status(GameState.missions, m["id"])
		var pin_color := Palette.GERMOGLIO if st == Missions.DONE else (Palette.RUGIADA if st == Missions.ACTIVE else Palette.ROSA_CANINA)
		var note := Rect2(52 + (4 if i == _index else 0), y, 218, 24)
		UiDraw.paper(self, note, Palette.BIGLIETTO if i == _index else Palette.CORTECCIA_CHIARA)
		if i == _index:
			draw_rect(Rect2(note.position.x - 6, y + 4, 3, 16), Palette.MIELE)
		UiDraw.pin(self, note.position + Vector2(9, 12), pin_color)
		_text(font, Vector2(note.position.x + 18, y + 16), m["titolo"], 12, Palette.HUMUS)
	var sel: Dictionary = board[_index]
	var letter := Rect2(286, 58, 306, 236)
	UiDraw.paper(self, letter)
	for ly in range(int(letter.position.y) + 40, int(letter.end.y) - 8, 16):  # righe del foglio
		draw_rect(Rect2(letter.position.x + 10, ly, letter.size.x - 24, 1), Palette.CORTECCIA_CHIARA)
	UiFont.draw(self, letter.position + Vector2(12, 24), sel["titolo"], 20, Palette.HUMUS, HORIZONTAL_ALIGNMENT_LEFT, 280)
	UiFont.draw_multiline(self, letter.position + Vector2(12, 52), String(sel["testo"]), 282, 12, Palette.CORTECCIA, 16)
	var y := letter.position.y + 140
	var where := Missions.where(sel)
	if where != "":
		_text(font, Vector2(letter.position.x + 12, y), Lang.t("Dove: %s") % where, 12, Palette.HUMUS)
		y += 17
	if sel["tipo"] == "sconfiggi" and Missions.status(GameState.missions, sel["id"]) == Missions.ACTIVE:
		_text(font, Vector2(letter.position.x + 12, y), Lang.t("Avanzamento: %s") % Lang.t(Missions.progress_text(sel, GameState.missions)), 12, Palette.HUMUS)
		y += 17
	var prize: Dictionary = sel.get("premio", {})
	var parts := [Lang.t("%d ghiande") % int(prize.get("ghiande", 0))]
	for item_id in prize.get("oggetti", {}):
		parts.append("%s x%d" % [GameData.items()[item_id]["name"], int(prize["oggetti"][item_id])])
	if sel.get("sblocca", {}).has("dungeon"):
		parts.append(Lang.t("una strada nuova"))
	if sel.get("sblocca", {}).has("abitante"):
		parts.append(Lang.t("un nuovo vicino"))
	UiFont.draw_multiline(self, Vector2(letter.position.x + 12, y), Lang.t("Premio: %s") % ", ".join(PackedStringArray(parts)), 196, 12, Palette.HUMUS, 3)
	UiFont.draw(self, Vector2(letter.position.x + 12, letter.end.y - 12), "— " + String(sel["mittente"]), 16, Palette.CORTECCIA)
	var st := Missions.status(GameState.missions, sel["id"])
	var stamp: Array = {Missions.DONE: ["FATTA!", Palette.MUSCHIO], Missions.ACTIVE: ["IN CORSO", Palette.STAGNO]}.get(st, ["NUOVA", Palette.ROSA_CANINA])
	UiDraw.stamp(self, Vector2(letter.end.x - 52, letter.end.y - 22), stamp[0], stamp[1])
	var hint := ["Invio", "accetta"]
	match st:
		Missions.DONE:
			hint = ["Invio", "consegna"]
		Missions.ACTIVE:
			hint = ["", "in corso"]
	var pairs: Array = [["↑/↓", "scegli"]]
	if hint[0] != "":
		pairs.append(hint)
	pairs.append(["Esc", "esci"])
	UiDraw.hints(self, Vector2(46, 326), pairs)


func _text(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	UiFont.draw(self, pos, text, size, color)
