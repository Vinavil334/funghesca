class_name FieldCombat
extends MapBattle
## Combattimento dentro l'esplorazione (il modo di base, opzione "Sulla mappa"): non si apre
## nessuna battaglia. Ogni mossa del capo è un giro: poi agiscono i compagni, poi i nemici.
## Logica pura sopra MapBattle (posizioni, gittata, aree, linea di vista) e BattleState (danni,
## stati, spore); le scelte di chi agisce da solo stanno in FieldAI.
##
## Regole:
## - il capo cammina, urta un nemico per attaccarlo, oppure usa un'azione dal menu (abilità con la
##   loro gittata e area, Riparo, Passa); la sua azione decide quanto dura il giro (un passo
##   STEP_COST, un'abilità il suo costo);
## - gli altri agiscono secondo la loro Ifa e il tempo del giro (begin_round, actions_this_round):
##   in ogni turno o fanno un passo o agiscono; i costi, i rallentamenti e gli anticipi spostano
##   la loro energia come l'attesa nella battaglia;
## - un nemico entra nello scontro quando vede un eroe da vicino (ENGAGE_RANGE); gli altri girano
##   per il piano;
## - i compagni, finché c'è un nemico nello scontro, combattono da soli; altrimenti seguono il capo
##   in fila;
## - ogni nemico sconfitto dà subito esperienza e ghiande.

## Distanza (in caselle) entro cui un nemico che vede un eroe entra nello scontro.
const ENGAGE_RANGE := 6
## Fuori dagli scontri, camminando, ogni tanti turni gli eroi in piedi recuperano 1 PV.
const REGEN_EVERY := 4

var _calm_turns := 0

var heroes: Array[Combatant] = []
## FloorEnemies.MapEnemy -> Combatant (creato la prima volta che serve)
var enemy_of: Dictionary = {}
var enemy_level := 1
## Moltiplicatori dei nemici (il pozzo, la modalità facile la applica BattleState).
var soften: Dictionary = {}
## Moltiplicatori dei guardiani (`guardiani_ridotti` in dungeons.json).
var guardian_soften: Dictionary = {}
## FloorEnemies.MapEnemy -> livelli in più (guardiani)
var level_bonus: Dictionary = {}
## Combatant -> energia accumulata: la velocità decide quante azioni si fanno in un giro.
var energy: Dictionary = {}
## Energia iniziale: chi non ha ancora agito.
const START_ENERGY := 0.4
## Un passo costa mezzo turno (un'azione normale costa 100): avvicinarsi non regala troppi colpi
## a chi aspetta, e spostarsi per mirare meglio conviene.
const STEP_COST := 50.0
## Combatant -> tempo perso (tick, come l'attesa in battaglia) da scontare al prossimo giro.
var delayed: Dictionary = {}
## Costo dell'azione del capo in questo giro (100 = un passo) e il tempo che ne risulta.
var round_cost := 100.0
var round_ticks := 100.0


func _init(party: Array[Combatant], floor_level: DungeonFloor, seed_value: int, level_of_enemies: int = 1, soften_stats: Dictionary = {}) -> void:
	super(BattleState.new(party, [] as Array[Combatant], seed_value), floor_level, {})
	heroes = party
	enemy_level = level_of_enemies
	soften = soften_stats


# --- chi sta dove ------------------------------------------------------------------------------

func place(c: Combatant, cell: Vector2i) -> void:
	cells[c] = cell


## Il combattente di un nemico della mappa (lo crea al primo bisogno, al livello del piano).
func combatant_for(e: FloorEnemies.MapEnemy) -> Combatant:
	if not enemy_of.has(e):
		var none: Array[Combatant] = []
		var made := BattleState.with_party(none, [e.kind], 0, enemy_level + int(level_bonus.get(e, 0)), 0,
				guardian_soften if e.is_guardian() and not guardian_soften.is_empty() else soften)
		enemy_of[e] = made.combatants[0]
	var c: Combatant = enemy_of[e]
	cells[c] = e.cell
	return c


## Il nemico della mappa di un combattente, o null.
func map_enemy(c: Combatant) -> FloorEnemies.MapEnemy:
	for e in enemy_of:
		if enemy_of[e] == c:
			return e
	return null


## Allinea le posizioni con i nemici della mappa (si muovono anche fuori dallo scontro) e dimentica
## chi non c'è più (scappato o tolto).
func sync_enemies(list: Array[FloorEnemies.MapEnemy]) -> void:
	for e in enemy_of.keys():
		if not e in list:
			forget(e)
	for e in list:
		combatant_for(e)


func forget(e: FloorEnemies.MapEnemy) -> void:
	if not enemy_of.has(e):
		return
	var c: Combatant = enemy_of[e]
	cells.erase(c)
	state.combatants.erase(c)
	enemy_of.erase(e)


