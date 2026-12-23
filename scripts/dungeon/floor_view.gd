class_name FloorView
extends Node2D
## Disegna il piano con le tile da 24px: solo le caselle esplorate, e più scure
## quelle che il giocatore non vede in questo momento. Disegna solo ciò che sta nell'inquadratura.

const TILE := 24
const ATLAS := preload("res://art/dungeon/tiles.png")
const DECOS := preload("res://art/dungeon/decorations.png")
## Radici grigie, scrigno chiuso, scrigno aperto, fonte (tools/make_art.py).
const FEATURES := preload("res://art/dungeon/features.png")
## Decorazioni per tema: colonne di art/dungeon/decorations.png (vedi tools/make_art.py).
## 0-2 foglie, 3 sassi, 4 felce, 5 funghetti, 6 radice, 7 ghianda.
## 8 coccio, 9 cartellino, 10 neve, 11 ciuffo gelato, 12 laccio, 13 funghetti luminosi.
const DECO_COLUMNS: Array[int] = [0, 1, 2, 0, 3, 4, 5, 6]
var deco_columns: Array[int] = DECO_COLUMNS
## Quante caselle di pavimento su 100 hanno una decorazione.
const DECO_DENSITY := 14
var deco_density := DECO_DENSITY
# Colonne dell'atlante art/dungeon/tiles.png (vedi tools/make_art.py)
const STAIRS := 6
## Le cinque tile del villaggio (cespugli sopra e fronte, tre prati), d'estate e d'inverno.
const VILLAGE := 7
const WINTER_VILLAGE := 72
var floor_variants: Array[int] = [0, 1, 2]
var floor_special := 3
var wall_top := 4
var wall_face := 5
## Se falso, le pareti non hanno il ciglio chiaro (cespugli del villaggio).
var wall_rims := true
## Colori del ciglio delle pareti (lato in luce e in ombra) e dell'ombra che gettano sul pavimento:
## campo "ciglio" dell'aspetto, senza sono quelli della terra e del muschio.
const RIMS := ["NOCCIOLA", "CORTECCIA", "MUSCHIO_PROFONDO"]
var rim_light := Palette.NOCCIOLA
var rim_dark := Palette.CORTECCIA
var edge_shade := Palette.MUSCHIO_PROFONDO

var level: DungeonFloor
## Caselle visibili ora (chiave Vector2i -> true).
var visible_now: Dictionary = {}
## Scrigni, fonte e radici del piano (vuoto nei dungeon senza cose speciali).
var features: FloorFeatures
## Trappole del piano (le si vede solo scoperte) e il resto di FloorEvents.
var events: FloorEvents
## Dove sta il capo: gli scrigni nascosti luccicano da vicino.
var player_cell := Vector2i.ZERO
var _time := 0.0


func show_floor(new_level: DungeonFloor) -> void:
	level = new_level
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
			var column := _atlas_column(cell)
			if column < 0:
				continue
			var dest := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE))
			if column == STAIRS:
				# il ceppo cavo sta sul pavimento di questo dungeon
				draw_texture_rect_region(ATLAS, dest, Rect2(floor_variants[0] * TILE, 0, TILE, TILE))
			draw_texture_rect_region(ATLAS, dest, Rect2(column * TILE, 0, TILE, TILE))
			_draw_details(cell, dest, column)
			if features != null:
				_draw_feature(cell, dest)
			if not visible_now.has(cell):
				draw_rect(dest, shade)


## Bordi delle pareti, ombre sul pavimento e decorazioni: rendono il piano meno a griglia.
func _draw_details(cell: Vector2i, dest: Rect2, column: int) -> void:
	var walkable := _open(cell)
	if walkable:
		# ombra portata dalla parete sopra e dalle pareti ai lati
		var shade := edge_shade
		if not _open(cell + Vector2i.UP):
			draw_rect(Rect2(dest.position, Vector2(TILE, 3)), shade)
		if not _open(cell + Vector2i.LEFT):
			draw_rect(Rect2(dest.position, Vector2(2, TILE)), shade)
		if column != STAIRS and level.get_tile(cell) == DungeonFloor.FLOOR:
			var h := absi(hash([cell, "deco"]))
			if h % 100 < deco_density:
				var deco := deco_columns[(h / 100) % deco_columns.size()]
				draw_texture_rect_region(DECOS, dest, Rect2(deco * TILE, 0, TILE, TILE))
		return
	if column == wall_top and wall_rims:
		# ciglio della parete: dove sotto o di lato c'è pavimento si vede il bordo chiaro
		if level.is_walkable(cell + Vector2i.LEFT):
			draw_rect(Rect2(dest.position, Vector2(2, TILE)), rim_light)
			draw_rect(Rect2(dest.position + Vector2(2, 0), Vector2(1, TILE)), Palette.PRUGNA_NOTTE)
		if level.is_walkable(cell + Vector2i.RIGHT):
			draw_rect(Rect2(dest.position + Vector2(TILE - 2, 0), Vector2(2, TILE)), rim_dark)
			draw_rect(Rect2(dest.position + Vector2(TILE - 3, 0), Vector2(1, TILE)), Palette.PRUGNA_NOTTE)
		if level.is_walkable(cell + Vector2i.UP):
			draw_rect(Rect2(dest.position, Vector2(TILE, 2)), rim_light)
			draw_rect(Rect2(dest.position + Vector2(0, 2), Vector2(TILE, 1)), Palette.PRUGNA_NOTTE)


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


func _atlas_column(cell: Vector2i) -> int:
	match level.get_tile(cell):
		DungeonFloor.STAIRS:
			return STAIRS
		DungeonFloor.FLOOR, DungeonFloor.ROOTS, DungeonFloor.PROP:
			# variante stabile per casella, così il pavimento non "sfarfalla"
			var h := absi(hash(cell))
			if h % 23 == 0:
				return floor_special
			return floor_variants[h % floor_variants.size()]
		_:
			if level.is_walkable(cell + Vector2i.DOWN):
				return wall_face
			return wall_top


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


## Aspetto di un dungeon (campo "aspetto" di dungeons.json): colonne dell'atlante per pavimento e muri.
func use_dungeon_look(look: Dictionary) -> void:
	if look.is_empty():
		return
	floor_variants.assign(look.get("pavimento", floor_variants))
	floor_special = int(look.get("speciale", floor_special))
	wall_top = int(look.get("muro_sopra", wall_top))
	wall_face = int(look.get("muro_fronte", wall_face))
	var rims: Array = look.get("ciglio", RIMS)
	rim_light = Palette.named(rims[0])
	rim_dark = Palette.named(rims[1])
	edge_shade = Palette.named(rims[2])
	deco_columns.assign(look.get("decorazioni", DECO_COLUMNS))
	deco_density = int(look.get("densita", DECO_DENSITY))
	queue_redraw()


## Il prato del villaggio, con i cespugli al posto delle pareti di terra; d'inverno le stesse tile sotto la neve.
func use_village_look(snowy := false) -> void:
	var first := WINTER_VILLAGE if snowy else VILLAGE
	wall_top = first
	wall_face = first + 1
	floor_variants = [first + 2, first + 3, first + 4]
	floor_special = first + 3
	wall_rims = false
	if snowy:
		deco_columns = [10, 3, 11]
	else:
		deco_columns = [3, 4, 5, 4, 0]
	deco_density = 8
