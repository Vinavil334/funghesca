class_name VillageScenes
extends Node
## Le scene del villaggio: l'inizio, il giro con la guida e i momenti della storia. Dispone chi parla
## attorno a Nonna Morchella (la squadra due file sotto, di schiena), fa camminare chi arriva, gli
## abitanti chiamati in causa e gli ospiti, e a fine scena riporta ognuno al suo posto.
## La usa Village, che la tiene come figlio; la mappa e la squadra restano lì.

const TILE := FloorView.TILE
## Passo di chi cammina da solo nelle scene (la guida, gli ospiti) e della squadra durante il giro:
## la stessa velocità, così la squadra segue la guida senza restare indietro.
const SCENE_STEP := 0.2
## Un abitante chiamato in una scena (o che torna a casa) si vede camminare al massimo per tante
## caselle: di più sarebbe fuori dallo schermo.
const NEAR_STEPS := 9
## Quanto sotto il posto guardato sta il centro dello schermo: in basso c'è il foglio del dialogo.
const LOOK_LOWER := Vector2(0, 28)

## Gli abitanti lontani dal loro posto per una scena: id -> casella dove tornano.
var away := {}
## Chi è sul palco nella scena in corso (id -> PlayerAvatar) e dopo quale battuta se ne va.
var walkers_on_stage := {}
var _leaving_at := {}
## Il campo "guarda" della scena in corso: {luogo, da, a} = in quelle battute la telecamera sta lì.
var _look := {}
var _looking := false
## Gli ospiti che stanno uscendo, finché si vedono.
var _departing: Array[PlayerAvatar] = []
var _v: Village


func _init(village: Village) -> void:
	_v = village


## Partita nuova: si comincia al laghetto, fuori dal villaggio, con una battuta per partire.
func intro() -> void:
	await get_tree().create_timer(0.6).timeout
	_v.dialogue.play(GameData.village()["giro"].get("accoglienza", []))


## Al cancello, la prima volta: la guida (un abitante) viene incontro e mostra gli edifici importanti,
## poi lascia la squadra da Nonna Morchella, che racconta l'inizio della storia.
func tour() -> void:
	GameState.tour_done = true
	_v.moving = true
	var plan: Dictionary = GameData.village()["giro"]
	var guide_id := String(plan["guida"])
	var post := Vector2i(-1, -1)
	for c: Vector2i in _v.npcs:
		if _v.npcs[c] == guide_id:
			post = c
	if post.x < 0:
		_v.moving = false
		tell_pending()
		return
	# la guida lascia il suo posto e cammina
	_v.npcs.erase(post)
	_v.blocked.erase(post)
	_v.village_layer.npcs = _v.npcs
	var guide := _spawn_walker(String(GameData.villagers()[guide_id]["sprite"]))
	guide.position = _v.cell_center(post)
	walkers_on_stage = {guide_id: guide}
	# incontro al cancello: la guida due caselle sopra, la squadra sotto di schiena
	var meet := _stage_cells(_v.cell + Vector2i(0, -2), 1 + _party_size(), 1, false)
	if not meet.is_empty():
		await _walk(guide, _v.path_to(post, meet["others"][0]))
		await _party_to(meet["party"])
	guide.face(Vector2i.DOWN)
	await _say_scene(plan.get("cancello", []))
	for stop in plan["tappe"]:
		var anchor := _stop_anchor(String(stop["posto"]))
		var taken := String(stop["posto"]) == "anello"
		var stage := _stage_cells(anchor, 1 + _party_size(), 1, taken)
		if stage.is_empty():
			continue
		var guide_cell := Vector2i((guide.position / TILE).floor())
		_walk(guide, _v.path_to(guide_cell, stage["others"][0]))
		# la squadra parte un paio di passi dopo, dietro alla guida e alla stessa velocità
		await get_tree().create_timer(SCENE_STEP * 2.0).timeout
		await _party_to(stage["party"])
		while guide.has_meta("walking"):
			await get_tree().process_frame
		guide.face(Vector2i.DOWN)
		await _say_scene(stop["battute"])
	# la guida torna al suo posto
	walkers_on_stage = {}
	await _walk(guide, _v.path_to(Vector2i((guide.position / TILE).floor()), post))
	guide.queue_free()
	_v.npcs[post] = guide_id
	_v.blocked[post] = true
	_v.village_layer.npcs = _v.npcs
	_v.moving = false
	GameState.save_game()
	tell_pending()


