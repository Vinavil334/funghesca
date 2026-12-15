extends Node
## La palette di Funghesca: 32 colori, 23 presi da Libresca · Sottobosco e 9 aggiunti.
## Fonte unica: art/palette/funghesca.hex (stesso ordine). Usa sempre questi nomi,
## mai colori scritti a mano negli script o nelle scene.

# Inchiostri
const INCHIOSTRO_PROFONDO := Color("#130e17")
const PRUGNA_NOTTE := Color("#211a26") # contorno di sprite e tile, mai nero puro
const INCHIOSTRO := Color("#2d2433")
const PRUGNA := Color("#4a3e4f")
const PRUGNA_CHIARA := Color("#5e5463")
# Neutri
const TOPINA := Color("#a99aa8")
const LILLA_GRIGIO := Color("#c3b8c4")
const CORTECCIA_CHIARA := Color("#d9cdba")
const AVENA := Color("#f4ecdd")
const PANNA := Color("#fffaf1")
# Muschio
const MUSCHIO_PROFONDO := Color("#1f3320")
const MUSCHIO_SCURO := Color("#2f4a2c")
const MUSCHIO := Color("#4e6a3d")
const FELCE := Color("#7a9455")
const GERMOGLIO := Color("#a9c98f")
const LICHENE := Color("#dce6c9")
# Amanita
const RUGGINE := Color("#5c1d14")
const AMANITA_SCURA := Color("#8a2a1a")
const ROSA_CANINA := Color("#b8492f")
const CORALLO := Color("#f0896b")
const ROSA_PALLIDO := Color("#e9b7a8")
# Miele
const AMBRA := Color("#8a5a0b")
const MIELE_SCURO := Color("#c98a2a")
const MIELE := Color("#edb54a")
const LUCCIOLA := Color("#f7db7a")
# Terra
const HUMUS := Color("#3a2e2a")
const CORTECCIA := Color("#6b4a35")
const NOCCIOLA := Color("#a87a52")
const BIGLIETTO := Color("#f6ddb0")
# Acqua
const STAGNO_NOTTE := Color("#2c3e52")
const STAGNO := Color("#4f7487")
const RUGIADA := Color("#8fbfc4")


## Un colore della palette dal suo nome (es. "STAGNO_NOTTE"), per i dati in JSON.
func named(color_name: String) -> Color:
	var colors: Dictionary = get_script().get_script_constant_map()
	return colors.get(color_name, INCHIOSTRO_PROFONDO)
