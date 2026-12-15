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
	var font := UiFont.text()
	UiDraw.veil(self)
	UiDraw.panel(self, Rect2(40, 30, 560, 300), "Zaino")
	if _ids.is_empty():
		UiFont.draw(self, Vector2(56, 90), "Lo zaino è vuoto: cerca oggetti nei piani.", 14, Palette.LILLA_GRIGIO)
	for i in _ids.size():
		var item: Dictionary = GameData.items()[_ids[i]]
		var y := 70 + i * 30
		if i == _index:
			UiDraw.selection(self, Rect2(50, y - 2, 290, 28))
		draw_texture_rect_region(ITEMS_TEX, Rect2(56, y, ICON, ICON), Rect2(int(item["icona"]) * ICON, 0, ICON, ICON))
		var color := Palette.AVENA if item.get("fuori_battaglia", false) else Palette.TOPINA
		UiFont.draw(self, Vector2(88, y + 17), item["name"], 14, color, HORIZONTAL_ALIGNMENT_LEFT, 200)
		UiFont.draw(self, Vector2(300, y + 17), "×%d" % int(GameState.inventory[_ids[i]]), 14, Palette.AVENA)
	if not _ids.is_empty():
		var item: Dictionary = GameData.items()[_ids[_index]]
		UiFont.draw_multiline(self, Vector2(360, 80), item["desc"], 220, 14, Palette.LILLA_GRIGIO)
	# squadra
	for i in _party.size():
		var c := _party[i]
		var y := 190 + i * 34
		if _choosing_target and i == _target_index:
			UiDraw.selection(self, Rect2(352, y - 4, 236, 30))
		UiFont.draw(self, Vector2(360, y + 12), c.name, 14, Palette.AVENA)
		UiFont.draw(self, Vector2(450, y + 9), "PV %d/%d  L %d/%d" % [c.hp, c.max_hp, c.linfa, c.max_linfa], 11, Palette.LILLA_GRIGIO)
		UiDraw.bar(self, Rect2(450, y + 14, 64, 3), float(c.hp) / c.max_hp, Palette.GERMOGLIO if c.hp * 3 > c.max_hp else Palette.CORALLO)
		UiDraw.bar(self, Rect2(520, y + 14, 50, 3), float(c.linfa) / maxi(1, c.max_linfa), Palette.RUGIADA)
	if _choosing_target:
		UiDraw.hints(self, Vector2(56, 318), [["↑/↓", "su chi lo usi?"], ["Invio", "conferma"], ["Esc", "indietro"]])
	else:
		UiDraw.hints(self, Vector2(56, 318), [["↑/↓", "scegli"], ["Invio", "usa"], ["I", "chiudi"]])
	if _note != "":
		UiFont.draw(self, Vector2(360, 300), _note, 12, Palette.GERMOGLIO, HORIZONTAL_ALIGNMENT_LEFT, 230)