## Dove si ferma la guida per mostrare un posto: davanti alla porta o accanto a Nonna Morchella.
func _stop_anchor(place: String) -> Vector2i:
	if place == "anello":
		return _morchella_cell()
	var best := Vector2i(-1, -1)
	for c: Vector2i in _v.places:
		if _v.places[c] == place and (best.x < 0 or c.x < best.x):
			best = c
	if place == "partenza":
		# l'ingresso sta in fondo alla mappa: la guida si mette sopra, la squadra sulla soglia
		return best + Vector2i(0, -3)
	return best


func _say_scene(lines: Array) -> void:
	if lines.is_empty():
		return
	_v.moving = false
	_v.dialogue.play(lines)
	await _v.dialogue.finished
	_v.moving = true


## Racconta i momenti della storia in attesa, uno dopo l'altro. Chi si unisce compare subito in fila.
## Con "scena" (data/storia.json) i personaggi arrivano camminando prima di parlare e gli ospiti
## se ne vanno alla fine (o dopo la battuta indicata in "escono").
func tell_pending() -> void:
	# prima del giro del villaggio la storia aspetta: la racconta Nonna Morchella alla fine del giro
	if not GameState.tour_done and _v.intro_cell.x >= 0:
		return
	var moment := GameState.next_story()
	if moment.is_empty():
		return
	var scene: Dictionary = moment.get("scena", {})
	_v.moving = true
	var card: SceneCard = null
	if scene.has("stacco"):
		card = SceneCard.new(String(scene["stacco"]["testo"]))
		_v.get_node("Hud").add_child(card)
		await card.close()
		GameState.day_time = float(scene["stacco"]["ora"])
	# la squadra va davanti a Nonna Morchella, di schiena (se non c'è già)
	while not away.is_empty():
		await get_tree().process_frame  # chi torna a casa dalla scena di prima
	while _guests_in_sight():
		await get_tree().process_frame  # e chi se ne va
	# qualcosa nella radura può essere cambiato proprio adesso (i lacci attorno al germoglio)
	_v.village_layer.sprout_stage = GameState.sprout_stage()
	var arriving: Array = scene.get("arrivano", [])
	var cast := _scene_cast(moment)
	var party_count := 1 + _party_size() - arriving.size()
	var stage := _stage_cells(_morchella_cell(), party_count, cast.size(), true)
	while stage.is_empty() and cast.size() > arriving.size() + scene.get("ospiti", []).size():
		cast.pop_back()  # non c'è posto per tutti: gli ultimi parlano da dove sono
		stage = _stage_cells(_morchella_cell(), party_count, cast.size(), true)
	var walkers := {}  # nome -> PlayerAvatar
	var hidden: Array[PlayerAvatar] = []
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in cast:
		if id in arriving:
			for f in _v.followers:
				if f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
					f.visible = false
					hidden.append(f)
		walkers[id] = _spawn_walker(String(heroes[id]["sprite"]) if heroes.has(id) else _guest_sheet(id))
	if not stage.is_empty() and _v.cell != stage["party"][0]:
		await _party_to(stage["party"])
	elif not stage.is_empty():
		_v.player.face(Vector2i.UP)
		for f in _v.followers:
			f.face(Vector2i.UP)
	if card != null:
		await card.open()
	if not walkers.is_empty():
		var spots: Array = stage["others"] if not stage.is_empty() else _free_spots_near(_v.cell, walkers.size())
		var k := 0
		for id in walkers:
			var from := _entrance()
			if _v.npcs.values().has(id):
				# un abitante lascia il suo posto; chi è appena venuto a stare qui arriva dalla strada
				var post := _take_from_post(id, walkers[id])
				if not id in scene.get("ospiti", []):
					from = post
			var path := _v.path_to(from, spots[k], _party_cells())
			if from != _entrance():
				path = path.slice(maxi(0, path.size() - NEAR_STEPS))
				walkers[id].position = _v.cell_center(from if path.is_empty() else path[0])
			_walk(walkers[id], path, 0.08 * k)
			k += 1
		while _anyone_walking(walkers):
			await get_tree().process_frame
		for id in walkers:
			# girati verso lo schermo, come Nonna Morchella
			walkers[id].face(Vector2i.DOWN if not stage.is_empty() else _toward(walkers[id], _v.player.position))
		if stage.is_empty():
			_v.player.face(_toward(_v.player, walkers.values()[0].position))
	_v.moving = false
	walkers_on_stage = walkers
	_leaving_at = scene.get("escono", {})
	_look = scene.get("guarda", {})
	_v.dialogue.play(moment["battute"])
	await _v.dialogue.finished
	_leaving_at = {}
	_look = {}
	_look_at(false)
	walkers_on_stage = {}
	for id in walkers:
		if not is_instance_valid(walkers[id]):
			continue  # se n'è già andato
		if id in scene.get("arrivano", []):
			walkers[id].queue_free()
		elif not walkers[id].has_meta("leaving"):
			_leave(walkers[id])
	for f in hidden:
		if is_instance_valid(f):
			f.visible = true
	GameState.save_game()
	_v.refresh_followers()
	if moment.has("unisce"):
		_v.toast.show_message(Lang.t("%s si unisce alla squadra (livello %d)!") % [heroes[moment["unisce"]]["name"], int(GameState.hero_progress(moment["unisce"])["level"])])
	_v.village_layer.sprout_stage = GameState.sprout_stage()
	if moment.get("finale", false):
		await _show_ending()
	tell_pending()


