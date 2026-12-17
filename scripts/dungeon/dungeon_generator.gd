class_name DungeonGenerator
extends RefCounted
## Genera un piano di dungeon a stanze e corridoi. Logica pura, senza nodi: si testa da riga di
## comando (vedi tests/). Stesso seme e stessi parametri danno sempre lo stesso piano.
##
## Come funziona (idea presa dai roguelike a griglia, scritta da noi):
## 1. La mappa si divide in una griglia di celle (GRIGLIA). Ogni cella sarà una stanza, un
##    incrocio (una sola casella dove i corridoi si incontrano) oppure niente.
## 2. Lo schema del piano decide quali celle sono stanze e quali collegamenti sono permessi:
##    classico, anello, crocevia, salone (vedi _assign_cells).
## 3. Un cammino casuale che tende a tenere la direzione unisce tutte le celle (il piano è sempre
##    connesso); poi qualche collegamento in più chiude degli anelli, così ci sono più strade.
## 4. Gli incroci rimasti in fondo a un vicolo cieco si tolgono, finché non ce ne sono più.
## 5. Due stanze vicine e collegate a volte si fondono in una stanza grande.
## 6. Si scavano stanze e corridoi: ogni corridoio esce da un lato della stanza, piega una volta
##    a metà strada ed entra nel lato della cella vicina.
## 7. Ritocchi: corridoi larghi due caselle o con uno slargo (corridoi_larghi, slarghi: lì ci si
##    può passare accanto, e i compagni non restano chiusi dietro al capo), angoli rosicchiati
##    (imperfezioni) e colonne o ceppi nelle stanze grandi (strutture).
## 8. Ingresso in una stanza a caso, scala in una stanza lontana; se il piano non va bene
##    (scala troppo vicina, caselle staccate) si riprova con un seme derivato.

const EMPTY := 0
const ROOM := 1
const ANCHOR := 2

## Schemi conosciuti (le chiavi di "schemi" in dungeons.json).
const LAYOUTS: Array[String] = ["classico", "anello", "crocevia", "salone"]
## Passi minimi tra ingresso e scala.
const MIN_STAIRS_DISTANCE := 10

var width: int = 48
var height: int = 32
var max_rooms: int = 10
var room_min: int = 5
var room_max: int = 10
## schema -> peso: quale disposizione usare (estratta a ogni piano).
var layouts: Dictionary = {"classico": 1}
## Probabilità di collegare anche due celle vicine non già unite (anelli, strade alternative).
var loops: float = 0.2
## Probabilità che due stanze vicine e collegate diventino una sola.
var merge: float = 0.1
## Probabilità che una stanza abbia gli angoli rosicchiati.
var imperfect: float = 0.3
## Probabilità che una stanza grande abbia colonne o ceppi in mezzo.
var structures: float = 0.3
## Probabilità che un tratto di corridoio sia largo due caselle per tutta la sua lunghezza.
var wide: float = 0.15
## Probabilità che un tratto di corridoio (lungo almeno 4) abbia uno slargo di 2-3 caselle.
var bays: float = 0.5
## Griglia fissa (colonne, righe); Vector2i.ZERO = scelta in base alle stanze e alla mappa.
var grid := Vector2i.ZERO

# stato del piano in costruzione
var _rng: RandomNumberGenerator
var _cols := 0
var _rows := 0
var _kinds := PackedInt32Array()
var _areas: Array[Rect2i] = []
## coppia di celle (Vector2i(min, max)) -> true
var _links: Dictionary = {}
## cella -> gruppo di stanza (stanze fuse = stesso gruppo), -1 se non è una stanza
var _group := PackedInt32Array()
var _group_rects: Dictionary = {}
var _anchor_points: Dictionary = {}
## tratti dritti dei corridoi scavati: [inizio, fine]
var _segments: Array = []


