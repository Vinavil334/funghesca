class_name VillageLayer
extends Node2D
## Disegna gli edifici del villaggio sopra il prato: Bottega, ingresso del dungeon,
## Anello delle fate (funghetti in cerchio) e qualche lucciola. Cartelli con i nomi.
## Il villaggio vive: foglie che cadono, fumo dai comignoli, abitanti che si guardano intorno,
## e l'ora del giorno (GameState.day_time): tramonto, notte con le finestre accese e tante lucciole,
## alba. Durante le scene, sopra chi parla compare un segno con la sua espressione.

const TILE := FloorView.TILE
const BOTTEGA := preload("res://art/village/bottega.png")
const INGRESSO := preload("res://art/village/ingresso.png")
const NODO := preload("res://art/village/nodo.png")
const CASA := preload("res://art/village/casa.png")
## Gli stessi con la neve sul tetto.
const BOTTEGA_NEVE := preload("res://art/village/bottega_neve.png")
const INGRESSO_NEVE := preload("res://art/village/ingresso_neve.png")
const NODO_NEVE := preload("res://art/village/nodo_neve.png")
const CASA_NEVE := preload("res://art/village/casa_neve.png")
## Il germoglio della Quercia nei suoi tre momenti (GameState.sprout_stage).
const GERMOGLIO := preload("res://art/village/germoglio.png")
## Quello che si è lasciato accanto al germoglio (GameState.keepsake dà la colonna).
const ACCANTO := preload("res://art/village/accanto.png")
const ANELLO := preload("res://art/village/anello.png")
## Sentiero (colonne 0-2) e piazza (3-4), generati da tools/make_art.py.
const TERRENO := preload("res://art/village/terreno.png")
## Le migliorie di Mastro Coprino: un riquadro 48x48 ciascuna, nell'ordine di data/migliorie.json.
const MIGLIORIE := preload("res://art/village/migliorie.png")

var buildings := {}
var places := {}
## casella -> "morchella" o id di un abitante
var npcs := {}
## casella -> ":" sentiero o "+" piazza (il resto è prato)
var ground := {}
## Staccionate, orti e acqua: casella -> "f", "g" o "w".
var decor := {}
## "autunno", "inverno" o "primavera" (GameState.season): cambia prato, tetti e quello che cade.
var season := "autunno"
var sprout_stage := 0
var keepsake := -1
## Prato libero, dove in primavera spuntano i fiori.
var meadow: Array[Vector2i] = []
## Cosa succede premendo Invio adesso ("" se niente), dove scriverlo e chi si ha davanti ("" = nessuno).
var prompt := ""
var prompt_name := ""
var prompt_at := Vector2.ZERO
## Chi si è girato a salutare la squadra: casella -> {"row": verso dove guarda, "until": fino a quando}.
var _greeting := {}
var _textures := {}
var _time := 0.0
## Polvere della miglioria appena costruita: {"id", "t"}.
var _puff := {}
var _ground_node: Node2D
## Il suggerimento sta sopra tutto, anche sopra i funghetti che camminano.
var _prompt_node: Node2D
## Il cielo: la luce del tramonto e della notte sopra tutto il villaggio, con le luci che brillano.
var _sky_node: Node2D
var _light_node: Node2D
var _mark_node: Node2D
## Dove sta la squadra (posizioni sulla mappa): di notte la circonda la luce della lanterna.
var party_at: Array[Vector2] = []
## Ora del giorno, da 0 a 1 (la tiene aggiornata Village da GameState.day_time).
var day_time := 0.25
## Grandezza del villaggio in pixel (per il velo della notte e le foglie).
var map_size := Vector2(1056, 624)
## Chi parla in una scena: dove sta (Vector2.INF = nessuno) e con che espressione.
var speaker_at := Vector2.INF
var speaker_expr := "normale"
var speaker_line_time := 0.0


func setup(building_cells: Dictionary, place_cells: Dictionary, npc_cells: Dictionary = {}, ground_cells: Dictionary = {}) -> void:
	buildings = building_cells
	places = place_cells
	npcs = npc_cells
	ground = ground_cells
	if _ground_node == null:
		# il terreno non si muove: si disegna una volta sola, sotto il resto
		_ground_node = Node2D.new()
		_ground_node.show_behind_parent = true
		_ground_node.draw.connect(_draw_ground)
		add_child(_ground_node)
		_sky_node = Node2D.new()
		_sky_node.z_index = 40
		_sky_node.draw.connect(_draw_sky)
		add_child(_sky_node)
		# le luci della notte si sommano ai colori sotto il velo (fusione additiva): illuminano
		# davvero invece di velare
		_light_node = Node2D.new()
		_light_node.z_index = 41
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_light_node.material = additive
		_light_node.draw.connect(_draw_lights)
		add_child(_light_node)
		_mark_node = Node2D.new()
		_mark_node.z_index = 42
		_mark_node.draw.connect(_draw_speaker_mark)
		add_child(_mark_node)
		_prompt_node = Node2D.new()
		_prompt_node.z_index = 50
		_prompt_node.draw.connect(_draw_prompt)
		add_child(_prompt_node)
	_ground_node.queue_redraw()
	queue_redraw()


