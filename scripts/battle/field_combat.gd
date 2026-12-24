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
## - gli altri agiscono secondo la loro Ifa e il tempo del giro (begin_round, gain, turn_kind):
##   in ogni turno o fanno un passo o agiscono; i costi, i rallentamenti e gli anticipi spostano
##   il loro tempo come l'attesa nella battaglia; la squadra cammina allo stesso passo del capo;
## - un nemico entra nello scontro quando vede un eroe da vicino (ENGAGE_RANGE); gli altri girano
##   per il piano;
## - i compagni, finché c'è un nemico nello scontro, combattono da soli; altrimenti seguono il capo
##   in fila;
## - ogni nemico sconfitto dà subito esperienza e ghiande.

## Distanza (in caselle) entro cui un nemico che vede un eroe entra nello scontro.
const ENGAGE_RANGE := 6
## Fuori dagli scontri, camminando, ogni tanti turni gli eroi in piedi recuperano 1 PV.
const REGEN_EVERY := 4
## Ogni quanti passi si recupera su questo piano (meno sui piani di rugiada).
var regen_every := REGEN_EVERY

var _calm_turns := 0
## Piano gelido (campo "freddo" del dungeon): camminando non si recupera, e ogni `cold_every` turni
## fuori dagli scontri chi è in piedi perde 1 linfa. La Brace o un raggio di sole lo spengono.
const COLD_EVERY := 12
var cold := false
var cold_every := COLD_EVERY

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
## Combatant -> tempo accumulato (tick, come l'attesa in battaglia): chi ne ha abbastanza agisce.
var energy: Dictionary = {}
## Tempo iniziale, in parti di un turno: chi non ha ancora agito.
const START_ENERGY := 0.4
## Un passo costa mezzo turno (un'azione normale costa 100): avvicinarsi non regala troppi colpi
## a chi aspetta, e spostarsi per mirare meglio conviene.
const STEP_COST := 50.0
## Quanto lontano saltano veleno e fuoco di un nemico caduto (tratto "contagio").
const SPREAD_RANGE := 3
## Turni al massimo per giro (chi è molto più veloce non ne fa a raffica).
const MAX_TURNS := 3
## Combatant -> tempo perso (tick, come l'attesa in battaglia) da scontare al prossimo giro.
var delayed: Dictionary = {}
## Combatant -> aiuti (potenziamenti, difese, spinte, linfa: non le cure) fatti di fila in questo
## scontro. Li guarda FieldAI, perché i compagni non passino lo scontro ad aiutare.
var helps: Dictionary = {}
## Costo dell'azione del capo in questo giro e il tempo che ne risulta; round_step = il capo ha
## solo fatto un passo (vedi leader_stepped).
var round_cost := 100.0
var round_step := false
var round_ticks := 100.0

## Come combattono i compagni: "liberi" vanno incontro ai nemici, "vicini" restano a LEASH
## caselle dal capo e colpiscono chi arriva (GameState.companion_tactic).
var tactic := "liberi"
const LEASH := 2
## Chi fa la guardia alla scala se ne allontana al massimo di tante caselle, per arrivare a chi lo
## colpisce da lontano.
const GUARD_LEASH := 3
## La regola propria del guardiano in campo (muffa, radici, immersione).
var rules := GuardianRules.new()
## I nemici del piano (sync_enemies): ci finiscono anche quelli che nascono durante lo scontro.
var _on_floor: Array[FloorEnemies.MapEnemy] = []
var _entered_round := -1
var _rounds := 0

## Il capo di questo giro (begin_round).
var leader: Combatant = null

## Che turno può fare qualcuno con il tempo che ha (turn_kind).
enum Turn { NONE, STEP, FULL }


func _init(party: Array[Combatant], floor_level: DungeonFloor, seed_value: int, level_of_enemies: int = 1, soften_stats: Dictionary = {}) -> void:
	super(BattleState.new(party, [] as Array[Combatant], seed_value), floor_level, {})
	heroes = party
	enemy_level = level_of_enemies
	soften = soften_stats
	state.nearest_friend = _nearest_to_fallen


