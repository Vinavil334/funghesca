class_name SpecialFloor
extends RefCounted
## Un piano disegnato a mano ("piano_speciale" in dungeons.json). Logica pura.
## La mappa è una lista di righe: '#' roccia, '.' pavimento, '@' ingresso, '>' scala, 'e' nemico,
## 'c' scrigno, 'h' scrigno nascosto, 's' fonte, 'r' radici secche, '*' oggetto.
## Le stanze si trovano da sole (rettangoli di pavimento almeno 3x3): servono alla vista e alla minimappa.

var level: DungeonFloor
var enemy_cells: Array[Vector2i] = []
var item_cells: Array[Vector2i] = []
## casella -> true se lo scrigno è nascosto
var chest_cells: Dictionary = {}
var spring := Vector2i(-1, -1)
var roots: Array[Vector2i] = []


func _init(rows: Array) -> void:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	level = DungeonFloor.new(w, h)
	for y in h:
		var row := String(rows[y])
		for x in row.length():
			var c := Vector2i(x, y)
			var ch := row[x]
			if ch == "#":
				continue
			level.set_tile(c, DungeonFloor.FLOOR)
			match ch:
				"@":
					level.start = c
				">":
					level.stairs = c
					level.set_tile(c, DungeonFloor.STAIRS)
				"e":
					enemy_cells.append(c)
				"*":
					item_cells.append(c)
				"c":
					chest_cells[c] = false
				"h":
					chest_cells[c] = true
				"s":
					spring = c
				"r":
					roots.append(c)
					level.set_tile(c, DungeonFloor.ROOTS)
	level.rooms = find_rooms(level)


## Le stanze: rettangoli di pavimento (almeno 3x3, non sovrapposti), presi da sinistra in alto e
## allargati prima a destra e poi in giù. Il resto del pavimento conta come corridoio.
static func find_rooms(floor_level: DungeonFloor) -> Array[Rect2i]:
	var taken := {}
	var rooms: Array[Rect2i] = []
	for y in floor_level.height:
		for x in floor_level.width:
			var c := Vector2i(x, y)
			if taken.has(c) or not _open(floor_level, c, taken):
				continue
			var w := 0
			while _open(floor_level, Vector2i(x + w, y), taken):
				w += 1
			var h := 1
			while true:
				var ok := true
				for dx in w:
					if not _open(floor_level, Vector2i(x + dx, y + h), taken):
						ok = false
						break
				if not ok:
					break
				h += 1
			if w < 3 or h < 3:
				continue
			var room := Rect2i(x, y, w, h)
			rooms.append(room)
			for ry in range(room.position.y, room.end.y):
				for rx in range(room.position.x, room.end.x):
					taken[Vector2i(rx, ry)] = true
	return rooms


static func _open(floor_level: DungeonFloor, c: Vector2i, taken: Dictionary) -> bool:
	return floor_level.in_bounds(c) and floor_level.get_tile(c) != DungeonFloor.WALL \
			and floor_level.get_tile(c) != DungeonFloor.ROOTS and not taken.has(c)


## Mette scrigni, fonte e radici del disegno in un FloorFeatures vuoto.
func fill_features(features: FloorFeatures) -> void:
	for c in chest_cells:
		# dietro le radici lo scrigno è "segreto": più ricco
		features.chests[c] = {"nascosto": bool(chest_cells[c]), "segreto": _behind_roots(c), "aperto": false}
	features.spring = spring
	features.roots.assign(roots)
	for room in level.rooms:
		if _behind_roots(room.get_center()):
			features.secret_rooms.append(room)


## Vero se dall'ingresso non si arriva a `c` senza passare dalle radici.
func _behind_roots(c: Vector2i) -> bool:
	if roots.is_empty():
		return false
	return not level.walk_distances(level.start).has(c)
