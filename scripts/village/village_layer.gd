class_name VillageLayer
extends Node2D
## Disegna gli edifici del villaggio sopra il prato: Bottega, ingresso del dungeon,
## Anello delle fate (funghetti in cerchio) e qualche lucciola. Cartelli con i nomi.

const TILE := FloorView.TILE
const BOTTEGA := preload("res://art/village/bottega.png")
const INGRESSO := preload("res://art/village/ingresso.png")
const NODO := preload("res://art/village/nodo.png")
const CASA := preload("res://art/village/casa.png")
const ANELLO := preload("res://art/village/anello.png")
## Sentiero (colonne 0-2) e piazza (3-4), generati da tools/make_art.py.
const TERRENO := preload("res://art/village/terreno.png")

var buildings := {}
var places := {}
## casella -> "morchella" o id di un abitante
var npcs := {}
## casella -> ":" sentiero o "+" piazza (il resto è prato)
var ground := {}
## Cosa succede premendo Invio adesso ("" se niente) e dove scriverlo.
var prompt := ""
var prompt_at := Vector2.ZERO
var _textures := {}
var _time := 0.0
var _ground_node: Node2D
## Il suggerimento sta sopra tutto, anche sopra i funghetti che camminano.
var _prompt_node: Node2D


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
		var variant := absi(hash(c)) % 3 if kind == ":" else 3 + absi(hash(c)) % 2
		var top_left := Vector2(c * TILE)
		_ground_node.draw_texture_rect_region(TERRENO, Rect2(top_left, Vector2(TILE, TILE)), Rect2(variant * TILE, 0, TILE, TILE))
	for c: Vector2i in ground:
		for d in DungeonFloor.DIRECTIONS:
			if ground.has(c + d):
				continue
			_grass_edge(c, d)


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
	for k in TILE / 3:
		var depth := 2 + ((seed_value >> k) & 1) + (1 if (seed_value >> (k + 5)) % 5 == 0 else 0)
		var p := origin + along * (k * 3)
		var size := along * 3 + Vector2(absi(d.x), absi(d.y)) * depth
		var r := Rect2(p, size)
		if d == Vector2i.RIGHT or d == Vector2i.DOWN:
			r.position += inward * (depth - 2)
		_ground_node.draw_rect(r, Palette.MUSCHIO)
		if (seed_value >> (k + 2)) % 3 == 0:
			_ground_node.draw_rect(Rect2(r.position + inward.max(Vector2.ZERO) * (depth - 1), Vector2.ONE), Palette.FELCE)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _prompt_node != null:
		_prompt_node.queue_redraw()


func _draw() -> void:
	var font := UiFont.text()
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.4
	if buildings.has("anello"):
		var center := Vector2(buildings["anello"] * TILE) + Vector2(TILE, TILE) / 2.0
		draw_texture(ANELLO, center - Vector2(60, 62))
		# la runa della pietra pulsa, e dai funghetti salgono spore luminose
		var glow := Palette.LUCCIOLA
		glow.a = 0.18 + 0.14 * sin(_time * 2.0)
		draw_circle(center + Vector2(0, 0), 7.0, glow)
		for k in 12:
			var phase := fmod(_time * 0.35 + k * 0.37, 1.0)
			var a := TAU * k / 12.0 + 0.13
			var base := center + Vector2(cos(a) * 43.0, sin(a) * 43.0 * 0.82 - 10.0)
			var p := base + Vector2(sin(_time * 1.5 + k) * 3.0, -phase * 26.0)
			var spore := Palette.LUCCIOLA if k % 2 == 0 else Palette.ROSA_PALLIDO
			spore.a = 0.8 * sin(phase * PI)
			draw_rect(Rect2(p.round(), Vector2(1, 1)), spore)
		_sign(font, center + Vector2(0, -TILE * 2.5), "Anello delle fate")
	if buildings.has("bottega"):
		var top_left := Vector2(buildings["bottega"] * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 66), Vector2(64, 6)), shadow)
		draw_texture(BOTTEGA, top_left)
		_sign(font, top_left + Vector2(36, -4), "Bottega")
	if buildings.has("ingresso"):
		var top_left := Vector2(buildings["ingresso"] * TILE)
		draw_texture(INGRESSO, top_left)
		_sign(font, top_left + Vector2(24, -2), "Spedizioni")
	for top_left_cell in buildings.get("case", []):
		var top_left := Vector2(top_left_cell * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 42), Vector2(40, 5)), shadow)
		draw_texture(CASA, top_left)
	if buildings.has("nodo"):
		var top_left := Vector2(buildings["nodo"] * TILE)
		var pulse := Palette.LICHENE
		pulse.a = 0.15 + 0.12 * sin(_time * 2.5)
		draw_circle(top_left + Vector2(24, 30), 26.0, pulse)
		draw_texture(NODO, top_left)
		_sign(font, top_left + Vector2(24, -2), "Nodo del Micelio")
	for c in npcs:
		var id: String = npcs[c]
		var path := "res://art/characters/morchella.png" if id == "morchella" else String(GameData.villagers()[id]["sprite"])
		if not _textures.has(path):
			_textures[path] = load(path)
		var center := Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0
		draw_rect(Rect2(center + Vector2(-9, 9), Vector2(18, 2)), shadow)
		var bob := roundf(sin(_time * 2.0 + c.x) * 0.6)  # stanno fermi, ma respirano
		draw_texture_rect_region(_textures[path], Rect2(center + Vector2(-12, -14 + bob), Vector2(TILE, TILE)), Rect2(0, 0, TILE, TILE))
		if id == "morchella":
			_sign(font, center + Vector2(0, -16), "Nonna Morchella")
	# lucciole sopra la radura
	for i in 10:
		var p := Vector2(80 + (i * 137) % 480, 70 + (i * 71) % 220) + Vector2(sin(_time * 0.8 + i) * 10, cos(_time * 0.6 + i * 2) * 6)
		var g := Palette.LUCCIOLA
		g.a = 0.2 + 0.15 * sin(_time * 3.0 + i)
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(5, 5)), g)
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Palette.LUCCIOLA)


## Il suggerimento sopra la testa del funghetto: "[Invio] parla", "[Invio] entra"...
func _draw_prompt() -> void:
	if prompt == "":
		return
	var size := 10
	var w := UiFont.width("Invio", size) + 8 + 4 + UiFont.width(prompt, size) + 6
	var bob := roundf(sin(_time * 3.0))
	var r := Rect2(roundf(prompt_at.x - w / 2.0), prompt_at.y - 16 + bob, w, 16)
	_prompt_node.draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	_prompt_node.draw_rect(r, Palette.INCHIOSTRO)
	UiDraw.hints(_prompt_node, Vector2(r.position.x + 3, r.position.y + 12), [["Invio", prompt]], size)


func _sign(font: Font, center: Vector2, text: String) -> void:
	var size := 8
	var w := UiFont.width(text, size) + 8
	var r := Rect2(center.x - w / 2.0, center.y - 10, w, 11)
	draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	draw_rect(r, Palette.BIGLIETTO)
	UiFont.draw(self, Vector2(r.position.x + 4, r.position.y + 9), text, size, Palette.INCHIOSTRO)
