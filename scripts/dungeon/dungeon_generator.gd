class_name DungeonGenerator
extends RefCounted
## Genera un piano di dungeon a stanze e corridoi su una griglia.
## Logica pura, senza nodi: si testa da riga di comando (vedi tests/).
## Stesso seme e stessi parametri danno sempre lo stesso piano.


var width: int = 48
var height: int = 32
var max_rooms: int = 10
var room_min: int = 5
var room_max: int = 10


## Restituisce un DungeonFloor completo. Riprova con semi derivati se non riesce
## a piazzare almeno due stanze (succede solo con griglie molto piccole).
func generate(seed_value: int) -> DungeonFloor:
	for attempt in 8:
		var result := _try_generate(hash([seed_value, attempt]))
		if result != null:
			return result
	push_error("DungeonGenerator: impossibile generare un piano %dx%d" % [width, height])
	return null


func _try_generate(seed_value: int) -> DungeonFloor:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var level := DungeonFloor.new(width, height)
	var rooms: Array[Rect2i] = []

	# Stanze: proviamo più volte a piazzare rettangoli che non si toccano.
	for i in max_rooms * 6:
		if rooms.size() >= max_rooms:
			break
		var w := rng.randi_range(room_min, room_max)
		var h := rng.randi_range(room_min, mini(room_max, height - 2))
		var x := rng.randi_range(1, width - w - 1)
		var y := rng.randi_range(1, height - h - 1)
		var room := Rect2i(x, y, w, h)
		var overlaps := false
		for other in rooms:
			if room.grow(1).intersects(other):
				overlaps = true
				break
		if overlaps:
			continue
		rooms.append(room)
		level.carve_rect(room)

	if rooms.size() < 2:
		return null

	# Corridoi: colleghiamo ogni stanza alla successiva ordinandole da sinistra a destra,
	# così il piano è sempre connesso e i corridoi non si intrecciano troppo.
	rooms.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_center().x < b.get_center().x)
	for i in range(1, rooms.size()):
		var from := rooms[i - 1].get_center()
		var to := rooms[i].get_center()
		if rng.randf() < 0.5:
			level.carve_h(from.x, to.x, from.y)
			level.carve_v(from.y, to.y, to.x)
		else:
			level.carve_v(from.y, to.y, from.x)
			level.carve_h(from.x, to.x, to.y)

	level.rooms = rooms
	level.start = rooms[rng.randi_range(0, rooms.size() - 1)].get_center()

	# Scala: la casella di pavimento più lontana (a piedi) dall'ingresso.
	var distances := level.walk_distances(level.start)
	var farthest := level.start
	var best := -1
	for cell in distances:
		if distances[cell] > best:
			best = distances[cell]
			farthest = cell
	level.stairs = farthest
	level.set_tile(farthest, DungeonFloor.STAIRS)
	return level