## Il finale: la Quercia che ricresce, un secolo in una schermata. Poi si torna al villaggio.
func _show_ending() -> void:
	_v.moving = true
	var ending := EndingScreen.new()
	_v.get_node("Hud").add_child(ending)
	await ending.finished
	ending.queue_free()
	_v.moving = false


## Chi sale sul palco in un momento della storia, oltre alla squadra e a Nonna Morchella: chi arriva,
## gli ospiti, poi gli abitanti e gli eroi rimasti in panchina che hanno almeno una battuta.
func _scene_cast(moment: Dictionary) -> Array[String]:
	var scene: Dictionary = moment.get("scena", {})
	var cast: Array[String] = []
	cast.assign(scene.get("arrivano", []) + scene.get("ospiti", []))
	var speakers := {}
	for line in moment["battute"]:
		if not Choices.may_play(line, moment["battute"], GameState.condition_met):
			continue
		speakers[String(line[0])] = true
	for id in _v.npcs.values():
		if id != "morchella" and not id in cast and speakers.has(String(GameData.villagers()[id]["name"])):
			cast.append(id)
	for id in GameState.recruited:
		if not id in GameState.party_ids() and not id in cast and speakers.has(String(GameData.combatants()["heroes"][id]["name"])):
			cast.append(id)
	return cast


## Con una storia da raccontare si comincia davanti a Nonna Morchella, di schiena verso lo schermo:
## si guarda la scena come da dietro la squadra. Restituisce le caselle della squadra (capo per primo).
func stand_by_morchella() -> Array[Vector2i]:
	var stage := _stage_cells(_morchella_cell(), 1 + _party_size(), 0, true)
	if stage.is_empty():
		return []
	_v.cell = stage["party"][0]
	_v.player.face(Vector2i.UP)
	return stage["party"]


func _morchella_cell() -> Vector2i:
	for c: Vector2i in _v.npcs:
		if _v.npcs[c] == "morchella":
			return c
	return _v.cell


func _party_size() -> int:
	return maxi(0, GameState.party_ids().size() - 1)


