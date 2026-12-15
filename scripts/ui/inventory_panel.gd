class_name InventoryPanel
extends Control
## Zaino sulla mappa: elenco degli oggetti con descrizione; quelli curativi si usano
## su un membro della squadra. I o Tab per aprire, su/giù per scegliere, Invio per usare,
## Esc (o di nuovo I) per chiudere.

signal escape_requested

const ICON := 24
## Vero nel villaggio: lì il Seme di ritorno non serve.
var in_village := false
const ITEMS_TEX := preload("res://art/items/items.png")

var _ids: Array[String] = []
var _index := 0
var _choosing_target := false
var _target_index := 0
var _party: Array[Combatant] = []
var _note := ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_refresh()
	_index = 0
	_choosing_target = false
	_note = ""
	visible = true
	queue_redraw()


func _refresh() -> void:
	_ids.clear()
	for id in GameState.inventory:
		_ids.append(id)
	_ids.sort()
	_party = GameState.build_party()
	_index = clampi(_index, 0, maxi(0, _ids.size() - 1))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_TAB]
	if event.is_action_pressed("ui_cancel") or close_key:
		if _choosing_target:
			_choosing_target = false
		else:
			visible = false
	elif event.is_action_pressed("ui_down"):
		if _choosing_target:
			_target_index = (_target_index + 1) % _party.size()
		elif not _ids.is_empty():
			_index = (_index + 1) % _ids.size()
	elif event.is_action_pressed("ui_up"):
		if _choosing_target:
			_target_index = (_target_index - 1 + _party.size()) % _party.size()
		elif not _ids.is_empty():
			_index = (_index - 1 + _ids.size()) % _ids.size()
	elif event.is_action_pressed("ui_accept") and not _ids.is_empty():
		var item: Dictionary = GameData.items()[_ids[_index]]
		if not _choosing_target:
			if item.get("effetti", {}).has("fuga"):
				if in_village:
					_note = "Sei già al villaggio."
				else:
					GameState.inventory[_ids[_index]] = int(GameState.inventory[_ids[_index]]) - 1
					if GameState.inventory[_ids[_index]] <= 0:
						GameState.inventory.erase(_ids[_index])
					visible = false
					escape_requested.emit()
			elif item.get("fuori_battaglia", false):
				_choosing_target = true
				_target_index = 0
			else:
				_note = "Questo si usa solo in battaglia."
		else:
			_use(_ids[_index], _party[_target_index])
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _use(item_id: String, target: Combatant) -> void:
	var item: Dictionary = GameData.items()[item_id]
	BattleState.apply_item_outside(item, target)
	GameState.store_party(_party, false)
	GameState.inventory[item_id] = int(GameState.inventory[item_id]) - 1
	if GameState.inventory[item_id] <= 0:
		GameState.inventory.erase(item_id)
	_note = "%s: %s usato." % [target.name, item["name"]]
	_choosing_target = false
	_refresh()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var veil := Palette.INCHIOSTRO_PROFONDO
	veil.a = 0.75
	draw_rect(Rect2(0, 0, 640, 360), veil)
	var panel := Rect2(40, 30, 560, 300)
	draw_rect(panel, Palette.INCHIOSTRO)
	draw_rect(panel, Palette.PRUGNA, false, 2.0)
	draw_string(font, Vector2(56, 56), "Zaino", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.MIELE)
	if _ids.is_empty():
		draw_string(font, Vector2(56, 90), "Lo zaino è vuoto: cerca oggetti nei piani.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.LILLA_GRIGIO)
	for i in _ids.size():
		var item: Dictionary = GameData.items()[_ids[i]]
		var y := 70 + i * 30
		if i == _index:
			draw_rect(Rect2(50, y - 2, 290, 28), Palette.PRUGNA)
		draw_texture_rect_region(ITEMS_TEX, Rect2(56, y, ICON, ICON), Rect2(int(item["icona"]) * ICON, 0, ICON, ICON))
		var color := Palette.AVENA if item.get("fuori_battaglia", false) else Palette.TOPINA
		draw_string(font, Vector2(88, y + 17), item["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 14, color)
		draw_string(font, Vector2(300, y + 17), "×%d" % int(GameState.inventory[_ids[i]]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AVENA)
	if not _ids.is_empty():
		var item: Dictionary = GameData.items()[_ids[_index]]
		draw_multiline_string(font, Vector2(360, 80), item["desc"], HORIZONTAL_ALIGNMENT_LEFT, 220, 14, -1, Palette.LILLA_GRIGIO)
	# squadra
	for i in _party.size():
		var c := _party[i]
		var y := 190 + i * 34
		if _choosing_target and i == _target_index:
			draw_rect(Rect2(352, y - 4, 236, 30), Palette.PRUGNA)
		draw_string(font, Vector2(360, y + 12), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AVENA)
		draw_string(font, Vector2(450, y + 12), "PV %d/%d  L %d/%d" % [c.hp, c.max_hp, c.linfa, c.max_linfa], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.LILLA_GRIGIO)
	var hint := "Su chi lo usi? Invio per confermare, Esc per tornare" if _choosing_target else "Invio: usa   Esc o I: chiudi"
	draw_string(font, Vector2(56, 318), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.TOPINA)
	if _note != "":
		draw_string(font, Vector2(360, 300), _note, HORIZONTAL_ALIGNMENT_LEFT, 230, 12, Palette.GERMOGLIO)
