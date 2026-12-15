class_name FieldSkillPanel
extends Control
## Abilità di esplorazione sulla mappa (FieldSkills): F per aprire, su/giù per scegliere,
## Invio per usare, Esc o F per chiudere. L'effetto sulla mappa lo applica DungeonRun.

signal used(option: Dictionary)

var _party: Array[Combatant] = []
var _options: Array[Dictionary] = []
var _index := 0
var _note := ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_party = GameState.build_party()
	_options = FieldSkills.options(_party, GameState.learned_by_hero())
	_index = 0
	_note = ""
	visible = true
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F
	if event.is_action_pressed("ui_cancel") or close_key:
		visible = false
	elif event.is_action_pressed("ui_down") and not _options.is_empty():
		_index = (_index + 1) % _options.size()
	elif event.is_action_pressed("ui_up") and not _options.is_empty():
		_index = (_index - 1 + _options.size()) % _options.size()
	elif event.is_action_pressed("ui_accept") and not _options.is_empty():
		use(_index)
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


## Usa l'abilità numero `i` (anche dalle registrazioni di prova).
func use(i: int) -> void:
	var option := _options[i]
	if not FieldSkills.can_use(option):
		_note = "%s non ha abbastanza linfa." % option["hero"].name
		return
	_note = FieldSkills.use(option, _party)
	GameState.store_party(_party, false)
	used.emit(option)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var veil := Palette.INCHIOSTRO_PROFONDO
	veil.a = 0.75
	draw_rect(Rect2(0, 0, 640, 360), veil)
	var panel := Rect2(40, 30, 560, 300)
	draw_rect(panel, Palette.INCHIOSTRO)
	draw_rect(panel, Palette.PRUGNA, false, 2.0)
	draw_string(font, Vector2(56, 56), "Abilità sulla mappa", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.MIELE)
	if _options.is_empty():
		draw_multiline_string(font, Vector2(56, 90), "Nessuno in squadra conosce ancora un'abilità da usare in esplorazione.", HORIZONTAL_ALIGNMENT_LEFT, 280, 14, -1, Palette.LILLA_GRIGIO)
	for i in _options.size():
		var o := _options[i]
		var y := 70 + i * 30
		if i == _index:
			draw_rect(Rect2(50, y - 2, 290, 28), Palette.PRUGNA)
		var color := Palette.AVENA if FieldSkills.can_use(o) else Palette.TOPINA
		draw_string(font, Vector2(58, y + 17), o["name"], HORIZONTAL_ALIGNMENT_LEFT, 150, 14, color)
		draw_string(font, Vector2(206, y + 17), o["hero"].name, HORIZONTAL_ALIGNMENT_LEFT, 90, 11, Palette.LILLA_GRIGIO)
		draw_string(font, Vector2(296, y + 17), "%d L" % int(o["linfa"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.RUGIADA)
	if not _options.is_empty():
		draw_multiline_string(font, Vector2(360, 80), _options[_index]["desc"], HORIZONTAL_ALIGNMENT_LEFT, 220, 14, -1, Palette.LILLA_GRIGIO)
	for i in _party.size():
		var c := _party[i]
		var y := 190 + i * 34
		draw_string(font, Vector2(360, y + 12), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AVENA)
		draw_string(font, Vector2(450, y + 12), "PV %d/%d  L %d/%d" % [c.hp, c.max_hp, c.linfa, c.max_linfa], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.LILLA_GRIGIO)
	draw_string(font, Vector2(56, 318), "Invio: usa   Esc o F: chiudi", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.TOPINA)
	if _note != "":
		draw_multiline_string(font, Vector2(360, 292), _note, HORIZONTAL_ALIGNMENT_LEFT, 230, 12, -1, Palette.GERMOGLIO)
