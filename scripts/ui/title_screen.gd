class_name TitleScreen
extends Control
## Schermata del titolo, la prima del gioco: Continua (se c'è un salvataggio), Nuova partita,
## Schermo intero, Esci. Sullo sfondo i funghetti camminano sul sentiero tra le lucciole.

const VILLAGE_SCENE := "res://scenes/village.tscn"
const TILES := preload("res://art/dungeon/tiles.png")
const TERRENO := preload("res://art/village/terreno.png")
const TILE := 24
const SPRITE := 24
## Chi cammina sullo sfondo, in fila.
const WALKERS := ["res://art/characters/funghetto.png", "res://art/characters/porcino.png",
		"res://art/characters/chiodino.png", "res://art/characters/esca.png", "res://art/characters/ovolo.png"]

var _index := 0
var _time := 0.0
var _has_save := false
## Scelta dello slot: "" = menu principale, "carica" o "nuova".
var _slots_mode := ""
var _slot_index := 0
## Vero mentre si chiede conferma prima di sovrascrivere uno slot con una nuova partita.
var _confirm := false
var _sheets: Array[Texture2D] = []
var _options := OptionsPanel.new()
var _credits := CreditsPanel.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Palette.MUSCHIO_PROFONDO)
	_has_save = SaveGame.latest_slot() > 0
	for path in WALKERS:
		_sheets.append(load(path))
	add_child(_options)
	add_child(_credits)
	Sound.enter("titolo")


func _items() -> Array[String]:
	var items: Array[String] = []
	if _has_save:
		items.append("Continua")
		items.append("Carica partita")
	items.append("Nuova partita")
	items.append("Opzioni")
	items.append("Crediti")
	items.append("Esci")
	return items


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _options.visible or _credits.visible:
		return
	Sound.menu(event)
	if _slots_mode != "":
		_slots_input(event)
		get_viewport().set_input_as_handled()
		return
	var items := _items()
	if event.is_action_pressed("ui_down"):
		_index = (_index + 1) % items.size()
	elif event.is_action_pressed("ui_up"):
		_index = (_index - 1 + items.size()) % items.size()
	elif event.is_action_pressed("ui_accept"):
		choose(items[_index])
	else:
		return
	get_viewport().set_input_as_handled()


func _slots_input(event: InputEvent) -> void:
	if _confirm:
		if event.is_action_pressed("ui_accept"):
			_new_game(_slot_index + 1)
		elif event.is_action_pressed("ui_cancel"):
			_confirm = false
		return
	if event.is_action_pressed("ui_cancel"):
		_slots_mode = ""
	elif event.is_action_pressed("ui_down"):
		_slot_index = (_slot_index + 1) % SaveGame.SLOTS
	elif event.is_action_pressed("ui_up"):
		_slot_index = (_slot_index - 1 + SaveGame.SLOTS) % SaveGame.SLOTS
	elif event.is_action_pressed("ui_accept"):
		var slot := _slot_index + 1
		var used := not SaveGame.slot_summary(slot).is_empty()
		if _slots_mode == "carica":
			if used and GameState.load_game(slot):
				_go_to_village()
		elif used:
			_confirm = true
		else:
			_new_game(slot)


## Sceglie una voce per nome (serve anche alle prove automatiche).
func choose(item: String) -> void:
	if item == "Continua":
		if GameState.load_game():
			_go_to_village()
		else:
			_has_save = false
			_index = 0
	elif item == "Carica partita":
		_slots_mode = "carica"
		_slot_index = maxi(0, SaveGame.latest_slot() - 1)
	elif item == "Nuova partita":
		_slots_mode = "nuova"
		_slot_index = 0
		for slot in range(1, SaveGame.SLOTS + 1):
			if SaveGame.slot_summary(slot).is_empty():
				_slot_index = slot - 1
				break
	elif item == "Opzioni":
		_options.open()
	elif item == "Crediti":
		_credits.open()
	elif item == "Esci":
		get_tree().quit()


func _new_game(slot := 1) -> void:
	GameState.new_game()
	GameState.slot = slot
	GameState.save_game()
	_go_to_village()


func _go_to_village() -> void:
	Transition.change_scene(VILLAGE_SCENE, "Valdombra", "il villaggio dei funghi")


func _draw() -> void:
	_draw_meadow()
	_draw_walkers()
	_draw_fireflies()
	_draw_logo()
	_draw_menu()


## Prato a tutto schermo con un sentiero che lo attraversa (righe 10-11 di caselle).
func _draw_meadow() -> void:
	for y in 16:
		for x in 27:
			var c := Vector2i(x, y)
			var src := FloorView.floor_region(FloorView.village_terrain(false), c)
			var tex := TILES
			if y == 11:
				tex = TERRENO
				src = VillageLayer.ground_region(":", c)
			draw_texture_rect_region(tex, Rect2(Vector2(c * TILE), Vector2(TILE, TILE)), src)
	# sera: il prato si scurisce verso l'alto
	for k in 8:
		var c := Palette.INCHIOSTRO_PROFONDO
		c.a = 0.5 - k * 0.06
		draw_rect(Rect2(0, k * 24, 640, 24), c)