## Legge il campo "forma" di un dungeon (vedi il _nota di dungeons.json).
func configure(shape: Dictionary) -> void:
	width = int(shape.get("larghezza", 48))
	height = int(shape.get("altezza", 32))
	max_rooms = int(shape.get("stanze", 10))
	room_min = int(shape.get("lato_min", 5))
	room_max = int(shape.get("lato_max", 10))
	layouts = shape.get("schemi", {"classico": 1})
	loops = float(shape.get("anelli", 0.2))
	merge = float(shape.get("fusione", 0.1))
	imperfect = float(shape.get("imperfezioni", 0.3))
	structures = float(shape.get("strutture", 0.3))
	wide = float(shape.get("corridoi_larghi", 0.15))
	bays = float(shape.get("slarghi", 0.5))
	var g: Array = shape.get("griglia", [])
	grid = Vector2i(int(g[0]), int(g[1])) if g.size() == 2 else Vector2i.ZERO


## Restituisce un DungeonFloor completo. Se un tentativo non va bene riprova con un seme derivato;
## gli ultimi tentativi usano lo schema classico, che riesce sempre.
func generate(seed_value: int) -> DungeonFloor:
	for attempt in 10:
		var result := _try_generate(hash([seed_value, attempt]), attempt >= 6)
		if result != null:
			return result
	push_error("DungeonGenerator: impossibile generare un piano %dx%d" % [width, height])
	return null


## Le dimensioni della griglia: celle abbastanza grandi per la stanza più piccola, circa una volta
## e mezza le stanze richieste, e celle non troppo strette o allungate.
func grid_size() -> Vector2i:
	if grid != Vector2i.ZERO:
		return grid
	var need := maxi(room_min, 3) + 2
	var target := float(max_rooms) * 1.5
	var best := Vector2i(2, 2)
	var best_score := INF
	for cols in range(2, 11):
		for rows in range(2, 9):
			var cw := float(width - 2) / cols
			var ch := float(height - 2) / rows
			if cw < need or ch < need:
				continue
			var score := absf(cols * rows - target) * 0.5 + absf(cw / ch - 1.2) * 3.0
			if score < best_score:
				best_score = score
				best = Vector2i(cols, rows)
	return best


func _try_generate(seed_value: int, safe: bool) -> DungeonFloor:
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value
	var size := grid_size()
	_cols = size.x
	_rows = size.y
	var layout := "classico" if safe else _pick_layout()
	if (layout == "anello" or layout == "crocevia") and (_cols < 3 or _rows < 3):
		layout = "classico"
	_kinds = PackedInt32Array()
	_kinds.resize(_cols * _rows)
	_group = PackedInt32Array()
	_group.resize(_cols * _rows)
	_group.fill(-1)
	_links = {}
	_group_rects = {}
	_anchor_points = {}
	_segments = []
	_areas = []
	for i in _cols * _rows:
		var gx := i % _cols
		var gy := i / _cols
		var x0 := 1 + gx * (width - 2) / _cols
		var x1 := 1 + (gx + 1) * (width - 2) / _cols
		var y0 := 1 + gy * (height - 2) / _rows
		var y1 := 1 + (gy + 1) * (height - 2) / _rows
		_areas.append(Rect2i(x0, y0, x1 - x0, y1 - y0))

	_assign_cells(layout)
	_connect(layout)
	_prune_dead_ends()
	_merge_rooms()
	var level := DungeonFloor.new(width, height)
	level.layout = layout
	_carve(level)
	if level.rooms.size() < 2:
		return null
	_widen_corridors(level)
	_add_imperfections(level)
	_add_structures(level, layout)
	if not _place_start_and_stairs(level):
		return null
	if level.walk_distances(level.start).size() != level.walkable_count():
		return null
	return level


func _pick_layout() -> String:
	var total := 0.0
	for k in layouts:
		if String(k) in LAYOUTS:
			total += float(layouts[k])
	if total <= 0.0:
		return "classico"
	var roll := _rng.randf() * total
	for k in layouts:
		if not String(k) in LAYOUTS:
			continue
		roll -= float(layouts[k])
		if roll <= 0.0:
			return String(k)
	return "classico"