func is_engaged(c: Combatant) -> bool:
	return c in state.combatants and c.side == Combatant.Side.ENEMIES


## Fa entrare nello scontro i nemici (fra quelli che possono, `candidates`) che vedono un eroe
## da vicino. Chi entra resta nello scontro finché non cade. Restituisce chi è appena entrato.
func update_engagement(candidates: Array[FloorEnemies.MapEnemy]) -> Array[Combatant]:
	var joined: Array[Combatant] = []
	for e in candidates:
		var c := combatant_for(e)
		if is_engaged(c) or not c.is_alive():
			continue
		for h in heroes:
			if h.is_alive() and distance(cells[h], e.cell) <= ENGAGE_RANGE and sees(cells[h], e.cell):
				state.combatants.append(c)
				joined.append(c)
				break
	return joined


## Nemici nello scontro ancora in piedi.
func engaged() -> Array[Combatant]:
	return state.alive(Combatant.Side.ENEMIES)


## Vero se c'è almeno un nemico nello scontro.
func hot() -> bool:
	return not engaged().is_empty()


# --- turni -------------------------------------------------------------------------------------

## Il tempo di un giro è quello dell'azione del capo: un passo vale STEP_COST, un'abilità il suo
## "costo" (un colpo pesante dura di più, Riparo di meno), più il tempo che il capo ha perso per
## un rallentamento (o meno, se un compagno l'ha spinto avanti). Va chiamato a inizio giro.
func begin_round(leader: Combatant) -> void:
	var ticks := leader.delay_for(round_cost) + float(delayed.get(leader, 0.0))
	delayed.erase(leader)
	round_ticks = maxf(leader.delay_for(30.0), ticks)
	round_cost = 100.0


## Quante azioni fa `c` in questo giro: accumula energia in proporzione al tempo del giro e alla
## sua Ifa, e agisce una volta per ogni punto (al massimo due). I rallentamenti tolgono energia, gli
## anticipi ne danno; il costo di ogni azione si paga dopo (vedi spend).
func actions_this_round(c: Combatant, _leader: Combatant = null) -> int:
	var unit := c.delay_for(100.0)
	var total := float(energy.get(c, START_ENERGY)) + round_ticks / unit - float(delayed.get(c, 0.0)) / unit
	delayed.erase(c)
	var n := clampi(int(floor(total + 0.0001)), 0, 2)
	energy[c] = clampf(total - n, -2.0, 1.5)
	return n


## Dopo un'azione: chi ha usato una mossa lenta (costo oltre 100) perde energia per il giro dopo,
## chi ne ha usata una rapida ne recupera. Un passo costa STEP_COST (action_id "passo").
func spend(c: Combatant, action_id: String) -> void:
	var cost := STEP_COST if action_id == "passo" else 100.0
	if state.actions.has(action_id):
		cost = float(state.actions[action_id].get("costo", 100))
	var extra := (cost - 100.0) / 100.0
	energy[c] = clampf(float(energy.get(c, START_ENERGY)) - extra, -2.0, 1.5)


## Chi viene rallentato perde `ticks` di tempo; con ticks negativi viene spinto avanti.
func lose_time(c: Combatant, ticks: float) -> void:
	delayed[c] = float(delayed.get(c, 0.0)) + ticks


## Rallentamenti (radici, ragnatele...) e anticipi negli eventi.
func apply_delays(events: Array[Dictionary]) -> void:
	for e in events:
		match String(e.get("type", "")):
			"delay":
				lose_time(e["target"], float(e.get("amount", 50.0)))
			"status":
				if String(e.get("status", "")) == "anticipo":
					lose_time(e["target"], -float(e.get("amount", 50.0)))


## L'avversario più vicino a piedi (chi ha "esca" attira i nemici), fra quelli nello scontro.
func nearest_opponent(actor: Combatant) -> Combatant:
	var foes := state.alive(state.opponents_of(actor))
	if foes.is_empty():
		return null
	if actor.side == Combatant.Side.ENEMIES:
		for h in foes:
			if h.statuses.has("esca") and distance(cells[h], cells[actor]) <= ENGAGE_RANGE:
				return h
	var walk := level.walk_distances(cells[actor])
	var best: Combatant = null
	var best_d := 1 << 20
	for f in foes:
		var d: int = walk.get(cells[f], 1 << 20)
		if d < best_d or (d == best_d and best != null and f.hp < best.hp):
			best_d = d
			best = f
	return best


