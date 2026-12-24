class_name JournalPanel
extends Control
## Il diario (J, o dalla pausa): tre pagine, Missioni, Storia e Bestiario. Sinistra/destra
## cambiano pagina, su/giù scelgono la voce; nella Storia Invio fa rileggere un momento.
## Le voci vengono da Journal (logica pura). È un quaderno vero: due fogli scritti a inchiostro.

signal closed

const ROWS := 11
const ROW_H := 21
## I due fogli: l'elenco a sinistra, la voce scelta a destra.
const LEFT_PAGE := Rect2(34, 70, 230, 252)
const RIGHT_PAGE := Rect2(268, 70, 340, 252)
## Gli inchiostri sulla carta.
var ink: Color = Palette.HUMUS
var faded: Color = Palette.CORTECCIA
var red: Color = Palette.AMANITA_SCURA
var green: Color = Palette.MUSCHIO

var _page := 0
var _index := 0
var _scroll := 0
var _time := 0.0
var _dialogue := DialoguePanel.new()
var _sprites := {}


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dialogue)


func open(page := 0) -> void:
	_page = page
	_index = 0
	_scroll = 0
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


## Le voci della pagina: per la Storia la prima è il consiglio di Nonna Morchella.
func _entries() -> Array[Dictionary]:
	match _page:
		0:
			return Journal.missions(GameState.missions)
		1:
			var list: Array[Dictionary] = [{"id": "", "titolo": "Il consiglio di Nonna Morchella"}]
			list.append_array(Journal.story(GameState.story_seen))
			return list
		3:
			return Tutorial.notes(GameData.tutorial(), GameState.tutorial_seen)
	return Journal.bestiary(GameState.bestiary)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _dialogue.visible:
		return
	Sound.menu(event)
	var count := _entries().size()
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("diario"):
		visible = false
		closed.emit()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("eroe_succ"):
		open((_page + 1) % Journal.PAGES.size())
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("eroe_prec"):
		open((_page + Journal.PAGES.size() - 1) % Journal.PAGES.size())
	elif event.is_action_pressed("ui_down") and count > 0:
		_index = (_index + 1) % count
	elif event.is_action_pressed("ui_up") and count > 0:
		_index = (_index - 1 + count) % count
	elif event.is_action_pressed("ui_accept") and _page == 1 and _index > 0 and _index < count:
		_dialogue.play(GameState.told_lines(_entries()[_index]["battute"]))
	else:
		return
	_scroll = clampi(_scroll, _index - ROWS + 1, _index)
	get_viewport().set_input_as_handled()
	queue_redraw()


func _draw() -> void:
	if _dialogue.visible:
		return
	UiDraw.veil(self)
	var r := Rect2(24, 22, 592, 324)
	UiDraw.panel(self, r, "Diario")
	# linguette delle pagine
	var x := 44.0
	for i in Journal.PAGES.size():
		var label := String(Journal.PAGES[i])
		var w := UiFont.width(label, 13) + 20
		var tab := Rect2(x, 46, w, 20)
		draw_rect(tab, Palette.PRUGNA_CHIARA if i == _page else Palette.PRUGNA)
		if i == _page:
			draw_rect(Rect2(tab.position + Vector2(0, tab.size.y - 2), Vector2(w, 2)), Palette.MIELE)
		UiFont.draw(self, tab.position + Vector2(10, 15), label, 13, Palette.AVENA if i == _page else Palette.TOPINA)
		x += w + 6
	for page in [LEFT_PAGE, RIGHT_PAGE]:
		UiDraw.paper(self, page)
		for y in range(int(page.position.y) + 28, int(page.end.y) - 8, 21):  # righe del quaderno
			draw_rect(Rect2(page.position.x + 8, y, page.size.x - 18, 1), Palette.CORTECCIA_CHIARA)
	var entries := _entries()
	if entries.is_empty():
		var empty: String = ["Nessuna missione presa: passa dal Nodo del Micelio.", "", "Ancora nessun nemico: il bestiario si riempie combattendo.", "Ancora nessun appunto: Porcino ne scrive mentre si combatte."][_page]
		UiFont.draw_multiline(self, Vector2(48, 93), empty, 200, 12, faded)
	else:
		_index = clampi(_index, 0, entries.size() - 1)
		for row in mini(ROWS, entries.size() - _scroll):
			var i := _scroll + row
			var y := 80 + row * ROW_H
			if i == _index:
				draw_rect(Rect2(42, y - 2, 212, ROW_H - 1), Palette.CORTECCIA_CHIARA)
				UiDraw.symbol(self, 0, Vector2(39 + roundf(sin(_time * 6.0)), y + 5))
			_draw_entry_row(entries[i], Vector2(52, y + 13), i == _index)
		if _scroll > 0:
			UiDraw.arrow(self, Vector2(240, 78), Vector2i.UP, faded)
		if _scroll + ROWS < entries.size():
			UiDraw.arrow(self, Vector2(240, 78 + ROWS * ROW_H), Vector2i.DOWN, faded)
		_draw_detail(entries[_index], Rect2(284, 80, 308, 226))
	if _page == 2:
		UiFont.draw(self, Vector2(r.end.x - 150, 60), Lang.t("Incontrati: %d/%d") % [entries.size(), Journal.bestiary_total()], 11, Palette.TOPINA)
	var hints := [["←/→", "pagina"], ["↑/↓", "scegli"]]
	if _page == 1 and _index > 0:
		hints.append(["Invio", "rileggi"])
	hints.append([Options.key("diario"), "chiudi"])
	UiDraw.hints(self, Vector2(44, 334), hints, 10)