## Le caselle di una scena davanti a `anchor` (chi parla): gli altri accanto a lui sulla sua fila,
## girati verso lo schermo; la squadra due file più giù, fianco a fianco e di schiena.
## Niente caselle sull'Anello, sotto i cartelli o occupate. Vuoto se non c'è posto.
func _stage_cells(anchor: Vector2i, party_count: int, others_count: int, anchor_taken: bool) -> Dictionary:
	var clutter := clutter()
	var used := {}
	var free := func(c: Vector2i) -> bool:
		return _v.level.is_walkable(c) and not _v.blocked.has(c) and not clutter.has(c) and not _v.npcs.has(c) and not used.has(c)
	var offsets := [0, -1, 1, -2, 2, -3, 3, -4, 4]
	var party: Array[Vector2i] = []
	for dx in offsets:
		var c := anchor + Vector2i(dx, 2)
		if party.size() < party_count and free.call(c):
			party.append(c)
			used[c] = true
	if party.size() < party_count:
		return {}
	var others: Array[Vector2i] = []
	for dx in offsets:
		if dx == 0 and anchor_taken:
			continue
		var c := anchor + Vector2i(dx, 0)
		if others.size() < others_count and (free.call(c) or (dx == 0 and not used.has(c))):
			others.append(c)
			used[c] = true
	if others.size() < others_count:
		return {}
	# la squadra si dispone da sinistra a destra con il capo al centro
	return {"party": party, "others": others}


## Caselle dove nelle scene non si mette nessuno: sopra l'Anello delle fate (il disegno è largo
## cinque caselle) e sulla casella sopra un abitante, dove c'è il suo cartello.
func clutter() -> Dictionary:
	var result := {}
	if _v.building_cells.has("anello"):
		var ring: Vector2i = _v.building_cells["anello"]
		for dy in range(-Village.RING_REACH, Village.RING_REACH + 1):
			for dx in range(-Village.RING_REACH, Village.RING_REACH + 1):
				result[ring + Vector2i(dx, dy)] = true
	for c: Vector2i in _v.npcs:
		result[c + Vector2i.UP] = true
	# il cartello "Spedizioni" sta sulla fila sopra la tana
	if _v.building_cells.has("ingresso"):
		var den: Vector2i = _v.building_cells["ingresso"]
		for dx in range(-1, 3):
			result[den + Vector2i(dx, -1)] = true
	return result


## La squadra cammina fino a `target` (i compagni in fila), poi ognuno va al suo posto della scena
## e tutti si girano di schiena.
func _party_to(stage: Array[Vector2i]) -> void:
	await _party_walk(_v.path_to(_v.cell, stage[0]))
	var visible: Array[PlayerAvatar] = []
	for f in _v.followers:
		if f.visible:
			visible.append(f)
	for i in visible.size():
		if i + 1 < stage.size():
			_walk(visible[i], _v.path_to(Vector2i((visible[i].position / TILE).floor()), stage[i + 1]))
	while visible.any(func(f: PlayerAvatar) -> bool: return f.has_meta("walking")):
		await get_tree().process_frame
	if stage.size() > _v.followers.size():
		_v.trail.cells.assign(stage.slice(1, _v.followers.size() + 1))
	_v.player.face(Vector2i.UP)
	for f in _v.followers:
		f.face(Vector2i.UP)


## La squadra percorre `path` come se la guidasse il giocatore, con i compagni in fila.
func _party_walk(path: Array[Vector2i]) -> void:
	for c in path:
		var d := c - _v.cell
		_v.player.face(Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y)))
		var previous := _v.cell
		_v.cell = c
		var before := _v.trail.cells.duplicate()
		_v.trail.advance(previous, _v.cell)
		_v.player.set_walking(true)
		var tween := create_tween().set_parallel()
		tween.tween_property(_v.player, "position", _v.cell_center(_v.cell), SCENE_STEP)
		DungeonRun.walk_followers(_v.followers, before, _v.trail.cells, _v.cell, tween, _v.cell_center)
		await tween.finished
	_v.player.set_walking(false)
	for f in _v.followers:
		f.set_walking(false)


## L'abitante `id` lascia il suo posto e diventa `walker`; la sua casella resta sua finché torna
## (_leave lo riporta lì). Dice dov'era.
func _take_from_post(id: String, walker: PlayerAvatar) -> Vector2i:
	var post: Vector2i = _v.npcs.find_key(id)
	_v.npcs.erase(post)
	away[id] = post
	walker.set_meta("home", id)
	return post


