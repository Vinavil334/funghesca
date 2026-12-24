class_name MicelioPanel
extends Control
## Il Micelio di un eroe, visto in sezione (all'Anello delle fate e dalla squadra, tasto M). In alto
## il fungo sull'erba con i compagni accanto; sotto, nella terra, i suoi tre fili che scendono e si
## intrecciano. Si sbloccano i nodi con i punti Micelio (regole in Progression.unlock_problem); dove
## due fili si incrociano c'è un nodo d'intreccio, in fondo il cuore. I fili che corrono sotto l'erba
## verso i compagni sono i legami (Bonds): si scelgono anche loro, per leggerli.
## Q/E = eroe, frecce = nodo vicino, Invio = sblocca, R = ridistribuisci, Esc = indietro.
## Se un'abilità nuova non entra tra le 4 in battaglia, chiede quale sostituire.
## Si apre anche in spedizione (Tab, poi M) per spendere i punti appena guadagnati; ridistribuire
## invece si può solo all'Anello (allow_refund).

signal closed

const SOIL_TEX := preload("res://art/ui/micelio_terra.png")
const SOIL := Rect2(26, 25, 392, 292)
const CARD := Rect2(428, 44, 180, 270)
const COLUMNS := [92, 222, 352]
const FIRST_ROW := 100
const ROW := 33
const GRASS := 67
const HEART := Vector2(222, 298)
## In che colonna sta ogni filo, riga per riga: è la treccia (gli scambi cadono sugli intrecci).
const BRAID := [[0, 0, 1, 2, 2, 2], [1, 1, 0, 0, 1, 1], [2, 2, 2, 1, 0, 0]]
const FRIENDS_X := [60, 128, 300, 346, 392]

var _heroes: Array = []
var _hero := 0
## Il nodo scelto (id), o "@eroe" per un legame.
var _at := ""
var _note := ""
var _time := 0.0
var _textures := {}
## Abilità appena sbloccata che aspetta un posto tra le 4 in battaglia ("" = nessuna).
var _swap_new := ""
var _swap_index := 0
## Il nodo appena sbloccato e da quanto (per la fioritura).
var _bloom := ""
var _bloom_time := 9.0
## R ridistribuisce i punti: solo all'Anello delle fate.
var allow_refund := true
## Quello che si muove (scintille nei fili, cursore, fungo) si disegna sopra, su un nodo a parte:
## la terra e i fili si ridisegnano solo quando cambia qualcosa.
var _living: Control
## Porcino che spiega fili e legami, la prima volta: un biglietto sulla terra ancora vuota.
var _guide := PanelGuide.new(Rect2(34, 226, 376, 84))


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_living = Control.new()
	_living.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_living)
	_living.draw.connect(_draw_living)
	add_child(_guide)


func open(hero_index := 0, heroes: Array = []) -> void:
	_heroes = heroes.duplicate() if not heroes.is_empty() else GameState.recruited.duplicate()
	_hero = clampi(hero_index, 0, _heroes.size() - 1)
	_note = ""
	_swap_new = ""
	_bloom = ""
	_select_first_open()
	visible = true
	_guide.open("micelio", {"punto_micelio": Progression.can_grow_node(_data(), _progress())})
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_bloom_time += delta
		_living.queue_redraw()
		if _swap_new != "":
			queue_redraw()


func _id() -> String:
	return String(_heroes[_hero])


func _data() -> Dictionary:
	return GameData.combatants()["heroes"][_id()]


func _progress() -> Dictionary:
	return GameState.hero_progress(_id())


## Il cursore parte dal primo nodo che si può sbloccare; se non ce ne sono, dalla base.
func _select_first_open() -> void:
	_at = String(Progression.branches(_data())[0]["nodi"][0]["id"])
	for node in Progression.all_nodes(_data()):
		if Progression.unlock_problem(_data(), _progress(), String(node["id"])) == "":
			_at = String(node["id"])
			return


# --- dove stanno le cose -------------------------------------------------------------------------

func _strand_pos(branch: int, k: int) -> Vector2:
	return Vector2(COLUMNS[BRAID[branch][k]], FIRST_ROW + k * ROW)


func _node_pos(node: Dictionary) -> Vector2:
	if node.has("intrecci_servono"):
		return HEART
	if node.has("tra"):
		var row := int(node["dopo"])
		var x := 0.0
		for b in _strands_of(node):
			x += _strand_pos(b, row).x / 2.0
		return Vector2(x, FIRST_ROW + row * ROW + ROW / 2.0)
	return _strand_pos(int(node["ramo"]), int(node["pos"]))


