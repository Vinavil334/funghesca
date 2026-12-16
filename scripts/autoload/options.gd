extends Node
## Opzioni del gioco, uguali per tutti gli slot: velocità del testo, volume, tasti.
## Si salvano in user://impostazioni.cfg (lo stesso file dello schermo intero di WindowKeys).

const SETTINGS_PATH := "user://impostazioni.cfg"
## [nome, caratteri al secondo]; l'ultima scrive tutto subito.
const TEXT_SPEEDS := [["Lenta", 30.0], ["Normale", 60.0], ["Veloce", 120.0], ["Subito", 100000.0]]
const VOLUME_STEPS := 10

var text_speed := 1
## Lingua del gioco (codice di Lang.LANGUAGES). La prima volta segue quella del sistema.
var language := "it"
## Volume generale, da 0 a VOLUME_STEPS.
var volume := 8
var bindings := KeyBindings.new()
## true dopo un pulsante del controller, false dopo un tasto: i suggerimenti a schermo
## mostrano i pulsanti del pad o i tasti della tastiera.
var using_pad := false


func _ready() -> void:
	var config := ConfigFile.new()
	language = "it" if OS.get_locale_language() == "it" else "en"
	if config.load(SETTINGS_PATH) == OK:
		language = String(config.get_value("opzioni", "lingua", language))
		text_speed = clampi(int(config.get_value("opzioni", "testo", text_speed)), 0, TEXT_SPEEDS.size() - 1)
		volume = clampi(int(config.get_value("opzioni", "volume", volume)), 0, VOLUME_STEPS)
		bindings.from_dict(config.get_value("tasti", "azioni", {}))
	bindings.apply()
	apply_volume()
	Lang.use(language)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


func save() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("opzioni", "testo", text_speed)
	config.set_value("opzioni", "volume", volume)
	config.set_value("opzioni", "lingua", language)
	config.set_value("tasti", "azioni", bindings.to_dict())
	config.save(SETTINGS_PATH)


func language_index() -> int:
	for i in Lang.LANGUAGES.size():
		if Lang.LANGUAGES[i][0] == language:
			return i
	return 0


func set_language(index: int) -> void:
	language = String(Lang.LANGUAGES[index][0])
	Lang.use(language)
	save()


func characters_per_second() -> float:
	return float(TEXT_SPEEDS[text_speed][1])


func text_speed_name() -> String:
	return String(TEXT_SPEEDS[text_speed][0])


func apply_volume() -> void:
	AudioServer.set_bus_mute(0, volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(volume) / VOLUME_STEPS)))


## Il nome del tasto di un'azione (o del pulsante, col controller), per i suggerimenti a schermo.
func key(action: String) -> String:
	if using_pad and PadBindings.button_name(action) != "":
		return PadBindings.button_name(action)
	return KeyBindings.key_name(int(bindings.keys.get(action, 0)))


func assign(action: String, new_key: int) -> String:
	var message := bindings.assign(action, new_key)
	bindings.apply()
	save()
	return message


func reset_keys() -> void:
	bindings.reset()
	bindings.apply()
	save()
