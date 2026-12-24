class_name DialoguePanel
extends Control
## I dialoghi in basso: un foglio cucito a un ramo con la battuta scritta a inchiostro, il ritratto di
## chi parla in una fetta di ceppo e il suo nome su una tavoletta inchiodata al ramo.
## Il testo si scrive lettera per lettera (veloce); Invio, Spazio o Esc lo mostrano tutto,
## poi passano alla battuta dopo. Le battute sono [chi parla, testo] o [chi parla, testo, espressione]:
## l'espressione (felice, arrabbiato, preoccupato, sorpreso) sceglie il ritratto in <sprite>_volti.png
## (tools/mushroom_sprites.py) e il segno nel fumettino accanto al ritratto. Un quarto elemento è una
## condizione: se è falsa quando tocca a lei, la battuta si salta.
## Una battuta [chi risponde, {"scelta": id}] è una scelta (Choices): sul foglio la domanda e le
## risposte, su e giù per scorrerle, Invio per dirne una. Esc non sceglie.

signal finished
## Una battuta nuova comincia (serve alle scene: chi deve camminare, cammina).
signal line_started(index: int)
## Si è risposto a una scelta (già segnata in GameState).
signal chosen(id: String, option: String)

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
## Appena compare una scelta Invio non vale ancora: chi sta scorrendo il dialogo non risponde per sbaglio.
const CHOICE_WAIT := 0.4
## Per quanto resta la striscia con quello che una risposta ha cambiato (secondi).
const NEWS_TIME := 4.0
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
## La risposta indicata nella scelta corrente.
var _pick := 0
## Quello che l'ultima risposta ha cambiato (GameState.choose) e da quanto si legge.
var _news := ""
var _news_time := 0.0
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
	_open_time = 0.0
	_news = ""
	visible = true
	_start_line(0)


## Comincia la prima battuta che si può dire da `from` in poi; se non ce ne sono il dialogo finisce.
func _start_line(from: int) -> void:
	index = _next_from(from)
	_typed = 0.0
	_line_time = 0.0
	_pick = 0
	if index >= lines.size():
		visible = false
		finished.emit()
	else:
		line_started.emit(index)
	queue_redraw()


func _next_from(from: int) -> int:
	var i := from
	while i < lines.size() and not GameState.condition_met(Choices.condition(lines[i])):
		i += 1
	return i


## La scelta che si sta facendo (id di data/scelte.json), "" se è una battuta normale.
func choosing() -> String:
	return Choices.asked(lines[index]) if visible and index < lines.size() else ""


## Quello che si scrive sul foglio: la battuta, o la domanda di una scelta.
func _text() -> String:
	var choice := choosing()
	return String(Choices.info(choice)["domanda"]) if choice != "" else String(lines[index][1])


## Vero se la battuta corrente è scritta tutta.
func line_complete() -> bool:
	return index >= lines.size() or _typed >= _text().length()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_line_time += delta
		_open_time += delta
		_news_time += delta
		_typed += delta * Options.characters_per_second()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var choice := choosing()
	if choice != "":
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			var count := Choices.options(choice).size()
			_pick = (_pick + (1 if event.is_action_pressed("ui_down") else -1) + count) % count
			Sound.menu(event)
		elif event.is_action_pressed("ui_accept") and _line_time >= CHOICE_WAIT:
			Sound.menu(event)
			next()
		elif not (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		Sound.play("dialogo")
		next()
		get_viewport().set_input_as_handled()


## Invio: se la battuta si sta ancora scrivendo la mostra tutta, altrimenti passa alla dopo. In una
## scelta dice la risposta indicata.
func next() -> void:
	var choice := choosing()
	if choice != "":
		var said := String(Choices.options(choice)[_pick]["id"])
		_news = GameState.choose(choice, said)
		_news_time = 0.0
		chosen.emit(choice, said)
	elif not line_complete():
		_typed = _text().length()
		queue_redraw()
		return
	_start_line(index + 1)


## Chi parla nella battuta corrente ("" a dialogo finito).
func speaker() -> String:
	return String(lines[index][0]) if visible and index < lines.size() else ""


func line_time() -> float:
	return _line_time


## L'espressione della battuta corrente ("normale" se non c'è).
func expression() -> String:
	if index >= lines.size():
		return "normale"
	var choice := choosing()
	if choice == "" and (lines[index] as Array).size() < 3:
		return "normale"
	# in una scelta la faccia è quella della risposta indicata
	var expr := String(Choices.options(choice)[_pick].get("espressione", "normale")) if choice != "" else String(lines[index][2])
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
	var text := _text()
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
	_draw_news()
	if choosing() != "":
		_draw_choice(choosing(), rise)
		return
	UiFont.draw_typed(self, TEXT_AT + rise, text, TEXT_WIDTH, 17, Palette.HUMUS, int(_typed), LINE_HEIGHT)
	if not line_complete():
		return
	# finita la battuta: una foglia che dondola se ce n'è un'altra, un puntino d'inchiostro se è l'ultima
	if _next_from(index + 1) < lines.size():
		UiDraw.symbol(self, 0, Vector2(530 + roundf(sin(_time * 5.0) * 2.0), 322), Color.WHITE, 2)
	else:
		draw_rect(Rect2(536, 328 + roundf(sin(_time * 5.0)), 4, 4), Palette.CORTECCIA)


## Una scelta: la domanda in piccolo e le risposte una sotto l'altra, con la foglia su quella indicata.
func _draw_choice(id: String, rise: Vector2) -> void:
	UiFont.draw_typed(self, TEXT_AT + rise + Vector2(0, -2), _text(), TEXT_WIDTH, 13, Palette.CORTECCIA, int(_typed))
	# i tasti, in fondo alla riga della domanda
	var x := TEXT_AT.x + TEXT_WIDTH - 78
	for key in ["↑/↓", "Invio"]:
		x += UiDraw.key_cap(self, Vector2(x, TEXT_AT.y - 2) + rise, PadBindings.hint_name(key) if Options.using_pad else key) + 4
	var options := Choices.options(id)
	for i in options.size():
		var at := TEXT_AT + rise + Vector2(14, 20 + i * LINE_HEIGHT)
		if i == _pick:
			draw_rect(Rect2(at + Vector2(-6, -14), Vector2(TEXT_WIDTH - 4, LINE_HEIGHT - 1)), Palette.CORTECCIA_CHIARA)
			UiDraw.symbol(self, 0, at + Vector2(-16 + roundf(sin(_time * 6.0)), -9))
		UiFont.draw(self, at, String(options[i]["testo"]), 17, Palette.AMANITA_SCURA if i == _pick else Palette.HUMUS)


## La striscia sopra il foglio con quello che una risposta ha cambiato.
func _draw_news() -> void:
	if _news == "" or _news_time > NEWS_TIME:
		return
	var w := UiFont.width(_news, 13) + 36
	UiDraw.patch(self, "nastro", Rect2(616 - w, SHEET_AT.y - 24, w, 26))
	UiFont.draw(self, Vector2(616 - w + 18, SHEET_AT.y - 7), _news, 13, Palette.AVENA)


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
