class_name FloorView
extends Node2D
## Disegna il piano con le tile da 24px: solo le caselle esplorate, e più scure
## quelle che il giocatore non vede in questo momento. Disegna solo ciò che sta nell'inquadratura.

const TILE := 24
const ATLAS := preload("res://art/dungeon/tiles.png")
const DECOS := preload("res://art/dungeon/decorations.png")
## Radici grigie, scrigni, fonte, trappole e scala (tools/make_art.py).
const FEATURES := preload("res://art/dungeon/features.png")
## Decorazioni per tema: colonne di art/dungeon/decorations.png (vedi tools/make_art.py).
## 0-2 foglie, 3 sassi, 4 felce, 5 funghetti, 6 radice, 7 ghianda.
## 8 coccio, 9 cartellino, 10 neve, 11 ciuffo gelato, 12 laccio, 13 funghetti luminosi.
const DECO_COLUMNS: Array[int] = [0, 1, 2, 0, 3, 4, 5, 6]
var deco_columns: Array[int] = DECO_COLUMNS
## Quante caselle di pavimento su 100 hanno una decorazione.
const DECO_DENSITY := 14
var deco_density := DECO_DENSITY
## I terreni nell'ordine dei blocchi di art/dungeon/tiles.png (tools/terrain_tiles.py, stesso ordine).
const TERRAINS: Array[String] = ["lettiera", "prato", "ceppo", "grotta", "ruscello", "orto", "torbiera",
		"radici", "faggio", "conca", "lacci", "villaggio", "villaggio_neve"]
## Pavimento e pareti sono toppe di 4x4 caselle che si ripetono senza giunte.
const PATCH := 4
## Colonna della scala in features.png.
const STAIRS := 22
## Pezzi di un blocco: colonna e riga. Speciali, ombre e bordi hanno due disegni affiancati.
const FLOOR_AT := Vector2i(0, 0)
const WALL_AT := Vector2i(4, 0)
const FACE_AT := Vector2i(8, 0)
const SPECIAL_AT := Vector2i(8, 1)
const SHADE_UP_AT := Vector2i(10, 1)
const RIM_LEFT_AT := Vector2i(8, 2)
const RIM_RIGHT_AT := Vector2i(10, 2)
const RIM_UP_AT := Vector2i(8, 3)
const SHADE_LEFT_AT := Vector2i(10, 3)
## Una casella di pavimento su tante ha una cosa speciale (un funghetto, un fiore, un cristallo).
const SPECIAL_EVERY := 23
var terrain := 0

var level: DungeonFloor
## Caselle visibili ora (chiave Vector2i -> true).
var visible_now: Dictionary = {}
## Scrigni, fonte e radici del piano (vuoto nei dungeon senza cose speciali).
var features: FloorFeatures
## Trappole del piano (le si vede solo scoperte) e il resto di FloorEvents.
var events: FloorEvents
## Il luogo del piano: foglie, soffioni, ghiaccio, buche...
var place: FloorPlace
var _wisp_at := Vector2.INF
## Dove sta il capo: gli scrigni nascosti luccicano da vicino.
var player_cell := Vector2i.ZERO
var _time := 0.0


func show_floor(new_level: DungeonFloor) -> void:
	level = new_level
	_wisp_at = Vector2.INF
	visible_now.clear()
	queue_redraw()


func set_visible_cells(cells: Array[Vector2i]) -> void:
	visible_now.clear()
	for c in cells:
		visible_now[c] = true
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	# la telecamera si muove con morbidezza: ridisegniamo l'inquadratura a ogni fotogramma
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var view := _view_rect_in_cells()
	var shade := Palette.INCHIOSTRO_PROFONDO
	shade.a = 0.55
	for y in range(view.position.y, view.end.y):
		for x in range(view.position.x, view.end.x):
			var cell := Vector2i(x, y)
			if not level.is_explored(cell):
				continue
			var dest := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE))
			if _open(cell) or level.get_tile(cell) == DungeonFloor.ROOTS:
				_draw_floor(cell, dest)
			else:
				_draw_wall(cell, dest)
			if place != null:
				_draw_place(cell, dest)
			if features != null:
				_draw_feature(cell, dest)
			if not visible_now.has(cell):
				draw_rect(dest, shade)
	_draw_wisp()