## L'azione di un nemico come in battaglia (vedi FieldAI.enemy_move), ma sul più vicino.
func choose(actor: Combatant) -> Dictionary:
	var target := nearest_opponent(actor)
	if target == null:
		return {}
	var choice := state.choose_enemy_move(actor)
	var action_id: String = choice["action"]
	if action_id in ["usa_oggetto", "riparo"]:
		action_id = "attacca"
	var action: Dictionary = state.actions[action_id]
	var aim: Combatant = choice["target"]
	if is_offensive(action):
		# il bersaglio scelto come in battaglia (minaccia, chi è quasi a terra, l'esca), purché
		# non sia molto più lontano del più vicino: allora si va sul più vicino
		var walk := level.walk_distances(cells[actor])
		var near_d: int = walk.get(cells[target], 1 << 20)
		if aim == null or not aim.is_alive() or aim.side == actor.side or int(walk.get(cells[aim], 1 << 20)) > near_d + 2:
			aim = target
	return {"action": action_id, "target": aim}


## Un turno di chi agisce da solo: o si muove di una casella o agisce, come il capo (chi è più
## veloce fa più turni). Se deve muoversi ma ha un avversario accanto, lo colpisce invece di
## passargli davanti. Restituisce {"from", "path", "events", "center", "action"}.
func auto_turn(actor: Combatant) -> Dictionary:
	var from: Vector2i = cells[actor]
	var none := {"from": from, "path": [], "events": [] as Array[Dictionary], "center": from, "action": ""}
	if nearest_opponent(actor) == null:
		return none
	var move := FieldAI.best_move(self, actor) if actor.side == Combatant.Side.HEROES else FieldAI.enemy_move(self, actor)
	if move.is_empty():
		move = {"target": nearest_opponent(actor), "action": "attacca"}
	var events: Array[Dictionary] = []
	var path: Array = []
	var center: Vector2i = from
	if move.has("center"):
		center = move["center"]
		events = act(actor, String(move["action"]), center)
	else:
		# niente a tiro: un passo verso il bersaglio (i guardiani della scala restano lì)
		var me := map_enemy(actor)
		steps_left = 0 if me != null and me.is_guardian() and me.guardian.get("sulla_scala", false) else 1
		var target: Combatant = move["target"]
		if target != null and steps_left > 0:
			var plan := auto_plan(actor, {"action": String(move.get("action", "attacca")), "target": target})
			plan["action"] = ""
			path = plan.get("path", [])
			center = cells[target]
			events = run_plan(actor, plan)
	var used := ""
	for e in events:
		if String(e.get("type", "")) == "action":
			used = String(e.get("action", ""))
			break
	spend(actor, used if used != "" or path.is_empty() else "passo")
	return {"from": from, "path": path, "events": events, "center": center, "action": used}


## Usa un'azione puntata su `center`: chi viene colpito entra nello scontro.
func act(actor: Combatant, action_id: String, center: Vector2i) -> Array[Dictionary]:
	var action: Dictionary = state.actions[action_id]
	if is_offensive(action):
		for c in affected(actor, action, center):
			if c.side == Combatant.Side.ENEMIES and not c in state.combatants:
				state.combatants.append(c)
	var events := super(actor, action_id, center)
	apply_delays(events)
	return events


## Usa un oggetto su chi sta in `center`; un nemico colpito entra nello scontro.
func use_item(actor: Combatant, item_id: String, center: Vector2i) -> Array[Dictionary]:
	var target := at(center)
	if target != null and target.side == Combatant.Side.ENEMIES and not target in state.combatants:
		state.combatants.append(target)
	return super(actor, item_id, center)


## Il capo urta il nemico in `target`: lo attacca. Vuoto se lì non c'è un avversario.
func bump_attack(actor: Combatant, target: Vector2i) -> Array[Dictionary]:
	var other := at(target)
	if other == null or other.side == actor.side:
		return []
	return act(actor, "attacca", target)


## Inizio del turno di qualcuno: veleno, stati che scadono, equipaggiamento.
func start(actor: Combatant) -> Array[Dictionary]:
	return state.start_turn(actor)


## Un turno fuori dagli scontri: ogni REGEN_EVERY turni gli eroi in piedi recuperano 1 PV.
## Restituisce vero se qualcuno ha recuperato.
func calm_turn() -> bool:
	if hot():
		_calm_turns = 0
		return false
	_calm_turns += 1
	if _calm_turns % REGEN_EVERY != 0:
		return false
	var healed := false
	for h in heroes:
		if h.is_alive() and h.hp < h.max_hp:
			h.hp += 1
			healed = true
	return healed


## Nemici della mappa appena sconfitti (da togliere dal piano e premiare).
func fallen_enemies() -> Array[FloorEnemies.MapEnemy]:
	var result: Array[FloorEnemies.MapEnemy] = []
	for e in enemy_of:
		if not (enemy_of[e] as Combatant).is_alive():
			result.append(e)
	return result