## Sentieri e piazza sopra il prato, con il bordo d'erba frastagliato verso il prato.
func _draw_ground() -> void:
	for c: Vector2i in ground:
		var kind: String = ground[c]
		_ground_node.draw_texture_rect_region(TERRENO, Rect2(Vector2(c * TILE), Vector2(TILE, TILE)), ground_region(kind, c))
	for c: Vector2i in ground:
		for d in DungeonFloor.DIRECTIONS:
			if ground.has(c + d):
				continue
			_grass_edge(c, d)
	_draw_pond()
	for c: Vector2i in decor:
		if decor[c] == "g":
			_draw_garden(c)
	if season == "primavera":
		_draw_flowers()


## Dove sta in terreno.png il sentiero (":") o la piazza per quella casella: due toppe di 4x4 caselle.
static func ground_region(kind: String, c: Vector2i) -> Rect2:
	var at := Vector2i(posmod(c.x, FloorView.PATCH) + (0 if kind == ":" else FloorView.PATCH), posmod(c.y, FloorView.PATCH))
	return Rect2(at * TILE, Vector2i(TILE, TILE))


## Un disco a gradini, un rettangolo per riga: i cerchi di Godot sono lisci e stonano con la pixel art.
static func disc(node: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var c := center.round()
	for y in range(-int(radius), int(radius) + 1):
		var half := roundf(sqrt(radius * radius - y * y))
		if half > 0.0:
			node.draw_rect(Rect2(c + Vector2(-half, y), Vector2(half * 2.0, 1)), color)


## Primavera: ciuffi di fiori sul prato, più fitti vicino all'Anello e al germoglio.
func _draw_flowers() -> void:
	var petals := [Palette.PANNA, Palette.ROSA_PALLIDO, Palette.LUCCIOLA, Palette.RUGIADA]
	var heart: Vector2i = buildings.get("germoglio", buildings.get("anello", Vector2i.ZERO))
	for c in meadow:
		var h := absi(hash([c, "fiori"]))
		var near := maxi(absi(c.x - heart.x), absi(c.y - heart.y)) <= 5
		if h % 100 >= (70 if near else 28):
			continue
		for i in 1 + h % 3:
			var k := absi(hash([c, i]))
			var p := Vector2(c * TILE) + Vector2(3 + k % 17, 4 + (k / 17) % 15)
			_ground_node.draw_rect(Rect2(p + Vector2(0, 2), Vector2(1, 2)), Palette.FELCE)
			_ground_node.draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), petals[k % petals.size()])
			_ground_node.draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), petals[k % petals.size()])
			_ground_node.draw_rect(Rect2(p, Vector2.ONE), Palette.MIELE)


func _is_water(c: Vector2i) -> bool:
	return decor.get(c, "") == "w"


## Quanto un punto è "dentro" un insieme di caselle (0..1), sfumato tra i centri: a metà passa la riva.
static func _inside(cells: Dictionary, at: Vector2) -> float:
	var g := at / TILE - Vector2(0.5, 0.5)
	var c := Vector2i(g.floor())
	var f := g - Vector2(c)
	var top := lerpf(float(cells.has(c)), float(cells.has(c + Vector2i.RIGHT)), f.x)
	var bottom := lerpf(float(cells.has(c + Vector2i.DOWN)), float(cells.has(c + Vector2i.ONE)), f.x)
	return lerpf(top, bottom, f.y)