## Colonne di features.png per le cose dei luoghi: intera e usata (-1 = sparisce).
const PLACE_COLUMNS := {"mucchi": [23, 24], "soffioni": [25, 26], "dispensa": [27, 27], "lucine": [28, -1],
		"barchetta": [29, 29], "spaventapasseri": [30, 31], "gallerie": [33, 33], "nido": [34, 35],
		"dormiente": [37, 38]}
const WISP_COLUMN := 32
const ICE_COLUMN := 36
const ITEMS := preload("res://art/items/items.png")


## La cosa del luogo che sta su questa casella, o il ghiaccio.
func _draw_place(cell: Vector2i, dest: Rect2) -> void:
	if place.ice.has(cell):
		draw_texture_rect_region(FEATURES, dest, Rect2(ICE_COLUMN * TILE, 0, TILE, TILE))
	if not place.has_thing(cell):
		return
	var used: bool = place.things[cell]
	var column := int(PLACE_COLUMNS[place.kind][1 if used else 0])
	if column < 0:
		return
	var at := dest
	if place.kind == "lucine":
		at.position.y += roundf(sin(_time * 3.0 + cell.x) * 2.0)
	draw_texture_rect_region(FEATURES, at, Rect2(column * TILE, 0, TILE, TILE))
	if place.kind == "dispensa" and not used:
		var icon := int(GameData.items()[place.goods[cell]]["icona"])
		draw_texture_rect_region(ITEMS, Rect2(dest.position + Vector2(0, -3), dest.size), Rect2(icon * TILE, 0, TILE, TILE))


## Il fuoco fatuo si vede anche da lontano e nella nebbia: è una luce.
func _draw_wisp() -> void:
	if place == null or place.wisp() == FloorPlace.NOWHERE:
		return
	var target := Vector2(place.wisp() * TILE)
	_wisp_at = target if _wisp_at == Vector2.INF else _wisp_at.move_toward(target, get_process_delta_time() * TILE * 7.0)
	var bob := roundf(sin(_time * 4.0) * 2.0)
	EnemyLayer.draw_shadow(self, (_wisp_at + Vector2(TILE / 2.0, 20)).round(), 10)
	draw_texture_rect_region(FEATURES, Rect2(_wisp_at.round() + Vector2(0, bob), Vector2(TILE, TILE)), Rect2(WISP_COLUMN * TILE, 0, TILE, TILE))


## Il pavimento con quello che ci sta sopra: cose speciali, decorazioni, scala e l'ombra delle pareti.
func _draw_floor(cell: Vector2i, dest: Rect2) -> void:
	draw_texture_rect_region(ATLAS, dest, floor_region(terrain, cell))
	var kind := level.get_tile(cell)
	if kind == DungeonFloor.FLOOR:
		# scelte stabili per casella, così il pavimento non "sfarfalla"
		var h := absi(hash([cell, "deco"]))
		if absi(hash(cell)) % SPECIAL_EVERY == 0:
			_draw_piece(SPECIAL_AT + Vector2i(h % 2, 0), dest)
		elif h % 100 < deco_density:
			var deco := deco_columns[(h / 100) % deco_columns.size()]
			draw_texture_rect_region(DECOS, dest, Rect2(deco * TILE, 0, TILE, TILE))
	if not _open(cell + Vector2i.UP):
		_draw_piece(SHADE_UP_AT + Vector2i(posmod(cell.x, 2), 0), dest)
	if not _open(cell + Vector2i.LEFT):
		_draw_piece(SHADE_LEFT_AT + Vector2i(posmod(cell.y, 2), 0), dest)
	if kind == DungeonFloor.STAIRS:
		draw_texture_rect_region(FEATURES, dest, Rect2(STAIRS * TILE, 0, TILE, TILE))