## Un nemico entra nello scontro. Se è il primo, lo scontro comincia: i tratti che valgono una
## volta per scontro tornano pronti e chi ha le radici pronte agisce subito.
func enter(c: Combatant) -> void:
	var starting := not hot()
	state.combatants.append(c)
	rules.enter(self, c)
	if c == rules.foe:
		_entered_round = _rounds
	# la scorta entra con lui: solo quella lo protegge, non chi arriva dopo
	if rules.active() and _entered_round == _rounds:
		BattleState.link_wards(rules.foe, engaged())
	if not starting:
		return
	state.begin_clash()
	helps.clear()
	for h in heroes:
		if h.traits.has("rapido_inizio"):
			energy[h] = h.delay_for(100.0)


## Il nemico nello scontro più vicino a uno appena caduto, entro SPREAD_RANGE caselle (o null).
func _nearest_to_fallen(fallen: Combatant) -> Combatant:
	var best: Combatant = null
	var best_d := SPREAD_RANGE + 1
	for c in engaged():
		var d := distance(cells.get(fallen, Vector2i.ZERO), cells.get(c, Vector2i.ZERO))
		if c != fallen and d < best_d:
			best = c
			best_d = d
	return best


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
	_on_floor = list
	for e in enemy_of.keys():
		if not e in list:
			forget(e)
	for e in list:
		combatant_for(e)


## Un nemico nuovo nasce in `cell` nel mezzo dello scontro (le radici che ricrescono).
func spawn(kind: String, cell: Vector2i) -> Combatant:
	var e := FloorEnemies.MapEnemy.new(kind, cell)
	e.alert = 2
	_on_floor.append(e)
	var c := combatant_for(e)
	enter(c)
	return c


## Sposta un nemico, sulla mappa e nello scontro.
func put(c: Combatant, cell: Vector2i) -> void:
	cells[c] = cell
	var e := map_enemy(c)
	if e != null:
		e.cell = cell