## Acqua del laghetto, un pixel alla volta: terra di riva, acqua bassa chiara, acqua, acqua fonda al
## largo, con la riva che ondeggia; poi riflessi, ninfee e canne.
func _draw_pond() -> void:
	var water: Array[Vector2i] = []
	var wet := {}
	for c: Vector2i in decor:
		if decor[c] == "w":
			water.append(c)
			wet[c] = true
	if water.is_empty():
		return
	var mid := func(c: Vector2i) -> Vector2: return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0
	var frozen := season == "inverno"
	var shore := Palette.LILLA_GRIGIO if frozen else Palette.CORTECCIA
	var shallow := Palette.PANNA if frozen else Palette.RUGIADA
	var surface := Palette.RUGIADA if frozen else Palette.STAGNO
	var deep := {}
	var box := Rect2i(water[0], Vector2i.ONE)
	for c in water:
		box = box.expand(c).expand(c + Vector2i.ONE)
		if not frozen and DungeonFloor.DIRECTIONS.all(func(d: Vector2i) -> bool: return _is_water(c + d)):
			deep[c] = true
	box = box.grow(1)
	for y in range(box.position.y * TILE, box.end.y * TILE):
		var run_from := box.position.x * TILE
		var run_color := Color.TRANSPARENT
		for x in range(run_from, box.end.x * TILE + 1):
			var at := Vector2(x + 0.5, y + 0.5)
			var wobble := 0.05 * (sin(x * 0.31 + y * 0.12) + sin(y * 0.37 - x * 0.09))
			var depth := _inside(wet, at) + wobble
			var color := Color.TRANSPARENT
			if depth > 0.62:
				color = Palette.STAGNO_NOTTE if _inside(deep, at) + wobble > 0.5 else surface
			elif depth > 0.5:
				color = shallow
			elif depth > 0.4:
				color = shore
			if color != run_color:
				if run_color.a > 0.0:
					_ground_node.draw_rect(Rect2(run_from, y, x - run_from, 1), run_color)
				run_from = x
				run_color = color
	if frozen:
		# ghiaccio: niente fondo scuro né ninfee, solo riflessi e qualche crepa
		for c in water:
			var k := absi(hash(c))
			var at: Vector2 = mid.call(c)
			_ground_node.draw_rect(Rect2(at + Vector2(-6 + k % 8, -4 + (k / 7) % 8), Vector2(5, 1)), Palette.PANNA)
			if k % 3 == 0:
				_ground_node.draw_line(at + Vector2(-4, 3), at + Vector2(1, 0), Palette.STAGNO)
				_ground_node.draw_line(at + Vector2(1, 0), at + Vector2(6, 2), Palette.STAGNO)
		return
	for c in water:
		var k := absi(hash(c))
		var at: Vector2 = mid.call(c)
		_ground_node.draw_rect(Rect2(at + Vector2(-6 + k % 8, -4 + (k / 7) % 8), Vector2(5, 1)), Palette.STAGNO if k % 2 == 0 else Palette.RUGIADA)
		if k % 4 == 1:
			disc(_ground_node, at + Vector2(3, 3), 4.0, Palette.MUSCHIO)
			_ground_node.draw_rect(Rect2(at + Vector2(3, 2), Vector2(4, 2)), Palette.STAGNO_NOTTE)
			if k % 8 == 1:
				_ground_node.draw_rect(Rect2(at + Vector2(1, 1), Vector2(2, 2)), Palette.ROSA_PALLIDO)
		# canne sulla riva
		for d in DungeonFloor.DIRECTIONS:
			if _is_water(c + d) or absi(hash([c, d])) % 3 != 0:
				continue
			var base := (at + Vector2(d) * 15.0).round()
			for i in 3:
				_ground_node.draw_rect(Rect2(base + Vector2(i * 3 - 3, -6 + (i % 2) * 2), Vector2(1, 7 - (i % 2) * 2)), Palette.FELCE)


## Un orto: terra lavorata a solchi, con germogli e ogni tanto una zucca.
func _draw_garden(c: Vector2i) -> void:
	var top_left := Vector2(c * TILE)
	_ground_node.draw_rect(Rect2(top_left, Vector2(TILE, TILE)), Palette.HUMUS)
	for row in 3:
		var y := top_left.y + 4 + row * 8
		_ground_node.draw_rect(Rect2(top_left.x + 1, y + 3, TILE - 2, 2), Palette.CORTECCIA)
		if season == "inverno":  # solchi pieni di neve, spuntano solo i cavoli
			_ground_node.draw_rect(Rect2(top_left.x + 1, y + 1, TILE - 2, 3), Palette.AVENA)
			_ground_node.draw_rect(Rect2(top_left.x + 1, y, TILE - 2, 1), Palette.PANNA)
			if absi(hash([c, row])) % 3 == 0:
				disc(_ground_node, Vector2(top_left.x + 6 + row * 5, y + 1), 2.0, Palette.MUSCHIO)
			continue
		for i in 3:
			var x := top_left.x + 4 + i * 8
			var k := absi(hash([c, row, i]))
			if k % 7 == 0:
				disc(_ground_node, Vector2(x + 1, y + 2), 2.5, Palette.MIELE_SCURO)
				_ground_node.draw_rect(Rect2(x, y - 2, 1, 2), Palette.MUSCHIO)
			else:
				_ground_node.draw_rect(Rect2(x, y, 3, 2), Palette.FELCE if k % 2 == 0 else Palette.GERMOGLIO)
				_ground_node.draw_rect(Rect2(x + 1, y - 1, 1, 1), Palette.GERMOGLIO)


## Ciuffi d'erba lungo il lato di una casella che confina con il prato.
func _grass_edge(c: Vector2i, d: Vector2i) -> void:
	var top_left := Vector2(c * TILE)
	var along := Vector2(absi(d.y), absi(d.x))  # direzione del bordo
	var origin := top_left
	if d == Vector2i.RIGHT:
		origin += Vector2(TILE - 2, 0)
	elif d == Vector2i.DOWN:
		origin += Vector2(0, TILE - 2)
	var inward := -Vector2(d)
	var seed_value := absi(hash([c, d]))
	var tuft := Palette.AVENA if season == "inverno" else Palette.MUSCHIO
	var tip := Palette.PANNA if season == "inverno" else Palette.FELCE
	for k in TILE / 3:
		var depth := 2 + ((seed_value >> k) & 1) + (1 if (seed_value >> (k + 5)) % 5 == 0 else 0)
		var p := origin + along * (k * 3)
		var size := along * 3 + Vector2(absi(d.x), absi(d.y)) * depth
		var r := Rect2(p, size)
		if d == Vector2i.RIGHT or d == Vector2i.DOWN:
			r.position += inward * (depth - 2)
		_ground_node.draw_rect(r, tuft)
		if (seed_value >> (k + 2)) % 3 == 0:
			_ground_node.draw_rect(Rect2(r.position + inward.max(Vector2.ZERO) * (depth - 1), Vector2.ONE), tip)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _prompt_node != null:
		_prompt_node.queue_redraw()
		_sky_node.queue_redraw()
		_light_node.queue_redraw()
		_mark_node.queue_redraw()