# --- 2. che cosa c'è in ogni cella ------------------------------------------------------------

func _cell(gx: int, gy: int) -> int:
	return gy * _cols + gx


func _is_border(i: int) -> bool:
	var gx := i % _cols
	var gy := i / _cols
	return gx == 0 or gy == 0 or gx == _cols - 1 or gy == _rows - 1


func _is_corner(i: int) -> bool:
	var gx := i % _cols
	var gy := i / _cols
	return (gx == 0 or gx == _cols - 1) and (gy == 0 or gy == _rows - 1)


## classico: stanze in celle a caso, incroci nelle altre.
## anello: le celle del bordo formano un giro chiuso (stanze e incroci), al centro una stanza
##   raggiunta da uno o più raggi; il resto del centro è roccia.
## crocevia: le celle interne sono incroci tutti collegati tra loro; le stanze stanno sul bordo
##   (non negli angoli) e ognuna si apre solo verso il centro.
## salone: come classico, ma quattro celle al centro diventano un'unica stanza enorme.
func _assign_cells(layout: String) -> void:
	var cells: Array[int] = []
	for i in _cols * _rows:
		cells.append(i)
	match layout:
		"anello":
			var ring: Array[int] = []
			var inner: Array[int] = []
			for i in cells:
				_kinds[i] = ANCHOR if _is_border(i) else EMPTY
				if _is_border(i):
					ring.append(i)
				else:
					inner.append(i)
			_shuffle(ring)
			for k in mini(maxi(max_rooms - 1, 2), ring.size()):
				_kinds[ring[k]] = ROOM
			_kinds[inner[_rng.randi_range(0, inner.size() - 1)]] = ROOM
		"crocevia":
			var sides: Array[int] = []
			for i in cells:
				if _is_corner(i):
					_kinds[i] = EMPTY
				elif _is_border(i):
					_kinds[i] = EMPTY
					sides.append(i)
				else:
					_kinds[i] = ANCHOR
			_shuffle(sides)
			for k in mini(maxi(max_rooms, 2), sides.size()):
				_kinds[sides[k]] = ROOM
		_:
			_shuffle(cells)
			var rooms := clampi(max_rooms, 2, cells.size())
			for k in cells.size():
				_kinds[cells[k]] = ROOM if k < rooms else ANCHOR
			if layout == "salone" and _cols >= 3 and _rows >= 2:
				var gx := _rng.randi_range(maxi(0, _cols / 2 - 1), mini(_cols - 2, _cols / 2))
				var gy := _rng.randi_range(maxi(0, _rows / 2 - 1), mini(_rows - 2, _rows / 2))
				var hall: Array[int] = [_cell(gx, gy), _cell(gx + 1, gy), _cell(gx, gy + 1), _cell(gx + 1, gy + 1)]
				for i in hall:
					_kinds[i] = ROOM
					_group[i] = hall[0]
					_links[_key(hall[0], i)] = true


