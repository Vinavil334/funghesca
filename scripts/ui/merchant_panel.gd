class_name MerchantPanel
extends Control
## La bisaccia di Gambasecca, la mercante che si incontra sui piani: come la Bottega, ma con poca
## merce e i prezzi da viaggio (FloorEvents.stock). Su/giù per scegliere, Invio compra, Esc chiude.

signal closed

const ICON := 24
const ITEMS_TEX := preload("res://art/items/items.png")
const FACE := preload("res://art/characters/gambasecca_volti.png")

var events: FloorEvents
var _index := 0
var _note := ""
var _time := 0.0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open(floor_events: FloorEvents) -> void:
	events = floor_events
	_index = 0
	_note = ""
	visible = true
	queue_redraw()


func _ids() -> Array:
	var ids := events.stock.keys()
	ids.sort()
	return ids


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var ids := _ids()
	if event.is_action_pressed("ui_cancel"):
		visible = false
		closed.emit()
	elif ids.is_empty():
		if event.is_action_pressed("ui_accept"):
			visible = false
			closed.emit()
		else:
			return
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_index = (_index + (1 if event.is_action_pressed("ui_down") else -1) + ids.size()) % ids.size()
	elif event.is_action_pressed("ui_accept"):
		_buy(ids[_index])
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _buy(id: String) -> void:
	var price := int(events.stock[id]["prezzo"])
	if GameState.ghiande < price:
		_note = "Non ti bastano le ghiande, cappellino."
		return
	if not events.buy(id):
		return
	GameState.ghiande -= price
	GameState.add_item(id)
	_note = Lang.t("Ecco a te: %s. Usalo bene!") % GameData.items()[id]["name"]
	_index = clampi(_index, 0, maxi(0, _ids().size() - 1))


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if not visible or events == null:
		return
	UiDraw.veil(self, 0.6)
	var r := Rect2(108, 60, 424, 236)
	UiDraw.panel(self, r, "La bisaccia di Gambasecca")
	# il ritratto, sull'erba come nei dialoghi
	var frame := Rect2(r.position.x + 16, r.position.y + 24, 64, 64)
	draw_rect(frame, Palette.MUSCHIO_SCURO)
	for k in 5:
		draw_rect(Rect2(frame.position.x + 4 + k * 12, frame.end.y - 6 - (k % 3) * 2, 2, 6 + (k % 3) * 2), Palette.MUSCHIO)
	var expr := 1 if _note != "" else 0
	draw_texture_rect_region(FACE, Rect2(frame.position + Vector2(8, 4), Vector2(48, 48)), Rect2(expr * ICON, 0, ICON, ICON))
	draw_rect(frame, Palette.CORTECCIA, false, 2.0)
	# le ghiande in alto a destra
	var text := "%d" % GameState.ghiande
	var w := UiFont.width(text, 14)
	draw_texture_rect_region(ITEMS_TEX, Rect2(r.end.x - 40 - w, r.position.y + 10, 20, 20), Rect2(5 * ICON, 0, ICON, ICON))
	UiFont.draw(self, Vector2(r.end.x - 18 - w, r.position.y + 25), text, 14, Palette.MIELE)
	var ids := _ids()
	var x := r.position.x + 96
	if ids.is_empty():
		UiFont.draw_multiline(self, Vector2(x, r.position.y + 50), "La bisaccia è vuota: hai comprato tutto.", 300, 12, Palette.LILLA_GRIGIO)
	for i in ids.size():
		var id: String = ids[i]
		var item: Dictionary = GameData.items()[id]
		var y := r.position.y + 32 + i * 28
		if i == _index:
			UiDraw.selection(self, Rect2(x - 6, y - 2, 312, 26), _time)
		draw_texture_rect_region(ITEMS_TEX, Rect2(x, y, ICON, ICON), Rect2(int(item["icona"]) * ICON, 0, ICON, ICON))
		var price := int(events.stock[id]["prezzo"])
		var ok := GameState.ghiande >= price
		UiFont.draw(self, Vector2(x + 32, y + 16), item["name"], 13, Palette.AVENA if ok else Palette.PRUGNA_CHIARA)
		UiFont.draw(self, Vector2(x + 190, y + 16), Lang.t("%d gh.") % price, 12, Palette.MIELE if ok else Palette.PRUGNA_CHIARA)
		UiFont.draw(self, Vector2(x + 250, y + 16), Lang.t("ne ha %d") % int(events.stock[id]["quanti"]), 10, Palette.TOPINA)
	if not ids.is_empty():
		var sel: Dictionary = GameData.items()[ids[clampi(_index, 0, ids.size() - 1)]]
		UiFont.draw_multiline(self, Vector2(r.position.x + 16, r.end.y - 46), sel["desc"], r.size.x - 32, 12, Palette.LILLA_GRIGIO, 2)
	if _note != "":
		UiFont.draw(self, Vector2(r.position.x + 16, r.end.y - 14), _note, 11, Palette.GERMOGLIO)
	UiDraw.hints(self, Vector2(r.position.x + 120, r.end.y + 16), [["Invio", "compra"], ["Esc", "esci"]])
