class_name OptionsPanel
extends Control
## Opzioni (dal titolo e dalla pausa): lingua, velocità del testo, volume, schermo intero, testo grande,
## difficoltà, filtro per daltonici e tasti.
## Su/giù sceglie, sinistra/destra cambia il valore, Invio apre i tasti o conferma, Esc torna indietro.
## Nella pagina dei tasti: Invio su un'azione, poi si preme il tasto nuovo (Esc annulla).

signal closed

const ROWS := ["lingua", "testo", "volume", "musica", "effetti", "schermo", "grande", "difficolta", "combattimento", "daltonismo", "tasti", "indietro"]
## Le righe con la barra: riga -> proprietà di Options.
const VOLUMES := {"volume": "volume", "musica": "music_volume", "effetti": "effects_volume"}
const ROW_HEIGHT := 20

var _index := 0
var _keys_page := false
var _key_index := 0
## Vero mentre si aspetta il tasto nuovo per l'azione scelta.
var _waiting := false
var _note := ""
var _time := 0.0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_index = 0
	_keys_page = false
	_waiting = false
	_note = ""
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	Sound.menu(event)
	if _waiting:
		var key := event as InputEventKey
		if key == null or not key.pressed or key.echo:
			return
		_waiting = false
		if key.physical_keycode == KEY_ESCAPE:
			_note = ""
			return
		_note = Options.assign(KeyBindings.action_ids()[_key_index], key.physical_keycode)
		return
	if _keys_page:
		_keys_input(event)
		return
	var step := 0
	if event.is_action_pressed("ui_left"):
		step = -1
	elif event.is_action_pressed("ui_right"):
		step = 1
	if event.is_action_pressed("ui_cancel"):
		_close()
	elif event.is_action_pressed("ui_up"):
		_index = (_index - 1 + ROWS.size()) % ROWS.size()
	elif event.is_action_pressed("ui_down"):
		_index = (_index + 1) % ROWS.size()
	elif step != 0 or event.is_action_pressed("ui_accept"):
		_change(ROWS[_index], step if step != 0 else 1, event.is_action_pressed("ui_accept"))


func _change(row: String, step: int, accept: bool) -> void:
	match row:
		"lingua":
			Options.set_language((Options.language_index() + step + Lang.LANGUAGES.size()) % Lang.LANGUAGES.size())
		"testo":
			Options.text_speed = (Options.text_speed + step + Options.TEXT_SPEEDS.size()) % Options.TEXT_SPEEDS.size()
			Options.save()
		"volume", "musica", "effetti":
			var value := int(Options.get(VOLUMES[row]))
			if accept and value == Options.VOLUME_STEPS:
				value = 0
			else:
				value = clampi(value + step, 0, Options.VOLUME_STEPS)
			Options.set(VOLUMES[row], value)
			Options.apply_volume()
			Options.save()
		"schermo":
			WindowKeys.toggle_fullscreen()
		"grande":
			Options.text_size = (Options.text_size + step + Options.TEXT_SIZES.size()) % Options.TEXT_SIZES.size()
			_apply()
		"difficolta":
			Options.difficulty = (Options.difficulty + step + Options.DIFFICULTIES.size()) % Options.DIFFICULTIES.size()
			_apply()
		"combattimento":
			Options.battle_mode = (Options.battle_mode + step + Options.BATTLE_MODES.size()) % Options.BATTLE_MODES.size()
			Options.save()
		"daltonismo":
			Options.color_filter = (Options.color_filter + step + Options.COLOR_FILTERS.size()) % Options.COLOR_FILTERS.size()
			_apply()
		"tasti":
			if accept:
				_keys_page = true
				_key_index = 0
				_note = ""
		"indietro":
			if accept:
				_close()


func _apply() -> void:
	Options.apply_accessibility()
	Options.save()


func _keys_input(event: InputEvent) -> void:
	var count := KeyBindings.ACTIONS.size() + 1
	if event.is_action_pressed("ui_cancel"):
		_keys_page = false
		_note = ""
	elif event.is_action_pressed("ui_up"):
		_key_index = (_key_index - 1 + count) % count
	elif event.is_action_pressed("ui_down"):
		_key_index = (_key_index + 1) % count
	elif event.is_action_pressed("ui_accept"):
		if _key_index == count - 1:
			Options.reset_keys()
			_note = "Tasti di base ripristinati."
		else:
			_waiting = true
			_note = Lang.t("Premi il tasto nuovo per %s (Esc annulla).") % Lang.t(KeyBindings.label(KeyBindings.action_ids()[_key_index]))


func _row_text(row: String) -> Array:
	match row:
		"lingua":
			return ["Lingua", String(Lang.LANGUAGES[Options.language_index()][1])]
		"testo":
			return ["Velocità del testo", Options.text_speed_name()]
		"volume":
			return ["Volume", ""]
		"musica":
			return ["Musica", ""]
		"effetti":
			return ["Effetti", ""]
		"schermo":
			return ["Schermo intero", "sì" if WindowKeys.is_fullscreen() else "no"]
		"grande":
			return ["Testo", String(Options.TEXT_SIZES[Options.text_size])]
		"difficolta":
			return ["Difficoltà", String(Options.DIFFICULTIES[Options.difficulty])]
		"combattimento":
			return ["Combattimento", String(Options.BATTLE_MODES[Options.battle_mode])]
		"daltonismo":
			return ["Colori per daltonici", String(Options.COLOR_FILTERS[Options.color_filter][0])]
		"tasti":
			return ["Tasti", ""]
	return ["Indietro", ""]


