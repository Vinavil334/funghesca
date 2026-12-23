class_name MicelioPanel
extends Control
## Il Micelio delle abilità (all'Anello delle fate, tasto M): per ogni eroe tre rami che
## crescono dal suo ritratto verso l'alto. Un nodo si sblocca con i punti Micelio se l'eroe
## ha il livello e il nodo sotto nello stesso ramo è già sbloccato.
## Q/E = eroe, sinistra/destra = ramo, su/giù = nodo, Invio = sblocca, R = ridistribuisci, Esc = indietro.
## Se un'abilità nuova non entra tra le 4 in battaglia, chiede quale sostituire.
## Si apre anche in spedizione (Tab, poi M) per spendere i punti appena guadagnati; ridistribuire
## invece si può solo all'Anello (allow_refund).

signal closed

const TREE_X := [92, 222, 352]
const NODE_BOTTOM := 257
const NODE_STEP := 34
const ROOT := Vector2(222, 300)
const NODE_R := 11.0

var _heroes: Array = []
var _hero := 0
var _branch := 0
var _node := 0
var _note := ""
var _time := 0.0
var _textures := {}
## Abilità appena sbloccata che aspetta un posto tra le 4 in battaglia ("" = nessuna).
var _swap_new := ""
var _swap_index := 0
## R ridistribuisce i punti: solo all'Anello delle fate.
var allow_refund := true


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open(hero_index := 0, heroes: Array = []) -> void:
	_heroes = heroes.duplicate() if not heroes.is_empty() else GameState.recruited.duplicate()
	_hero = clampi(hero_index, 0, _heroes.size() - 1)
	_branch = 0
	_node = 0
	_note = ""
	_swap_new = ""
	_select_first_open()
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _id() -> String:
	return String(_heroes[_hero])


func _data() -> Dictionary:
	return GameData.combatants()["heroes"][_id()]


func _progress() -> Dictionary:
	return GameState.hero_progress(_id())


func _nodes(branch: int) -> Array:
	return Progression.branches(_data())[branch]["nodi"]


func _current() -> Dictionary:
	return _nodes(_branch)[_node]


