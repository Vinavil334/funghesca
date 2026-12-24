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
	Sound.menu(event)
	var close_key: bool = event.is_action_pressed("abilita_mappa")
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
		_note = Lang.t("%s non ha abbastanza linfa.") % option["hero"].name
		return
	_note = FieldSkills.use(option, _party)
	GameState.store_party(_party, false)
	used.emit(option)


func _draw() -> void:
	var font := UiFont.text()
	UiDraw.veil(self)
	UiDraw.panel(self, Rect2(40, 30, 560, 300), "Abilità sulla mappa")
	if _options.is_empty():
		UiFont.draw_multiline(self, Vector2(56, 90), "Nessuno in squadra conosce ancora un'abilità da usare in esplorazione.", 280, 14, Palette.LILLA_GRIGIO)
	for i in _options.size():
		var o := _options[i]
		var y := 70 + i * 30
		if i == _index:
			UiDraw.selection(self, Rect2(50, y - 2, 290, 28))
		var color := Palette.AVENA if FieldSkills.can_use(o) else Palette.TOPINA
		UiFont.draw(self, Vector2(58, y + 17), o["name"], 14, color, HORIZONTAL_ALIGNMENT_LEFT, 150)
		UiFont.draw(self, Vector2(206, y + 17), o["hero"].name, 11, Palette.LILLA_GRIGIO, HORIZONTAL_ALIGNMENT_LEFT, 90)
		UiFont.draw(self, Vector2(296, y + 17), Lang.t("%d L") % int(o["linfa"]), 12, Palette.RUGIADA)
	if not _options.is_empty():
		UiFont.draw_multiline(self, Vector2(360, 80), _options[_index]["desc"], 220, 14, Palette.LILLA_GRIGIO)
	for i in _party.size():
		var c := _party[i]
		var y := 190 + i * 34
		UiFont.draw(self, Vector2(360, y + 12), c.name, 14, Palette.AVENA)
		UiFont.draw(self, Vector2(450, y + 9), Lang.t("PV %d/%d  L %d/%d") % [c.hp, c.max_hp, c.linfa, c.max_linfa], 11, Palette.LILLA_GRIGIO)
		UiDraw.bar(self, Rect2(450, y + 14, 64, 3), float(c.hp) / c.max_hp, Palette.GERMOGLIO if c.hp * 3 > c.max_hp else Palette.CORALLO)
		UiDraw.bar(self, Rect2(520, y + 14, 50, 3), float(c.linfa) / maxi(1, c.max_linfa), Palette.RUGIADA)
	UiDraw.hints(self, Vector2(56, 318), [["↑/↓", "scegli"], ["Invio", "usa"], [Options.key("abilita_mappa"), "chiudi"]])
	if _note != "":
		UiFont.draw_multiline(self, Vector2(360, 292), _note, 230, 12, Palette.GERMOGLIO)