func _shuffle(list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t := list[i]
		list[i] = list[j]
		list[j] = t


# --- 3. collegamenti --------------------------------------------------------------------------

func _key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


func _neighbors(i: int) -> Array[int]:
	var gx := i % _cols
	var gy := i / _cols
	var result: Array[int] = []
	if gx > 0:
		result.append(i - 1)
	if gx < _cols - 1:
		result.append(i + 1)
	if gy > 0:
		result.append(i - _cols)
	if gy < _rows - 1:
		result.append(i + _cols)
	return result


## Quali coppie di celle vicine lo schema permette di collegare.
func _allowed(a: int, b: int, layout: String) -> bool:
	# anello: al centro c'è solo la stanza dei raggi, quindi ogni coppia usata va bene
	if _kinds[a] == EMPTY or _kinds[b] == EMPTY:
		return false
	match layout:
		"crocevia":
			# tra incroci, o da una stanza verso l'incrocio interno
			return _kinds[a] == ANCHOR or _kinds[b] == ANCHOR
	return true


## Un cammino casuale che preferisce tenere la direzione unisce tutte le celle usate; poi
## collegamenti in più chiudono degli anelli. L'anello ha il giro del bordo sempre chiuso.
func _connect(layout: String) -> void:
	var active: Array[int] = []
	for i in _kinds.size():
		if _kinds[i] != EMPTY:
			active.append(i)
	if layout == "anello":
		for i in active:
			for n in _neighbors(i):
				if _is_border(i) and _is_border(n) and _kinds[n] != EMPTY:
					_links[_key(i, n)] = true
	var start := active[_rng.randi_range(0, active.size() - 1)]
	var visited := {start: true}
	var stack: Array[int] = [start]
	var heading := {start: 0}
	while not stack.is_empty():
		var cur: int = stack.back()
		var options: Array[int] = []
		for n in _neighbors(cur):
			if not visited.has(n) and _allowed(cur, n, layout):
				options.append(n)
		if options.is_empty():
			stack.pop_back()
			continue
		var next := options[_rng.randi_range(0, options.size() - 1)]
		var straight: int = cur + int(heading[cur])
		if heading[cur] != 0 and straight in options and _rng.randf() < 0.5:
			next = straight
		_links[_key(cur, next)] = true
		visited[next] = true
		heading[next] = next - cur
		stack.append(next)
	# celle che lo schema non ha potuto raggiungere: diventano roccia
	for i in active:
		if not visited.has(i):
			_kinds[i] = EMPTY
	for i in active:
		for n in _neighbors(i):
			if n > i and visited.has(i) and visited.has(n) and _allowed(i, n, layout) \
					and not _links.has(_key(i, n)) and _rng.randf() < loops:
				_links[_key(i, n)] = true


func _degree(i: int) -> int:
	var count := 0
	for n in _neighbors(i):
		if _links.has(_key(i, n)):
			count += 1
	return count


## Toglie gli incroci in fondo a un vicolo cieco (un solo collegamento), finché ce ne sono.
func _prune_dead_ends() -> void:
	var changed := true
	while changed:
		changed = false
		for i in _kinds.size():
			if _kinds[i] == ANCHOR and _degree(i) <= 1:
				for n in _neighbors(i):
					_links.erase(_key(i, n))
				_kinds[i] = EMPTY
				changed = true


# --- 5. stanze fuse ---------------------------------------------------------------------------

func _merge_rooms() -> void:
	for i in _kinds.size():
		if _kinds[i] == ROOM and _group[i] < 0:
			_group[i] = i
	var sizes := {}
	for i in _kinds.size():
		if _group[i] >= 0:
			sizes[_group[i]] = int(sizes.get(_group[i], 0)) + 1
	var keys := _links.keys()
	keys.sort()
	for key in keys:
		var a: int = key.x
		var b: int = key.y
		if _kinds[a] != ROOM or _kinds[b] != ROOM or _group[a] == _group[b]:
			continue
		if int(sizes[_group[a]]) > 1 or int(sizes[_group[b]]) > 1 or _rng.randf() >= merge:
			continue
		var old := _group[b]
		_group[b] = _group[a]
		sizes[_group[a]] = 2
		sizes.erase(old)


# --- 6. scavare -------------------------------------------------------------------------------

## La stanza di una cella dentro la sua area, lasciando almeno una casella di roccia sul bordo:
## tra due stanze vicine restano sempre due caselle di parete.
func _room_in(area: Rect2i) -> Rect2i:
	var max_w := maxi(3, area.size.x - 2)
	var max_h := maxi(3, area.size.y - 2)
	var w := clampi(_rng.randi_range(room_min, room_max), 3, max_w)
	var h := clampi(_rng.randi_range(room_min, room_max), 3, max_h)
	var x := _rng.randi_range(area.position.x + 1, maxi(area.position.x + 1, area.end.x - 1 - w))
	var y := _rng.randi_range(area.position.y + 1, maxi(area.position.y + 1, area.end.y - 1 - h))
	return Rect2i(x, y, w, h)


func _carve(level: DungeonFloor) -> void:
	# stanze: una per gruppo (le stanze fuse prendono il rettangolo che contiene entrambe)
	for i in _kinds.size():
		if _kinds[i] == ROOM:
			var r := _room_in(_areas[i])
			var g := _group[i]
			_group_rects[g] = r if not _group_rects.has(g) else (_group_rects[g] as Rect2i).merge(r)
		elif _kinds[i] == ANCHOR:
			var a := _areas[i]
			_anchor_points[i] = Vector2i(_rng.randi_range(a.position.x + 1, a.end.x - 2), _rng.randi_range(a.position.y + 1, a.end.y - 2))
	var groups := _group_rects.keys()
	groups.sort()
	for g in groups:
		level.carve_rect(_group_rects[g])
		level.rooms.append(_group_rects[g])
	for i in _anchor_points:
		level.set_tile(_anchor_points[i], DungeonFloor.FLOOR)
	var keys := _links.keys()
	keys.sort()
	for key in keys:
		_carve_link(level, key.x, key.y)


## Il rettangolo che un corridoio deve raggiungere: la stanza della cella o la casella dell'incrocio.
func _shape(i: int) -> Rect2i:
	if _kinds[i] == ROOM:
		return _group_rects[_group[i]]
	return Rect2i(_anchor_points[i], Vector2i.ONE)


## Da dove può uscire un corridoio lungo un asse: la parte della stanza dentro la propria cella,
## senza le righe d'angolo se la stanza è abbastanza grande.
func _door_range(shape: Rect2i, area: Rect2i, vertical_side: bool) -> Vector2i:
	var lo := shape.position.y if vertical_side else shape.position.x
	var hi := (shape.end.y if vertical_side else shape.end.x) - 1
	var alo := area.position.y if vertical_side else area.position.x
	var ahi := (area.end.y if vertical_side else area.end.x) - 1
	if hi - lo >= 2:
		lo += 1
		hi -= 1
	var a := maxi(lo, alo)
	var b := mini(hi, ahi)
	return Vector2i(a, b) if a <= b else Vector2i(lo, hi)


## Corridoio tra due celle vicine: esce dal lato della prima, piega a metà strada (in un punto a
## caso dello spazio tra le due) ed entra dal lato della seconda.
func _carve_link(level: DungeonFloor, a: int, b: int) -> void:
	if _kinds[a] == ROOM and _kinds[b] == ROOM and _group[a] == _group[b]:
		return
	var sa := _shape(a)
	var sb := _shape(b)
	if b == a + 1:
		var ra := _door_range(sa, _areas[a], true)
		var rb := _door_range(sb, _areas[b], true)
		var ya := _rng.randi_range(ra.x, ra.y)
		var yb := _rng.randi_range(rb.x, rb.y)
		var lo := sa.end.x
		var hi := sb.position.x - 1
		var mid := _rng.randi_range(lo, hi) if lo <= hi else (lo + hi) / 2
		level.carve_h(sa.end.x - 1, mid, ya)
		level.carve_v(ya, yb, mid)
		level.carve_h(mid, sb.position.x, yb)
		_segments.append([Vector2i(sa.end.x - 1, ya), Vector2i(mid, ya)])
		_segments.append([Vector2i(mid, ya), Vector2i(mid, yb)])
		_segments.append([Vector2i(mid, yb), Vector2i(sb.position.x, yb)])
	else:
		var ra := _door_range(sa, _areas[a], false)
		var rb := _door_range(sb, _areas[b], false)
		var xa := _rng.randi_range(ra.x, ra.y)
		var xb := _rng.randi_range(rb.x, rb.y)
		var lo := sa.end.y
		var hi := sb.position.y - 1
		var mid := _rng.randi_range(lo, hi) if lo <= hi else (lo + hi) / 2
		level.carve_v(sa.end.y - 1, mid, xa)
		level.carve_h(xa, xb, mid)
		level.carve_v(mid, sb.position.y, xb)
		_segments.append([Vector2i(xa, sa.end.y - 1), Vector2i(xa, mid)])
		_segments.append([Vector2i(xa, mid), Vector2i(xb, mid)])
		_segments.append([Vector2i(xb, mid), Vector2i(xb, sb.position.y)])


# --- 7. ritocchi ------------------------------------------------------------------------------

## Corridoi più larghi: alcuni tratti diventano larghi due caselle (wide), in altri si apre uno
## slargo di 2-3 caselle (bays). Si allarga solo dentro la roccia, lontano dalle stanze (le pareti
## delle stanze restano intere, le porte non cambiano).
func _widen_corridors(level: DungeonFloor) -> void:
	var added: Array[Vector2i] = []
	for seg in _segments:
		var a: Vector2i = seg[0]
		var b: Vector2i = seg[1]
		var along := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		if along == Vector2i.ZERO:
			continue
		var cells: Array[Vector2i] = []
		var c := a
		while true:
			if not _in_room(level, c):
				cells.append(c)
			if c == b:
				break
			c += along
		if cells.size() < 3:
			continue
		var side := Vector2i(along.y, along.x)
		if _rng.randf() < 0.5:
			side = -side
		var stretch: Array[Vector2i] = []
		var roll := _rng.randf()
		if roll < wide:
			stretch = cells
		elif roll < wide + bays and cells.size() >= 4:
			var length := _rng.randi_range(2, 3)
			var from := _rng.randi_range(0, cells.size() - length)
			stretch = cells.slice(from, from + length)
		for cell in stretch:
			var n: Vector2i = cell + side
			if level.get_tile(n) == DungeonFloor.WALL and n.x > 1 and n.y > 1 and n.x < level.width - 2 and n.y < level.height - 2 \
					and not _in_room(level, n, 1) and not level.is_walkable(n + side):
				level.set_tile(n, DungeonFloor.FLOOR)
				added.append(n)
	# una casella allargata da sola sarebbe una nicchia cieca: si richiude
	var changed := true
	while changed:
		changed = false
		for n in added:
			if level.get_tile(n) != DungeonFloor.FLOOR:
				continue
			var exits := 0
			for d in DungeonFloor.DIRECTIONS:
				if level.is_walkable(n + d):
					exits += 1
			if exits <= 1:
				level.set_tile(n, DungeonFloor.WALL)
				changed = true


## Vero se `c` è in una stanza (o a `margin` caselle da una).
func _in_room(level: DungeonFloor, c: Vector2i, margin: int = 0) -> bool:
	for r in level.rooms:
		if r.grow(margin).has_point(c):
			return true
	return false


## Angoli rosicchiati: la parete entra di una o due caselle negli angoli delle stanze, così non
## sono tutte rettangoli perfetti. Mai dove arriva un corridoio.
func _add_imperfections(level: DungeonFloor) -> void:
	for room in level.rooms:
		if room.size.x < 5 or room.size.y < 5 or _rng.randf() >= imperfect:
			continue
		for corner in [room.position, Vector2i(room.end.x - 1, room.position.y),
				Vector2i(room.position.x, room.end.y - 1), room.end - Vector2i.ONE]:
			if _rng.randf() < 0.4:
				continue
			var c: Vector2i = corner
			var inward := Vector2i(1 if c.x == room.position.x else -1, 1 if c.y == room.position.y else -1)
			var bite: Array[Vector2i] = [c]
			if _rng.randf() < 0.5:
				bite.append(c + Vector2i(inward.x, 0))
			if _rng.randf() < 0.5:
				bite.append(c + Vector2i(0, inward.y))
			for t in bite:
				if not _touches_outside(level, room, t):
					level.set_tile(t, DungeonFloor.WALL)


## Vero se accanto a `cell` c'è pavimento fuori dalla stanza (un corridoio che entra).
func _touches_outside(level: DungeonFloor, room: Rect2i, cell: Vector2i) -> bool:
	for d in DungeonFloor.DIRECTIONS:
		var n: Vector2i = cell + d
		if not room.has_point(n) and level.is_walkable(n):
			return true
	return false


## Colonne in fila o ceppi sparsi nelle stanze grandi (sempre nel salone): pilastri alti due
## caselle, staccati tra loro e dalle pareti, così non chiudono mai il passaggio.
func _add_structures(level: DungeonFloor, layout: String) -> void:
	var biggest := -1
	var biggest_area := 0
	for k in level.rooms.size():
		var area := level.rooms[k].get_area()
		if area > biggest_area:
			biggest_area = area
			biggest = k
	for k in level.rooms.size():
		var room := level.rooms[k]
		if room.size.x < 8 or room.size.y < 8:
			continue
		var forced := layout == "salone" and k == biggest
		if not forced and _rng.randf() >= structures:
			continue
		if _rng.randf() < 0.5:
			# colonnato: pilastri a distanza regolare
			for y in range(room.position.y + 2, room.end.y - 3, 4):
				for x in range(room.position.x + 2, room.end.x - 2, 3):
					_pillar(level, Vector2i(x, y))
		else:
			# ceppi sparsi: pochi pilastri a caso, mai vicini tra loro
			var placed: Array[Vector2i] = []
			for attempt in room.get_area() / 6:
				var c := Vector2i(_rng.randi_range(room.position.x + 2, room.end.x - 3),
						_rng.randi_range(room.position.y + 2, room.end.y - 4))
				var ok := true
				for p in placed:
					if absi(p.x - c.x) < 3 or absi(p.y - c.y) < 4:
						ok = false
						break
				if ok and placed.size() < room.get_area() / 20:
					placed.append(c)
					_pillar(level, c)


func _pillar(level: DungeonFloor, top: Vector2i) -> void:
	level.set_tile(top, DungeonFloor.WALL)
	level.set_tile(top + Vector2i.DOWN, DungeonFloor.WALL)


# --- 8. ingresso e scala ----------------------------------------------------------------------

## Ingresso vicino al centro di una stanza a caso; scala in una stanza lontana (fra quelle almeno
## ai due terzi della distanza massima), su una casella a caso. Falso se la scala resta vicina.
func _place_start_and_stairs(level: DungeonFloor) -> bool:
	var start_room := level.rooms[_rng.randi_range(0, level.rooms.size() - 1)]
	level.start = _floor_near(level, start_room, start_room.get_center())
	var distances := level.walk_distances(level.start)
	var far_by_room: Array[int] = []
	var best := 0
	for room in level.rooms:
		var far := 0
		if room != start_room:
			for c in _room_floor(level, room):
				far = maxi(far, int(distances.get(c, 0)))
		far_by_room.append(far)
		best = maxi(best, far)
	if best < MIN_STAIRS_DISTANCE:
		return false
	var options: Array[Rect2i] = []
	for k in level.rooms.size():
		if far_by_room[k] * 3 >= best * 2 and far_by_room[k] >= MIN_STAIRS_DISTANCE:
			options.append(level.rooms[k])
	var room := options[_rng.randi_range(0, options.size() - 1)]
	var cells: Array[Vector2i] = []
	for c in _room_floor(level, room):
		if int(distances.get(c, 0)) >= MIN_STAIRS_DISTANCE:
			cells.append(c)
	level.stairs = cells[_rng.randi_range(0, cells.size() - 1)]
	level.set_tile(level.stairs, DungeonFloor.STAIRS)
	return true


func _room_floor(level: DungeonFloor, room: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			if level.get_tile(c) == DungeonFloor.FLOOR:
				cells.append(c)
	return cells


func _floor_near(level: DungeonFloor, room: Rect2i, target: Vector2i) -> Vector2i:
	var best := room.position
	var best_dist := 1 << 30
	for c in _room_floor(level, room):
		var d := absi(c.x - target.x) + absi(c.y - target.y)
		if d < best_dist:
			best_dist = d
			best = c
	return best
