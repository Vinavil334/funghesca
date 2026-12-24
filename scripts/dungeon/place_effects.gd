class_name PlaceEffects
extends Node
## Cosa succede nel luogo del piano (dove sta e le sue regole sono in FloorPlace): foglie frugate,
## soffioni, buche delle talpe, la foglia che porta a valle, il ghiaccio. La usa DungeonRun, che la
## tiene come figlio.

## Si sta scivolando sul ghiaccio in questa direzione (ZERO = no).
var sliding := Vector2i.ZERO
var _run: DungeonRun
## Con il tasto tenuto premuto si urta di continuo: vale solo una nuova pressione.
var _armed := true


func _init(run: DungeonRun) -> void:
	_run = run


## Il giocatore ha lasciato i tasti: il prossimo urto conta.
func released() -> void:
	_armed = true


## Il capo ha fatto un passo (`dir`) e sta sulla casella nuova.
func step(dir: Vector2i) -> void:
	var place := _run.place
	if place.kind == "":
		return
	var hot := _run.field != null and _run.field.hot()
	sliding = dir if not hot and place.slides(_run.cell, dir) and _run.foes.at(_run.cell + dir) == null else Vector2i.ZERO
	if place.kind == "ghiaccio" and place.ice.has(_run.cell):
		_say_once("trovato")
		return
	if place.kind == "gallerie" and hot:
		return
	var event := place.step_on(_run.cell)
	if event.is_empty():
		return
	match place.kind:
		"mucchi":
			_rummage(String(event["trovato"]))
		"soffioni":
			Sound.play("colpo_spore")
			for c in place.seen_from_above(_run.cell):
				if _run.level.is_walkable(c):
					_run.level.explore(c)
			_say("trovato")
		"dispensa":
			_give(String(event["oggetto"]))
			if event["furto"]:
				Sound.play("allarme")
				_pop_out("formica")
				_pop_out("formica")
				_run.foes.alarm = FloorPlace.THEFT_STEPS
				_say("furto")
			else:
				_say("trovato")
		"lucine":
			Sound.play("cura")
			_run.level.dark_radius += 1
			if event["tutte"]:
				_run.level.dark = false
			_run.look_around()
			_say("tutte" if event["tutte"] else "trovato")
		"fuoco_fatuo":
			_run.features.chests[event["scrigno"]]["nascosto"] = false
			_say("trovato")
		"gallerie":
			Sound.play("colpo_terra")
			await _run.traps.carry(event["verso"], 24.0)
			_say_once("trovato")


## Si va addosso a qualcosa del luogo. Vero se sulla casella c'era (e il passo non si fa).
func bump(cell: Vector2i) -> bool:
	var place := _run.place
	if not place.is_blocking(cell):
		return false
	if not _armed:
		return true
	_armed = false
	var hot := _run.field != null and _run.field.hot()
	var ready := not hot and (place.kind != "nido" or int(GameState.inventory.get(place.wants, 0)) > 0)
	var event := place.bump(cell, ready)
	if event.is_empty():
		return true
	if event["fase"] != "fatto":
		_say(event["fase"])
		if place.kind == "nido":
			_run.toast.show_message(Lang.t("Il nido vuole: %s. In cambio lascia: %s.") % [_item_name(place.wants), _item_name(place.gives)])
		return true
	_say("fatto")
	match place.kind:
		"barchetta":
			Sound.play("colpo_acqua")
			_run.descend(true)
		"spaventapasseri":
			Sound.play("allarme")
			_run.foes.scared = FloorPlace.SCARE_STEPS
		"nido":
			GameState.inventory[place.wants] = int(GameState.inventory[place.wants]) - 1
			if GameState.inventory[place.wants] <= 0:
				GameState.inventory.erase(place.wants)
			_give(place.gives)
		"dormiente":
			_run.traps.drain(FloorPlace.UNTIE_COST)
			var gift := FloorFeatures.chest_loot(GameState.current_dungeon(), true, hash([GameState.floor_seed(), cell]))
			for id in gift["oggetti"]:
				GameState.add_item(id, int(gift["oggetti"][id]))
			Sound.play("cura")
			_run.toast.show_message(Lang.t("Il dormiente vi lascia: %s") % ", ".join(gift["oggetti"].keys().map(
					func(id: String) -> String: return "%s x%d" % [_item_name(id), int(gift["oggetti"][id])])))
	return true


## Un mucchio di foglie: ghiande, un oggetto del dungeon o qualcuno che ci dormiva.
func _rummage(found: String) -> void:
	var key := hash([GameState.floor_seed(), _run.cell, "foglie"])
	match found:
		"nemico":
			var kinds := Progression.enemy_kinds(GameState.current_dungeon(), GameState.floor_number)
			_pop_out(kinds[absi(key) % kinds.size()])
			_say("nemico")
		"ghiande":
			var amount := 4 + absi(key) % 7
			GameState.ghiande += amount
			GameState.expedition_ghiande += amount
			Sound.play("ghiande")
			_run.toast.show_message(Lang.t("Hai trovato %d ghiande.") % amount)
		_:
			var pool: Array = GameState.current_dungeon()["oggetti"]
			_give(String(pool[absi(key) % pool.size()]))


func _give(id: String) -> void:
	GameState.add_item(id)
	Sound.play("raccogli")
	_run.toast.show_message(Lang.t("Hai raccolto: %s") % _item_name(id))


## Un nemico salta fuori accanto alla squadra.
func _pop_out(kind: String) -> void:
	var free := _run.free_cells_around(_run.cell)
	if free.is_empty():
		return
	var e := FloorEnemies.MapEnemy.new(kind, free[0])
	e.alert = 2
	_run.foes.enemies.append(e)


func _item_name(id: String) -> String:
	return String(GameData.items()[id]["name"])


func _say(moment: String) -> void:
	_run.talk.interrupt(GameData.events()["luoghi"][_run.place.kind].get(moment, []))


## Come _say, ma una volta sola per piano.
func _say_once(moment: String) -> void:
	if not _run.place.has_meta(moment):
		_run.place.set_meta(moment, true)
		_say(moment)
