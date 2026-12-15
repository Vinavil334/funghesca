extends Node
## Tasti della finestra validi ovunque: F11 o Alt+Invio per lo schermo intero.
## La scelta si ricorda tra una partita e l'altra (user://impostazioni.cfg).

const SETTINGS_PATH := "user://impostazioni.cfg"


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK and bool(config.get_value("schermo", "intero", false)):
		set_fullscreen(true)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := event as InputEventKey
	if key.physical_keycode == KEY_F11 or (key.physical_keycode == KEY_ENTER and key.alt_pressed):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("schermo", "intero", on)
	config.save(SETTINGS_PATH)