## La squadra che cammina sul sentiero, da sinistra a destra, e ricomincia.
func _draw_walkers() -> void:
	var span := 640.0 + 40.0 * _sheets.size() + 60.0
	var lead := fmod(_time * 30.0, span) - 40.0
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.4
	for i in _sheets.size():
		var x := roundf(lead - i * 30.0)
		if x < -30 or x > 660:
			continue
		var frame := int(_time * 6.0 + i) % 3
		var y := 11 * TILE - 6.0
		draw_rect(Rect2(x - 8, y + 20, 16, 2), shadow)
		# riga 3 del foglio: verso destra
		draw_texture_rect_region(_sheets[i], Rect2(Vector2(x - SPRITE / 2.0, y), Vector2(SPRITE, SPRITE)), Rect2(frame * SPRITE, 3 * SPRITE, SPRITE, SPRITE))


func _draw_fireflies() -> void:
	for i in 18:
		var p := Vector2(20 + (i * 151) % 600, 20 + (i * 83) % 320) + Vector2(sin(_time * 0.7 + i) * 14, cos(_time * 0.5 + i * 2) * 8)
		var g := Palette.LUCCIOLA
		g.a = 0.18 + 0.15 * sin(_time * 2.6 + i)
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(5, 5)), g)
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Palette.LUCCIOLA)


func _draw_logo() -> void:
	var title := "Funghesca"
	var size := 56
	var w := UiFont.width(title, size)
	var pos := Vector2(roundf(320 - w / 2.0), 92 + roundf(sin(_time * 1.5) * 2.0))
	for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2), Vector2(0, 4), Vector2(2, 4), Vector2(-2, 4)]:
		UiFont.draw(self, pos + d, title, size, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, pos + Vector2(0, 2), title, size, Palette.AMANITA_SCURA)
	UiFont.draw(self, pos, title, size, Palette.CORALLO)
	var sub := "un'avventura nel sottobosco"
	var sw := UiFont.width(sub, 13)
	UiFont.draw(self, Vector2(roundf(320 - sw / 2.0) + 1, 117), sub, 13, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, Vector2(roundf(320 - sw / 2.0), 116), sub, 13, Palette.BIGLIETTO)


func _draw_menu() -> void:
	if _options.visible or _credits.visible:
		return
	if _slots_mode != "":
		_draw_slots()
		return
	var items := _items()
	var r := Rect2(220, 140, 200, 30 + items.size() * 24)
	UiDraw.panel(self, r, "", false)
	for i in items.size():
		var y := r.position.y + 14 + i * 24
		if i == _index:
			UiDraw.selection(self, Rect2(r.position.x + 10, y, r.size.x - 20, 21), _time)
		UiFont.draw(self, Vector2(r.position.x + 22, y + 15), items[i], 13, Palette.AVENA if i == _index else Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(12, 348), [["↑/↓", "scegli"], ["Invio", "conferma"], ["F11", "schermo intero"]], 10)


## Gli slot di salvataggio: livello di Amanita, dungeon completati, ghiande e data.
func _draw_slots() -> void:
	var r := Rect2(150, 132, 340, 40 + SaveGame.SLOTS * 44)
	UiDraw.panel(self, r, "Carica partita" if _slots_mode == "carica" else "Nuova partita")
	for i in SaveGame.SLOTS:
		var info := SaveGame.slot_summary(i + 1)
		var y := r.position.y + 22 + i * 44
		var selected := i == _slot_index
		if selected:
			UiDraw.selection(self, Rect2(r.position.x + 12, y, r.size.x - 24, 40), _time)
		UiFont.draw(self, Vector2(r.position.x + 24, y + 17), Lang.t("Slot %d") % (i + 1), 13, Palette.MIELE if selected else Palette.LILLA_GRIGIO)
		if info.is_empty():
			UiFont.draw(self, Vector2(r.position.x + 90, y + 17), "Vuoto", 13, Palette.TOPINA)
			continue
		UiFont.draw(self, Vector2(r.position.x + 90, y + 17), Lang.t("Amanita livello %d · %d dungeon · %d ghiande") % [info["livello"], info["completati"], info["ghiande"]], 13, Palette.AVENA)
		UiFont.draw(self, Vector2(r.position.x + 90, y + 33), String(info["salvato"]).replace("T", " ").left(16), 11, Palette.TOPINA)
	if _confirm:
		var c := Rect2(r.position.x + 20, r.end.y - 4, r.size.x - 40, 44)
		UiDraw.panel(self, c, "", false)
		UiFont.draw_multiline(self, c.position + Vector2(12, 18), Lang.t("Lo slot %d ha già una partita: la nuova la cancella. Sicuro?") % (_slot_index + 1), c.size.x - 24, 11, Palette.ROSA_PALLIDO)
		UiDraw.hints(self, Vector2(12, 348), [["Invio", "sì, cancella"], ["Esc", "no"]], 10)
		return
	UiDraw.hints(self, Vector2(12, 348), [["↑/↓", "slot"], ["Invio", "carica" if _slots_mode == "carica" else "comincia qui"], ["Esc", "indietro"]], 10)