func _draw() -> void:
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.4
	var snowy := season == "inverno"
	if buildings.has("anello"):
		var center := Vector2(buildings["anello"] * TILE) + Vector2(TILE, TILE) / 2.0
		draw_texture(ANELLO, center - Vector2(60, 62))
		# la runa della pietra pulsa, e dai funghetti salgono spore luminose
		var glow := Palette.LUCCIOLA
		glow.a = 0.18 + 0.14 * sin(_time * 2.0)
		disc(self, center + Vector2(0, 0), 7.0, glow)
		for k in 12:
			var phase := fmod(_time * 0.35 + k * 0.37, 1.0)
			var a := TAU * k / 12.0 + 0.13
			var base := center + Vector2(cos(a) * 43.0, sin(a) * 43.0 * 0.82 - 10.0)
			var p := base + Vector2(sin(_time * 1.5 + k) * 3.0, -phase * 26.0)
			var spore := Palette.LUCCIOLA if k % 2 == 0 else Palette.ROSA_PALLIDO
			spore.a = 0.8 * sin(phase * PI)
			draw_rect(Rect2(p.round(), Vector2(1, 1)), spore)
		_sign(center + Vector2(0, -TILE * 2.5), "Anello delle fate")
	if buildings.has("bottega"):
		var top_left := Vector2(buildings["bottega"] * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 66), Vector2(64, 6)), shadow)
		draw_texture(BOTTEGA_NEVE if snowy else BOTTEGA, top_left)
		_sign(top_left + Vector2(36, -4), "Bottega")
	if buildings.has("ingresso"):
		var top_left := Vector2(buildings["ingresso"] * TILE)
		draw_texture(INGRESSO_NEVE if snowy else INGRESSO, top_left)
		_sign(top_left + Vector2(24, -2), "Spedizioni")
	var smoke_from: Array[Vector2] = []
	for top_left_cell in buildings.get("case", []):
		var top_left := Vector2(top_left_cell * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 42), Vector2(40, 5)), shadow)
		draw_texture(CASA_NEVE if snowy else CASA, top_left)
		# il comignolo: un rametto cavo sul cappello
		draw_rect(Rect2(top_left + Vector2(32, 2), Vector2(5, 7)), Palette.PRUGNA_NOTTE)
		draw_rect(Rect2(top_left + Vector2(33, 3), Vector2(3, 5)), Palette.CORTECCIA)
		draw_rect(Rect2(top_left + Vector2(33, 3), Vector2(1, 5)), Palette.NOCCIOLA)
		smoke_from.append(top_left + Vector2(34.5, 1))
	if buildings.has("bottega"):
		smoke_from.append(Vector2(buildings["bottega"] * TILE) + Vector2(56, 6))
	for i in smoke_from.size():
		_draw_smoke(smoke_from[i], i)
	if buildings.has("nodo"):
		var top_left := Vector2(buildings["nodo"] * TILE)
		var pulse := Palette.LICHENE
		pulse.a = 0.06 + 0.04 * sin(_time * 2.5)
		for radius: float in [27.0, 21.0, 15.0]:  # tre gradini di luce, più forte al centro
			disc(self, top_left + Vector2(24, 34), radius, pulse)
		draw_texture(NODO_NEVE if snowy else NODO, top_left)
		_sign(top_left + Vector2(24, -2), "Nodo del Micelio")
	_draw_fences()
	_draw_upgrades(shadow)
	_draw_sprout()
	_draw_keepsake()
	for c in npcs:
		var id: String = npcs[c]
		var path := "res://art/characters/morchella.png" if id == "morchella" else String(GameData.villagers()[id]["sprite"])
		if not _textures.has(path):
			_textures[path] = load(path)
		var center := Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0
		draw_rect(Rect2(center + Vector2(-9, 9), Vector2(18, 2)), shadow)
		var pose := idle_pose(id, c, _time, night_amount())
		if _greeting.has(c) and _time < float(_greeting[c]["until"]):
			pose = {"row": _greeting[c]["row"], "frame": 0, "offset": Vector2.ZERO, "sleep": false}
		draw_texture_rect_region(_textures[path], Rect2(center + Vector2(-12, -14) + pose["offset"], Vector2(TILE, TILE)),
				Rect2(int(pose["frame"]) * TILE, int(pose["row"]) * TILE, TILE, TILE))
		if pose["sleep"]:
			_draw_zzz(center + Vector2(6, -16), c.x + c.y)
	match season:
		"inverno":
			_draw_snow()
		"primavera":
			_draw_falling([Palette.ROSA_PALLIDO, Palette.PANNA, Palette.ROSA_PALLIDO, Palette.GERMOGLIO])
		_:
			_draw_falling([Palette.MIELE, Palette.NOCCIOLA, Palette.RUGGINE, Palette.AMBRA])
	# lucciole sopra la radura (di giorno poche e pallide; di notte le disegna il cielo)
	for i in 4:
		var p := Vector2(80 + (i * 137) % 480, 70 + (i * 71) % 220) + Vector2(sin(_time * 0.8 + i) * 10, cos(_time * 0.6 + i * 2) * 6)
		var g := Palette.LUCCIOLA
		g.a = 0.2 + 0.15 * sin(_time * 3.0 + i)
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(5, 5)), g)
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Palette.LUCCIOLA)


