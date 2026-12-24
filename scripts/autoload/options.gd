extends Node
## Opzioni del gioco, uguali per tutti gli slot: velocità del testo, volume, tasti e accessibilità
## (testo grande, modalità facile, filtro per daltonici).
## Si salvano in user://impostazioni.cfg (lo stesso file dello schermo intero di WindowKeys).

const SETTINGS_PATH := "user://impostazioni.cfg"
## [nome, caratteri al secondo]; l'ultima scrive tutto subito.
const TEXT_SPEEDS := [["Lenta", 30.0], ["Normale", 60.0], ["Veloce", 120.0], ["Subito", 100000.0]]
const VOLUME_STEPS := 10
const TEXT_SIZES := ["Normale", "Grande"]
const DIFFICULTIES := ["Normale", "Facile"]
## Filtri per daltonici: [nome, tipo per ColorFilter].
const COLOR_FILTERS := [["No", 0], ["Protanopia (rosso)", 1], ["Deuteranopia (verde)", 2], ["Tritanopia (blu)", 3]]

var text_speed := 1
## Lingua del gioco (codice di Lang.LANGUAGES). La prima volta segue quella del sistema.
var language := "it"
## Volume generale, da 0 a VOLUME_STEPS.
var volume := 8
## Volumi di musica ed effetti, da 0 a VOLUME_STEPS, sotto quello generale.
var music_volume := 8
var effects_volume := 8
## Testo grande (0 = normale, 1 = grande): vedi UiFont.large.
var text_size := 0
## Difficoltà (0 = normale, 1 = facile): vedi BattleState.easy.
var difficulty := 0
## Filtro per daltonici (indice di COLOR_FILTERS, 0 = nessuno).
var color_filter := 0
## Combattimento: FIELD = sulla mappa, dentro l'esplorazione (FieldCombat, di base), SCREEN = la
## schermata di battaglia classica.
const FIELD := 0
const SCREEN := 1
var battle_mode := FIELD
const BATTLE_MODES := ["Sulla mappa", "Schermata"]
var bindings := KeyBindings.new()
var _filter: ColorFilter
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
		music_volume = clampi(int(config.get_value("opzioni", "volume_musica", music_volume)), 0, VOLUME_STEPS)
		effects_volume = clampi(int(config.get_value("opzioni", "volume_effetti", effects_volume)), 0, VOLUME_STEPS)
		text_size = clampi(int(config.get_value("opzioni", "testo_grande", text_size)), 0, TEXT_SIZES.size() - 1)
		difficulty = clampi(int(config.get_value("opzioni", "difficolta", difficulty)), 0, DIFFICULTIES.size() - 1)
		color_filter = clampi(int(config.get_value("opzioni", "daltonismo", color_filter)), 0, COLOR_FILTERS.size() - 1)
		battle_mode = clampi(int(config.get_value("opzioni", "modo_combattimento", battle_mode)), 0, BATTLE_MODES.size() - 1)
		bindings.from_dict(config.get_value("tasti", "azioni", {}))
	bindings.apply()
	apply_volume()
	Lang.use(language)
	_filter = ColorFilter.new()
	add_child(_filter)
	apply_accessibility()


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
	config.set_value("opzioni", "volume_musica", music_volume)
	config.set_value("opzioni", "volume_effetti", effects_volume)
	config.set_value("opzioni", "lingua", language)
	config.set_value("opzioni", "testo_grande", text_size)
	config.set_value("opzioni", "difficolta", difficulty)
	config.set_value("opzioni", "daltonismo", color_filter)
	config.set_value("opzioni", "modo_combattimento", battle_mode)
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
	_apply_bus("Master", volume)
	_apply_bus(Sound.MUSIC_BUS, music_volume)
	_apply_bus(Sound.EFFECTS_BUS, effects_volume)


func _apply_bus(bus: String, steps: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, steps == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.001, float(steps) / VOLUME_STEPS)))


## Il nome del tasto di un'azione (o del pulsante, col controller), per i suggerimenti a schermo.
func key(action: String) -> String:
	if using_pad and PadBindings.button_name(action) != "":
		return PadBindings.button_name(action)
	return KeyBindings.key_name(int(bindings.keys.get(action, 0)))


## Mette i tasti veri al posto di {azione} in una frase dei dati, per esempio {squadra}.
func fill_keys(text: String) -> String:
	for action in bindings.keys:
		text = text.replace("{%s}" % action, key(String(action)))
	return text


func assign(action: String, new_key: int) -> String:
	var message := bindings.assign(action, new_key)
	bindings.apply()
	save()
	return message


func reset_keys() -> void:
	bindings.reset()
	bindings.apply()
	save()


## Applica testo grande, difficoltà e filtro dei colori (dopo averli cambiati o caricati).
func apply_accessibility() -> void:
	UiFont.large = text_size == 1
	BattleState.easy = difficulty == 1
	if _filter != null:
		_filter.set_mode(int(COLOR_FILTERS[color_filter][1]))
