class_name SoundBank
extends RefCounted
## Il catalogo di musica e suoni (data/audio/suoni.json), logica pura: quale brano e quale ambiente ha
## un posto, quale suono fa un evento dello scontro, chi ringraziare nei crediti.
## Non passa da GameData, perché titoli e autori non si traducono.

const PATH := "res://data/audio/suoni.json"
## Le animazioni dei colpi che hanno un suono loro ("colpo_fuoco"...); le altre usano "colpo_fendente".
const HIT_KINDS := ["fendente", "fuoco", "spore", "terra", "acqua"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
		else:
			push_error("SoundBank: %s non è un oggetto JSON valido" % PATH)
			_data = {"musica": {}, "ambienti": {}, "suoni": {}, "luoghi": {}, "fonti": []}
	return _data


## Musica e ambiente di un posto ("villaggio", id di un dungeon...): {"musica", "ambiente"}, id vuoti
## se il posto non ha ancora i suoi.
static func place(id: String) -> Dictionary:
	var found: Dictionary = data()["luoghi"].get(id, {})
	return {"musica": String(found.get("musica", "")), "ambiente": String(found.get("ambiente", ""))}


## Un brano, un ambiente o un suono: {"file", "volume" in dB}. Vuoto se non esiste.
static func entry(kind: String, id: String) -> Dictionary:
	return data()[kind].get(id, {})


## Il suono di un evento della logica di battaglia ("" se non ne fa).
static func event_sound(event: Dictionary, anim: String) -> String:
	match String(event.get("type", "")):
		"damage":
			match String(event.get("source", "")):
				"veleno":
					return "colpo_spore"
				"brucia":
					return "colpo_fuoco"
			return "colpo_" + (anim if anim in HIT_KINDS else "fendente")
		"heal", "linfa":
			# il poco che si recupera a ogni turno non suona: arriverebbe di continuo
			return "" if event.get("source", "") == "turno" else "cura"
		"guard", "warded":
			return "difesa"
		"status":
			return "difesa" if event.get("status", "") in ["difesa", "esca"] else "potenzia"
		"defeated":
			return "sconfitto"
		"phase", "sprout":
			return "allarme"
		"exposed":
			return "colpo_terra"
	return ""


## Le opere da citare nei crediti, nell'ordine del file: {"titolo", "autore", "licenza", "pagina"}.
static func credits() -> Array:
	return data()["fonti"]