## Il germoglio della Quercia accanto all'Anello: quando è libero dai lacci, qualche spora gli
## sale intorno.
func _draw_sprout() -> void:
	if not buildings.has("germoglio") or sprout_stage < 1:
		return
	var at := Vector2(buildings["germoglio"] * TILE) + Vector2(TILE / 2.0, TILE)
	draw_texture_rect_region(GERMOGLIO, Rect2(at - Vector2(24, 44), Vector2(48, 48)), Rect2((sprout_stage - 1) * 48, 0, 48, 48))
	if sprout_stage == 2:
		return
	for k in 5:
		var phase := fmod(_time * 0.3 + k * 0.21, 1.0)
		var spore := Palette.LUCCIOLA if k % 2 else Palette.GERMOGLIO
		spore.a = 0.8 * sin(phase * PI)
		draw_rect(Rect2((at + Vector2(-10 + k * 5 + sin(_time + k) * 2.0, -8 - phase * 24.0)).round(), Vector2.ONE), spore)


## La panca o la lanterna accanto al germoglio (chi ha scelto di non metterci niente non vede niente).
func _draw_keepsake() -> void:
	if keepsake >= 0 and buildings.has("accanto"):
		var at := Vector2(buildings["accanto"] * TILE) + Vector2(TILE / 2.0, TILE)
		draw_texture_rect_region(ACCANTO, Rect2(at - Vector2(24, 44), Vector2(48, 48)), Rect2(keepsake * 48, 0, 48, 48))


## Neve che scende piano, a fiocchi di due grandezze.
func _draw_snow() -> void:
	for i in 70:
		var speed := 12.0 + (i * 7) % 11
		var y := fposmod(_time * speed + i * 61.0, map_size.y + 20.0) - 10.0
		var x := fposmod(i * 89.0 + sin(_time * 0.6 + i) * 16.0 + _time * 4.0, map_size.x)
		var flake := Palette.PANNA
		flake.a = 0.9 if i % 3 else 0.6
		var size := 2.0 if i % 3 == 0 else 1.0
		draw_rect(Rect2(Vector2(x, y).round(), Vector2(size, size)), flake)


## Le migliorie costruite: ogni pezzo poggia sul fondo delle sue caselle (una lanterna per casella).
## Appena costruita, una nuvola di polvere e trucioli per un secondo (puff).
func _draw_upgrades(shadow: Color) -> void:
	var spots: Dictionary = buildings.get("migliorie", {})
	var order := Upgrades.all()
	for i in order.size():
		var id := String(order[i]["id"])
		if not spots.has(id):
			continue
		var groups: Array = []
		if String(order[i].get("effetto", "")) == "luce":
			for c in spots[id]:
				groups.append([c])
		else:
			groups.append(spots[id])
		for cells in groups:
			var box := Rect2i(cells[0], Vector2i.ONE)
			for c in cells:
				box = box.expand(c).expand(c + Vector2i.ONE)
			var bottom := Vector2(box.position.x + box.size.x / 2.0, box.end.y) * TILE
			draw_rect(Rect2(bottom + Vector2(-box.size.x * 10.0, -4), Vector2(box.size.x * 20.0, 4)), shadow)
			draw_texture_rect_region(MIGLIORIE, Rect2((bottom - Vector2(24, 48)).round(), Vector2(48, 48)), Rect2(i * 48, 0, 48, 48))
		if _puff.get("id", "") == id:
			var at := Vector2(Rect2i(spots[id][0], Vector2i.ONE).get_center()) * TILE
			var age := _time - float(_puff["t"])
			if age < 1.2:
				for k in 10:
					var a := TAU * k / 10.0
					var r := 6.0 + age * 26.0
					var dust := Palette.AVENA if k % 2 else Palette.CORTECCIA_CHIARA
					dust.a = 1.0 - age / 1.2
					draw_rect(Rect2((at + Vector2(cos(a) * r, sin(a) * r * 0.6 - age * 10.0)).round(), Vector2(2, 2)), dust)


