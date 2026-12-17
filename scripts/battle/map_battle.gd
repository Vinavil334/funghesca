class_name MapBattle
extends RefCounted
## Scontro sulla mappa del dungeon: posizioni, gittata, aree e IA. È la base di FieldCombat (il
## combattimento dentro l'esplorazione); da solo era la prima prova, uno scontro tattico sul posto.
## Logica pura sopra BattleState: turni, danni, stati e spore restano quelli; qui si aggiungono le
## posizioni, il movimento, la linea di vista, la gittata e le aree delle abilità.
##
## Regole:
## - nel proprio turno si muove fino a `passo` caselle (campo di combatants.json, di base 3), poi
##   si agisce; agire chiude il turno. Chi si muove soltanto e passa perde meno tempo (WAIT_COST);
## - ogni abilità ha una gittata (caselle, 0 = su di sé) e un'area: campi "gittata" e "area" di
##   actions.json, altrimenti valori dedotti dal bersaglio (vedi range_of e area_of);
## - per mirare oltre la mischia bisogna vedere la casella: pareti e colonne bloccano la vista;
## - i nemici scelgono mossa e bersaglio come in battaglia (BattleState.choose_enemy_move), poi
##   si avvicinano fino ad averlo a portata, e chi colpisce da lontano non si avvicina più del necessario.

const DEFAULT_STEPS := 3
## Costo del turno di chi passa senza agire (100 = un'azione normale).
const WAIT_COST := 60.0
## Gittata degli oggetti lanciati o passati a un compagno.
const ITEM_RANGE := 3

var state: BattleState
var level: DungeonFloor
## Combatant -> Vector2i
var cells: Dictionary = {}
var current: Combatant
var steps_left := 0


func _init(battle_state: BattleState, floor_level: DungeonFloor, placement: Dictionary) -> void:
	state = battle_state
	level = floor_level
	cells = placement.duplicate()


# --- dati delle abilità -----------------------------------------------------------------------

## Caselle percorribili in un turno.
static func steps_of(c: Combatant) -> int:
	var data := GameData.combatants()
	var group: Dictionary = data["heroes"] if c.side == Combatant.Side.HEROES else data["enemies"]
	return int(group.get(c.id, {}).get("passo", DEFAULT_STEPS))


## Gittata di un'azione: il campo "gittata", altrimenti dal bersaglio. I colpi di Forza su un
## nemico sono in mischia (1), quelli di Spora a distanza (4); le aree si lanciano a 4.
static func range_of(action: Dictionary) -> int:
	if action.has("gittata"):
		return int(action["gittata"])
	match String(action.get("bersaglio", "nemico")):
		"nemico":
			return 1 if String(action.get("scala", "forza")) == "forza" else 4
		"tutti_nemici", "alleato":
			return 4
	return 0


## Area di un'azione: {"forma": singolo|quadrato|croce|cerchio|linea, "raggio": n}. Il campo "area",
## altrimenti: "tutti_nemici" = quadrato 3x3, "tutti_alleati" = cerchio di raggio 2 intorno a sé.
static func area_of(action: Dictionary) -> Dictionary:
	if action.has("area"):
		return action["area"]
	match String(action.get("bersaglio", "nemico")):
		"tutti_nemici":
			return {"forma": "quadrato", "raggio": 1}
		"tutti_alleati":
			return {"forma": "cerchio", "raggio": 2}
	return {"forma": "singolo", "raggio": 0}


## Vero se l'azione colpisce gli avversari di chi la usa (altrimenti aiuta i suoi).
static func is_offensive(action: Dictionary) -> bool:
	return String(action.get("bersaglio", "nemico")) in ["nemico", "tutti_nemici"]


# --- posizioni --------------------------------------------------------------------------------

func at(cell: Vector2i) -> Combatant:
	for c in cells:
		if cells[c] == cell and (c as Combatant).is_alive():
			return c
	return null