## Un personaggio di passaggio, sulla tana delle spedizioni.
func _spawn_walker(sheet_path: String) -> PlayerAvatar:
	var w := PlayerAvatar.new()
	w.sheet = load(sheet_path)
	_v.add_child(w)
	_v.move_child(w, _v.player.get_index())
	w.position = _v.cell_center(_entrance())
	return w


## Il foglio di un ospite: i guardiani diventati amici ne hanno uno per camminare (<nome>_amico.png).
static func _guest_sheet(id: String) -> String:
	var friend := "res://art/characters/%s_amico.png" % id
	return friend if ResourceLoader.exists(friend) else "res://art/characters/%s.png" % id


## La casella davanti alla tana delle spedizioni: di lì arriva e se ne va chi è di passaggio.
func _entrance() -> Vector2i:
	for c: Vector2i in _v.places:
		if _v.places[c] == "partenza":
			return c
	return _v.cell


## Cammina lungo `path` una casella alla volta; finché cammina ha il metadato "walking".
func _walk(w: PlayerAvatar, path: Array[Vector2i], delay := 0.0) -> void:
	w.set_meta("walking", true)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for c in path:
		if not is_instance_valid(w):
			return
		w.face(_toward(w, _v.cell_center(c)))
		w.set_walking(true)
		var tween := create_tween()
		tween.tween_property(w, "position", _v.cell_center(c), SCENE_STEP)
		await tween.finished
		w.set_walking(false)
	if is_instance_valid(w):
		w.remove_meta("walking")


## Se ne va verso la tana e sparisce; un abitante invece torna al suo posto.
func _leave(w: PlayerAvatar) -> void:
	w.set_meta("leaving", true)
	var party := _party_cells()  # passa di fianco alla squadra, non in mezzo
	var start := Vector2i((w.position / TILE).floor())
	if w.has_meta("home"):
		var id := String(w.get_meta("home"))
		var post: Vector2i = away[id]
		_v.blocked.erase(post)
		var path := _v.path_to(start, post, party)
		_v.blocked[post] = true
		# più in là non si vede: ci arriva da solo
		await _walk(w, path.slice(0, NEAR_STEPS))
		_v.npcs[post] = id
		away.erase(id)
		w.queue_free()
		return
	_departing.append(w)
	await _walk(w, _v.path_to(start, _entrance(), party))
	_departing.erase(w)
	if is_instance_valid(w):
		var tween := create_tween()
		tween.tween_property(w, "modulate:a", 0.0, 0.3)
		await tween.finished
		w.queue_free()


## Dove sta la squadra: chi arriva e chi se ne va ci gira attorno.
func _party_cells() -> Dictionary:
	var cells := {_v.cell: true}
	for c in _v.trail.cells:
		cells[c] = true
	return cells


## Vero se un ospite che se ne va è ancora sul palco: la scena dopo lo aspetta.
func _guests_in_sight() -> bool:
	var bottom := _v.cell_center(_morchella_cell()).y + TILE * 3.5
	return _departing.any(func(w: PlayerAvatar) -> bool: return is_instance_valid(w) and w.position.y < bottom)


## La telecamera scivola sul posto indicato da "guarda" (sopra il foglio del dialogo) o torna sulla squadra.
func _look_at(on: bool) -> void:
	if on == _looking:
		return
	_looking = on
	var offset := Vector2.ZERO
	if on:
		offset = _v.cell_center(_v.building_cells[_look["luogo"]]) - _v.player.position + LOOK_LOWER
	create_tween().tween_property(_v.camera, "offset", offset.round(), 0.6).set_trans(Tween.TRANS_SINE)


## Vero mentre la telecamera guarda un posto invece di chi parla.
func looking_away() -> bool:
	return _looking


func _anyone_walking(walkers: Dictionary) -> bool:
	for id in walkers:
		if is_instance_valid(walkers[id]) and walkers[id].has_meta("walking"):
			return true
	return false


func _toward(w: Node2D, target: Vector2) -> Vector2i:
	var d := target - w.position
	if absf(d.x) > absf(d.y):
		return Vector2i.RIGHT if d.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if d.y > 0 else Vector2i.UP


