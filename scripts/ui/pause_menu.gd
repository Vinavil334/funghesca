class_name PauseMenu
extends Control
## Menu di pausa (Esc quando non è aperto nient'altro): riprendi, schermo intero, torna al
## titolo, esci. Al villaggio la partita si salva prima di uscire; in spedizione no (si riparte
## dall'ultimo ritorno al villaggio) e il menu lo dice.

const TITLE_SCENE := "res://scenes/title.tscn"

## Vero al villaggio: lì si salva.
var in_village := true
var _index := 0
var _time := 0.0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_index = 0
	visible = true
	queue_redraw()


func _items() -> Array[String]:
	var fullscreen: bool = WindowKeys.is_fullscreen()
	return ["Riprendi", "Schermo intero: %s" % ("sì" if fullscreen else "no"), "Torna al titolo", "Esci dal gioco"]


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var count := _items().size()
	if event.is_action_pressed("ui_cancel"):
		visible = false
	elif event.is_action_pressed("ui_down"):
		_index = (_index + 1) % count
	elif event.is_action_pressed("ui_up"):
		_index = (_index - 1 + count) % count
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_choose(_index)
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(i: int) -> void:
	match i:
		0:
			visible = false
		1:
			WindowKeys.toggle_fullscreen()
		2:
			if in_village:
				GameState.save_game()
			get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		3:
			if in_village:
				GameState.save_game()
			get_tree().quit()


func _draw() -> void:
	UiDraw.veil(self)
	var r := Rect2(200, 92, 240, 176)
	UiDraw.panel(self, r, "Pausa")
	var items := _items()
	for i in items.size():
		var y := 124 + i * 26
		if i == _index:
			UiDraw.selection(self, Rect2(216, y - 2, 208, 22), _time)
		UiFont.draw(self, Vector2(228, y + 14), items[i], 13, Palette.AVENA if i == _index else Palette.LILLA_GRIGIO)
	var note := "La partita è salvata qui al villaggio." if in_village else "La spedizione in corso non si salva: si riparte dall'ultimo ritorno al villaggio."
	UiFont.draw_multiline(self, Vector2(216, 240), note, 210, 11, Palette.TOPINA)
