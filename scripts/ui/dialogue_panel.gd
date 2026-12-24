class_name DialoguePanel
extends Control
## I dialoghi in basso: un foglio cucito a un ramo con la battuta scritta a inchiostro, il ritratto di
## chi parla in una fetta di ceppo e il suo nome su una tavoletta inchiodata al ramo.
## Il testo si scrive lettera per lettera (veloce); Invio, Spazio o Esc lo mostrano tutto,
## poi passano alla battuta dopo. Le battute sono [chi parla, testo] o [chi parla, testo, espressione]:
## l'espressione (felice, arrabbiato, preoccupato, sorpreso) sceglie il ritratto in <sprite>_volti.png
## (tools/mushroom_sprites.py) e il segno nel fumettino accanto al ritratto.

signal finished
## Una battuta nuova comincia (serve alle scene: chi deve camminare, cammina).
signal line_started(index: int)

## I caratteri al secondo vengono dalle opzioni (Options.characters_per_second).

const SIZE := 24
const SHEET := preload("res://art/ui/dialogo.png")
const FRAME := preload("res://art/ui/ceppo.png")
## Dove stanno sullo schermo il foglio, la fetta di ceppo e l'inizio del testo.
const SHEET_AT := Vector2(8, 232)
const FRAME_AT := Vector2(12, 240)
const TEXT_AT := Vector2(118, 279)
const TEXT_WIDTH := 484.0
const LINE_HEIGHT := 20.0
## Ritratti di chi non è un eroe della squadra.
const PORTRAITS := {"Nonna Morchella": "res://art/characters/morchella.png", "Gambasecca": "res://art/characters/gambasecca.png"}

var lines: Array = []
var index := 0
var _textures := {}
var _time := 0.0
## Caratteri già scritti della battuta corrente.
var _typed := 0.0
## Secondi dall'inizio della battuta corrente (per i segni delle espressioni).
var _line_time := 0.0
## Secondi da quando il dialogo è cominciato.
var _open_time := 0.0
## Colonne di <sprite>_volti.png.
const EXPRESSIONS := ["normale", "felice", "arrabbiato", "preoccupato", "sorpreso"]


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
	_line_time = 0.0
	_open_time = 0.0
	visible = true
	line_started.emit(0)
	queue_redraw()


## Vero se la battuta corrente è scritta tutta.
func line_complete() -> bool:
	return index >= lines.size() or _typed >= String(lines[index][1]).length()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_line_time += delta
		_open_time += delta
		_typed += delta * Options.characters_per_second()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		Sound.play("dialogo")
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
	_line_time = 0.0
	if index >= lines.size():
		visible = false
		finished.emit()
	else:
		line_started.emit(index)
	queue_redraw()


## Chi parla nella battuta corrente ("" a dialogo finito).
func speaker() -> String:
	return String(lines[index][0]) if visible and index < lines.size() else ""


func line_time() -> float:
	return _line_time


## L'espressione della battuta corrente ("normale" se non c'è).
func expression() -> String:
	if index >= lines.size() or (lines[index] as Array).size() < 3:
		return "normale"
	var expr := String(lines[index][2])
	return expr if expr in EXPRESSIONS else "normale"


## I volti di chi parla (<sprite>_volti.png, una colonna per espressione) o null.
func _faces(speaker: String) -> Texture2D:
	var key := speaker + "#volti"
	if not _textures.has(key):
		var tex := _portrait(speaker)
		var path := tex.resource_path.replace(".png", "_volti.png") if tex != null else ""
		_textures[key] = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _textures[key]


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
	var speaker: String = lines[index][0]
	var text: String = lines[index][1]
	# il foglio sale di qualche pixel quando il dialogo comincia
	var rise := Vector2(0, roundf(pow(1.0 - clampf(_open_time / 0.18, 0.0, 1.0), 2.0) * 28.0))
	draw_texture_rect(SHEET, Rect2(SHEET_AT + rise, SHEET.get_size() * 2), false)
	draw_texture_rect(FRAME, Rect2(FRAME_AT + rise, FRAME.get_size() * 2), false)
	var expr := expression()
	_draw_portrait(speaker, expr, FRAME_AT + rise)
	UiDraw.emote(self, FRAME_AT + rise + Vector2(74, -10), expr, _time, _line_time)
	var plank := Rect2(Vector2(118, SHEET_AT.y + 2) + rise, Vector2(UiFont.width(speaker, 20) + 34, 30))
	UiDraw.patch(self, "tavoletta", plank)
	UiFont.draw(self, plank.position + Vector2(17, 20), speaker, 20, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, plank.position + Vector2(17, 19), speaker, 20, Palette.BIGLIETTO)
	UiFont.draw_typed(self, TEXT_AT + rise, text, TEXT_WIDTH, 17, Palette.HUMUS, int(_typed), LINE_HEIGHT)
	if not line_complete():
		return
	# finita la battuta: una foglia che dondola se ce n'è un'altra, un puntino d'inchiostro se è l'ultima
	if index < lines.size() - 1:
		UiDraw.symbol(self, 0, Vector2(530 + roundf(sin(_time * 5.0) * 2.0), 322), Color.WHITE, 2)
	else:
		draw_rect(Rect2(536, 328 + roundf(sin(_time * 5.0)), 4, 4), Palette.CORTECCIA)


## Il ritratto dentro la fetta di ceppo, col gesto dell'espressione.
func _draw_portrait(speaker: String, expr: String, frame: Vector2) -> void:
	var tex := _portrait(speaker)
	if tex == null:
		return
	var offset := Vector2(12, 12 + roundf(sin(_time * 4.0)))
	match expr:
		"felice":  # saltella
			offset.y = 12 - roundf(absf(sin(_time * 7.0)) * 3.0)
		"arrabbiato":  # trema
			offset.x = 12 + (1 if int(_time * 30.0) % 2 == 0 else -1)
		"sorpreso":  # un balzo all'inizio della battuta
			offset.y = 12 - roundf(maxf(0.0, 1.0 - _line_time * 4.0) * 6.0)
	var faces := _faces(speaker)
	var column := EXPRESSIONS.find(expr) if faces != null else 0
	draw_texture_rect_region(faces if faces != null else tex, Rect2(frame + offset, Vector2(SIZE, SIZE) * 3), Rect2(column * SIZE, 0, SIZE, SIZE))