func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Caselle raggiungibili da `c` con `steps` passi: casella -> passi. Si attraversano i compagni
## (ma non ci si ferma sopra), non gli avversari.
func reachable(c: Combatant, steps: int) -> Dictionary:
	var start: Vector2i = cells[c]
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if dist[cur] >= steps:
			continue
		for d in DungeonFloor.DIRECTIONS:
			var n: Vector2i = cur + d
			if dist.has(n) or level.get_tile(n) == DungeonFloor.WALL or level.get_tile(n) == DungeonFloor.ROOTS:
				continue
			var other := at(n)
			if other != null and other.side != c.side:
				continue
			dist[n] = dist[cur] + 1
			queue.append(n)
	var result := {}
	for cell in dist:
		var other := at(cell)
		if other == null or other == c:
			result[cell] = dist[cell]
	return result


## Il percorso più corto da `c` a `goal` dentro i passi rimasti (vuoto se non si arriva).
func path_to(c: Combatant, goal: Vector2i) -> Array[Vector2i]:
	var start: Vector2i = cells[c]
	var prev := {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == goal:
			break
		for d in DungeonFloor.DIRECTIONS:
			var n: Vector2i = cur + d
			if prev.has(n) or level.get_tile(n) == DungeonFloor.WALL or level.get_tile(n) == DungeonFloor.ROOTS:
				continue
			var other := at(n)
			if other != null and other.side != c.side:
				continue
			prev[n] = cur
			queue.append(n)
	if not prev.has(goal):
		return []
	var path: Array[Vector2i] = []
	var step := goal
	while step != start:
		path.push_front(step)
		step = prev[step]
	return path


## Muove `c` fino a `goal`, se ci arriva con i passi rimasti. Restituisce il percorso fatto.
func move(c: Combatant, goal: Vector2i) -> Array[Vector2i]:
	var options := reachable(c, steps_left)
	if not options.has(goal) or goal == cells[c]:
		return []
	var path := path_to(c, goal)
	if path.is_empty() or path.size() > steps_left:
		return []
	steps_left -= path.size()
	cells[c] = goal
	return path


## Linea di vista tra due caselle: nessuna parete sulla linea che le unisce (i combattenti non
## bloccano). Vedi DungeonFloor.line_clear.
func sees(a: Vector2i, b: Vector2i) -> bool:
	return level.line_clear(a, b)


# --- mirare -----------------------------------------------------------------------------------

## Dove si può puntare un'azione da `from`: le caselle entro la gittata che si vedono.
func aim_cells(from: Vector2i, action: Dictionary) -> Array[Vector2i]:
	var r := range_of(action)
	var result: Array[Vector2i] = []
	for y in range(from.y - r, from.y + r + 1):
		for x in range(from.x - r, from.x + r + 1):
			var c := Vector2i(x, y)
			if distance(c, from) <= r and level.is_walkable(c) and (r <= 1 or sees(from, c)):
				result.append(c)
	return result


## Le caselle toccate da un'azione puntata su `center` da `origin`.
func area_cells(action: Dictionary, origin: Vector2i, center: Vector2i) -> Array[Vector2i]:
	var area := area_of(action)
	var r := int(area.get("raggio", 0))
	var result: Array[Vector2i] = []
	match String(area.get("forma", "singolo")):
		"quadrato":
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					result.append(center + Vector2i(x, y))
		"croce":
			result.append(center)
			for d in DungeonFloor.DIRECTIONS:
				for k in range(1, r + 1):
					result.append(center + d * k)
		"cerchio":
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					if absi(x) + absi(y) <= r:
						result.append(center + Vector2i(x, y))
		"linea":
			var dir := Vector2i(signi(center.x - origin.x), signi(center.y - origin.y))
			if absi(center.x - origin.x) >= absi(center.y - origin.y):
				dir.y = 0
			else:
				dir.x = 0
			for k in range(1, maxi(r, range_of(action)) + 1):
				var c := origin + dir * k
				if not level.is_walkable(c):
					break
				result.append(c)
		_:
			result.append(center)
	return result.filter(func(c: Vector2i) -> bool: return level.is_walkable(c))


## Chi prende un'azione puntata su `center`: gli avversari (o i compagni, per cure e protezioni)
## nell'area. Le azioni "sé" toccano solo chi le usa.
func affected(actor: Combatant, action: Dictionary, center: Vector2i) -> Array[Combatant]:
	var result: Array[Combatant] = []
	if String(action.get("bersaglio", "")) == "sé" or action.get("riparo", false):
		result.append(actor)
		return result
	var wanted := state.opponents_of(actor) if is_offensive(action) else actor.side
	for cell in area_cells(action, cells[actor], center):
		var c := at(cell)
		if c != null and c.side == wanted and not c in result:
			result.append(c)
	return result


## Vero se `actor` può usare l'azione puntandola su `center` da dove sta, e prende qualcuno.
func can_aim(actor: Combatant, action_id: String, center: Vector2i) -> bool:
	var action: Dictionary = state.actions[action_id]
	if not state.can_use(actor, action_id):
		return false
	if range_of(action) == 0:
		return center == cells[actor]
	var from: Vector2i = cells[actor]
	var r := range_of(action)
	if distance(center, from) > r or not level.is_walkable(center) or (r > 1 and not sees(from, center)):
		return false
	return not affected(actor, action, center).is_empty()


# --- turni ------------------------------------------------------------------------------------

## Fa partire il turno del prossimo: restituisce gli eventi di inizio turno (veleno...).
func begin_turn() -> Array[Dictionary]:
	current = state.next_actor()
	steps_left = steps_of(current)
	return state.start_turn(current)


## Usa un'azione puntata su `center`. Chiude il turno.
func act(actor: Combatant, action_id: String, center: Vector2i) -> Array[Dictionary]:
	var action: Dictionary = state.actions[action_id]
	steps_left = 0
	if String(action.get("bersaglio", "")) == "sé" or action.get("riparo", false):
		return state.perform(actor, action_id, actor)
	return state.perform_on(actor, action_id, affected(actor, action, center))


## Usa un oggetto su chi sta in `center` (entro ITEM_RANGE). Chiude il turno.
func use_item(actor: Combatant, item_id: String, center: Vector2i) -> Array[Dictionary]:
	steps_left = 0
	var target := at(center)
	return state.use_item(actor, item_id, target if target != null else actor)


## Oggetti: dove si possono usare (compagni o nemici a portata, secondo il bersaglio dell'oggetto).
func item_targets(actor: Combatant, item_id: String) -> Array[Vector2i]:
	var item: Dictionary = state.items[item_id]
	var foes := String(item.get("bersaglio", "alleato")) in ["nemico", "tutti_nemici"]
	var result: Array[Vector2i] = []
	for c in cells:
		var who := c as Combatant
		if not who.is_alive() or distance(cells[who], cells[actor]) > ITEM_RANGE:
			continue
		if (who.side != actor.side) == foes and sees(cells[actor], cells[who]):
			result.append(cells[who])
	return result


## Chi si muove e basta (o passa) perde meno tempo di chi agisce.
func pass_turn(actor: Combatant) -> void:
	steps_left = 0
	actor.wait += actor.delay_for(WAIT_COST)


# --- intelligenza dei nemici (e dei compagni in automatico) -----------------------------------

## Il piano di chi agisce da solo: {"path": [...], "action": id o "", "center": casella}.
## `choice` = mossa e bersaglio già scelti ({"action", "target"}), altrimenti come in battaglia.
## Mossa e bersaglio come in battaglia; poi la casella raggiungibile più vicina da cui l'azione
## arriva (chi colpisce da lontano resta il più lontano possibile); se non c'è, si avvicina.
func auto_plan(actor: Combatant, choice: Dictionary = {}) -> Dictionary:
	if choice.is_empty():
		choice = state.choose_enemy_move(actor)
	var action_id: String = choice["action"]
	var target: Combatant = choice["target"]
	var action: Dictionary = state.actions[action_id]
	if range_of(action) == 0 or (target == actor and not is_offensive(action)):
		return {"path": [], "action": action_id, "center": cells[actor]}
	var aim: Vector2i = cells[target]
	var options := reachable(actor, steps_left)
	var best := Vector2i(-1, -1)
	var best_score := -INF
	var r := range_of(action)
	for cell in options:
		var d := distance(cell, aim)
		if d > r or d == 0 or (r > 1 and not sees(cell, aim)):
			continue
		# pochi passi; a distanza, meglio lontani dal bersaglio
		var score := -float(options[cell]) * 2.0 + (float(d) if r > 1 else 0.0)
		if score > best_score:
			best_score = score
			best = cell
	if best.x >= 0:
		return {"path": [] if best == cells[actor] else path_to(actor, best), "goal": best, "action": action_id, "center": aim}
	# troppo lontano: si avvicina il più possibile (a piedi, aggirando le pareti e chi sta in mezzo)
	var to_target := _approach_distances(actor, aim, r)
	var closest := cells[actor] as Vector2i
	var closest_d: int = to_target.get(closest, 1 << 20)
	for cell in options:
		var d: int = to_target.get(cell, 1 << 20)
		if d < closest_d:
			closest_d = d
			closest = cell
	return {"path": [] if closest == cells[actor] else path_to(actor, closest), "goal": closest, "action": "", "center": aim}


## Passi da ogni casella fino a una casella libera da cui `actor` arriva su `aim` con gittata `r`.
## Chi sta in mezzo conta come un muro (si gira intorno); se così non si arriva da nessuna parte,
## si passa attraverso tutti come se non ci fossero.
func _approach_distances(actor: Combatant, aim: Vector2i, r: int) -> Dictionary:
	var goals: Array[Vector2i] = []
	for y in range(aim.y - r, aim.y + r + 1):
		for x in range(aim.x - r, aim.x + r + 1):
			var c := Vector2i(x, y)
			if c == aim or distance(c, aim) > r or not level.is_walkable(c):
				continue
			var who := at(c)
			if (who == null or who == actor) and (r <= 1 or sees(c, aim)):
				goals.append(c)
	var dist := {}
	var queue: Array[Vector2i] = []
	for g in goals:
		dist[g] = 0
		queue.append(g)
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for d in DungeonFloor.DIRECTIONS:
			var n: Vector2i = cur + d
			if dist.has(n) or not level.is_walkable(n):
				continue
			var who := at(n)
			if who != null and who != actor:
				continue
			dist[n] = int(dist[cur]) + 1
			queue.append(n)
	if dist.has(cells[actor]):
		return dist
	return _walk_distances_from(aim, actor)


## Quanti passi servono ad `actor` per arrivare a gittata `r` da `aim` senza passare su nessuno
## (0 se c'è già, -1 se ora la strada è chiusa, per esempio da un compagno in un corridoio).
func approach_steps(actor: Combatant, aim: Vector2i, r: int) -> int:
	var from: Vector2i = cells[actor]
	if distance(from, aim) <= r and (r <= 1 or sees(from, aim)):
		return 0
	var dist := _approach_distances(actor, aim, r)
	if not dist.has(from):
		return -1
	# la strada c'è davvero solo se il primo passo è libero
	for d in DungeonFloor.DIRECTIONS:
		var n: Vector2i = from + d
		if dist.has(n) and int(dist[n]) < int(dist[from]) and level.is_walkable(n) and at(n) == null:
			return int(dist[from])
	return -1


## Passi a piedi da `origin` a ogni casella, attraversando chiunque tranne che le pareti.
func _walk_distances_from(origin: Vector2i, _who: Combatant) -> Dictionary:
	return level.walk_distances(origin)


## Esegue il piano di auto_plan: si muove e, se può, agisce; altrimenti passa. Restituisce gli eventi.
func run_plan(actor: Combatant, plan: Dictionary) -> Array[Dictionary]:
	if plan.has("goal") and plan["goal"] != cells[actor]:
		move(actor, plan["goal"])
	if String(plan["action"]) != "" and (range_of(state.actions[plan["action"]]) == 0 or can_aim(actor, plan["action"], plan["center"])):
		return act(actor, plan["action"], plan["center"])
	if String(plan["action"]) != "" and plan["action"] != "attacca" and can_aim(actor, "attacca", plan["center"]):
		return act(actor, "attacca", plan["center"])
	pass_turn(actor)
	return []