## Una miglioria appena costruita fa polvere (la disegna _draw_upgrades).
func puff(id: String) -> void:
	_puff = {"id": id, "t": _time}


## Quanto è notte, da 0 (giorno pieno) a 1 (notte fonda), con il tramonto e l'alba in mezzo.
func night_amount() -> float:
	return night_of(day_time)


## Notte da 0 a 1 per un'ora del giorno: giorno fino a 0,45, tramonto fino a 0,6, notte fino a 0,9, alba.
static func night_of(t: float) -> float:
	t = fposmod(t, 1.0)
	if t < 0.45:
		return 0.0
	if t < 0.6:
		return (t - 0.45) / 0.15
	if t < 0.9:
		return 1.0
	return 1.0 - (t - 0.9) / 0.1


## Il colore del tramonto (0 fuori dal tramonto e dall'alba, 1 al culmine).
static func dusk_of(t: float) -> float:
	t = fposmod(t, 1.0)
	if t >= 0.42 and t < 0.6:
		return sin((t - 0.42) / 0.18 * PI)
	if t >= 0.88:
		return 0.6 * sin((t - 0.88) / 0.12 * PI)
	return 0.0


## Chi sta in `c` si gira verso `toward` per `seconds` secondi, mentre saluta.
func turn_to(c: Vector2i, toward: Vector2i, seconds: float) -> void:
	var d := toward - c
	var row := 0
	if absi(d.x) > absi(d.y):
		row = 3 if d.x > 0 else 2
	elif d.y < 0:
		row = 1
	_greeting[c] = {"row": row, "until": _time + seconds}


## Vero se l'abitante in `c` sta dormendo.
func is_asleep(c: Vector2i) -> bool:
	return npcs.has(c) and bool(idle_pose(npcs[c], c, _time, night_amount())["sleep"])


## Cosa fa un abitante adesso: {"row", "frame", "offset", "sleep"}. Stanno al loro posto ma si
## guardano intorno, ogni tanto fanno un saltello; di notte gli abitanti (non la Nonna) sonnecchiano.
static func idle_pose(id: String, c: Vector2i, time: float, night: float) -> Dictionary:
	var h := float(absi(hash([id, c])) % 1000) / 1000.0
	var pose := {"row": 0, "frame": 0, "offset": Vector2(0, roundf(sin(time * 2.0 + c.x) * 0.6)), "sleep": false}
	if night > 0.7 and id != "morchella" and h < 0.6:
		pose["sleep"] = true
		pose["offset"] = Vector2(0, 1 + roundf(sin(time * 1.2 + c.x) * 0.5))
		return pose
	var cycle := fmod(time + h * 9.0, 9.0)
	if cycle < 1.6:
		pose["row"] = 2  # guarda a sinistra
	elif cycle >= 4.5 and cycle < 6.1:
		pose["row"] = 3  # guarda a destra
	elif cycle >= 7.5 and cycle < 7.9 and id != "morchella":
		pose["offset"] = Vector2(0, -roundf(sin((cycle - 7.5) / 0.4 * PI) * 3.0))  # saltello
		pose["frame"] = 1
	return pose


## Staccionate di legno: un paletto per casella e le assi verso le caselle vicine con la staccionata.
func _draw_fences() -> void:
	for c: Vector2i in decor:
		if decor[c] != "f":
			continue
		var center := Vector2(c * TILE) + Vector2(TILE / 2.0, TILE / 2.0)
		if decor.get(c + Vector2i.RIGHT, "") == "f":
			for y in [-4, 2]:
				draw_rect(Rect2(center + Vector2(0, y - 1), Vector2(TILE, 4)), Palette.PRUGNA_NOTTE)
				draw_rect(Rect2(center + Vector2(0, y), Vector2(TILE, 2)), Palette.NOCCIOLA)
		if decor.get(c + Vector2i.DOWN, "") == "f":
			draw_rect(Rect2(center + Vector2(-2, 0), Vector2(4, TILE)), Palette.PRUGNA_NOTTE)
			draw_rect(Rect2(center + Vector2(-1, 0), Vector2(2, TILE)), Palette.NOCCIOLA)
		var post := Rect2(center + Vector2(-3, -9), Vector2(6, 15))
		draw_rect(post.grow(1), Palette.PRUGNA_NOTTE)
		draw_rect(post, Palette.CORTECCIA)
		draw_rect(Rect2(post.position, Vector2(2, post.size.y)), Palette.NOCCIOLA)
		draw_rect(Rect2(post.position, Vector2(post.size.x, 2)), Palette.PANNA if season == "inverno" else Palette.CORTECCIA_CHIARA)


