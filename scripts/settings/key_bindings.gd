class_name KeyBindings
extends RefCounted
## Tasti riassegnabili (logica pura). Ogni azione ha un tasto; le frecce, Invio, Esc e F11
## funzionano sempre e non si possono togliere. Assegnare un tasto già usato da un'altra azione
## scambia i due tasti, così nessuna azione resta senza. Mappa grande (in spedizione) e Micelio
## (nei pannelli della squadra) non si incontrano mai: possono avere lo stesso tasto.

## [azione, nome nel menu, tasto di base]
const ACTIONS := [
	["su", "Camminare su", KEY_W],
	["giu", "Camminare giù", KEY_S],
	["sinistra", "Camminare a sinistra", KEY_A],
	["destra", "Camminare a destra", KEY_D],
	["corri", "Correre", KEY_SHIFT],
	["zaino", "Zaino", KEY_I],
	["squadra", "Squadra", KEY_TAB],
	["abilita_mappa", "Abilità sulla mappa", KEY_F],
	["mappa", "Mappa grande", KEY_M],
	["micelio", "Micelio delle abilità", KEY_M],
	["diario", "Diario", KEY_J],
]
## Tasti che servono già ad altro in tutti i menu: non si assegnano.
const RESERVED := [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_F11, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_SPACE, KEY_E, KEY_Q, KEY_R, KEY_T]
## Coppie di azioni che possono condividere un tasto.
const SHAREABLE := [["mappa", "micelio"]]

## azione -> tasto (Key)
var keys: Dictionary = {}


func _init() -> void:
	reset()


func reset() -> void:
	keys.clear()
	for a in ACTIONS:
		keys[a[0]] = int(a[2])


static func action_ids() -> Array[String]:
	var ids: Array[String] = []
	for a in ACTIONS:
		ids.append(String(a[0]))
	return ids


static func label(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return String(a[1])
	return action


static func key_name(key: int) -> String:
	match key:
		KEY_SHIFT:
			return "Maiusc"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		KEY_BACKSPACE:
			return "Canc"
		KEY_CAPSLOCK:
			return "Bloc Maiusc"
	return OS.get_keycode_string(key)


static func _shareable(a: String, b: String) -> bool:
	for pair in SHAREABLE:
		if a in pair and b in pair:
			return true
	return false


## Assegna un tasto a un'azione. Restituisce il messaggio per il giocatore.
func assign(action: String, key: int) -> String:
	if not keys.has(action):
		return "Azione sconosciuta."
	if key in RESERVED:
		return Lang.t("%s serve già nei menu: scegli un altro tasto.") % key_name(key)
	var old := int(keys[action])
	for other in keys:
		if other != action and int(keys[other]) == key and not _shareable(action, String(other)):
			keys[other] = old
			keys[action] = key
			return Lang.t("%s su %s; %s passa a %s.") % [label(action), key_name(key), label(String(other)), key_name(old)]
	keys[action] = key
	return Lang.t("%s su %s.") % [label(action), key_name(key)]


## Registra le azioni nell'InputMap del gioco.
func apply() -> void:
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = int(keys[action]) as Key
		InputMap.action_add_event(action, event)
	# i pulsanti del controller, cancellati qui sopra insieme ai tasti
	PadBindings.apply()


func to_dict() -> Dictionary:
	return keys.duplicate()


## Legge i tasti salvati; quelli mancanti o non validi restano quelli di base.
func from_dict(saved: Dictionary) -> void:
	reset()
	for action in saved:
		if keys.has(action) and int(saved[action]) > 0 and not int(saved[action]) in RESERVED:
			keys[action] = int(saved[action])
