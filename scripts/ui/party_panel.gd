class_name PartyPanel
extends Control
## La squadra, sulla mappa (Tab, anche in spedizione). A sinistra il corpo dell'eroe con le sue tre
## parti (GrowthDraw.body), dove si spendono i Nutrienti; a destra le abilità imparate. Q/E cambiano
## eroe, sinistra/destra colonna, Invio nutre una statistica o mette e toglie un'abilità, M apre il
## Micelio. Esc o Tab chiudono. Per ridistribuire i punti serve l'Anello delle fate.

const SPRITE := 24

var _party: Array[Combatant] = []
var _hero := 0
var _index := 0
var _note := ""
var _time := 0.0
var _textures := {}
var _micelio: MicelioPanel
## La colonna scelta: il corpo (statistiche) o le abilità.
var _on_body := false
var _stat := 0
## Porcino che spiega il corpo, la prima volta.
var _guide := PanelGuide.new(Rect2(334, 160, 262, 108))


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_guide)
	_micelio = MicelioPanel.new()
	_micelio.allow_refund = false
	add_child(_micelio)
	_micelio.closed.connect(_on_micelio_closed)


func _on_micelio_closed() -> void:
	_party = GameState.build_party()
	_index = 0
	queue_redraw()


func open() -> void:
	_party = GameState.build_party()
	_on_body = int(_progress_of(_hero).get("nutrienti", 0)) > 0
	_hero = clampi(_hero, 0, _party.size() - 1)
	_index = 0
	_note = ""
	visible = true
	_guide.open("squadra", {"nutrienti": Progression.can_feed(_progress())})
	queue_redraw()


func _progress_of(index: int) -> Dictionary:
	return GameState.hero_progress(_party[clampi(index, 0, _party.size() - 1)].id)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _data() -> Dictionary:
	return GameData.combatants()["heroes"][_party[_hero].id]


func _progress() -> Dictionary:
	return GameState.hero_progress(_party[_hero].id)