## Gli indici dei due fili di un intreccio.
func _strands_of(node: Dictionary) -> Array:
	var rami := Progression.branches(_data())
	return range(rami.size()).filter(func(b: int) -> bool: return rami[b]["id"] in node["tra"])


func _colors_of(node: Dictionary) -> Array:
	var rami := Progression.branches(_data())
	if node.has("intrecci_servono"):
		return []
	if node.has("tra"):
		var both := _strands_of(node)
		# a sinistra il colore del filo che arriva da sinistra
		both.sort_custom(func(a: int, b: int) -> bool: return _strand_pos(a, int(node["dopo"])).x < _strand_pos(b, int(node["dopo"])).x)
		return both.map(func(b: int) -> String: return String(rami[b]["colore"]))
	return [String(rami[int(node["ramo"])]["colore"])]


func _friends() -> Array:
	if GameState.in_endless():
		return []
	return GameState.recruited.filter(func(id: String) -> bool: return id != _id())


func _friend_pos(id: String) -> Vector2:
	return Vector2(FRIENDS_X[_friends().find(id) % FRIENDS_X.size()], GRASS - 12)


func _open(id: String) -> bool:
	return Progression.is_unlocked(_data(), _progress(), id)


# --- comandi -------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	Sound.menu(event)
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
		_bloom = ""
		_guide.close()
		_select_first_open()
	elif event.is_action_pressed("ui_left"):
		_move(Vector2.LEFT)
	elif event.is_action_pressed("ui_right"):
		_move(Vector2.RIGHT)
	elif event.is_action_pressed("ui_up"):
		_move(Vector2.UP)
	elif event.is_action_pressed("ui_down"):
		_move(Vector2.DOWN)
	elif event.is_action_pressed("ui_accept"):
		if not _at.begins_with("@"):
			_unlock()
	elif event.is_action_pressed("ridistribuisci") and not allow_refund:
		_note = "Per ridistribuire i punti serve l'Anello delle fate, al villaggio."
	elif event.is_action_pressed("ridistribuisci"):
		Progression.refund_micelio(_data(), _progress())
		Progression.auto_equip(_data(), _progress(), Progression.learned(_data(), _progress()))
		_note = "I fili si ritirano: tutti i punti sono di nuovo liberi."
	elif not pressed and not event is InputEventJoypadButton:
		return
	# finestra in primo piano: gli altri tasti non arrivano alla mappa sotto
	get_viewport().set_input_as_handled()
	queue_redraw()


## Il cursore va al nodo più vicino in quella direzione (contando anche i compagni sull'erba).
func _move(dir: Vector2) -> void:
	var places := {}
	for node in Progression.all_nodes(_data()):
		places[String(node["id"])] = _node_pos(Progression.find_node(_data(), String(node["id"])))
	for friend in _friends():
		places["@" + friend] = _friend_pos(friend)
	var here: Vector2 = places.get(_at, HEART)
	var best := ""
	var best_score := INF
	for id in places:
		var d: Vector2 = places[id] - here
		var along := d.dot(dir)
		var side := absf(d.dot(Vector2(dir.y, dir.x)))
		# ai lati si guarda quasi solo la stessa riga; in su e in giù si può seguire un filo in diagonale
		if along < 6.0 or (dir.x != 0.0 and side > along * 1.2):
			continue
		var score := along + side * (2.4 if dir.x != 0.0 else 0.45)
		if score < best_score:
			best = id
			best_score = score
	if best != "":
		_at = best
		_note = ""
		# il biglietto si toglie quando si scende fin lì, o quando ha detto quello che doveva
		if _guide.covers(places[best]) or _guide.step_id() == "primo_nodo":
			_guide.close()


func _unlock() -> void:
	var node := Progression.find_node(_data(), _at)
	var before := _open(_at)
	_note = Progression.unlock(_data(), _progress(), _at)
	if before or not _open(_at):
		return
	_bloom = _at
	_bloom_time = 0.0
	_guide.close()
	_guide.happen("nodo")
	if Progression.is_passive(node):
		return
	var equipped := Progression.equipped(_data(), _progress())
	if equipped.size() < Progression.MAX_EQUIPPED:
		var ids: Array[String] = [_at]
		Progression.auto_equip(_data(), _progress(), ids)
		_note += " " + Lang.t("Pronta per la battaglia.")
	elif not _at in equipped:
		_swap_new = _at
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