## Caselle libere vicine a `center` (non della squadra, non occupate), dalle più vicine.
func _free_spots_near(center: Vector2i, count: int) -> Array[Vector2i]:
	var taken := clutter()
	taken[center] = true
	for c in _v.trail.cells:
		taken[c] = true
	# tutte le caselle raggiungibili lì vicino...
	var candidates: Array[Vector2i] = []
	var seen := {center: true}
	var queue: Array[Vector2i] = [center]
	var head := 0
	while head < queue.size() and candidates.size() < 40:
		var c := queue[head]
		head += 1
		if not taken.has(c) and not _v.places.has(c):
			candidates.append(c)
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if not seen.has(n) and _v.level.is_walkable(n) and not _v.blocked.has(n):
				seen[n] = true
				queue.append(n)
	# ...meglio sulla stessa fila di chi parla (in vista, non sotto la finestra del dialogo)
	var score := func(c: Vector2i) -> int:
		var dy := c.y - center.y
		return absi(c.x - center.x) + (absi(dy) * 3 if dy <= 0 else dy * 6)
	candidates.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return score.call(p) < score.call(q) if score.call(p) != score.call(q) else p.x < q.x)
	var result: Array[Vector2i] = []
	for c in candidates:
		# mai subito sopra o sotto qualcuno: il cappello di chi sta sotto coprirebbe la faccia
		if result.size() < count and not _stacked(c, result, center):
			result.append(c)
	while result.size() < count:
		result.append(candidates[result.size()] if result.size() < candidates.size() else center)
	return result


## Vero se nella casella sopra o sotto `c` c'è già qualcuno (capo, compagni, abitanti, altri posti).
func _stacked(c: Vector2i, spots: Array[Vector2i], leader: Vector2i) -> bool:
	for n in [c + Vector2i.UP, c + Vector2i.DOWN]:
		if n == leader or n in spots or n in _v.trail.cells or _v.npcs.has(n):
			return true
	return false


## Durante una scena, a ogni battuta: chi deve andarsene (campo "escono") se ne va. Le battute con
## una condizione falsa si saltano, quindi vale anche la prima battuta dopo quella indicata.
func on_line(i: int) -> void:
	_look_at(not _look.is_empty() and _v.building_cells.has(_look["luogo"]) and i >= int(_look["da"]) and i <= int(_look["a"]))
	for id in _leaving_at:
		if int(_leaving_at[id]) <= i and walkers_on_stage.has(id) and is_instance_valid(walkers_on_stage[id]) and not walkers_on_stage[id].has_meta("leaving"):
			_leave(walkers_on_stage[id])


## Sopra la testa di chi parla in una scena (Vector2.INF se non è sulla mappa).
func speaker_position(speaker: String) -> Vector2:
	var shown := Lang.t(speaker)
	var heroes: Dictionary = GameData.combatants()["heroes"]
	# sopra il cappello, non sulla faccia
	var head := Vector2(0, -18)
	for id in walkers_on_stage:
		# chi è solo di passaggio (Gambasecca) si riconosce dal ritratto
		if is_instance_valid(walkers_on_stage[id]) and DialoguePanel.PORTRAITS.keys().any(func(name: String) -> bool: return Lang.t(name) == shown and DialoguePanel.PORTRAITS[name] == walkers_on_stage[id].sheet.resource_path):
			return walkers_on_stage[id].position + head
		var who: Dictionary = heroes.get(id, GameData.villagers().get(id, GameData.combatants()["enemies"].get(id, {})))
		if is_instance_valid(walkers_on_stage[id]) and String(who.get("name", "")) == shown:
			return walkers_on_stage[id].position + head
	for id in heroes:
		if String(heroes[id]["name"]) != shown:
			continue
		if _v.player.sheet != null and _v.player.sheet.resource_path == heroes[id]["sprite"]:
			return _v.player.position + head
		for f in _v.followers:
			if f.visible and f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
				return f.position + head
	for c in _v.npcs:
		var id: String = _v.npcs[c]
		var name := Lang.t("Nonna Morchella") if id == "morchella" else String(GameData.villagers()[id]["name"])
		if name == shown:
			return _v.cell_center(c) + Vector2(0, -18 if id != "morchella" else -24)
	return Vector2.INF
