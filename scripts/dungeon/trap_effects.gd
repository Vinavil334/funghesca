class_name TrapEffects
extends Node
## Cosa succede quando scatta una trappola (la logica di dove stanno è in FloorEvents): danno, linfa
## bevuta, allarme, la buca che cede e la folata che porta via la squadra. La usa DungeonRun, che la
## tiene come figlio.

## Una buca ha ceduto: finito il passo si cade al piano dopo.
var falling := false
var _run: DungeonRun


func _init(run: DungeonRun) -> void:
	_run = run


## Le trappole: sotto i piedi del capo scattano; accanto, a volte, qualcuno se ne accorge.
func step() -> void:
	if _run.events == null:
		return
	var trap := _run.events.step_on(_run.cell)
	if trap.is_empty():
		if not _run.events.notice_near(_run.cell).is_empty():
			_run.talk.say(GameData.events()["scoperta"])
		return
	Sound.play("allarme")
	_run.talk.say(trap.get("voci", []))
	match String(trap.get("effetto", "")):
		"danno":
			await _damage(float(trap.get("danno", 0.1)))
		"allarme":
			_run.foes.alarm = _run.events.alarm
			if _run.field_view != null:
				_run.field_view.shake(3.0)
		"buca":
			await _damage(float(trap.get("danno", 0.08)))
			falling = true
		"linfa":
			drain(float(trap.get("danno", 0.15)))
		"vento":
			await _wind()


## Una trappola toglie a ogni eroe in piedi una parte della vita (mai l'ultimo punto).
func _damage(share: float) -> void:
	if _run.field != null:
		var shown: Array[Dictionary] = []
		for h in _run.field.heroes:
			var lost := FloorEvents.trap_damage(h.hp, h.max_hp, share) if h.is_alive() else 0
			if lost > 0:
				h.hp -= lost
				shown.append({"type": "damage", "target": h, "amount": lost, "source": "veleno"})
		await _run.field_view.show_events(shown)
		_run.store_field_heroes()
		return
	for c in GameState.build_party():
		var lost := FloorEvents.trap_damage(c.hp, c.max_hp, share)
		GameState.party_status[c.id] = {"hp": c.hp - lost, "linfa": c.linfa}


## Una trappola che beve la linfa: ogni eroe in piedi ne perde una parte del suo massimo.
func drain(share: float) -> void:
	if _run.field != null:
		_run.field_view.shake(2.0)
		for h in _run.field.heroes:
			if h.is_alive():
				h.linfa = maxi(0, h.linfa - ceili(h.max_linfa * share))
		_run.store_field_heroes()
		return
	for c in GameState.build_party():
		GameState.party_status[c.id] = {"hp": c.hp, "linfa": maxi(0, c.linfa - ceili(c.max_linfa * share))}


## Una folata solleva la squadra e la posa in un'altra stanza. In mezzo a uno scontro scuote soltanto.
func _wind() -> void:
	if _run.field != null and _run.field.hot():
		_run.field_view.shake(3.0)
		return
	var target := _run.events.wind_target(_run.cell, _run.foes, _run.features)
	if target != _run.cell:
		await carry(target, -60.0)


## Porta la squadra a `target`: `rise` = di quanti pixel si sposta sparendo (in su con la folata,
## in giù nelle buche delle talpe).
func carry(target: Vector2i, rise: float) -> void:
	var party := _run.party_avatars()
	var up := create_tween().set_parallel()
	for a in party:
		up.tween_property(a, "position:y", a.position.y + rise, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		up.tween_property(a, "modulate:a", 0.0, 0.35)
	await up.finished
	_run.cell = target
	_run.trail.place(_run.level, _run.cell, _run.followers.size())
	var spots: Array[Vector2i] = [_run.cell]
	spots.append_array(_run.trail.cells)
	for i in party.size():
		party[i].position = _run.cell_center(spots[i]) + Vector2(0, rise)
	if _run.field != null:
		for c in _run.field_view.avatars:
			_run.field.place(c, spots[party.find(_run.field_view.avatars[c])])
	_run.camera.reset_smoothing()
	_run.look_around()
	var down := create_tween().set_parallel()
	for i in party.size():
		down.tween_property(party[i], "position", _run.cell_center(spots[i]), 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		down.tween_property(party[i], "modulate:a", 1.0, 0.2)
	await down.finished
