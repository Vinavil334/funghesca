class_name GuardianRules
extends RefCounted
## La regola propria di un guardiano nello scontro sulla mappa (logica pura): campo "regola" del
## nemico in combatants.json. La tiene FieldCombat, così il gioco e il simulatore giocano la stessa.
## - muffa (il Grigiore): la muffa si allarga sul pavimento a ogni giro e lo rinforza; un colpo di
##   fuoco la brucia dove arriva, e lì per un po' non ricresce;
## - radici (Radice Madre): finché una delle sue radici è in piedi non sente i colpi
##   (Combatant.wards, vale anche nella schermata); in seconda fase ne ricrescono altre;
## - immersione (il Ditisco): sparisce sott'acqua e le bolle mostrano dove esce; dopo un'azione del
##   capo, o due passi, viene su e colpisce chi è rimasto lì.

## Fuori dal piano: né da qui né da un'altra parte si vede o si raggiunge.
const NOWHERE := Vector2i(-99, -99)
## Quanto fiato ha chi si immerge: un passo del capo ne toglie 1, un'azione 2.
const BREATH := 2
## Quanto vale per l'IA dei compagni bruciare una casella di muffa (in PV).
const MOLD_WORTH := 1.0

## Spente, i guardiani combattono come tutti gli altri (banco=regole nel simulatore).
static var enabled := true

## Il guardiano in campo e la sua regola (vuota se non ne ha).
var foe: Combatant
var rule: Dictionary = {}
var kind := ""

## Caselle con la muffa, e quelle appena bruciate con i giri che mancano perché possa ricrescere.
var mold := {}
var burnt := {}
var _growth := 0.0

## Il punto delle bolle (NOWHERE: non è sott'acqua) e da dove si è immerso.
var bubbles := NOWHERE
var _dived_from := NOWHERE
var _breath := 0
## Turni pieni dall'ultima immersione.
var _turns := 0


## Un nemico entra nello scontro.
func enter(fc: FieldCombat, c: Combatant) -> void:
	if not enabled or c.rule.is_empty():
		return
	foe = c
	rule = c.rule
	kind = String(rule["tipo"])
	mold.clear()
	burnt.clear()
	bubbles = NOWHERE
	# si immerge al primo turno pieno: la regola si vede subito
	_turns = int(rule.get("ogni", 0))
	if kind == "muffa":
		for cell in fc.cells_near(fc.cells[c], 1):
			mold[cell] = true
		_strengthen()


func active() -> bool:
	return foe != null and foe.is_alive()


func submerged(c: Combatant) -> bool:
	return c == foe and bubbles != NOWHERE and foe.is_alive()


## Passa un giro, lungo un passo o un'azione del capo.
func round_passed(fc: FieldCombat, only_step: bool) -> void:
	if not active():
		mold.clear()
		bubbles = NOWHERE
		return
	if bubbles != NOWHERE:
		_breath -= 1 if only_step else BREATH
	if kind == "muffa":
		for cell in burnt.keys():
			burnt[cell] = float(burnt[cell]) - (0.5 if only_step else 1.0)
			if burnt[cell] <= 0.0:
				burnt.erase(cell)
		_growth += float(rule["per_giro"]) * (0.5 if only_step else 1.0)
		while _growth >= 1.0:
			_growth -= 1.0
			_spread(fc)
		_strengthen()


# --- la muffa ----------------------------------------------------------------------------------

## Una casella nuova accanto a quelle che ci sono già; se il fuoco le ha tolte tutte, riparte da lui.
func _spread(fc: FieldCombat) -> void:
	if mold.size() >= int(rule["massimo"]):
		return
	var home: Vector2i = fc.cells[foe]
	var options: Array[Vector2i] = []
	for cell in (mold.keys() if not mold.is_empty() else [home]):
		for d in DungeonFloor.DIRECTIONS:
			var n: Vector2i = cell + d
			if fc.level.is_walkable(n) and not mold.has(n) and not burnt.has(n) and not n in options \
					and fc.distance(n, home) <= int(rule["raggio"]):
				options.append(n)
	if not options.is_empty():
		mold[options[fc.state.rng.randi_range(0, options.size() - 1)]] = true


func _strengthen() -> void:
	foe.might = int(rule["forza_senza"]) + int(rule["forza_per_casella"]) * mold.size()


