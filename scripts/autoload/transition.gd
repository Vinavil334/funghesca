extends CanvasLayer
## Schermata di caricamento tra le scene: il fondo si scurisce, compare il nome del posto
## con un funghetto che cammina, la scena nuova si carica in un altro thread e poi si schiarisce.
## Si usa anche tra un piano e l'altro del dungeon (cover), senza cambiare scena.

const FADE := 0.25
## Il cartello resta almeno così, anche se il caricamento è istantaneo: si fa in tempo a leggerlo.
const MIN_CARD := 0.7
const WALKER := preload("res://art/characters/funghetto.png")

var _screen := _Screen.new()
var busy := false


class _Screen extends Control:
	var alpha := 0.0
	var card := 0.0
	var title := ""
	var subtitle := ""
	var time := 0.0

	func _process(delta: float) -> void:
		time += delta
		if alpha > 0.0:
			queue_redraw()

	func _draw() -> void:
		if alpha <= 0.0:
			return
		var size := get_viewport_rect().size
		var veil := Palette.INCHIOSTRO_PROFONDO
		veil.a = alpha
		draw_rect(Rect2(Vector2.ZERO, size), veil)
		if card <= 0.0:
			return
		var mid := size / 2.0
		UiFont.draw(self, Vector2(0, mid.y - 6), title, 28, _fade(Palette.MIELE), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if subtitle != "":
			UiFont.draw(self, Vector2(0, mid.y + 16), subtitle, 13, _fade(Palette.LILLA_GRIGIO), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		# funghetto che cammina verso destra, con i puntini del caricamento
		var frame := int(time * 6.0) % 3
		var at := Vector2(size.x - 150, size.y - 40)
		draw_texture_rect_region(WALKER, Rect2(at, Vector2(24, 24)), Rect2(frame * 24, 3 * 24, 24, 24), _fade(Color.WHITE))
		var dots := ".".repeat(1 + int(time * 3.0) % 3)
		UiFont.draw(self, at + Vector2(30, 17), Lang.t("Caricamento") + dots, 11, _fade(Palette.TOPINA))

	func _fade(c: Color) -> Color:
		c.a = card
		return c


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)


## Mentre lo schermo è coperto i tasti non arrivano al gioco.
func _input(event: InputEvent) -> void:
	if busy and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


## Cambia scena con la schermata di caricamento. title = nome del posto in cui si arriva.
func change_scene(path: String, title: String, subtitle := "") -> void:
	if busy:
		return
	busy = true
	ResourceLoader.load_threaded_request(path)
	await _fade_to(1.0, FADE)
	_screen.title = title
	_screen.subtitle = subtitle
	await _card_to(1.0, 0.15)
	var waited := 0.0
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or waited < MIN_CARD:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	get_tree().change_scene_to_packed(scene)
	await get_tree().process_frame
	await _card_to(0.0, 0.15)
	await _fade_to(0.0, FADE)
	busy = false


## Copre lo schermo, chiama `work` (per esempio costruire il piano nuovo) e scopre.
func cover(work: Callable, title: String, subtitle := "") -> void:
	busy = true
	await _fade_to(1.0, FADE * 0.8)
	_screen.title = title
	_screen.subtitle = subtitle
	await _card_to(1.0, 0.1)
	work.call()
	await get_tree().create_timer(0.45).timeout
	await _card_to(0.0, 0.1)
	await _fade_to(0.0, FADE)
	busy = false


func _fade_to(value: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(_screen, "alpha", value, seconds)
	await t.finished


func _card_to(value: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(_screen, "card", value, seconds)
	await t.finished
