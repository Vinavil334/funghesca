class_name Lang
extends RefCounted
## Lingue del gioco. Il testo si scrive in italiano (nel codice e in data/*.json) e l'italiano è
## anche la chiave: data/lang/<codice>.json dice come si traduce ogni frase. Le frasi con i
## segnaposto (%s, %d) si traducono prima di riempirle: Lang.t("Hai trovato %d ghiande.") % n.
## UiFont traduce da solo il testo che disegna; GameData traduce i dati quando li legge.

const LANGUAGES := [["it", "Italiano"], ["en", "English"]]
const PATH := "res://data/lang/%s.json"

static var _loaded := {}


## Imposta la lingua (carica la traduzione la prima volta) e svuota i dati già letti.
static func use(code: String) -> void:
	if code != "it" and not _loaded.has(code):
		var text := FileAccess.get_file_as_string(PATH % code)
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			var tr := Translation.new()
			tr.locale = code
			for key in parsed:
				if not String(key).begins_with("_") and String(parsed[key]) != "":
					tr.add_message(key, parsed[key])
			TranslationServer.add_translation(tr)
			_loaded[code] = true
	TranslationServer.set_locale(code)
	GameData.clear_cache()


static func current() -> String:
	return TranslationServer.get_locale().left(2)


## La frase nella lingua del gioco (uguale se non c'è traduzione).
static func t(s: String) -> String:
	if s == "" or current() == "it":
		return s
	return String(TranslationServer.translate(s))


## I dati letti da data/*.json, tradotti: tutte le stringhe che non sono id (minuscole senza spazi).
## Le frasi tutte minuscole di una parola sola, quindi, nei dati non si traducono.
static func translate_data(value: Variant) -> Variant:
	if current() == "it":
		return value
	if value is Dictionary:
		for key in value:
			value[key] = translate_data(value[key])
		return value
	if value is Array:
		for i in value.size():
			value[i] = translate_data(value[i])
		return value
	if value is String and not _id_like(value):
		return t(value)
	return value


static func _id_like(s: String) -> bool:
	# gli id dei dati sono minuscoli e senza spazi ("muffina", "completato:lettiera", "sé")
	return not s.contains(" ") and s == s.to_lower()
