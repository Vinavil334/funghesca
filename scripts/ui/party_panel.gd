class_name PartyPanel
extends Control
## La squadra, sulla mappa (Tab, anche in spedizione): per ogni eroe PV, linfa, esperienza,
## statistiche e abilità. Sinistra/destra cambiano eroe, su/giù scorrono le abilità imparate,
## Invio ne mette o toglie una tra le 4 in battaglia, M apre il Micelio delle abilità per spendere
## i punti Micelio. Esc o Tab chiudono. Nel Pozzo delle ife (da soli) sinistra/destra passa dalle
## abilità ai punti Nutrienti, che lì si spendono qui (Invio) invece che all'Anello.

const SPRITE := 24
const GEAR_TEX := preload("res://art/items/gear.png")

var _party: Array[Combatant] = []
var _hero := 0
var _index := 0
var _note := ""
var _time := 0.0
var _textures := {}
var _micelio: MicelioPanel
## Nel pozzo: vero quando a destra ci sono i Nutrienti da spendere invece delle abilità.
var _nutrients := false
const STAT_NAMES := {"vigore": "Vigore (PV)", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello (difesa)", "spora": "Spora (stati, cure)", "ifa": "Ifa (velocità)"}


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_nutrients = false
	_hero = clampi(_hero, 0, _party.size() - 1)
	_index = 0
	_note = ""
	visible = true
	queue_redraw()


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
	var close_key: bool = event.is_action_pressed("squadra")
	var skills := _skills()
	if _nutrients:
		skills.assign(Progression.STATS)
	if event.is_action_pressed("ui_cancel") or close_key:
		visible = false
	elif GameState.in_endless() and (event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left")):
		_nutrients = not _nutrients
		_index = 0
		_note = ""
	elif _nutrients and event.is_action_pressed("ui_accept"):
		var stat := String(Progression.STATS[_index])
		if Progression.spend_point(_progress(), stat):
			_note = Lang.t("+%d %s.") % [int(Progression.POINT_VALUE[stat]), Lang.t(STAT_NAMES[stat])]
		else:
			_note = "Non ci sono punti Nutrienti da spendere."
		_party = GameState.build_party()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
		var step := 1 if event.is_action_pressed("ui_right") else -1
		_hero = (_hero + step + _party.size()) % _party.size()
		_index = 0
		_note = ""
	elif event.is_action_pressed("ui_down") and not skills.is_empty():
		_index = (_index + 1) % skills.size()
	elif event.is_action_pressed("ui_up") and not skills.is_empty():
		_index = (_index - 1 + skills.size()) % skills.size()
	elif event.is_action_pressed("micelio"):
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
	# a sinistra: ritratto, barre, statistiche
	var face := Rect2(46, 62, 54, 54)
	draw_rect(face, Palette.MUSCHIO_SCURO)
	draw_rect(face, Palette.CORTECCIA, false, 2.0)
	_draw_face(c, face.position + Vector2(3, 3 + roundf(sin(_time * 4.0))), 2.0)
	UiFont.draw(self, Vector2(112, 76), Lang.t("%s · livello %d") % [c.name, c.level], 13, Palette.MIELE)
	var need := Progression.xp_to_next(c.level)
	UiFont.draw(self, Vector2(112, 92), Lang.t("esperienza %d/%d") % [int(progress.get("xp", 0)), need], 11, Palette.TOPINA)
	UiDraw.bar(self, Rect2(112, 98, 160, 4), float(progress.get("xp", 0)) / maxf(1.0, need), Palette.MIELE)
	UiFont.draw(self, Vector2(112, 116), Lang.t(Lang.t("PV %d/%d")) % [c.hp, c.max_hp], 11, Palette.LILLA_GRIGIO)
	UiDraw.bar(self, Rect2(170, 110, 102, 4), float(c.hp) / c.max_hp, Palette.GERMOGLIO)
	UiFont.draw(self, Vector2(112, 130), Lang.t("Linfa %d/%d") % [c.linfa, c.max_linfa], 11, Palette.LILLA_GRIGIO)
	UiDraw.bar(self, Rect2(170, 124, 102, 4), float(c.linfa) / maxf(1.0, c.max_linfa), Palette.RUGIADA)
	var stats := [["Forza", c.forza], ["Cappello (difesa)", c.cappello], ["Spora (stati, cure)", c.spora], ["Ifa (velocità)", c.ifa]]
	for i in stats.size():
		var y := 154 + i * 17
		UiFont.draw(self, Vector2(50, y), stats[i][0], 13, Palette.LILLA_GRIGIO)
		UiFont.draw(self, Vector2(230, y), str(stats[i][1]), 13, Palette.AVENA, HORIZONTAL_ALIGNMENT_RIGHT, 40)
	# equipaggiamento: si guarda qui, si cambia all'Anello
	var worn := Equipment.worn(progress)
	for i in Equipment.SLOTS.size():
		var box := Rect2(50 + i * 22, 212, 20, 20)
		draw_rect(box, Palette.INCHIOSTRO)
		draw_rect(box, Palette.PRUGNA, false, 1.0)
		var piece_id := String(worn.get(Equipment.SLOTS[i], ""))
		if piece_id != "":
			draw_texture_rect_region(GEAR_TEX, box, Rect2(int(Equipment.piece(piece_id)["icona"]) * SPRITE, 0, SPRITE, SPRITE))
	UiFont.draw(self, Vector2(120, 226), "Lo lasciano i guardiani del pozzo" if GameState.in_endless() else "Si cambia all'Anello delle fate", 10, Palette.TOPINA)
	var free := Progression.micelio_free(_data(), progress)
	UiFont.draw(self, Vector2(50, 246), Lang.t("Punti Nutrienti da spendere: %d") % int(progress.get("nutrienti", 0)), 11, Palette.MIELE if int(progress.get("nutrienti", 0)) > 0 else Palette.TOPINA)
	UiFont.draw(self, Vector2(50, 260), Lang.t("Punti Micelio da spendere: %d") % free, 11, Palette.MIELE if free > 0 else Palette.TOPINA)
	var where := "Nel pozzo i Nutrienti si spendono qui: sinistra o destra." if GameState.in_endless() else "Nutrienti all'Anello delle fate, Micelio anche qui con M."
	UiFont.draw_multiline(self, Vector2(50, 274), where, 230, 11, Palette.TOPINA)
	UiDraw.divider(self, 290, 62, 290)
	if _nutrients:
		_draw_nutrients(c, progress)
		return
	# a destra: abilità
	var skills := _skills()
	var equipped := Progression.equipped(_data(), progress)
	UiFont.draw(self, Vector2(304, 72), Lang.t("In battaglia: %d su %d") % [equipped.size(), Progression.MAX_EQUIPPED], 11, Palette.MIELE)
	var desc := ""
	for i in skills.size():
		var id := skills[i]
		var action: Dictionary = GameData.actions()[id]
		var y := 80 + i * 17
		if i == _index:
			UiDraw.selection(self, Rect2(300, y, 296, 16), _time)
			desc = String(action["desc"])
		if id in equipped:
			draw_rect(Rect2(306, y + 5, 7, 7), Palette.GERMOGLIO)
		else:
			draw_rect(Rect2(306, y + 5, 7, 7), Palette.GERMOGLIO, false, 1.0)
		UiFont.draw(self, Vector2(320, y + 13), String(action["name"]), 12, Palette.AVENA)
		if action.has("esplorazione"):
			UiDraw.sparkle(self, Vector2(326 + UiFont.width(String(action["name"]), 12), y + 8), Palette.AVENA)
		var cost := Lang.t("%d linfa") % int(action.get("linfa", 0)) if int(action.get("spore", 0)) == 0 else Lang.t("%d spore") % int(action["spore"])
		UiFont.draw(self, Vector2(520, y + 13), cost, 11, Palette.RUGIADA, HORIZONTAL_ALIGNMENT_RIGHT, 70)
	draw_rect(Rect2(300, 286, 296, 1), Palette.PRUGNA_CHIARA)
	UiFont.draw_multiline(self, Vector2(304, 298), desc if _note == "" else _note, 290, 11, Palette.LILLA_GRIGIO, 2)
	UiDraw.hints(self, Vector2(46, 326), [["←/→", "Nutrienti" if GameState.in_endless() else "eroe"], ["↑/↓", "abilità"], ["Invio", "metti o togli"], [Options.key("micelio"), "Micelio"], [Options.key("squadra"), "chiudi"]], 10)


## Nel pozzo: i punti Nutrienti si spendono da qui, una statistica alla volta.
func _draw_nutrients(c: Combatant, progress: Dictionary) -> void:
	var points := int(progress.get("nutrienti", 0))
	UiFont.draw(self, Vector2(304, 72), Lang.t("Punti Nutrienti: %d") % points, 11, Palette.MIELE if points > 0 else Palette.TOPINA)
	var values := {"vigore": c.max_hp, "linfa": c.max_linfa, "forza": c.forza, "cappello": c.cappello, "spora": c.spora, "ifa": c.ifa}
	for i in Progression.STATS.size():
		var stat := String(Progression.STATS[i])
		var y := 82 + i * 22
		if i == _index:
			UiDraw.selection(self, Rect2(300, y, 296, 20), _time)
		UiFont.draw(self, Vector2(310, y + 15), STAT_NAMES[stat], 13, Palette.AVENA)
		UiFont.draw(self, Vector2(470, y + 15), str(values[stat]), 13, Palette.AVENA, HORIZONTAL_ALIGNMENT_RIGHT, 40)
		UiFont.draw(self, Vector2(520, y + 15), Lang.t("+%d a punto") % int(Progression.POINT_VALUE[stat]), 11, Palette.RUGIADA, HORIZONTAL_ALIGNMENT_RIGHT, 70)
	draw_rect(Rect2(300, 286, 296, 1), Palette.PRUGNA_CHIARA)
	var desc := "I punti oltre uno per livello in una statistica valgono un terzo: conviene dividerli."
	UiFont.draw_multiline(self, Vector2(304, 298), desc if _note == "" else _note, 290, 11, Palette.LILLA_GRIGIO, 2)
	UiDraw.hints(self, Vector2(46, 326), [["←/→", "abilità"], ["↑/↓", "statistica"], ["Invio", "spendi un punto"], [Options.key("squadra"), "chiudi"]], 10)


func _draw_face(c: Combatant, at: Vector2, scale: float) -> void:
	if not _textures.has(c.sprite_path):
		_textures[c.sprite_path] = load(c.sprite_path)
	draw_texture_rect_region(_textures[c.sprite_path], Rect2(at, Vector2(SPRITE, SPRITE) * scale), Rect2(0, 0, SPRITE, SPRITE))
