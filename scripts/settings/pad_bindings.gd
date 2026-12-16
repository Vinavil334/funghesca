class_name PadBindings
extends RefCounted
## Comandi del controller (logica pura) e tasti fissi dei pannelli. Il controller ha una
## disposizione fissa sul modello dei pad più diffusi (A conferma, B indietro, croce o levetta
## sinistra per muoversi); i nomi dei tasti seguono le lettere dei pad stile Xbox.
## Si aggiungono all'InputMap dopo i tasti di KeyBindings, che a ogni riassegnazione li cancella.

## azione -> pulsanti del controller (JoyButton)
const BUTTONS := {
	"ui_accept": [JOY_BUTTON_A],
	"ui_cancel": [JOY_BUTTON_B, JOY_BUTTON_START],
	"zaino": [JOY_BUTTON_X],
	"squadra": [JOY_BUTTON_Y],
	"abilita_mappa": [JOY_BUTTON_RIGHT_SHOULDER],
	"mappa": [JOY_BUTTON_BACK],
	"diario": [JOY_BUTTON_LEFT_STICK],
	"micelio": [JOY_BUTTON_BACK],
	"su": [JOY_BUTTON_DPAD_UP],
	"giu": [JOY_BUTTON_DPAD_DOWN],
	"sinistra": [JOY_BUTTON_DPAD_LEFT],
	"destra": [JOY_BUTTON_DPAD_RIGHT],
	"eroe_prec": [JOY_BUTTON_LEFT_SHOULDER],
	"eroe_succ": [JOY_BUTTON_RIGHT_SHOULDER],
	"scegli_squadra": [JOY_BUTTON_X],
	"ridistribuisci": [JOY_BUTTON_Y],
}
## azione -> [asse, verso]: levetta sinistra per camminare, grilletti per correre.
const AXES := {
	"su": [[JOY_AXIS_LEFT_Y, -1.0]],
	"giu": [[JOY_AXIS_LEFT_Y, 1.0]],
	"sinistra": [[JOY_AXIS_LEFT_X, -1.0]],
	"destra": [[JOY_AXIS_LEFT_X, 1.0]],
	"corri": [[JOY_AXIS_TRIGGER_RIGHT, 1.0], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
}
## Azioni dei pannelli con il tasto fisso (non si riassegnano: sono in KeyBindings.RESERVED).
const FIXED_KEYS := {
	"eroe_prec": KEY_Q,
	"eroe_succ": KEY_E,
	"scegli_squadra": KEY_T,
	"ridistribuisci": KEY_R,
}
## Nome a schermo dei tasti fissi quando si gioca col controller.
const HINT_NAMES := {
	"Invio": "A",
	"Esc": "B",
	"Q/E": "LB/RB",
	"T": "X",
	"R": "Y",
}
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3",
}


## Aggiunge all'InputMap i pulsanti del controller e i tasti fissi dei pannelli.
static func apply() -> void:
	for action in FIXED_KEYS:
		_ensure(action)
		InputMap.action_erase_events(action)
		var key := InputEventKey.new()
		key.physical_keycode = int(FIXED_KEYS[action]) as Key
		InputMap.action_add_event(action, key)
	for action in BUTTONS:
		_ensure(action)
		for button in BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = int(button) as JoyButton
			event.device = -1
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	for action in AXES:
		_ensure(action)
		for pair in AXES[action]:
			var motion := InputEventJoypadMotion.new()
			motion.axis = int(pair[0]) as JoyAxis
			motion.axis_value = float(pair[1])
			motion.device = -1
			if not InputMap.action_has_event(action, motion):
				InputMap.action_add_event(action, motion)


static func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.5)


## Il nome del pulsante del controller per un'azione ("" se non ne ha).
static func button_name(action: String) -> String:
	if action == "corri":
		return "RT"
	var buttons: Array = BUTTONS.get(action, [])
	if buttons.is_empty():
		return ""
	return String(BUTTON_NAMES.get(int(buttons[0]), "?"))


## Traduce il nome di un tasto fisso dei suggerimenti ("Invio", "Esc", "Q/E"...) per il controller.
static func hint_name(key_label: String) -> String:
	return String(HINT_NAMES.get(key_label, key_label))