## Le caselle dove si cammina entro `radius` da `center`, lui compreso, dalle più vicine.
func cells_near(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for r in radius + 1:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if absi(x) + absi(y) == r and level.is_walkable(center + Vector2i(x, y)):
					result.append(center + Vector2i(x, y))
	return result


## Come cells_near, ma solo le caselle libere (senza la scala) che si vedono da `center`.
func free_near(center: Vector2i, radius: int, also_center := false) -> Array[Vector2i]:
	return cells_near(center, radius).filter(func(c: Vector2i) -> bool:
		return (also_center or c != center) and level.get_tile(c) == DungeonFloor.FLOOR and at(c) == null \
				and not _on_floor.any(func(e: FloorEnemies.MapEnemy) -> bool: return e.cell == c) and sees(center, c))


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
				enter(c)
				joined.append(c)
				break
	return joined


## Vero se `c` è il guardiano che custodisce la scala.
func guards_stairs(c: Combatant) -> bool:
	var e := map_enemy(c) if c.side == Combatant.Side.ENEMIES else null
	return e != null and e.is_guardian() and bool(e.guardian.get("sulla_scala", false))


## Vero se il guardiano della scala combatte ancora: finché è in piedi nessun eroe ci sale sopra,
## nemmeno quando lui si è spostato.
func stairs_closed() -> bool:
	return engaged().any(guards_stairs)


## Come MapBattle.reachable, ma il guardiano della scala resta nei paraggi e gli eroi non gli
## passano alle spalle.
func reachable(c: Combatant, steps: int) -> Dictionary:
	var result := super(c, steps)
	if guards_stairs(c):
		for cell in result.keys():
			if cell != cells[c] and distance(cell, level.stairs) > GUARD_LEASH:
				result.erase(cell)
	elif c.side == Combatant.Side.HEROES and result.has(level.stairs) and cells[c] != level.stairs and stairs_closed():
		result.erase(level.stairs)
	return result


## Nemici nello scontro ancora in piedi.
func engaged() -> Array[Combatant]:
	return state.alive(Combatant.Side.ENEMIES)


## Vero se c'è almeno un nemico nello scontro.
func hot() -> bool:
	return not engaged().is_empty()


# --- turni -------------------------------------------------------------------------------------


## Il capo ha fatto un passo: il giro dura un passo.
func leader_stepped() -> void:
	round_cost = STEP_COST
	round_step = true


## Quanto tempo costa un passo a `c`. La squadra cammina insieme, allo stesso passo del capo
## (l'Ifa decide quante volte si agisce, non quanto si corre); i nemici camminano col loro passo.
func step_ticks(c: Combatant) -> float:
	if c.side == Combatant.Side.HEROES:
		return STEP_COST
	return c.delay_for(STEP_COST)


## Il tempo di un giro è quello dell'azione del capo: un passo vale step_ticks, un'abilità il suo
## "costo" (un colpo pesante dura di più, Riparo di meno), più il tempo che il capo ha perso per
## un rallentamento (o meno, se un compagno l'ha spinto avanti). Va chiamato a inizio giro.
func begin_round(lead: Combatant) -> void:
	leader = lead
	_rounds += 1
	rules.round_passed(self, round_step)
	var base := step_ticks(lead) if round_step else lead.delay_for(round_cost)
	var ticks := base + float(delayed.get(lead, 0.0))
	delayed.erase(lead)
	round_ticks = maxf(lead.delay_for(30.0), ticks)
	round_cost = 100.0
	round_step = false


## Inizio del giro di `c`: riceve il tempo del giro (meno quello perso per un rallentamento, più
## quello di un anticipo). Non si mette da parte più di un turno intero.
func gain(c: Combatant) -> void:
	var unit := c.delay_for(100.0)
	var had := clampf(float(energy.get(c, START_ENERGY * unit)), -2.0 * unit, unit)
	energy[c] = had + round_ticks - float(delayed.get(c, 0.0))
	delayed.erase(c)
	if rules.submerged(c):
		# sott'acqua il tempo non conta: esce quando finisce il fiato
		energy[c] = unit


## Che turno può fare `c` adesso: con un turno intero di tempo agisce o si muove (FULL), con
## almeno un passo solo si muove (STEP), altrimenti aspetta.
func turn_kind(c: Combatant) -> Turn:
	var have := float(energy.get(c, 0.0))
	if have >= c.delay_for(100.0) - 0.001:
		return Turn.FULL
	if have >= step_ticks(c) - 0.001:
		return Turn.STEP
	return Turn.NONE


## Quanti turni fa `c` in questo giro, se ogni turno fosse un'azione (per i conti e i test).
func actions_this_round(c: Combatant, _leader: Combatant = null) -> int:
	gain(c)
	var n := 0
	while n < MAX_TURNS and turn_kind(c) == Turn.FULL:
		spend(c, "attacca")
		n += 1
	return n


## Dopo un turno si paga il suo tempo: un passo step_ticks (action_id "passo"), un'azione il suo
## costo (più lenta se costa più di 100), un turno passato senza far nulla un turno intero.
func spend(c: Combatant, action_id: String) -> void:
	var ticks := c.delay_for(100.0)
	if action_id == "passo":
		ticks = step_ticks(c)
	elif state.actions.has(action_id):
		ticks = c.delay_for(BattleState.time_cost(c, state.actions[action_id]))
	energy[c] = float(energy.get(c, 0.0)) - ticks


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
	# chi è sott'acqua non si raggiunge; chi è protetto solo se non c'è altro
	foes = foes.filter(func(f: Combatant) -> bool: return not rules.submerged(f))
	var open := foes.filter(func(f: Combatant) -> bool: return not f.is_warded())
	if not open.is_empty():
		foes = open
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
	# chi si immerge sulla mappa si tuffa a modo suo (GuardianRules.dive_turn)
	if action_id in ["usa_oggetto", "riparo"] or (actor == rules.foe and action_id == String(rules.rule.get("al_posto_di", ""))):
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
## veloce fa più turni). Con `step_only` (ha tempo solo per un passo, vedi turn_kind) si muove se
## vuole muoversi, altrimenti aspetta: allora "waited" è vero e non si paga nulla.
## Restituisce {"from", "path", "events", "center", "action", "waited"}.
func auto_turn(actor: Combatant, step_only: bool = false) -> Dictionary:
	var from: Vector2i = cells[actor]
	var none := {"from": from, "path": [], "events": [] as Array[Dictionary], "center": from, "action": "", "waited": false}
	if actor == rules.foe and rules.kind == "immersione":
		var dive := rules.dive_turn(self, step_only)
		if not dive.is_empty():
			return dive
	var near := nearest_opponent(actor)
	if near == null and actor.side == Combatant.Side.ENEMIES:
		return none
	var move := FieldAI.best_move(self, actor) if actor.side == Combatant.Side.HEROES else FieldAI.enemy_move(self, actor)
	if near == null and move.is_empty():
		# l'ultimo nemico è sott'acqua: si aspetta che esca
		none["waited"] = true
		return none
	if move.is_empty():
		move = {"target": nearest_opponent(actor), "action": "attacca"}
	if step_only and move.has("center"):
		none["waited"] = true
		return none
	if move.has("hold"):
		# "vicini": resta accanto al capo, pronto a colpire chi arriva
		spend(actor, "passo")
		return none
	if move.has("step"):
		# un passo verso una casella da cui agire meglio (FieldAI.best_move guarda un passo avanti)
		steps_left = 1
		var went := move(actor, move["step"])
		spend(actor, "passo" if not went.is_empty() else "")
		return {"from": from, "path": went, "events": [] as Array[Dictionary], "center": move["step"], "action": "", "waited": false}
	var events: Array[Dictionary] = []
	var path: Array = []
	var center: Vector2i = from
	if move.has("center"):
		center = move["center"]
		events = act(actor, String(move["action"]), center)
	else:
		# niente a tiro: un passo verso il bersaglio (chi custodisce la scala non se ne allontana)
		steps_left = 1
		var target: Combatant = move["target"]
		if target != null:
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
	return {"from": from, "path": path, "events": events, "center": center, "action": used, "waited": false}


## Usa un'azione puntata su `center`: chi viene colpito entra nello scontro.
func act(actor: Combatant, action_id: String, center: Vector2i) -> Array[Dictionary]:
	var action: Dictionary = state.actions[action_id]
	if is_offensive(action):
		for c in affected(actor, action, center):
			if c.side == Combatant.Side.ENEMIES and not c in state.combatants:
				enter(c)
	if is_help(action):
		helps[actor] = int(helps.get(actor, 0)) + 1
	elif is_offensive(action):
		helps.erase(actor)
	var mold := rules.burnable(self, actor, action, center)
	var events := super(actor, action_id, center)
	apply_delays(events)
	events.append_array(rules.burn(mold))
	rules.regrow(self, events)
	return events


## Vero se l'azione aiuta soltanto (né colpi né cure).
static func is_help(action: Dictionary) -> bool:
	return not is_offensive(action) and not action.get("effetti", {}).has("cura") and not action.get("riparo", false)


## Come in MapBattle; il fuoco si può puntare anche solo sulla muffa.
func can_aim(actor: Combatant, action_id: String, center: Vector2i) -> bool:
	if super(actor, action_id, center):
		return true
	var action: Dictionary = state.actions[action_id]
	return state.can_use(actor, action_id) and not rules.burnable(self, actor, action, center).is_empty() \
			and center in aim_cells(cells[actor], action)


## Usa un oggetto su chi sta in `center`; un nemico colpito entra nello scontro.
func use_item(actor: Combatant, item_id: String, center: Vector2i) -> Array[Dictionary]:
	var target := at(center)
	if target != null and target.side == Combatant.Side.ENEMIES and not target in state.combatants:
		enter(target)
	var events := super(actor, item_id, center)
	rules.regrow(self, events)
	return events


## Il capo urta il nemico in `target`: lo attacca. Vuoto se lì non c'è un avversario.
func bump_attack(actor: Combatant, target: Vector2i) -> Array[Dictionary]:
	var other := at(target)
	if other == null or other.side == actor.side:
		return []
	return act(actor, "attacca", target)


## Inizio del turno di qualcuno: veleno, stati che scadono, equipaggiamento.
func start(actor: Combatant) -> Array[Dictionary]:
	if rules.submerged(actor):
		return []
	var events := state.start_turn(actor)
	rules.regrow(self, events)
	return events


## Vero se in questi eventi di inizio turno c'è solo il recupero di ogni turno (PV e linfa dei
## tratti) o uno stato che finisce: camminando si mostrano senza fermare il passo.
static func only_recovery(events: Array[Dictionary]) -> bool:
	return events.all(func(e: Dictionary) -> bool:
		return e["type"] == "expired" or (e["type"] in ["heal", "linfa"] and e.get("source", "") == "turno"))


## Un turno fuori dagli scontri: ogni REGEN_EVERY turni gli eroi in piedi recuperano 1 PV (al
## freddo invece perdono linfa).
## Restituisce vero se qualcuno ha recuperato.
func calm_turn() -> bool:
	if hot():
		_calm_turns = 0
		return false
	# lo scontro è finito: al prossimo si riparte dal tempo iniziale
	energy.clear()
	_calm_turns += 1
	if cold:
		if _calm_turns % cold_every == 0:
			for h in heroes:
				if h.is_alive():
					h.linfa = maxi(0, h.linfa - 1)
		return false
	if _calm_turns % regen_every != 0:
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