# --- la terra e i fili ---------------------------------------------------------------------------

func _draw() -> void:
	UiDraw.veil(self)
	UiDraw.panel(self, Rect2(20, 20, 600, 326))
	if _heroes.is_empty():
		return
	draw_texture_rect(SOIL_TEX, SOIL, false)
	draw_rect(SOIL, Palette.PRUGNA_NOTTE, false, 1.0)
	UiDraw.title_tab(self, Vector2(38, 11), "Micelio")
	var data := _data()
	var progress := _progress()
	for friend in _friends():
		_draw_bond(friend)
	var rami := Progression.branches(data)
	for b in rami.size():
		_draw_strand(b, rami[b])
	for x in Progression.crossings(data):
		if _open(String(x["id"])) and _open(String(Progression.heart(data)["id"])):
			_thread(_node_pos(x), HEART, Palette.LUCCIOLA, true, 40)
	for raw in Progression.all_nodes(data):
		var node := Progression.find_node(data, String(raw["id"]))
		_draw_node(node, data, progress)
	_draw_card(data, progress)
	var free := Progression.micelio_free(data, progress)
	UiFont.draw(self, Vector2(428, 38), Lang.t("Punti Micelio: %d") % free, 12, Palette.MIELE if free > 0 else Palette.TOPINA)
	var hints := [["Q/E", "eroe"], ["frecce", "segui i fili"], ["Invio", "sblocca"], ["R", "ridistribuisci"], ["Esc", "indietro"]]
	if not allow_refund:
		hints.remove_at(3)
	if _swap_new != "":
		hints = [["↑/↓", "scegli"], ["Invio", "conferma"], ["Esc", "più tardi"]]
	UiDraw.hints(self, Vector2(34, 333), hints, 9)


## Il percorso di un filo tra due punti: parte e arriva dritto, ondeggia in mezzo. Un punto per pixel.
func _path(a: Vector2, b: Vector2, seed_value: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var flat := absf(b.x - a.x) > absf(b.y - a.y) * 3.0
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for i in steps + 1:
		var t := float(i) / maxf(1.0, steps)
		var ease_t := t * t * (3.0 - 2.0 * t)
		var p := Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t if flat else lerpf(t, ease_t, 0.6)))
		var sway := sin(t * PI * 2.0 + seed_value * 1.7) * 2.5 * sin(t * PI)
		if flat:
			p.y += sway + sin(t * PI) * (6.0 + seed_value % 3 * 2.0)
		else:
			p.x += sway
		points.append(p.round())
	return points


## Un filo di micelio: acceso è spesso, chiaro e con i suoi pelucchi; spento si intravede appena.
func _thread(a: Vector2, b: Vector2, color: Color, lit: bool, seed_value: int, thick := 2) -> void:
	var points := _path(a, b, seed_value)
	if not lit:
		var faint := color.lerp(Palette.HUMUS, 0.55)
		for i in points.size():
			if i % 5 < 3:
				draw_rect(Rect2(points[i], Vector2(1, 1)), faint)
		return
	for p in points:
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(thick + 2, 3)), Palette.PRUGNA_NOTTE)
	for i in range(6, points.size() - 4, 7):
		# pelucchi: ife sottili che cercano ai lati
		var side := 1 if (i * 13 + seed_value * 7) % 4 < 2 else -1
		var hair := points[i]
		for k in 3 + (i * 5 + seed_value) % 5:
			hair += Vector2(side, 1 if (k + i) % 3 != 0 else 0)
			draw_rect(Rect2(hair, Vector2(1, 1)), color.lerp(Palette.HUMUS, 0.35))
	for p in points:
		draw_rect(Rect2(p, Vector2(thick, 1)), color)
	for i in range(0, points.size(), 3):
		draw_rect(Rect2(points[i], Vector2(1, 1)), color.lerp(Palette.PANNA, 0.45))


