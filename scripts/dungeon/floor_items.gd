class_name FloorItems
extends RefCounted
## Oggetti sparsi su un piano, da raccogliere passandoci sopra. Logica pura.

## casella -> id oggetto
var items: Dictionary = {}


func _init(level: DungeonFloor, seed_value: int, kinds: Array[String], count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var candidates: Array[Vector2i] = []
	for room in level.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR and c != level.start:
					candidates.append(c)
	for i in count:
		if candidates.is_empty() or kinds.is_empty():
			break
		var cell: Vector2i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		items[cell] = kinds[rng.randi_range(0, kinds.size() - 1)]


## Restituisce l'id dell'oggetto raccolto, o "" se nella casella non c'è niente.
func pick_up(cell: Vector2i) -> String:
	if not items.has(cell):
		return ""
	var kind: String = items[cell]
	items.erase(cell)
	return kind
