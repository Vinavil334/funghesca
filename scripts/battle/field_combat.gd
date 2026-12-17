class_name FieldCombat
extends MapBattle
## Combattimento dentro l'esplorazione (prova, opzione "Sulla mappa"): non si apre nessuna
## battaglia. Ogni mossa del capo è un turno: poi agiscono i compagni, poi i nemici.
## Logica pura sopra MapBattle (posizioni, gittata, aree, linea di vista) e BattleState (danni,
## stati, spore).
##
## Regole:
## - il capo cammina, urta un nemico per attaccarlo, oppure usa un'azione dal menu (abilità con la
##   loro gittata e area, Riparo, Passa);
## - un nemico entra nello scontro quando vede un eroe da vicino (ENGAGE_RANGE): da lì a ogni giro
##   si avvicina di una casella o colpisce, con la sua gittata; gli altri girano per il piano;
## - i compagni, finché c'è un nemico nello scontro, combattono da soli (il nemico più vicino);
##   altrimenti seguono il capo in fila;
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

## Quante azioni fa `c` in questo giro rispetto al capo (che ne fa sempre una): chi è più veloce
## ogni tanto ne fa due, chi è più lento ogni tanto salta il turno. "Lento" dimezza.
func actions_this_round(c: Combatant, leader: Combatant) -> int:
	var factor := clampf(leader.delay_for(100.0) / c.delay_for(100.0), 0.5, 2.0)
	if c.statuses.has("lento"):
		factor *= 0.5
	var total := float(energy.get(c, 0.4)) + factor
	var n := mini(2, int(floor(total + 0.0001)))
	energy[c] = total - n
	return n


## Chi viene rallentato (radici, ragnatele...) perde un'azione.
func lose_turn(c: Combatant) -> void:
	energy[c] = maxf(-1.0, float(energy.get(c, 0.4)) - 1.0)


## Azioni fatte da chi è stato rallentato negli eventi.
func apply_delays(events: Array[Dictionary]) -> void:
	for e in events:
		if String(e.get("type", "")) == "delay":
			lose_turn(e["target"])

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


## Mossa di chi agisce da solo (nemici e compagni): come in battaglia, ma sul più vicino.
func choose(actor: Combatant) -> Dictionary:
	var target := nearest_opponent(actor)
	if target == null:
		return {}
	if actor.side == Combatant.Side.HEROES:
		var heal := _hero_heal(actor)
		if not heal.is_empty():
			return heal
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


## Un compagno con una cura la usa sul compagno più ferito (sotto metà vita) che può raggiungere.
func _hero_heal(actor: Combatant) -> Dictionary:
	var wounded: Combatant = null
	for h in heroes:
		if h.is_alive() and h.hp * 2 < h.max_hp and (wounded == null or h.hp * wounded.max_hp < wounded.hp * h.max_hp):
			wounded = h
	if wounded == null:
		return {}
	for id in actor.action_ids:
		var action: Dictionary = state.actions[id]
		if not action.get("effetti", {}).has("cura") or not state.can_use(actor, id):
			continue
		var kind := String(action.get("bersaglio", ""))
		if kind == "sé" and wounded != actor:
			continue
		if kind in ["alleato", "tutti_alleati", "sé"] and distance(cells[actor], cells[wounded]) <= range_of(action) + 1:
			return {"action": id, "target": wounded}
	return {}


## Un turno di chi agisce da solo: una casella di movimento e, se arriva, l'azione.
## Restituisce {"from", "path", "events", "center"} (center = dove ha mirato).
func auto_turn(actor: Combatant) -> Dictionary:
	var from: Vector2i = cells[actor]
	var choice := choose(actor)
	if choice.is_empty():
		return {"from": from, "path": [], "events": [] as Array[Dictionary], "center": from, "action": ""}
	# i guardiani che fanno la guardia alla scala non se ne allontanano
	var me := map_enemy(actor)
	steps_left = 0 if me != null and me.is_guardian() and me.guardian.get("sulla_scala", false) else 1
	var plan := auto_plan(actor, choice)
	var events := run_plan(actor, plan)
	apply_delays(events)
	var used := ""
	for e in events:
		if String(e.get("type", "")) == "action":
			used = String(e.get("action", ""))
			break
	return {"from": from, "path": plan.get("path", []), "events": events, "center": plan.get("center", from), "action": used}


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
