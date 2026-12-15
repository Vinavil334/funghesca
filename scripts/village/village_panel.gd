class_name VillagePanel
extends Control
## Pannelli dei luoghi del villaggio:
## - "bottega": compra oggetti con le ghiande (Invio compra, Esc chiude);
## - "anello": livelli e punti Nutrienti (sinistra/destra = eroe, su/giù = statistica,
##   Invio = spendi un punto, R = ridistribuisci tutto);
## - "partenza": conferma la spedizione (Invio parte, Esc resta).

signal depart_requested

const ICON := 24
const ITEMS_TEX := preload("res://art/items/items.png")
const STAT_NAMES := {"vigore": "Vigore (PV)", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello (difesa)", "ifa": "Ifa (velocità)"}

var place := ""
var _index := 0
var _hero_index := 0
var _note := ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open(which: String) -> void:
	place = which
	_index = 0
	_hero_index = 0
	_note = ""
	visible = true
	queue_redraw()


func _shop_ids() -> Array:
	var ids := []
	for id in GameData.items():
		if not id.begins_with("_") and GameData.items()[id].has("prezzo"):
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
		var party := GameState.party_ids()
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			_hero_index = (_hero_index + 1) % party.size()
		elif up or down:
			_index = (_index + (1 if down else -1) + Progression.STATS.size()) % Progression.STATS.size()
		elif accept:
			var progress := GameState.hero_progress(party[_hero_index])
			if Progression.spend_point(progress, Progression.STATS[_index]):
				_note = "Punto speso."
			else:
				_note = "Non ci sono punti Nutrienti da spendere."
		elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
			Progression.refund(GameState.hero_progress(party[_hero_index]))
			_note = "Punti ridistribuiti: spendili di nuovo come preferisci."
		else:
			return
	elif place == "partenza":
		if accept:
			visible = false
			depart_requested.emit()
		else:
			return
	get_viewport().set_input_as_handled()
	queue_redraw()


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
	if _note != "":
		_text(font, Vector2(56, 300), _note, 12, Palette.GERMOGLIO)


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
	var party := GameState.party_ids()
	var id: String = party[_hero_index]
	var data: Dictionary = GameData.combatants()["heroes"][id]
	var progress := GameState.hero_progress(id)
	for i in party.size():
		var name: String = GameData.combatants()["heroes"][party[i]]["name"]
		var x := 260 + i * 110
		if i == _hero_index:
			draw_rect(Rect2(x - 6, 40, 100, 22), Palette.PRUGNA)
		_text(font, Vector2(x, 56), name, 14, Palette.AVENA)
	_text(font, Vector2(56, 84), "Livello %d   ·   esperienza %d/%d" % [int(progress["level"]), int(progress["xp"]), Progression.xp_to_next(int(progress["level"]))], 13, Palette.LILLA_GRIGIO)
	_text(font, Vector2(56, 104), "Punti Nutrienti da spendere: %d" % int(progress["nutrienti"]), 14, Palette.ROSA_PALLIDO if int(progress["nutrienti"]) > 0 else Palette.TOPINA)
	for i in Progression.STATS.size():
		var stat: String = Progression.STATS[i]
		var y := 120 + i * 30
		if i == _index:
			draw_rect(Rect2(50, y - 2, 330, 26), Palette.PRUGNA)
		_text(font, Vector2(60, y + 16), STAT_NAMES[stat], 14, Palette.AVENA)
		_text(font, Vector2(240, y + 16), str(Progression.stat_value(data, progress, stat)), 14, Palette.AVENA)
		var spent := int(progress["bonus"].get(stat, 0))
		if spent > 0:
			_text(font, Vector2(280, y + 16), "+%d punti" % spent, 11, Palette.GERMOGLIO)
		_text(font, Vector2(400, y + 16), "+%d per punto" % int(Progression.POINT_VALUE[stat]), 11, Palette.TOPINA)
	_text(font, Vector2(56, 318), "Sinistra/destra: eroe   Invio: spendi un punto   R: ridistribuisci   Esc: esci", 11, Palette.TOPINA)


func _draw_depart(font: Font) -> void:
	var dungeon: Dictionary = GameData.dungeons()["lettiera"]
	_text(font, Vector2(56, 60), dungeon["name"], 20, Palette.MIELE)
	var lines := [
		"%d piani. Nemici: %s." % [int(dungeon["piani"]), ", ".join(PackedStringArray(dungeon["nemici"].map(func(e: String) -> String: return GameData.combatants()["enemies"][e]["name"])))],
		"In fondo all'ultimo piano c'è un premio di %d ghiande." % int(dungeon["premio"]),
		"Se la squadra si ritira perdi metà delle ghiande trovate e metà dello zaino.",
		"Un Seme di ritorno ti riporta qui con tutto lo zaino.",
	]
	for i in lines.size():
		_text(font, Vector2(56, 100 + i * 24), lines[i], 13, Palette.LILLA_GRIGIO)
	_text(font, Vector2(56, 230), "Partire?", 16, Palette.AVENA)
	_text(font, Vector2(56, 318), "Invio: parti   Esc: resta al villaggio", 11, Palette.TOPINA)


func _text(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
