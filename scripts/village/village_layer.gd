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
## Il cielo: la luce del tramonto e della notte sopra tutto il villaggio, con le luci che brillano.
var _sky_node: Node2D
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
		_sky_node.queue_redraw()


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
	var smoke_from: Array[Vector2] = []
	for top_left_cell in buildings.get("case", []):
		var top_left := Vector2(top_left_cell * TILE)
		draw_rect(Rect2(top_left + Vector2(4, 42), Vector2(40, 5)), shadow)
		draw_texture(CASA, top_left)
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
		var pose := idle_pose(id, c, _time, night_amount())
		draw_texture_rect_region(_textures[path], Rect2(center + Vector2(-12, -14) + pose["offset"], Vector2(TILE, TILE)),
				Rect2(int(pose["frame"]) * TILE, int(pose["row"]) * TILE, TILE, TILE))
		if pose["sleep"]:
			_draw_zzz(center + Vector2(6, -16), c.x + c.y)
		if id == "morchella":
			_sign(font, center + Vector2(0, -16), "Nonna Morchella")
	_draw_leaves()
	# lucciole sopra la radura (di giorno poche e pallide; di notte le disegna il cielo)
	for i in 4:
		var p := Vector2(80 + (i * 137) % 480, 70 + (i * 71) % 220) + Vector2(sin(_time * 0.8 + i) * 10, cos(_time * 0.6 + i * 2) * 6)
		var g := Palette.LUCCIOLA
		g.a = 0.2 + 0.15 * sin(_time * 3.0 + i)
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(5, 5)), g)
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Palette.LUCCIOLA)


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


## Fumo dal comignolo: sbuffi che salgono, si allargano e si spengono, piegati dal vento.
func _draw_smoke(from: Vector2, k: int) -> void:
	for i in 5:
		var phase := fmod(_time * 0.22 + i * 0.2 + k * 0.13, 1.0)
		var p := from + Vector2(phase * 10.0 + sin(_time + i + k) * 1.5, -phase * 26.0)
		var puff := Palette.LILLA_GRIGIO if i % 2 == 0 else Palette.CORTECCIA_CHIARA
		puff.a = 0.55 * (1.0 - phase)
		draw_circle(p.round(), 1.5 + phase * 3.0, puff)


## Foglie che cadono sul villaggio, girando su sé stesse.
func _draw_leaves() -> void:
	var colors := [Palette.MIELE, Palette.NOCCIOLA, Palette.RUGGINE, Palette.AMBRA]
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


## Il cielo sopra il villaggio: velo del tramonto e della notte, poi le luci che lo bucano
## (finestre, Anello, lucciole) e il segno sopra chi parla.
func _draw_sky() -> void:
	var night := night_amount()
	var dusk := dusk_of(day_time)
	var area := Rect2(Vector2(-240, -240), map_size + Vector2(480, 480))
	if dusk > 0.0:
		var warm := Palette.AMBRA
		warm.a = 0.22 * dusk
		_sky_node.draw_rect(area, warm)
	if night > 0.0:
		var dark := Palette.INCHIOSTRO_PROFONDO
		dark.a = 0.55 * night
		_sky_node.draw_rect(area, dark)
		var blue := Palette.STAGNO_NOTTE
		blue.a = 0.18 * night
		_sky_node.draw_rect(area, blue)
		_draw_night_lights(night)
	if speaker_at != Vector2.INF:
		var bob := roundf(sin(_time * 5.0))
		var tip := (speaker_at + Vector2(0, -4 + bob)).round()
		_sky_node.draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, -4), tip + Vector2(3, -4), tip]), Palette.PANNA)
		if speaker_expr != "normale":
			UiDraw.expression_mark(_sky_node, speaker_at + Vector2(9, -12), speaker_expr, _time, speaker_line_time)


func _draw_night_lights(night: float) -> void:
	var lit := clampf((night - 0.2) / 0.5, 0.0, 1.0)
	for top_left_cell in buildings.get("case", []):
		var top_left := Vector2(top_left_cell * TILE)
		var glow := Palette.MIELE
		glow.a = 0.25 * lit * (0.85 + 0.15 * sin(_time * 3.0 + top_left.x))
		_sky_node.draw_circle(top_left + Vector2(30, 27), 9.0, glow)
		var pane := Palette.LUCCIOLA
		pane.a = lit
		_sky_node.draw_circle(top_left + Vector2(30, 27), 2.6, pane)
	if buildings.has("bottega"):
		var top_left := Vector2(buildings["bottega"] * TILE)
		var glow := Palette.MIELE
		glow.a = 0.25 * lit
		_sky_node.draw_circle(top_left + Vector2(21, 32), 10.0, glow)
		var pane := Palette.LUCCIOLA
		pane.a = lit
		_sky_node.draw_rect(Rect2(top_left + Vector2(16, 28), Vector2(10, 8)), pane)
	if buildings.has("nodo"):
		var glow := Palette.LICHENE
		glow.a = 0.2 * night * (0.7 + 0.3 * sin(_time * 2.5))
		_sky_node.draw_circle(Vector2(buildings["nodo"] * TILE) + Vector2(24, 30), 22.0, glow)
	if buildings.has("anello"):
		var center := Vector2(buildings["anello"] * TILE) + Vector2(TILE, TILE) / 2.0
		var rune := Palette.LUCCIOLA
		rune.a = (0.3 + 0.2 * sin(_time * 2.0)) * night
		_sky_node.draw_circle(center, 10.0, rune)
	# di notte la radura si riempie di lucciole
	for i in 26:
		var base := Vector2(fposmod(40.0 + i * 151.0, map_size.x), fposmod(50.0 + i * 89.0, map_size.y))
		var p := base + Vector2(sin(_time * 0.7 + i) * 14.0, cos(_time * 0.5 + i * 2.0) * 9.0)
		var blink := 0.5 + 0.5 * sin(_time * 2.4 + i * 1.7)
		var g := Palette.LUCCIOLA
		g.a = 0.22 * night * blink
		_sky_node.draw_circle(p.round(), 4.0, g)
		var core := Palette.LUCCIOLA
		core.a = night * (0.4 + 0.6 * blink)
		_sky_node.draw_rect(Rect2(p.round(), Vector2(1, 1)), core)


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