## Fumo dal comignolo: sbuffi che salgono, si allargano e si spengono, piegati dal vento.
func _draw_smoke(from: Vector2, k: int) -> void:
	for i in 5:
		var phase := fmod(_time * 0.22 + i * 0.2 + k * 0.13, 1.0)
		var p := from + Vector2(phase * 10.0 + sin(_time + i + k) * 1.5, -phase * 26.0)
		var puff := Palette.LILLA_GRIGIO if i % 2 == 0 else Palette.CORTECCIA_CHIARA
		puff.a = 0.55 * (1.0 - phase)
		disc(self, p.round(), 1.5 + phase * 3.0, puff)


## Foglie d'autunno o petali di primavera che cadono sul villaggio, girando su sé stessi.
func _draw_falling(colors: Array[Color]) -> void:
	for i in 9:
		var speed := 14.0 + (i * 7) % 9
		var y := fposmod(_time * speed + i * 97.0, map_size.y + 40.0) - 20.0
		var x := fposmod(i * 131.0 + _time * 6.0 + sin(_time * 0.9 + i) * 18.0, map_size.x)
		var turn := sin(_time * 3.0 + i)
		var w := maxf(1.0, absf(turn) * 4.0)
		var leaf: Color = colors[i % colors.size()]
		draw_rect(Rect2(Vector2(x, y).round() - Vector2(w / 2.0, 1), Vector2(roundf(w), 2)), leaf)
		if absf(turn) > 0.5:
			draw_rect(Rect2(Vector2(x, y).round() + Vector2(0, -1), Vector2(1, 1)), leaf.darkened(0.3))


## Zeta di chi dorme, che salgono e svaniscono.
func _draw_zzz(at: Vector2, k: int) -> void:
	for i in 2:
		var phase := fmod(_time * 0.5 + i * 0.5 + k * 0.17, 1.0)
		var p := (at + Vector2(phase * 4.0 + i * 3.0, -phase * 10.0)).round()
		var z := Palette.PANNA
		z.a = sin(phase * PI)
		draw_rect(Rect2(p, Vector2(3, 1)), z)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), z)
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(3, 1)), z)


## Il cielo sopra il villaggio: velo del tramonto e della notte. La notte è blu di luna, non nera:
## i colori restano leggibili e le luci (in _draw_lights) li scaldano.
func _draw_sky() -> void:
	var night := night_amount()
	var dusk := dusk_of(day_time)
	var area := Rect2(Vector2(-240, -240), map_size + Vector2(480, 480))
	if dusk > 0.0:
		var warm := Palette.AMBRA
		warm.a = 0.22 * dusk
		_sky_node.draw_rect(area, warm)
	if night > 0.0:
		var moon := Palette.STAGNO_NOTTE
		moon.a = NIGHT_BLUE * night
		_sky_node.draw_rect(area, moon)
		var dark := Palette.INCHIOSTRO_PROFONDO
		dark.a = NIGHT_DARK * night
		_sky_node.draw_rect(area, dark)


## Quanto vela la notte: blu di luna e un po' di buio.
const NIGHT_BLUE := 0.36
const NIGHT_DARK := 0.06
## Cerchi di una pozza di luce: tanti e tenui, così non si vedono gli anelli.
const GLOW_STEPS := 10


## Il fumettino sopra chi parla in una scena, con il segno dell'espressione.
func _draw_speaker_mark() -> void:
	UiDraw.speaker_mark(_mark_node, speaker_at, speaker_expr, _time, speaker_line_time)


## Una pozza di luce morbida (cerchi sovrapposti, più forte al centro). Disegnata in modo additivo.
func _glow(at: Vector2, radius: float, color: Color, strength: float) -> void:
	for k in GLOW_STEPS:
		var c := color
		c.a = strength / GLOW_STEPS
		_light_node.draw_circle(at.round(), radius * (1.0 - float(k) / GLOW_STEPS), c)


