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
## Vero mentre si chiede conferma prima di cancellare il salvataggio con una nuova partita.
var _confirm := false
var _sheets: Array[Texture2D] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Palette.MUSCHIO_PROFONDO)
	_has_save = SaveGame.exists()
	for path in WALKERS:
		_sheets.append(load(path))


func _items() -> Array[String]:
	var items: Array[String] = []
	if _has_save:
		items.append("Continua")
	items.append("Nuova partita")
	items.append("Schermo intero: %s" % ("sì" if WindowKeys.is_fullscreen() else "no"))
	items.append("Esci")
	return items


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var items := _items()
	if _confirm:
		if event.is_action_pressed("ui_accept"):
			_new_game()
		elif event.is_action_pressed("ui_cancel"):
			_confirm = false
		else:
			return
	elif event.is_action_pressed("ui_down"):
		_index = (_index + 1) % items.size()
	elif event.is_action_pressed("ui_up"):
		_index = (_index - 1 + items.size()) % items.size()
	elif event.is_action_pressed("ui_accept"):
		choose(items[_index])
	else:
		return
	get_viewport().set_input_as_handled()


## Sceglie una voce per nome (serve anche alle prove automatiche).
func choose(item: String) -> void:
	if item == "Continua":
		if GameState.load_game():
			get_tree().change_scene_to_file.call_deferred(VILLAGE_SCENE)
		else:
			_has_save = false
			_index = 0
	elif item == "Nuova partita":
		if _has_save:
			_confirm = true
		else:
			_new_game()
	elif item.begins_with("Schermo intero"):
		WindowKeys.toggle_fullscreen()
	elif item == "Esci":
		get_tree().quit()


func _new_game() -> void:
	GameState.new_game()
	GameState.save_game()
	get_tree().change_scene_to_file.call_deferred(VILLAGE_SCENE)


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
			var variant := absi(hash(c)) % 3
			var src := Rect2((9 + variant) * TILE, 0, TILE, TILE)
			var tex := TILES
			if y == 11:
				tex = TERRENO
				src = Rect2(variant * TILE, 0, TILE, TILE)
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
	var items := _items()
	var r := Rect2(220, 140, 200, 30 + items.size() * 24)
	UiDraw.panel(self, r, "", false)
	if _confirm:
		UiFont.draw_multiline(self, Vector2(r.position.x + 14, r.position.y + 22), "Una nuova partita cancella quella salvata. Sicuro?", r.size.x - 28, 13, Palette.AVENA)
		UiDraw.hints(self, Vector2(r.position.x + 14, r.end.y - 12), [["Invio", "sì"], ["Esc", "no"]])
		return
	for i in items.size():
		var y := r.position.y + 14 + i * 24
		if i == _index:
			UiDraw.selection(self, Rect2(r.position.x + 10, y, r.size.x - 20, 21), _time)
		UiFont.draw(self, Vector2(r.position.x + 22, y + 15), items[i], 13, Palette.AVENA if i == _index else Palette.LILLA_GRIGIO)
	UiDraw.hints(self, Vector2(12, 348), [["↑/↓", "scegli"], ["Invio", "conferma"], ["F11", "schermo intero"]], 10)