func _draw_entry_row(entry: Dictionary, at: Vector2, selected: bool) -> void:
	var color := red if selected else ink
	match _page:
		0:
			var done: bool = entry["stato"] == Missions.DONE
			if entry["stato"] == Missions.DELIVERED:
				UiDraw.check(self, at + Vector2(-6, -4), green)
				color = faded
			elif done:
				UiDraw.sparkle(self, at + Vector2(-6, -4), red)
			UiFont.draw(self, at + Vector2(4, 0), entry["titolo"], 12, color, HORIZONTAL_ALIGNMENT_LEFT, 196)
		1:
			if entry["id"] == "":
				UiDraw.sparkle(self, at + Vector2(-6, -4), red)
			UiFont.draw(self, at + Vector2(4, 0), entry["titolo"], 12, color, HORIZONTAL_ALIGNMENT_LEFT, 196)
		2:
			UiFont.draw(self, at + Vector2(4, 0), entry["nome"], 12, color, HORIZONTAL_ALIGNMENT_LEFT, 196)
		3:
			UiFont.draw(self, at + Vector2(4, 0), entry["titolo"], 12, color, HORIZONTAL_ALIGNMENT_LEFT, 196)


func _draw_detail(entry: Dictionary, area: Rect2) -> void:
	var x := area.position.x
	var y := area.position.y
	match _page:
		0:
			var m: Dictionary = entry["missione"]
			UiFont.draw(self, Vector2(x, y + 14), m["titolo"], 15, red)
			UiFont.draw(self, Vector2(x, y + 32), Lang.t("da %s") % m.get("mittente", ""), 11, faded)
			UiFont.draw_multiline(self, Vector2(x, y + 50), m["testo"], area.size.x, 12, ink, 6)
			var where := Missions.where(m)
			var status := Missions.progress_text(m, GameState.missions)
			UiFont.draw(self, Vector2(x, y + 158), status, 12, green if entry["stato"] != Missions.ACTIVE else red)
			if where != "":
				UiFont.draw(self, Vector2(x, y + 176), where, 11, faded)
			var prize: Dictionary = m.get("premio", {})
			var parts: Array[String] = []
			if int(prize.get("ghiande", 0)) > 0:
				parts.append(Lang.t("%d ghiande") % int(prize["ghiande"]))
			for item in prize.get("oggetti", {}):
				parts.append("%s x%d" % [GameData.items()[item]["name"], int(prize["oggetti"][item])])
			if not parts.is_empty():
				UiFont.draw_multiline(self, Vector2(x, y + 194), Lang.t("Premio: %s") % ", ".join(parts), area.size.x, 11, faded, 2)
		1:
			UiFont.draw(self, Vector2(x, y + 14), entry["titolo"], 15, red)
			if entry["id"] == "":
				UiFont.draw_multiline(self, Vector2(x, y + 36), Options.fill_keys(GameState.current_hint()), area.size.x, 12, ink, 9)
				return
			var lines: Array = GameState.told_lines(entry["battute"])
			var text_y := y + 36
			for i in mini(4, lines.size()):
				UiFont.draw(self, Vector2(x, text_y), String(lines[i][0]), 11, red)
				UiFont.draw_multiline(self, Vector2(x, text_y + 14), String(lines[i][1]), area.size.x, 11, ink, 2)
				text_y += 44
			if lines.size() > 4:
				UiFont.draw(self, Vector2(x, text_y + 4), Lang.t("... e altre %d battute") % (lines.size() - 4), 11, faded)
		3:
			UiFont.draw(self, Vector2(x, y + 14), entry["titolo"], 15, red)
			var line := FloorEvents.voice(entry.get("voci", []), GameState.party_ids())
			if line.is_empty():
				line = entry["voci"][0]
			UiFont.draw(self, Vector2(x, y + 38), String(GameData.combatants()["heroes"][line[0]]["name"]), 11, red)
			UiFont.draw_multiline(self, Vector2(x, y + 52), String(line[1]), area.size.x, 12, ink, 5)
			var kx := x
			for pair in entry.get("tasti", []):
				var key := String(pair[0])
				if key != "":
					kx += UiDraw.key_cap(self, Vector2(kx, y + 140), Options.key(key.substr(1)) if key.begins_with("@") else key) + 4
				UiFont.draw(self, Vector2(kx, y + 141), String(pair[1]), 11, ink)
				kx += UiFont.width(String(pair[1]), 11) + 12
		2:
			var id: String = entry["id"]
			var data: Dictionary = GameData.combatants()["enemies"][id]
			draw_rect(Rect2(x, y, 52, 52), Palette.CORTECCIA_CHIARA)
			draw_rect(Rect2(x, y, 52, 52), faded, false, 2.0)
			draw_texture_rect_region(_sprite(id, String(data["sprite"])), Rect2(x + 2, y + 2, 48, 48), Rect2(0, 0, 24, 24))
			UiFont.draw(self, Vector2(x + 62, y + 18), entry["nome"], 15, red)
			UiFont.draw_multiline(self, Vector2(x + 62, y + 30), String(data.get("bestiario", "")), area.size.x - 62, 11, ink, 4)
			var facts := Journal.enemy_facts(id, GameState.bestiary.get(id, {}))
			var fy := y + 92
			for line in facts:
				UiFont.draw_multiline(self, Vector2(x, fy), line, area.size.x, 11, faded, 2)
				fy += 18 if UiFont.width(line, 11) <= area.size.x else 32


func _sprite(id: String, path: String) -> Texture2D:
	if not _sprites.has(id):
		_sprites[id] = load(path)
	return _sprites[id]
