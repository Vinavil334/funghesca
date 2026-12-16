class_name SaveGame
extends RefCounted
## Salvataggio della partita: logica pura, senza nodi. Si salva solo al villaggio (tra una
## spedizione e l'altra, come nei dungeon a piani: una spedizione interrotta non si salva).
## Il file è testo di Godot (var_to_str): tiene i tipi (interi, dizionari, array) come sono.
## Lo stato è un oggetto qualsiasi con i campi elencati in FIELDS (in gioco è GameState).

const VERSION := 1
const PATH := "user://salvataggio.save"
## I campi di GameState che fanno la partita. Quelli della spedizione in corso restano fuori.
const FIELDS := ["ghiande", "progress", "inventory", "recruited", "party", "completed",
		"story_seen", "story_pending", "missions", "villagers", "battles_fought"]
## Campi aggiunti dopo: si salvano come gli altri, ma un salvataggio vecchio senza di loro va bene lo stesso.
const OPTIONAL_FIELDS := ["boss_scenes"]


## Fotografia dello stato, pronta da scrivere.
static func snapshot(state: Object) -> Dictionary:
	var data := {"versione": VERSION, "salvato": Time.get_datetime_string_from_system(false, true)}
	for field in FIELDS + OPTIONAL_FIELDS:
		var value: Variant = state.get(field)
		data[field] = value.duplicate(true) if value is Dictionary or value is Array else value
	return data


## Rimette lo stato com'era nella fotografia. Falso se la fotografia non va bene.
static func restore(state: Object, data: Dictionary) -> bool:
	if int(data.get("versione", 0)) < 1 or int(data.get("versione", 0)) > VERSION:
		return false
	for field in FIELDS:
		if not data.has(field):
			return false
	for field in FIELDS + OPTIONAL_FIELDS:
		if not data.has(field):
			continue
		var value: Variant = data[field]
		var current: Variant = state.get(field)
		if current is Dictionary:
			current.clear()
			current.merge(value, true)
		elif current is Array:
			current.clear()
			current.append_array(value)
		else:
			state.set(field, value)
	state.set("started", true)
	state.set("party_status", {})
	state.set("return_message", "")
	return true


static func write(data: Dictionary, path := PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Salvataggio non riuscito: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(var_to_str(data))
	return true


## Legge un salvataggio; dizionario vuoto se non c'è o è rovinato.
static func read(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = str_to_var(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


static func exists(path := PATH) -> bool:
	return not read(path).is_empty()


static func erase(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path) if path.begins_with("user://") else path)