## La parete: di fronte se sotto c'è pavimento, altrimenti dall'alto; dove confina con il pavimento ha il ciglio.
func _draw_wall(cell: Vector2i, dest: Rect2) -> void:
	draw_texture_rect_region(ATLAS, dest, face_region(terrain, cell) if _open(cell + Vector2i.DOWN) else wall_region(terrain, cell))
	if _open(cell + Vector2i.UP):
		_draw_piece(RIM_UP_AT + Vector2i(posmod(cell.x, 2), 0), dest)
	if _open(cell + Vector2i.LEFT):
		_draw_piece(RIM_LEFT_AT + Vector2i(posmod(cell.y, 2), 0), dest)
	if _open(cell + Vector2i.RIGHT):
		_draw_piece(RIM_RIGHT_AT + Vector2i(posmod(cell.y, 2), 0), dest)


func _draw_piece(at: Vector2i, dest: Rect2) -> void:
	draw_texture_rect_region(ATLAS, dest, _region(terrain, at))


static func _region(which: int, at: Vector2i) -> Rect2:
	return Rect2(at.x * TILE, (which * PATCH + at.y) * TILE, TILE, TILE)


## Dove sta nell'atlante il pavimento del terreno `which` per quella casella (la usano anche titolo e finale).
static func floor_region(which: int, cell: Vector2i) -> Rect2:
	return _region(which, FLOOR_AT + Vector2i(posmod(cell.x, PATCH), posmod(cell.y, PATCH)))


static func wall_region(which: int, cell: Vector2i) -> Rect2:
	return _region(which, WALL_AT + Vector2i(posmod(cell.x, PATCH), posmod(cell.y, PATCH)))


static func face_region(which: int, cell: Vector2i) -> Rect2:
	return _region(which, FACE_AT + Vector2i(posmod(cell.x, PATCH), 0))


## Pavimento per la grafica: anche dove sta una cosa che sbarra il passo (porta di resina, Gambasecca).
func _open(cell: Vector2i) -> bool:
	return level.is_walkable(cell) or level.get_tile(cell) == DungeonFloor.PROP


## Colonne di art/dungeon/features.png per le trappole: nascosta e scattata.
const TRAP_COLUMNS := {"sbuffo": [8, 11], "urlatore": [9, 12], "buca": [10, 13],
		"folata": [14, 18], "ghiaccio_sottile": [15, 19], "mucchio_di_neve": [16, 20], "laccio": [17, 21]}


