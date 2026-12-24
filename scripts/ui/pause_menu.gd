class_name PauseMenu
extends Control
## Menu di pausa (Esc quando non è aperto nient'altro): riprendi, comandi, schermo intero,
## torna al titolo, esci. Al villaggio la partita si salva prima di uscire; in spedizione no (si riparte
## dall'ultimo ritorno al villaggio) e il menu lo dice.

const TITLE_SCENE := "res://scenes/title.tscn"

## Vero al villaggio: lì si salva.
var in_village := true
var _index := 0
var _time := 0.0
var _options := OptionsPanel.new()
var _journal := JournalPanel.new()
## Vero se il diario è stato aperto direttamente (J): chiudendolo si torna al gioco, non alla pausa.
var _journal_only := false
## Vero mentre si legge la pagina dei comandi.
var _commands := false

## La pagina dei comandi: [tasti, cosa fanno]. Una riga vuota separa i gruppi.
## I tasti riassegnabili si leggono dalle opzioni.
func _command_rows() -> Array:
	if Options.using_pad:
		return [
			["Croce o levetta", "camminare, scegliere nei menu"],
			["RT", "correre"],
			["A", "parlare, entrare, confermare"],
			["B", "indietro"],
			["Start", "pausa"],
			["Y", "la squadra: statistiche e abilità (Select: Micelio)"],
			["X", "lo zaino"],
			["L3", "il diario"],
			["RB", "abilità di esplorazione (in spedizione)"],
			["Select", "mappa grande del piano (in spedizione)"],
			["", ""],
			["In battaglia", "su/giù sceglie, A conferma, B torna indietro"],
			["", "sinistra/destra scelgono il bersaglio"],
			["All'Anello delle fate", "LB/RB eroe, X squadra, sinistra/destra colonna, Y ridistribuisci"],
			["", "Select apre il Micelio delle abilità: A sblocca un nodo"],
		]
	var walk := Lang.t("Frecce o %s%s%s%s") % [Options.key("su"), Options.key("sinistra"), Options.key("giu"), Options.key("destra")]
	return [
		[walk, "camminare (tenendo premuto)"],
		[Options.key("corri"), "correre"],
		["Invio, Spazio o E", "parlare, entrare, confermare"],
		["Esc", "indietro, pausa"],
		[Options.key("squadra"), Lang.t("la squadra: statistiche e abilità (%s: Micelio)") % Options.key("micelio")],
		[Options.key("zaino"), "lo zaino"],
		[Options.key("diario"), "il diario: missioni, storia, bestiario"],
		[Options.key("abilita_mappa"), "abilità di esplorazione (in spedizione)"],
		[Options.key("mappa"), "mappa grande del piano (in spedizione)"],
		["F11 o Alt+Invio", "schermo intero"],
		["", ""],
		["In battaglia", "su/giù sceglie, Invio conferma, Esc torna indietro"],
		["", "sinistra/destra scelgono il bersaglio"],
		["", "Invio fa proseguire dopo le mosse dei nemici"],
		["All'Anello delle fate", "Q/E eroe, T squadra, sinistra/destra colonna, R ridistribuisci"],
		["", Lang.t("%s apre il Micelio delle abilità: Invio sblocca un nodo") % Options.key("micelio")],
	]


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_options)
	add_child(_journal)
	_journal.closed.connect(func() -> void:
		if _journal_only:
			visible = false)


func open() -> void:
	_index = 0
	_commands = false
	_journal_only = false
	visible = true
	queue_redraw()


## Apre subito il diario (tasto J sulla mappa).
func open_journal() -> void:
	open()
	_journal_only = true
	_journal.open()


func _items() -> Array[String]:
	var fullscreen: bool = WindowKeys.is_fullscreen()
	return ["Riprendi", "Diario", "Comandi", "Opzioni", Lang.t("Schermo intero: %s") % Lang.t("sì" if fullscreen else "no"), "Torna al titolo", "Esci dal gioco"]


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _options.visible or _journal.visible:
		return
	Sound.menu(event)
	var count := _items().size()
	if _commands:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_commands = false
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		visible = false
	elif event.is_action_pressed("ui_down"):
		_index = (_index + 1) % count
	elif event.is_action_pressed("ui_up"):
		_index = (_index - 1 + count) % count
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_choose(_index)
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(i: int) -> void:
	match i:
		0:
			visible = false
		1:
			_journal.open()
		2:
			_commands = true
		3:
			_options.open()
		4:
			WindowKeys.toggle_fullscreen()
		5:
			if in_village:
				GameState.save_game()
			Transition.change_scene(TITLE_SCENE, "Funghesca")
		6:
			if in_village:
				GameState.save_game()
			get_tree().quit()


func _draw() -> void:
	if _journal.visible:
		return
	UiDraw.veil(self)
	if _commands:
		_draw_commands()
		return
	var r := Rect2(200, 48, 240, 276)
	UiDraw.panel(self, r, "Pausa")
	var items := _items()
	for i in items.size():
		var y := 76 + i * 26
		if i == _index:
			UiDraw.selection(self, Rect2(216, y - 2, 208, 22), _time)
		UiFont.draw(self, Vector2(228, y + 14), items[i], 13, Palette.AVENA if i == _index else Palette.LILLA_GRIGIO)
	var note := Lang.t("La partita si salva qui al villaggio, nello slot %d.") % GameState.slot if in_village else "La spedizione in corso non si salva: si riparte dall'ultimo ritorno al villaggio."
	UiFont.draw_multiline(self, Vector2(216, 266), note, 210, 11, Palette.TOPINA)


func _draw_commands() -> void:
	var r := Rect2(40, 24, 560, 312)
	UiDraw.panel(self, r, "Comandi")
	var rows := _command_rows()
	for i in rows.size():
		var y := 60 + i * 16
		UiFont.draw(self, Vector2(60, y), rows[i][0], 13, Palette.MIELE)
		UiFont.draw(self, Vector2(230, y), rows[i][1], 13, Palette.AVENA)
	UiDraw.hints(self, Vector2(60, 324), [["Invio", "indietro"], ["Esc", "indietro"]])