## I tratti di un filo, dall'eroe in giù: [da, a, acceso, seme]. Dove c'è un intreccio ci passa.
func _strand_runs(b: int, ramo: Dictionary) -> Array:
	var nodes: Array = ramo["nodi"]
	var runs := [[Vector2(COLUMNS[1], GRASS + 2), _strand_pos(b, 0), _open(String(nodes[0]["id"])), b]]
	for k in range(1, nodes.size()):
		var up := _open(String(nodes[k - 1]["id"]))
		var down := _open(String(nodes[k]["id"]))
		var from := _strand_pos(b, k - 1)
		var to := _strand_pos(b, k)
		var cross := {}
		for x in Progression.crossings(_data()):
			if ramo["id"] in x["tra"] and int(x["dopo"]) == k - 1:
				cross = x
		if cross.is_empty():
			runs.append([from, to, up and down, b * 7 + k])
		else:
			var knot := _open(String(cross["id"]))
			var mid := _node_pos(cross)
			runs.append([from, mid, up and (down or knot), b * 7 + k])
			runs.append([mid, to, down and (up or knot), b * 7 + k + 3])
	return runs


func _draw_strand(b: int, ramo: Dictionary) -> void:
	var color := Palette.named(String(ramo["colore"]))
	for run in _strand_runs(b, ramo):
		_thread(run[0], run[1], color, run[2], run[3])
	# il nome del filo, accanto al primo tratto
	var at := _strand_pos(b, 0)
	var name := Lang.t(String(ramo["nome"]))
	var w := UiFont.width(name, 11)
	var pos := Vector2(at.x + 9, at.y + 21) if b < 2 else Vector2(SOIL.end.x - w - 6, at.y - 16)
	var shade := Palette.PRUGNA_NOTTE
	shade.a = 0.6
	draw_rect(Rect2(pos.x - 3, pos.y - 10, w + 6, 13), shade)
	UiFont.draw(self, pos, name, 11, color)


## Il filo sotto l'erba verso un compagno: più il legame è forte, più è spesso.
func _draw_bond(friend: String) -> void:
	var grade := Bonds.grade(GameState.bonds, _id(), friend)
	var from := Vector2(COLUMNS[1], GRASS + 3)
	var to := Vector2(_friend_pos(friend).x, GRASS + 3)
	var seed_value: int = _friends().find(friend) * 2
	_thread(from, to, Palette.AVENA if grade > 0 else Palette.TOPINA, grade > 0, seed_value, maxi(1, grade))


func _draw_node(node: Dictionary, data: Dictionary, progress: Dictionary) -> void:
	var id := String(node["id"])
	var at := _node_pos(node)
	var unlocked := _open(id)
	var problem := Progression.unlock_problem(data, progress, id)
	GrowthDraw.node(self, at, node, _colors_of(node), unlocked, problem == "")
	if GameData.actions().has(id) and id in Progression.equipped(data, progress):
		UiDraw.check(self, at + Vector2(6, -5), Palette.PANNA)


# --- quello che si muove -------------------------------------------------------------------------

func _draw_living() -> void:
	if not visible or _heroes.is_empty():
		return
	var data := _data()
	var progress := _progress()
	# la linfa che scorre nei fili accesi, dall'eroe verso il fondo
	var rami := Progression.branches(data)
	for b in rami.size():
		var color := Palette.named(String(rami[b]["colore"])).lerp(Palette.PANNA, 0.7)
		for run in _strand_runs(b, rami[b]):
			if not run[2]:
				continue
			var a: Vector2 = run[0]
			var t := fposmod(_time * 0.55 - a.y / 90.0 - b * 0.3, 1.6)
			if t < 1.0:
				var points := _path(a, run[1], run[3])
				var p := points[int(t * (points.size() - 1))]
				_living.draw_rect(Rect2(p - Vector2(1, 1), Vector2(4, 4)), color)
	for friend in _friends():
		var at := _friend_pos(friend)
		var here: bool = friend in GameState.party_ids()
		_sprite(friend, at, Color.WHITE if here else Color(0.6, 0.55, 0.65), 0.0)
	_sprite(_id(), Vector2(COLUMNS[1], GRASS - 12), Color.WHITE, roundf(absf(sin(_time * 2.4))))
	UiFont.draw(_living, Vector2(COLUMNS[1] - 80, 39), Lang.t("%s · livello %d") % [data["name"], int(progress["level"])], 12, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, 160)
	# i nodi pronti respirano
	for raw in Progression.all_nodes(data):
		var id := String(raw["id"])
		if Progression.unlock_problem(data, progress, id) == "":
			var glow := Palette.LUCCIOLA
			glow.a = 0.35 + 0.35 * sin(_time * 4.0)
			GrowthDraw.pixel_ring(_living, _node_pos(Progression.find_node(data, id)), 12 + int(_time * 2.0) % 2, glow)
	if _at.begins_with("@"):
		_cursor(_friend_pos(_at.substr(1)), 14)
	else:
		_cursor(_node_pos(Progression.find_node(data, _at)), 17 if _at == String(Progression.heart(data).get("id", "")) else 13)
	if _bloom != "" and _bloom_time < 0.9:
		_draw_bloom(_node_pos(Progression.find_node(data, _bloom)))