## Radici grigie, scrigni, fonte, stanza d'ambra e trappole scoperte sopra il pavimento.
func _draw_feature(cell: Vector2i, dest: Rect2) -> void:
	if level.get_tile(cell) == DungeonFloor.ROOTS:
		draw_texture_rect_region(FEATURES, dest, Rect2(0, 0, TILE, TILE))
		return
	if features.is_resin(cell):
		draw_texture_rect_region(FEATURES, dest, Rect2(4 * TILE, 0, TILE, TILE))
		return
	if cell == features.key_cell:
		var bob := roundf(sin(_time * 3.0) * 1.5)
		EnemyLayer.draw_shadow(self, dest.position + Vector2(TILE / 2.0, 19), 12)
		draw_texture_rect_region(FEATURES, Rect2(dest.position + Vector2(0, -3 + bob), dest.size), Rect2(5 * TILE, 0, TILE, TILE))
		var glint := Palette.LUCCIOLA
		glint.a = 0.5 + 0.5 * sin(_time * 5.0)
		draw_rect(Rect2(dest.position + Vector2(6, 4 + bob), Vector2(1, 1)), glint)
		return
	if events != null and events.trap_visible(cell):
		var trap: Dictionary = events.traps[cell]
		var cols: Array = TRAP_COLUMNS.get(String(trap["tipo"]), [8, 11])
		draw_texture_rect_region(FEATURES, dest, Rect2(int(cols[1 if trap["scattata"] else 0]) * TILE, 0, TILE, TILE), Color(1, 1, 1, 0.7) if trap["scattata"] else Color.WHITE)
		if not trap["scattata"]:
			# un segno che si nota: angolini rosa che pulsano piano
			var warn := Palette.ROSA_CANINA
			warn.a = 0.5 + 0.3 * sin(_time * 4.0)
			draw_rect(Rect2(dest.position + Vector2(1, 1), Vector2(4, 1)), warn)
			draw_rect(Rect2(dest.position + Vector2(1, 1), Vector2(1, 4)), warn)
			draw_rect(Rect2(dest.position + Vector2(TILE - 5, TILE - 2), Vector2(4, 1)), warn)
			draw_rect(Rect2(dest.position + Vector2(TILE - 2, TILE - 5), Vector2(1, 4)), warn)
	if cell == features.spring:
		var src := Rect2(3 * TILE, 0, TILE, TILE)
		draw_texture_rect_region(FEATURES, dest, src, Color(1, 1, 1, 0.45) if features.spring_used else Color.WHITE)
		return
	if not features.chests.has(cell):
		return
	var chest: Dictionary = features.chests[cell]
	if features.chest_visible(cell, player_cell):
		var faint: bool = chest["nascosto"] and not features.revealed and not chest["aperto"]
		if not faint:
			EnemyLayer.draw_shadow(self, dest.position + Vector2(TILE / 2.0, 20), 18)
		var col := (7 if chest["aperto"] else 6) if chest.get("ambra", false) else (2 if chest["aperto"] else 1)
		draw_texture_rect_region(FEATURES, dest, Rect2(col * TILE, 0, TILE, TILE), Color(1, 1, 1, 0.55) if faint else Color.WHITE)
	if chest["aperto"]:
		return
	# luccichio: sempre sugli scrigni visibili, solo da vicino su quelli nascosti
	if features.chest_visible(cell, player_cell):
		var glint := Palette.LUCCIOLA
		glint.a = 0.5 + 0.5 * sin(_time * 5.0 + cell.x)
		var at := dest.position + Vector2(17, 5 + roundf(sin(_time * 3.0)))
		draw_rect(Rect2(at, Vector2(1, 5)), glint)
		draw_rect(Rect2(at + Vector2(-2, 2), Vector2(5, 1)), glint)


func _view_rect_in_cells() -> Rect2i:
	var canvas := get_canvas_transform()
	var size := get_viewport_rect().size
	var top_left := canvas.affine_inverse() * Vector2.ZERO
	var bottom_right := canvas.affine_inverse() * size
	var from := Vector2i((top_left / TILE).floor()) - Vector2i.ONE
	var to := Vector2i((bottom_right / TILE).ceil()) + Vector2i.ONE
	from = from.clamp(Vector2i.ZERO, Vector2i(level.width, level.height))
	to = to.clamp(Vector2i.ZERO, Vector2i(level.width, level.height))
	return Rect2i(from, to - from)


## Aspetto di un dungeon (campo "aspetto" di dungeons.json): il terreno e le decorazioni.
func use_dungeon_look(look: Dictionary) -> void:
	if look.is_empty():
		return
	terrain = maxi(0, TERRAINS.find(String(look.get("terreno", TERRAINS[0]))))
	deco_columns.assign(look.get("decorazioni", DECO_COLUMNS))
	deco_density = int(look.get("densita", DECO_DENSITY))
	queue_redraw()


static func village_terrain(snowy: bool) -> int:
	return TERRAINS.find("villaggio_neve" if snowy else "villaggio")


## Il prato del villaggio, con i cespugli al posto delle pareti di terra; d'inverno sotto la neve.
func use_village_look(snowy := false) -> void:
	terrain = village_terrain(snowy)
	if snowy:
		deco_columns = [10, 3, 11]
	else:
		deco_columns = [3, 4, 5, 4, 0]
	deco_density = 8