func _draw_lights() -> void:
	var night := night_amount()
	if night <= 0.0:
		return
	var lit := clampf((night - 0.2) / 0.5, 0.0, 1.0)
	# la lanterna della squadra: chi cammina si vede bene anche di notte
	for i in party_at.size():
		_glow(party_at[i] + Vector2(0, -2), 40.0 if i == 0 else 24.0, Palette.MIELE, 0.12 * night)
	for top_left_cell in buildings.get("case", []):
		var top_left := Vector2(top_left_cell * TILE)
		var flicker := 0.85 + 0.15 * sin(_time * 3.0 + top_left.x)
		_glow(top_left + Vector2(30, 34), 28.0, Palette.MIELE, 0.13 * lit * flicker)
		var pane := Palette.LUCCIOLA
		pane.a = 0.8 * lit
		_light_node.draw_circle(top_left + Vector2(30, 27), 2.6, pane)
	if buildings.has("bottega"):
		var top_left := Vector2(buildings["bottega"] * TILE)
		_glow(top_left + Vector2(21, 38), 32.0, Palette.MIELE, 0.14 * lit)
		var pane := Palette.LUCCIOLA
		pane.a = 0.7 * lit
		_light_node.draw_rect(Rect2(top_left + Vector2(16, 28), Vector2(10, 8)), pane)
	if buildings.has("nodo"):
		_glow(Vector2(buildings["nodo"] * TILE) + Vector2(24, 30), 30.0, Palette.LICHENE, 0.12 * night * (0.7 + 0.3 * sin(_time * 2.5)))
	if buildings.has("anello"):
		var center := Vector2(buildings["anello"] * TILE) + Vector2(TILE, TILE) / 2.0
		_glow(center, 50.0, Palette.LUCCIOLA, (0.1 + 0.05 * sin(_time * 2.0)) * night)
	# le Lanterne di lucciole lungo i sentieri e il Focolare
	var spots: Dictionary = buildings.get("migliorie", {})
	if spots.has("focolare"):
		var hearth := Vector2(spots["focolare"][1] * TILE) + Vector2(0, 14)
		_glow(hearth, 44.0, Palette.MIELE, 0.22 * lit * (0.85 + 0.15 * sin(_time * 7.0)))
	if keepsake == 1 and buildings.has("accanto"):
		_glow(Vector2(buildings["accanto"] * TILE) + Vector2(15, 3), 44.0, Palette.MIELE, 0.3 * lit)
	for c in spots.get("lanterne", []):
		var lamp := Vector2(c * TILE) + Vector2(18, -4)
		var flicker := 0.85 + 0.15 * sin(_time * 4.0 + c.x * 1.3)
		_glow(lamp, 30.0, Palette.LUCCIOLA, 0.16 * lit * flicker)
	# di notte la radura si riempie di lucciole
	for i in 26:
		var base := Vector2(fposmod(40.0 + i * 151.0, map_size.x), fposmod(50.0 + i * 89.0, map_size.y))
		var p := base + Vector2(sin(_time * 0.7 + i) * 14.0, cos(_time * 0.5 + i * 2.0) * 9.0)
		var blink := 0.5 + 0.5 * sin(_time * 2.4 + i * 1.7)
		_glow(p, 6.0, Palette.LUCCIOLA, 0.35 * night * blink)
		var core := Palette.LUCCIOLA
		core.a = night * (0.4 + 0.6 * blink)
		_light_node.draw_rect(Rect2(p.round(), Vector2(1, 1)), core)


## Il foglietto sopra chi si ha davanti (il nome e "[Invio] parla") o sopra il funghetto ("[Invio] entra").
## La telecamera ingrandisce la mappa due volte: le parole si disegnano a metà, così restano grandi
## come nel resto dell'interfaccia e non coprono chi sta sotto.
func _draw_prompt() -> void:
	if prompt == "":
		return
	var size := 10
	var key: String = PadBindings.hint_name("Invio") if Options.using_pad else "Invio"
	var action_w := UiDraw.key_width(key, size) + 4 + UiFont.width(prompt, size)
	var w := maxf(action_w, UiFont.width(prompt_name, 13)) + 26
	var h := 46.0 if prompt_name != "" else 29.0
	var bob := roundf(sin(_time * 3.0))
	_prompt_node.draw_set_transform((prompt_at + Vector2(-w / 4.0, -h / 2.0 + bob)).round(), 0.0, Vector2(0.5, 0.5))
	UiDraw.patch(_prompt_node, "foglio", Rect2(0, 0, w, h))
	var y := 18.0
	if prompt_name != "":
		UiFont.draw(_prompt_node, Vector2(roundf((w - UiFont.width(prompt_name, 13)) / 2.0), 17), prompt_name, 13, Palette.HUMUS)
		y = 34.0
	var x := roundf((w - action_w) / 2.0)
	x += UiDraw.key_cap(_prompt_node, Vector2(x, y), key, size) + 4
	UiFont.draw(_prompt_node, Vector2(x, y + 1), prompt, size, Palette.CORTECCIA)
	_prompt_node.draw_set_transform(Vector2.ZERO)


## Il cartello di un posto: una tavoletta di legno su un paletto, con la scritta incisa (a metà
## grandezza, vedi _draw_prompt). `center` = dove poggia il paletto.
func _sign(center: Vector2, text: String) -> void:
	var w := ceilf(UiFont.width(text, 13) / 2.0) + 12
	var r := Rect2(roundf(center.x - w / 2.0), center.y - 15, w, 14)
	draw_rect(Rect2(roundf(center.x) - 2, r.end.y - 2, 4, 6), Palette.PRUGNA_NOTTE)
	draw_rect(Rect2(roundf(center.x) - 1, r.end.y - 2, 1, 5), Palette.NOCCIOLA)
	draw_rect(Rect2(roundf(center.x), r.end.y - 2, 1, 5), Palette.CORTECCIA)
	UiDraw.patch(self, "tavoletta", r, 1)
	if season == "inverno":
		draw_rect(Rect2(r.position.x + 1, r.position.y, w - 2, 2), Palette.PANNA)
	var at := Vector2(12, 18)
	draw_set_transform(r.position, 0.0, Vector2(0.5, 0.5))
	UiFont.draw(self, at + Vector2(0, 1), text, 13, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, at, text, 13, Palette.BIGLIETTO)
	draw_set_transform(Vector2.ZERO)