## Il cursore parte dal primo nodo ancora da sbloccare del primo ramo.
func _select_first_open() -> void:
	var nodes := _nodes(_branch)
	_node = 0
	for k in nodes.size():
		if not Progression.is_unlocked(_data(), _progress(), String(nodes[k]["id"])):
			_node = k
			return
	_node = nodes.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	var pressed := key != null and key.pressed and not key.echo
	if _swap_new != "":
		_swap_input(event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		visible = false
		closed.emit()
	elif event.is_action_pressed("eroe_prec") or event.is_action_pressed("eroe_succ"):
		_hero = (_hero + (1 if event.is_action_pressed("eroe_succ") else _heroes.size() - 1)) % _heroes.size()
		_note = ""
		_select_first_open()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var count := Progression.branches(_data()).size()
		_branch = (_branch + (1 if event.is_action_pressed("ui_right") else count - 1)) % count
		_node = mini(_node, _nodes(_branch).size() - 1)
		_note = ""
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var count := _nodes(_branch).size()
		_node = (_node + (1 if event.is_action_pressed("ui_up") else count - 1)) % count
		_note = ""
	elif event.is_action_pressed("ui_accept"):
		_unlock()
	elif event.is_action_pressed("ridistribuisci") and not allow_refund:
		_note = "I punti Micelio si ridistribuiscono all'Anello delle fate, al villaggio."
	elif event.is_action_pressed("ridistribuisci"):
		Progression.refund_micelio(_data(), _progress())
		Progression.auto_equip(_data(), _progress(), Progression.learned(_data(), _progress()))
		_note = "Punti Micelio ridistribuiti: restano solo le abilità di partenza."
	elif not pressed and not event is InputEventJoypadButton:
		return
	# finestra in primo piano: gli altri tasti non arrivano alla mappa sotto
	get_viewport().set_input_as_handled()
	queue_redraw()


func _unlock() -> void:
	var node := _current()
	var id := String(node["id"])
	var before := Progression.learned(_data(), _progress())
	_note = Progression.unlock(_data(), _progress(), id)
	if Progression.is_passive(node) or before.has(id) or not Progression.is_unlocked(_data(), _progress(), id):
		return
	var equipped := Progression.equipped(_data(), _progress())
	if equipped.size() < Progression.MAX_EQUIPPED:
		var ids: Array[String] = [id]
		Progression.auto_equip(_data(), _progress(), ids)
		_note += " " + Lang.t("Pronta per la battaglia.")
	else:
		_swap_new = id
		_swap_index = 0


## Scelta di quale abilità lasciare a riposo per far posto alla nuova (o tenere quelle di ora).
func _swap_input(event: InputEvent) -> void:
	var options := Progression.equipped(_data(), _progress()).size() + 1
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_swap_index = (_swap_index + (1 if event.is_action_pressed("ui_down") else options - 1)) % options
	elif event.is_action_pressed("ui_cancel"):
		_swap_new = ""
		_note = "Abilità sbloccata: puoi equipaggiarla all'Anello."
	elif event.is_action_pressed("ui_accept"):
		var equipped := Progression.equipped(_data(), _progress())
		var new_name := String(GameData.actions()[_swap_new]["name"])
		if _swap_index < equipped.size():
			var old := equipped[_swap_index]
			Progression.replace_equip(_data(), _progress(), old, _swap_new)
			_note = Lang.t("%s al posto di %s.") % [new_name, GameData.actions()[old]["name"]]
		else:
			_note = Lang.t("%s resta a riposo: puoi equipaggiarla all'Anello.") % new_name
		_swap_new = ""
	queue_redraw()


func _node_pos(branch: int, k: int) -> Vector2:
	return Vector2(TREE_X[branch], NODE_BOTTOM - k * NODE_STEP)


func _draw() -> void:
	UiDraw.veil(self)
	var r := Rect2(20, 20, 600, 326)
	UiDraw.panel(self, r, "Micelio delle abilità")
	if _heroes.is_empty():
		return
	var data := _data()
	var progress := _progress()
	var level := int(progress["level"])
	var free := Progression.micelio_free(data, progress)
	UiFont.draw(self, Vector2(200, 40), Lang.t("%s · livello %d") % [data["name"], level], 13, Palette.MIELE)
	UiFont.draw(self, Vector2(424, 40), Lang.t("Punti Micelio: %d") % free, 13, Palette.ROSA_PALLIDO if free > 0 else Palette.TOPINA, HORIZONTAL_ALIGNMENT_RIGHT, 180)
	var rami := Progression.branches(data)
	# radici: dal ritratto alla base di ogni ramo
	for b in rami.size():
		var base := _node_pos(b, 0)
		var color := Palette.named(String(rami[b]["colore"]))
		color.a = 0.55
		_hypha(ROOT + Vector2(0, -12), base + Vector2(0, NODE_R), color, 2.0, b)
	_draw_portrait(data)
	for b in rami.size():
		_draw_branch(b, rami[b], data, progress)
	_draw_info(data, progress)
	var hints := [["Q/E", "eroe"], ["←/→", "ramo"], ["↑/↓", "nodo"], ["Invio", "sblocca"], ["R", "ridistribuisci"], ["Esc", "indietro"]]
	if not allow_refund:
		hints.remove_at(4)
	if _swap_new != "":
		hints = [["↑/↓", "scegli"], ["Invio", "conferma"], ["Esc", "più tardi"]]
	UiDraw.hints(self, Vector2(34, 330), hints, 9)


## Un filo di micelio un po' ondulato tra due punti.
func _hypha(a: Vector2, b: Vector2, color: Color, width: float, seed_value: int) -> void:
	var points := PackedVector2Array()
	var steps := 10
	for i in steps + 1:
		var t := float(i) / steps
		var p := a.lerp(b, t)
		p.x += roundf(sin(t * PI * 2.0 + seed_value) * 3.0 * sin(t * PI))
		points.append(p.round())
	draw_polyline(points, color, width)


func _draw_portrait(data: Dictionary) -> void:
	var path := String(data["sprite"])
	if not _textures.has(path):
		_textures[path] = load(path)
	draw_circle(ROOT, 17, Palette.MUSCHIO_SCURO)
	draw_arc(ROOT, 17, 0, TAU, 32, Palette.CORTECCIA, 2.0)
	var bob := roundf(sin(_time * 3.0))
	draw_texture_rect_region(_textures[path], Rect2(ROOT + Vector2(-12, -14 + bob), Vector2(24, 24)), Rect2(0, 0, 24, 24))


func _draw_branch(b: int, ramo: Dictionary, data: Dictionary, progress: Dictionary) -> void:
	var color := Palette.named(String(ramo["colore"]))
	var nodes: Array = ramo["nodi"]
	var x: int = TREE_X[b]
	var title_color := color if b == _branch else Palette.TOPINA
	UiFont.draw(self, Vector2(x - 60, 62), String(ramo["nome"]), 13, title_color, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if b == _branch:
		draw_rect(Rect2(x - 30, 66, 60, 1), color)
	# fili tra i nodi
	for k in range(1, nodes.size()):
		var lit := Progression.is_unlocked(data, progress, String(nodes[k]["id"]))
		var a := _node_pos(b, k - 1) + Vector2(0, -NODE_R)
		var c := _node_pos(b, k) + Vector2(0, NODE_R)
		_hypha(a, c, color if lit else Palette.PRUGNA, 2.0 if lit else 1.0, b * 7 + k)
	for k in nodes.size():
		_draw_node(_node_pos(b, k), nodes[k], color, data, progress, b == _branch and k == _node)


func _draw_node(at: Vector2, node: Dictionary, color: Color, data: Dictionary, progress: Dictionary, selected: bool) -> void:
	var id := String(node["id"])
	var unlocked := Progression.is_unlocked(data, progress, id)
	var can := Progression.unlock_problem(data, progress, id) == ""
	var passive := Progression.is_passive(node)
	var reached := int(progress["level"]) >= int(node["livello"])
	var fill := Palette.INCHIOSTRO_PROFONDO
	var edge := Palette.PRUGNA_CHIARA
	if unlocked:
		fill = color
		edge = Palette.AVENA
	elif can:
		fill = Palette.PRUGNA
		edge = color
		# chiama: un alone che pulsa
		var glow := color
		glow.a = 0.35 + 0.25 * sin(_time * 5.0)
		draw_circle(at, NODE_R + 4, glow)
	if passive:
		var d := NODE_R + 1
		var shape := PackedVector2Array([at + Vector2(0, -d), at + Vector2(d, 0), at + Vector2(0, d), at + Vector2(-d, 0)])
		draw_colored_polygon(shape, fill)
		shape.append(shape[0])
		draw_polyline(shape, edge, 1.0)
	else:
		draw_circle(at, NODE_R, fill)
		draw_arc(at, NODE_R, 0, TAU, 24, edge, 1.0)
	# dentro: una spora (abilità) o un puntino doppio (passivo)
	var inner := Palette.PRUGNA_NOTTE if unlocked else (color if can else Palette.PRUGNA)
	if passive:
		draw_rect(Rect2(at + Vector2(-3, -1), Vector2(2, 2)), inner)
		draw_rect(Rect2(at + Vector2(1, -1), Vector2(2, 2)), inner)
	else:
		draw_circle(at, 3.0, inner)
	if GameData.actions().has(id) and id in Progression.equipped(data, progress):
		UiDraw.check(self, at + Vector2(NODE_R - 1, -NODE_R + 1), Palette.GERMOGLIO)
	if not unlocked:
		var label := Lang.t("Lv %d") % int(node["livello"]) if not reached else Lang.t("%d pt") % int(node["costo"])
		UiFont.draw(self, at + Vector2(NODE_R + 4, 4), label, 10, Palette.TOPINA if not reached else Palette.MIELE)
	if selected:
		var nudge := roundf(sin(_time * 6.0))
		var tip := at + Vector2(-NODE_R - 4 + nudge, 0)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -4), tip + Vector2(-6, 4), tip]), Palette.MIELE)
		draw_arc(at, NODE_R + 2, 0, TAU, 24, Palette.MIELE, 1.0)


