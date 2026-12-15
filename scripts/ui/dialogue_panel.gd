class_name DialoguePanel
extends Control
## Riquadro dei dialoghi in basso: ritratto di chi parla, nome e battuta.
## Invio, Spazio o Esc per andare avanti. Le battute sono coppie [chi parla, testo].

signal finished

const SIZE := 24
## Ritratti di chi non è un eroe della squadra.
const PORTRAITS := {"Nonna Morchella": "res://art/characters/morchella.png"}

var lines: Array = []
var index := 0
var _textures := {}
var _time := 0.0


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
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		next()
		get_viewport().set_input_as_handled()


func next() -> void:
	index += 1
	if index >= lines.size():
		visible = false
		finished.emit()
	queue_redraw()


func _portrait(speaker: String) -> Texture2D:
	if not _textures.has(speaker):
		var path: String = PORTRAITS.get(speaker, "")
		for who in GameData.combatants()["enemies"].values() + GameData.villagers().values() + GameData.combatants()["heroes"].values():
			if who["name"] == speaker:
				path = who["sprite"]
		_textures[speaker] = load(path) if path != "" else null
	return _textures[speaker]


func _draw() -> void:
	if not visible or index >= lines.size():
		return
	var font := ThemeDB.fallback_font
	var speaker: String = lines[index][0]
	var text: String = lines[index][1]
	var box := Rect2(16, 250, 608, 98)
	draw_rect(box.grow(2), Palette.PRUGNA_NOTTE)
	draw_rect(box, Palette.INCHIOSTRO)
	draw_rect(box, Palette.PRUGNA, false, 2.0)
	var frame := Rect2(28, 262, 74, 74)
	draw_rect(frame, Palette.MUSCHIO_SCURO)
	draw_rect(frame, Palette.PRUGNA_CHIARA, false, 1.0)
	var tex := _portrait(speaker)
	if tex != null:
		var bob := roundf(sin(_time * 4.0))
		draw_texture_rect_region(tex, Rect2(frame.position + Vector2(1, 1 + bob), Vector2(SIZE, SIZE) * 3), Rect2(0, 0, SIZE, SIZE))
	draw_string(font, Vector2(116, 276), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.MIELE)
	draw_multiline_string(font, Vector2(116, 298), text, HORIZONTAL_ALIGNMENT_LEFT, 494, 13, -1, Palette.AVENA)
	var hint := "▼" if index < lines.size() - 1 else "■"
	var blink := Palette.LILLA_GRIGIO
	blink.a = 0.5 + 0.5 * sin(_time * 6.0)
	draw_string(font, Vector2(600, 340), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, blink)
