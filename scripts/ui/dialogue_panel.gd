class_name DialoguePanel
extends Control
## Riquadro dei dialoghi in basso: ritratto di chi parla, nome e battuta.
## Il testo si scrive lettera per lettera (veloce); Invio, Spazio o Esc lo mostrano tutto,
## poi passano alla battuta dopo. Le battute sono coppie [chi parla, testo].

signal finished
## Una battuta nuova comincia (serve alle scene: chi deve camminare, cammina).
signal line_started(index: int)

## I caratteri al secondo vengono dalle opzioni (Options.characters_per_second).

const SIZE := 24
## Ritratti di chi non è un eroe della squadra.
const PORTRAITS := {"Nonna Morchella": "res://art/characters/morchella.png"}

var lines: Array = []
var index := 0
var _textures := {}
var _time := 0.0
## Caratteri già scritti della battuta corrente.
var _typed := 0.0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(new_lines: Array) -> void:
	if new_lines.is_empty():
		finished.emit()
		return
	lines = new_lines
	index = 0
	_typed = 0.0
	visible = true
	line_started.emit(0)
	queue_redraw()


## Vero se la battuta corrente è scritta tutta.
func line_complete() -> bool:
	return index >= lines.size() or _typed >= String(lines[index][1]).length()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_typed += delta * Options.characters_per_second()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		next()
		get_viewport().set_input_as_handled()


## Invio: se la battuta si sta ancora scrivendo la mostra tutta, altrimenti passa alla dopo.
func next() -> void:
	if not line_complete():
		_typed = String(lines[index][1]).length()
		queue_redraw()
		return
	index += 1
	_typed = 0.0
	if index >= lines.size():
		visible = false
		finished.emit()
	else:
		line_started.emit(index)
	queue_redraw()


func _portrait(speaker: String) -> Texture2D:
	if not _textures.has(speaker):
		var path := ""
		var shown := Lang.t(speaker)
		for name in PORTRAITS:
			if Lang.t(name) == shown:
				path = PORTRAITS[name]
		for who in GameData.combatants()["enemies"].values() + GameData.villagers().values() + GameData.combatants()["heroes"].values():
			if who["name"] == shown:
				path = who["sprite"]
		_textures[speaker] = load(path) if path != "" else null
	return _textures[speaker]


func _draw() -> void:
	if not visible or index >= lines.size():
		return
	var font := UiFont.text()
	var speaker: String = lines[index][0]
	var text: String = lines[index][1]
	var box := Rect2(16, 250, 608, 98)
	UiDraw.panel(self, box, "", false)
	var frame := Rect2(28, 262, 74, 74)
	draw_rect(frame, Palette.MUSCHIO_SCURO)
	for k in 6:  # erba dietro il ritratto
		draw_rect(Rect2(frame.position.x + 4 + k * 12, frame.end.y - 6 - (k % 3) * 2, 2, 6 + (k % 3) * 2), Palette.MUSCHIO)
	draw_rect(frame, Palette.CORTECCIA, false, 2.0)
	draw_rect(frame.grow(-2), Palette.PRUGNA_NOTTE, false, 1.0)
	var tex := _portrait(speaker)
	if tex != null:
		var bob := roundf(sin(_time * 4.0))
		draw_texture_rect_region(tex, Rect2(frame.position + Vector2(1, 1 + bob), Vector2(SIZE, SIZE) * 3), Rect2(0, 0, SIZE, SIZE))
	UiDraw.title_tab(self, Vector2(108, 240), speaker)
	UiFont.draw_typed(self, Vector2(116, 286), text, 494, 17, Palette.AVENA, int(_typed))
	if not line_complete():
		return
	var blink := Palette.LILLA_GRIGIO
	blink.a = 0.5 + 0.5 * sin(_time * 6.0)
	if index < lines.size() - 1:
		UiDraw.arrow(self, Vector2(603, 336), Vector2i.DOWN, blink)
	else:
		draw_rect(Rect2(600, 333, 6, 6), blink)