func _draw_info(data: Dictionary, progress: Dictionary) -> void:
	var box := Rect2(424, 54, 184, 266)
	draw_rect(box, Palette.PRUGNA_NOTTE)
	draw_rect(box, Palette.PRUGNA, false, 1.0)
	var x := box.position.x + 8
	var w := box.size.x - 16
	if _swap_new != "":
		_draw_swap(data, progress, x, w)
		return
	var node := _current()
	var id := String(node["id"])
	var ramo: Dictionary = Progression.branches(data)[_branch]
	var color := Palette.named(String(ramo["colore"]))
	UiFont.draw(self, Vector2(x, 74), Progression.node_name(node), 14, color)
	var desc := ""
	var kind := ""
	if Progression.is_passive(node):
		kind = "Passivo: sempre attivo"
		desc = String(node["desc"])
	else:
		var action: Dictionary = GameData.actions()[id]
		kind = Lang.t("%d linfa") % int(action.get("linfa", 0)) if int(action.get("spore", 0)) == 0 else Lang.t("%d spore") % int(action["spore"])
		kind = Lang.t("Abilità") + " · " + kind
		desc = String(action["desc"])
		if action.has("desc_esplorazione"):
			desc += " " + String(action["desc_esplorazione"])
	UiFont.draw(self, Vector2(x, 90), kind, 11, Palette.RUGIADA)
	var lines := UiFont.wrap_lines(desc, w, 11)
	var y := 108
	for line in lines:
		if y > 184:
			break
		UiFont.draw(self, Vector2(x, y), line, 11, Palette.LILLA_GRIGIO)
		y += 14
	# il ramo: a cosa serve
	var branch_lines := UiFont.wrap_lines(String(ramo["desc"]), w, 11)
	var by := 240 - branch_lines.size() * 14
	UiFont.draw(self, Vector2(x, by - 2), Lang.t("Ramo %s") % String(ramo["nome"]), 11, color)
	for i in branch_lines.size():
		UiFont.draw(self, Vector2(x, by + 12 + i * 14), branch_lines[i], 11, Palette.TOPINA)
	draw_rect(Rect2(x, 244, w, 1), Palette.PRUGNA)
	var status := ""
	var status_color := Palette.TOPINA
	if Progression.is_unlocked(data, progress, id):
		status = "Sbloccato."
		status_color = Palette.GERMOGLIO
	else:
		UiFont.draw(self, Vector2(x, 260), Lang.t("Livello %d · %d punti") % [int(node["livello"]), int(node["costo"])], 11, Palette.AVENA)
		var problem := Progression.unlock_problem(data, progress, id)
		status = "Invio per sbloccarlo." if problem == "" else problem
		status_color = Palette.MIELE if problem == "" else Palette.TOPINA
	if _note != "":
		status = _note
		status_color = Palette.ROSA_PALLIDO
	UiFont.draw_multiline(self, Vector2(x, 278), status, w, 11, status_color, 3)


func _draw_swap(data: Dictionary, progress: Dictionary, x: float, w: float) -> void:
	var new_name := String(GameData.actions()[_swap_new]["name"])
	UiFont.draw(self, Vector2(x, 74), new_name, 14, Palette.MIELE)
	UiFont.draw_multiline(self, Vector2(x, 92), Lang.t("Le abilità in battaglia sono già %d. Quale lascia il posto?") % Progression.MAX_EQUIPPED, w, 11, Palette.LILLA_GRIGIO, 3)
	var equipped := Progression.equipped(data, progress)
	var labels: Array[String] = []
	for id in equipped:
		labels.append(String(GameData.actions()[id]["name"]))
	labels.append("Tieni quelle di ora")
	for i in labels.size():
		var y := 142 + i * 22
		if i == _swap_index:
			UiDraw.selection(self, Rect2(x + 6, y - 1, w - 6, 20), _time)
		var color := Palette.AVENA if i < equipped.size() else Palette.TOPINA
		UiFont.draw(self, Vector2(x + 14, y + 14), labels[i], 12, color)