## Le abilità sbloccate nel Micelio dell'eroe, ramo dopo ramo.
func _skills() -> Array[String]:
	return Progression.learned(_data(), _progress())


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _micelio.visible:
		return
	Sound.menu(event)
	var close_key: bool = event.is_action_pressed("squadra")
	var skills := _skills()
	if event.is_action_pressed("ui_cancel") or close_key:
		visible = false
	elif event.is_action_pressed("eroe_prec") or event.is_action_pressed("eroe_succ"):
		_hero = (_hero + (1 if event.is_action_pressed("eroe_succ") else _party.size() - 1)) % _party.size()
		_index = 0
		_note = ""
		_guide.close()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
		_on_body = not _on_body
		_note = ""
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		var step := 1 if event.is_action_pressed("ui_down") else -1
		_note = ""
		if _on_body:
			_stat = posmod(_stat + step, Progression.STATS.size())
		elif not skills.is_empty():
			_index = posmod(_index + step, skills.size())
	elif _on_body and event.is_action_pressed("ui_accept"):
		var ids: Array = _party.map(func(c: Combatant) -> String: return c.id)
		_note = "" if _guide.feed(ids, _party[_hero].id, Progression.STATS[_stat]) else "Non bastano i Nutrienti: se ne guadagnano tre a ogni livello."
		_party = GameState.build_party()
	elif event.is_action_pressed("micelio"):
		_guide.close()
		var ids: Array = _party.map(func(c: Combatant) -> String: return c.id)
		_micelio.open(_hero, ids)
	elif event.is_action_pressed("ui_accept") and not skills.is_empty():
		_note = Progression.toggle_equip(_data(), _progress(), skills[_index])
		_party = GameState.build_party()
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _draw() -> void:
	UiDraw.veil(self)
	var r := Rect2(30, 24, 580, 312)
	UiDraw.panel(self, r, "Squadra")
	if _party.is_empty():
		return
	# linguette degli eroi
	var x := 200.0
	for i in _party.size():
		var c := _party[i]
		var w := UiFont.width(c.name, 11) + 30
		var tab := Rect2(x, 30, w, 20)
		draw_rect(tab, Palette.PRUGNA if i == _hero else Palette.INCHIOSTRO)
		if i == _hero:
			draw_rect(Rect2(tab.position.x, tab.end.y - 2, w, 2), Palette.MIELE)
		_draw_face(c, Vector2(x + 3, 32), 0.66)
		UiFont.draw(self, Vector2(x + 24, 45), c.name, 11, Palette.AVENA if i == _hero else Palette.TOPINA)
		x += w + 4
	var c := _party[_hero]
	var progress := _progress()
	# a sinistra: livello, barre e il corpo
	UiFont.draw(self, Vector2(46, 72), Lang.t("%s · livello %d") % [c.name, c.level], 13, Palette.MIELE)
	var need := Progression.xp_to_next(c.level)
	UiFont.draw(self, Vector2(180, 72), Lang.t("esp. %d/%d") % [int(progress.get("xp", 0)), need], 11, Palette.TOPINA, HORIZONTAL_ALIGNMENT_RIGHT, 126)
	UiDraw.bar(self, Rect2(46, 77, 260, 3), float(progress.get("xp", 0)) / maxf(1.0, need), Palette.MIELE)
	UiFont.draw(self, Vector2(46, 94), Lang.t("PV %d/%d") % [c.hp, c.max_hp], 11, Palette.LILLA_GRIGIO)
	UiDraw.bar(self, Rect2(46, 98, 124, 4), float(c.hp) / c.max_hp, Palette.GERMOGLIO)
	UiFont.draw(self, Vector2(182, 94), Lang.t("Linfa %d/%d") % [c.linfa, c.max_linfa], 11, Palette.LILLA_GRIGIO)
	UiDraw.bar(self, Rect2(182, 98, 124, 4), float(c.linfa) / maxf(1.0, c.max_linfa), Palette.RUGIADA)
	if not _textures.has(c.sprite_path):
		_textures[c.sprite_path] = load(c.sprite_path)
	GrowthDraw.body(self, Vector2(46, 110), c, progress, _textures[c.sprite_path], _stat if _on_body else -1, _time)
	var points := int(progress.get("nutrienti", 0))
	var free := Progression.micelio_free(_data(), progress)
	UiFont.draw(self, Vector2(46, 272), Lang.t("Nutrienti: %d") % points, 12, Palette.MIELE if points > 0 else Palette.TOPINA)
	UiFont.draw(self, Vector2(180, 272), Lang.t("Punti Micelio: %d") % free, 12, Palette.MIELE if free > 0 else Palette.TOPINA, HORIZONTAL_ALIGNMENT_RIGHT, 126)
	UiDraw.divider(self, 318, 62, 272)
	# a destra: abilità
	var skills := _skills()
	var equipped := Progression.equipped(_data(), progress)
	UiFont.draw(self, Vector2(334, 72), Lang.t("In battaglia: %d su %d") % [equipped.size(), Progression.MAX_EQUIPPED], 11, Palette.MIELE)
	var desc := ""
	for i in skills.size():
		var id := skills[i]
		var action: Dictionary = GameData.actions()[id]
		var y := 80 + i * 17
		if i == _index and not _on_body:
			UiDraw.selection(self, Rect2(332, y, 264, 16), _time)
			desc = String(action["desc"])
		if id in equipped:
			draw_rect(Rect2(338, y + 5, 7, 7), Palette.GERMOGLIO)
		else:
			draw_rect(Rect2(338, y + 5, 7, 7), Palette.GERMOGLIO, false, 1.0)
		UiFont.draw(self, Vector2(352, y + 13), String(action["name"]), 12, Palette.AVENA)
		if action.has("esplorazione"):
			UiDraw.sparkle(self, Vector2(358 + UiFont.width(String(action["name"]), 12), y + 8), Palette.AVENA)
		var cost := Lang.t("%d linfa") % int(action.get("linfa", 0)) if int(action.get("spore", 0)) == 0 else Lang.t("%d spore") % int(action["spore"])
		UiFont.draw(self, Vector2(520, y + 13), cost, 11, Palette.RUGIADA, HORIZONTAL_ALIGNMENT_RIGHT, 70)
	draw_rect(Rect2(40, 280, 556, 1), Palette.PRUGNA)
	if _on_body and _note == "":
		var said := GrowthDraw.stat_lines(progress, Progression.STATS[_stat])
		UiFont.draw(self, Vector2(46, 294), said[0], 11, Palette.AVENA)
		UiFont.draw_multiline(self, Vector2(46, 308), said[1], 548, 11, Palette.TOPINA, 1)
	else:
		UiFont.draw_multiline(self, Vector2(46, 294), desc if _note == "" else _note, 548, 11, Palette.LILLA_GRIGIO if _note == "" else Palette.MIELE, 2)
	UiDraw.hints(self, Vector2(46, 327), [["Q/E", "eroe"], ["←/→", "colonna"], ["Invio", "nutri" if _on_body else "metti o togli"], [Options.key("micelio"), "Micelio"], [Options.key("squadra"), "chiudi"]], 10)


func _draw_face(c: Combatant, at: Vector2, scale: float) -> void:
	if not _textures.has(c.sprite_path):
		_textures[c.sprite_path] = load(c.sprite_path)
	draw_texture_rect_region(_textures[c.sprite_path], Rect2(at, Vector2(SPRITE, SPRITE) * scale), Rect2(0, 0, SPRITE, SPRITE))