## Le caselle di muffa che un colpo di fuoco puntato su `center` brucia: la sua area, o tutto
## attorno al bersaglio se colpisce uno solo.
func burnable(fc: FieldCombat, actor: Combatant, action: Dictionary, center: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if kind != "muffa" or not active() or actor.side != Combatant.Side.HEROES \
			or String(action.get("elemento", "")) != "fuoco" or not MapBattle.is_offensive(action):
		return result
	var reached := fc.area_cells(action, fc.cells[actor], center)
	if String(MapBattle.area_of(action).get("forma", "singolo")) == "singolo":
		reached = fc.cells_near(center, 1)
	for cell in reached:
		if mold.has(cell):
			result.append(cell)
	return result


func burn(cells: Array[Vector2i]) -> Array[Dictionary]:
	if cells.is_empty():
		return []
	for cell in cells:
		mold.erase(cell)
		burnt[cell] = float(rule["bruciata"])
	if active():
		_strengthen()
	return [{"type": "mold_burnt", "cells": cells}]


# --- le radici ---------------------------------------------------------------------------------

## Dopo gli eventi di un'azione: se comincia la seconda fase di chi si protegge con le radici, ne
## ricrescono altre accanto a lui.
func regrow(fc: FieldCombat, events: Array[Dictionary]) -> void:
	if kind != "radici" or not active():
		return
	for e in events:
		if e["type"] != "phase" or e["target"] != foe:
			continue
		for cell in fc.free_near(fc.cells[foe], 2).slice(0, int(rule["ricrescono"])):
			var root := fc.spawn(String(rule["nemico"]), cell)
			foe.wards.append(root)
			events.append({"type": "sprout", "target": root})
		return


# --- sott'acqua --------------------------------------------------------------------------------

## Il turno di chi si immerge, in questo ordine: aspetta sott'acqua, esce, oppure ogni tanti turni si tuffa.
## Vuoto se fa un turno normale.
func dive_turn(fc: FieldCombat, step_only: bool) -> Dictionary:
	if submerged(foe):
		if _breath > 0:
			return _turn(NOWHERE, [], "", true)
		return _surface(fc)
	if step_only:
		return {}
	_turns += 1
	if _turns < int(rule["ogni"]):
		return {}
	var near: Array[Combatant] = []
	for h in fc.state.alive(Combatant.Side.HEROES):
		if fc.distance(fc.cells[h], fc.cells[foe]) <= int(rule["raggio"]):
			near.append(h)
	if near.is_empty():
		return {}
	_turns = 0
	_dived_from = fc.cells[foe]
	bubbles = fc.cells[fc.state.pick_target(foe, near)]
	_breath = BREATH
	fc.put(foe, NOWHERE)
	fc.energy[foe] = 0.0
	return _turn(_dived_from, [{"type": "dive", "target": foe, "cell": _dived_from}], "", false)


## Viene su dove ci sono le bolle (o lì accanto, se c'è qualcuno) e colpisce chi è vicino.
func _surface(fc: FieldCombat) -> Dictionary:
	var center := bubbles
	var free := fc.free_near(center, 3, true)
	bubbles = NOWHERE
	fc.put(foe, free[0] if not free.is_empty() else _dived_from)
	var action := String(rule["mossa"])
	var hit: Array[Combatant] = []
	for h in fc.state.alive(Combatant.Side.HEROES):
		if fc.distance(fc.cells[h], center) <= 1:
			hit.append(h)
	var events: Array[Dictionary] = [{"type": "surface", "target": foe, "cell": center}]
	events.append_array(fc.state.perform_on(foe, action, hit))
	fc.apply_delays(events)
	fc.spend(foe, action)
	return _turn(center, events, action, false)


static func _turn(center: Vector2i, events: Array[Dictionary], action: String, waited: bool) -> Dictionary:
	return {"from": center, "path": [], "events": events, "center": center, "action": action, "waited": waited}


## Le caselle dove colpirà uscendo (vuoto se non è sott'acqua).
func splash_cells(fc: FieldCombat) -> Array[Vector2i]:
	if not active() or bubbles == NOWHERE:
		return []
	return fc.cells_near(bubbles, 1)


## Il danno che `c` può aspettarsi restando in `cell` quando esce; sulle bolle pesa un po' di più,
## così chi è in mezzo sa da che parte andare.
func danger(fc: FieldCombat, c: Combatant, cell: Vector2i) -> float:
	if not submerged(foe) or c.side == foe.side:
		return 0.0
	var d := fc.distance(cell, bubbles)
	if d > 1:
		return 0.0
	return FieldAI.expected_damage(foe, c, fc.state.actions[String(rule["mossa"])]) * (1.0 if d == 0 else 0.8)