func _draw() -> void:
	UiDraw.veil(self)
	if _keys_page:
		_draw_keys()
		return
	var r := Rect2(130, 12, 380, 330)
	UiDraw.panel(self, r, "Opzioni")
	for i in ROWS.size():
		var y := r.position.y + 26 + i * ROW_HEIGHT
		var row: String = ROWS[i]
		var texts := _row_text(row)
		var selected := i == _index
		if selected:
			UiDraw.selection(self, Rect2(r.position.x + 14, y - 2, r.size.x - 28, ROW_HEIGHT), _time)
		UiFont.draw(self, Vector2(r.position.x + 26, y + 13), texts[0], 13, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
		if VOLUMES.has(row):
			var value := int(Options.get(VOLUMES[row]))
			UiDraw.bar(self, Rect2(r.position.x + 196, y + 6, 90, 5), float(value) / Options.VOLUME_STEPS, Palette.MIELE)
			UiFont.draw(self, Vector2(r.position.x + 294, y + 13), str(value), 13, Palette.MIELE)
		elif texts[1] != "":
			UiFont.draw(self, Vector2(r.position.x + 196, y + 13), texts[1], 13, Palette.MIELE)
		if selected and row in ["lingua", "testo", "volume", "musica", "effetti", "schermo", "grande", "difficolta", "combattimento", "daltonismo"]:
			UiDraw.arrow(self, Vector2(r.position.x + 186, y + 8), Vector2i.LEFT, Palette.MIELE)
			UiDraw.arrow(self, Vector2(r.end.x - 20, y + 8), Vector2i.RIGHT, Palette.MIELE)
	var notes := {
		"lingua": "Italiano o inglese: cambia tutto il testo del gioco, anche i dialoghi.",
		"volume": "Volume generale del gioco: vale per la musica e per gli effetti.",
		"musica": "Volume della musica.",
		"effetti": "Volume dei suoni: passi, colpi, menu e ambiente.",
		"tasti": "Scegli i tasti per camminare, correre, zaino, squadra e gli altri comandi.",
		"grande": "Testo grande: dialoghi, elenchi e suggerimenti più facili da leggere.",
		"difficolta": "Facile: nemici più deboli, e se la squadra si ritira non perdi ghiande né oggetti. Si cambia quando vuoi.",
		"combattimento": "Sulla mappa: si combatte mentre esplori, urtando i nemici o con Invio per le abilità. Schermata: ogni scontro apre la battaglia classica a turni.",
		"daltonismo": "Corregge i colori di tutto il gioco per chi distingue male rosso e verde, o blu e giallo.",
	}
	var note := String(notes.get(ROWS[_index], "Il testo dei dialoghi si scrive a questa velocità; Invio lo mostra subito tutto."))
	UiFont.draw_multiline(self, Vector2(r.position.x + 20, r.end.y - 52), note, r.size.x - 40, 11, Palette.TOPINA, 2)
	UiDraw.hints(self, Vector2(r.position.x + 20, r.end.y - 8), [["↑/↓", "scegli"], ["←/→", "cambia"], ["Esc", "indietro"]], 10)


func _draw_keys() -> void:
	var r := Rect2(110, 24, 420, 312)
	UiDraw.panel(self, r, "Tasti")
	var ids := KeyBindings.action_ids()
	for i in ids.size() + 1:
		var y := r.position.y + 24 + i * 20
		var selected := i == _key_index
		if selected:
			UiDraw.selection(self, Rect2(r.position.x + 14, y - 2, r.size.x - 28, 20), _time)
		if i == ids.size():
			UiFont.draw(self, Vector2(r.position.x + 26, y + 13), "Ripristina i tasti di base", 13, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
			continue
		UiFont.draw(self, Vector2(r.position.x + 26, y + 13), KeyBindings.label(ids[i]), 13, Palette.AVENA if selected else Palette.LILLA_GRIGIO)
		var shown := "..." if _waiting and selected else Options.key(ids[i])
		UiFont.draw(self, Vector2(r.position.x + 260, y + 13), shown, 13, Palette.MIELE)
	var note := _note if _note != "" else "Frecce, Invio, Spazio ed Esc funzionano sempre. Il controller ha comandi fissi."
	UiFont.draw_multiline(self, Vector2(r.position.x + 20, r.end.y - 32), note, r.size.x - 40, 11, Palette.ROSA_PALLIDO if _note != "" else Palette.TOPINA, 2)
	UiDraw.hints(self, Vector2(r.position.x + 20, r.end.y - 8), [["↑/↓", "scegli"], ["Invio", "cambia tasto"], ["Esc", "indietro"]], 10)
