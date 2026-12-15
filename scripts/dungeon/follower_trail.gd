class_name FollowerTrail
extends RefCounted
## La fila dei compagni che seguono il capo sulla mappa. Logica pura: ogni compagno prende la
## casella lasciata da chi gli sta davanti. Se il capo cammina addosso a un compagno, quel compagno
## prende il suo posto (scambio), e chi finirebbe sulla casella del capo resta fermo.

var cells: Array[Vector2i] = []


## Mette `count` compagni nelle caselle libere più vicine a `leader` (visita in ampiezza).
func place(level: DungeonFloor, leader: Vector2i, count: int, blocked: Dictionary = {}) -> void:
	cells.clear()
	var seen := {leader: true}
	var queue: Array[Vector2i] = [leader]
	var head := 0
	while head < queue.size() and cells.size() < count:
		var c := queue[head]
		head += 1
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if seen.has(n) or not level.is_walkable(n) or blocked.has(n):
				continue
			seen[n] = true
			queue.append(n)
			if cells.size() < count:
				cells.append(n)
	while cells.size() < count:
		cells.append(leader)


## Il capo è passato da `previous` a `leader`: i compagni avanzano.
func advance(previous: Vector2i, leader: Vector2i) -> void:
	var old := cells.duplicate()
	for i in cells.size():
		var target: Vector2i = previous if i == 0 else old[i - 1]
		if target != leader:
			cells[i] = target


func is_occupied(c: Vector2i) -> bool:
	return c in cells