func _sprite(id: String, at: Vector2, tint: Color, bob: float) -> void:
	var path := String(GameData.combatants()["heroes"][id]["sprite"])
	if not _textures.has(path):
		_textures[path] = load(path)
	_living.draw_texture_rect_region(_textures[path], Rect2(at - Vector2(12, 12 + bob), Vector2(24, 24)), Rect2(0, 0, 24, 24), tint)


## Quattro angoli che si stringono attorno a quello che si guarda.
func _cursor(at: Vector2, r: float) -> void:
	var reach := r + roundf(sin(_time * 6.0) + 1.0)
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = (at + d * reach).round()
		_living.draw_rect(Rect2(corner - Vector2(5 if d.x > 0 else 0, 1), Vector2(6, 2)), Palette.MIELE)
		_living.draw_rect(Rect2(corner - Vector2(1, 5 if d.y > 0 else 0), Vector2(2, 6)), Palette.MIELE)


## Un nodo che si apre: spore che schizzano e un anello che si allarga.
func _draw_bloom(at: Vector2) -> void:
	var t := _bloom_time / 0.9
	var ring := Palette.PANNA
	ring.a = 1.0 - t
	GrowthDraw.pixel_ring(_living, at, int(10 + t * 22), ring, 1.0, 2)
	for k in 14:
		var angle := k * TAU / 14 + (k % 3) * 0.2
		var far := (12 + (k * 5) % 9) + t * (18 + (k * 7) % 14)
		var size := 2 if t < 0.6 else 1
		var p := at + Vector2(cos(angle), sin(angle)) * far + Vector2(0, t * t * 8)
		_living.draw_rect(Rect2(p.round(), Vector2(size, size)), Palette.LUCCIOLA if k % 2 == 0 else Palette.PANNA)


# --- il biglietto a destra -----------------------------------------------------------------------

func _draw_card(data: Dictionary, progress: Dictionary) -> void:
	UiDraw.paper(self, CARD)
	var x := CARD.position.x + 12
	var w := CARD.size.x - 24
	if _swap_new != "":
		_draw_swap(data, progress, x, w)
	elif _at.begins_with("@"):
		_draw_bond_card(_at.substr(1), x, w)
	else:
		_draw_node_card(data, progress, x, w)


## Scrive un paragrafo e restituisce la riga dopo.
func _write(x: float, y: float, w: float, text: String, color: Color) -> float:
	for line in UiFont.wrap_lines(Lang.t(text), w, 11):
		UiFont.draw(self, Vector2(x, y), line, 11, color)
		y += 14
	return y


func _draw_node_card(data: Dictionary, progress: Dictionary, x: float, w: float) -> void:
	var node := Progression.find_node(data, _at)
	var rami := Progression.branches(data)
	GrowthDraw.node(self, Vector2(x + 11, 66), node, _colors_of(node), true, true)
	var y := 64.0
	for line in UiFont.wrap_lines(Progression.node_name(node), w - 38, 13):
		UiFont.draw(self, Vector2(x + 32, y), line, 13, Palette.HUMUS)
		y += 15
	var where := ""
	if node.has("intrecci_servono"):
		where = "Il cuore del Micelio"
	elif node.has("tra"):
		var names := _strands_of(node).map(func(b: int) -> String: return Lang.t(String(rami[b]["nome"])))
		where = Lang.t("Tra %s e %s") % names
	else:
		where = Lang.t("Filo: %s") % Lang.t(String(rami[int(node["ramo"])]["nome"]))
	y = _write(x, maxf(y + 6, 92), w, where, Palette.CORTECCIA) + 4
	var desc := String(node.get("desc", ""))
	if not Progression.is_passive(node):
		var action: Dictionary = GameData.actions()[_at]
		desc = Lang.t(String(action["desc"]))
		if action.has("desc_esplorazione"):
			desc += " " + Lang.t(String(action["desc_esplorazione"]))
		var price := Lang.t("%d linfa") % int(action.get("linfa", 0)) if int(action.get("spore", 0)) == 0 else Lang.t("%d spore") % int(action["spore"])
		y = _write(x, y, w, price, Palette.STAGNO) + 4
	_write(x, y, w, desc, Palette.HUMUS)
	# in fondo: quanto costa, o che ce l'hai già
	draw_rect(Rect2(x, 252, w, 1), Palette.NOCCIOLA)
	if _note != "":
		_write(x, 268, w, _note, Palette.AMANITA_SCURA)
		return
	if _open(_at):
		_write(x, 268, w, "Già cresciuto." if Progression.is_passive(node) else "Già imparata.", Palette.MUSCHIO)
		return
	var problem := Progression.unlock_problem(data, progress, _at)
	UiFont.draw(self, Vector2(x, 268), (Lang.t("Livello %d · 1 punto") % int(node["livello"]) if int(node["costo"]) == 1 else Lang.t("Livello %d · %d punti") % [int(node["livello"]), int(node["costo"])]), 11, Palette.HUMUS)
	_write(x, 284, w, "Invio per farlo crescere." if problem == "" else problem, Palette.AMANITA_SCURA if problem == "" else Palette.CORTECCIA)


## Il legame con un compagno: la loro riga, quello che dà adesso e cosa manca.
func _draw_bond_card(friend: String, x: float, w: float) -> void:
	var info := Bonds.info(_id(), friend)
	var heroes: Dictionary = GameData.combatants()["heroes"]
	var grade := Bonds.grade(GameState.bonds, _id(), friend)
	var y := 64.0
	for line in UiFont.wrap_lines(Lang.t(String(info["nome"])), w, 13):
		UiFont.draw(self, Vector2(x, y), line, 13, Palette.HUMUS)
		y += 15
	y = _write(x, y + 2, w, Lang.t("Insieme a %s") % heroes[friend]["name"], Palette.CORTECCIA) + 4
	y = _write(x, y, w, String(info["testo"]), Palette.HUMUS) + 8
	for g in range(1, Bonds.STEPS.size() + 1):
		var gift := Bonds.gift(_id(), friend, g)
		var line := Traits.line(gift["bonus"], gift["tratti"])
		var have := grade >= g
		# un pezzo di filo, spesso quanto il grado
		draw_rect(Rect2(x, y - 5, 12, g), Palette.MUSCHIO if have else Palette.CORTECCIA_CHIARA)
		y = _write(x + 18, y, w - 18, Lang.t(Bonds.STEP_NAMES[g - 1]) + ": " + line, Palette.MUSCHIO_SCURO if have else Palette.CORTECCIA) + 3
	draw_rect(Rect2(x, 252, w, 1), Palette.NOCCIOLA)
	var below := 0.0
	var count := Bonds.count(GameState.bonds, _id(), friend)
	if grade < Bonds.STEPS.size():
		below = _write(x, 268, w, Lang.t("Battete insieme altri %d nemici e il filo cresce.") % (Bonds.STEPS[grade] - count), Palette.CORTECCIA)
	else:
		below = _write(x, 268, w, "Più stretto di così non si può.", Palette.MUSCHIO)
	if not (friend in GameState.party_ids() and _id() in GameState.party_ids()):
		_write(x, below + 1, w, "Vale solo in squadra insieme.", Palette.AMANITA_SCURA)


func _draw_swap(data: Dictionary, progress: Dictionary, x: float, w: float) -> void:
	UiFont.draw(self, Vector2(x, 66), String(GameData.actions()[_swap_new]["name"]), 13, Palette.HUMUS)
	_write(x, 84, w, Lang.t("In battaglia se ne portano %d. Quale resta a riposo?") % Progression.MAX_EQUIPPED, Palette.CORTECCIA)
	var labels: Array[String] = []
	for id in Progression.equipped(data, progress):
		labels.append(String(GameData.actions()[id]["name"]))
	labels.append("Tieni quelle di ora")
	for i in labels.size():
		var y := 134 + i * 22
		if i == _swap_index:
			draw_rect(Rect2(x - 4, y - 1, w + 8, 19), Palette.CORTECCIA_CHIARA)
			UiDraw.arrow(self, Vector2(x + 2 + roundf(sin(_time * 6.0)), y + 9), Vector2i.RIGHT, Palette.AMANITA_SCURA, 4.0)
		UiFont.draw(self, Vector2(x + 12, y + 13), labels[i], 12, Palette.HUMUS if i < labels.size() - 1 else Palette.CORTECCIA)
