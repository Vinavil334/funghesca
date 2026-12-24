extends Node
## Stato della partita: sopravvive tra villaggio, spedizioni e battaglie.

## Partita iniziata (zaino e ghiande di partenza già dati).
var started := false
## Dungeon della spedizione in corso (id di data/dungeons.json).
var dungeon_id := "lettiera"
## Seme della spedizione in corso: stesso seme, stessi piani (utile per i test e i bug).
var expedition_seed: int = 0
## Piano corrente della spedizione, da 1.
var floor_number: int = 1
## Ghiande: la moneta del bosco.
var ghiande: int = 0
## Ambra: si trova negli scrigni d'ambra e la lasciano i guardiani la prima volta; serve alle
## migliorie del villaggio. Non sta nello zaino: non si perde mai.
var ambra: int = 0
## Migliorie del villaggio costruite da Mastro Coprino (Upgrades): id -> true.
var upgrades: Dictionary = {}
## Guardiani già battuti almeno una volta (la prima volta lasciano l'ambra): id del nemico -> true.
var guardians_beaten: Dictionary = {}
## Passi del primo piano guidato già visti (Tutorial): id -> true.
var tutorial_seen: Dictionary = {}
## Ghiande raccolte nella spedizione in corso (metà si perdono se si viene sconfitti).
var expedition_ghiande: int = 0
## Progresso di ogni eroe: id -> {level, xp, nutrienti, bonus, equip} (vedi Progression).
var progress: Dictionary = {}
## Punti vita e linfa della squadra durante la spedizione: id -> {hp, linfa}.
## Vuoto = squadra in piena forma (al villaggio ci si riposa).
var party_status: Dictionary = {}
## Zaino della squadra: id oggetto -> quantità.
var inventory: Dictionary = {}
## Contatore delle battaglie, per dare a ognuna un seme diverso ma riproducibile.
var battles_fought: int = 0
## Messaggio da mostrare al villaggio al ritorno (esito della spedizione).
var return_message := ""
## Ritirate di fila dall'ultimo dungeon completato (non si salva): alla terza si ricorda la modalità facile.
var retreats := 0
const RETREATS_FOR_HINT := 3
## Eroi che si sono uniti (id), e quelli che partono in spedizione (al massimo max_squadra, il capo sempre).
var recruited: Array = []
var party: Array = []
## Dungeon completati almeno una volta: id -> true.
var completed: Dictionary = {}
## Momenti della storia già visti, e quelli da raccontare al prossimo ritorno al villaggio.
var story_seen: Dictionary = {}
var story_pending: Array = []
## Missioni del Nodo del Micelio (vedi Missions) e abitanti arrivati al villaggio grazie a loro.
var missions: Dictionary = {}
var villagers: Array = []
## Scene prima dei guardiani già viste (id del nemico = true): la seconda volta si accorciano.
var boss_scenes: Dictionary = {}
## Guardiani già battuti di cui si è sentita la battuta dopo lo scontro (id del nemico = true).
var boss_farewells: Dictionary = {}
## Chiacchiere in cammino già sentite (Chatter): id -> true.
var chats_heard: Dictionary = {}
## Bestiario del diario: id del nemico -> {"visti": battaglie in cui c'era, "sconfitti": quanti battuti}.
var bestiary: Dictionary = {}
## Equipaggiamento posseduto: id -> quanti (anche quelli indossati, vedi Equipment).
var gear: Dictionary = {}
## Legami tra gli eroi (Bonds): "amanita+porcino" -> nemici battuti insieme.
var bonds: Dictionary = {}
## L'ultima spedizione, per come ne parla il villaggio (VillageNews.new_trip). Vuoto = nessuna.
var last_trip: Dictionary = {}
## Risposte date nelle scelte della storia (Choices): id della scelta -> id dell'opzione.
var choices: Dictionary = {}
## Ora del giorno al villaggio, da 0 a 1 (0,25 = mattina, 0,5 = tramonto, 0,75 = notte fonda).
## Scorre piano mentre si sta al villaggio e fa un salto a ogni spedizione (vedi VillageLayer).
var day_time := 0.25
## Quanto avanza l'ora a ogni spedizione.
const DAY_PER_EXPEDITION := 0.3
## Pozzo delle ife (vedi Endless): piano più profondo raggiunto e l'eroe scelto per scendere.
var endless_best := 0
## Il giro del villaggio con la guida è già stato fatto (a ogni partita nuova si comincia al laghetto).
var tour_done := true
## Come combattono i compagni sulla mappa: "liberi" (vanno incontro ai nemici) o "vicini"
## (restano accanto al capo e colpiscono chi arriva). Si cambia dal menu delle azioni.
var companion_tactic := "liberi"
var endless_hero := ""
## Durante una discesa nel pozzo: progressi, squadra e zaino veri, messi da parte (vuoto = no).
var _main := {}
## Il piano del pozzo già costruito ([seme, piano] -> dungeon), per non rifarlo a ogni chiamata.
var _endless_floor := {}
## Chiacchierate con ogni abitante, per variare le battute (non si salvano).
var _talks := {}
var _last_newest := {}
## I commenti che ogni abitante poteva già fare l'ultima volta (VillageNews.comments).
var _last_comments := {}
## Falso nelle registrazioni di prova (tools/capture.gd): non toccano il salvataggio vero.
var autosave := true


func new_game() -> void:
	var data := GameData.combatants()
	started = true
	inventory = data.get("starting_inventory", {}).duplicate()
	ghiande = int(data.get("starting_ghiande", 0))
	progress.clear()
	recruited = data["party"].duplicate()
	party = data["party"].duplicate()
	for id in party:
		progress[id] = Progression.new_progress()
	party_status.clear()
	completed.clear()
	story_seen.clear()
	story_pending.clear()
	missions.clear()
	villagers.clear()
	boss_scenes.clear()
	boss_farewells.clear()
	chats_heard.clear()
	bestiary.clear()
	gear.clear()
	bonds.clear()
	last_trip = {}
	_talks.clear()
	_last_newest.clear()
	_last_comments.clear()
	choices.clear()
	day_time = 0.25
	endless_best = 0
	endless_hero = ""
	tour_done = false
	companion_tactic = "liberi"
	ambra = 0
	tutorial_seen = {}
	upgrades = {}
	guardians_beaten = {}
	_main.clear()
	check_story()


## Lo slot di salvataggio della partita in corso (da 1 a SaveGame.SLOTS).
var slot := 1


## Salva la partita nel suo slot (si chiama dal villaggio). Vero se è andata.
func save_game() -> bool:
	if not autosave or in_endless():
		return false
	return SaveGame.write(SaveGame.snapshot(self), SaveGame.slot_path(slot))


## Carica la partita di uno slot (0 = quello salvato per ultimo). Falso se non c'è o non si legge.
func load_game(from_slot := 0) -> bool:
	if from_slot <= 0:
		from_slot = SaveGame.latest_slot()
	if from_slot <= 0:
		return false
	var data := SaveGame.read(SaveGame.slot_path(from_slot))
	if data.is_empty():
		return false
	if not SaveGame.restore(self, data):
		return false
	# partite salvate prima del corpo a tre parti e dei legami
	for id in progress:
		Progression.migrate(progress[id])
	if not data.has("bonds"):
		var beaten := 0
		for kind in bestiary:
			beaten += int(bestiary[kind].get("sconfitti", 0))
		bonds.clear()
		Bonds.seed_from_history(bonds, recruited, party, beaten)
	if not data.has("last_trip"):
		last_trip = {}
	Missions.prune(missions)
	slot = from_slot
	# una versione nuova del gioco può avere momenti della storia che ora toccano a questa partita
	check_story()
	return true


func ensure_started() -> void:
	if not started:
		new_game()


func start_expedition(seed_value: int = -1, dungeon: String = "lettiera") -> void:
	ensure_started()
	_leave_endless()
	dungeon_id = dungeon
	if Endless.is_endless(GameData.dungeons()[dungeon]):
		_enter_endless()
	expedition_seed = seed_value if seed_value >= 0 else randi()
	floor_number = 1
	party_status.clear()
	battles_fought = 0
	expedition_ghiande = 0
	# la Dispensa prepara la scorta per la partenza (non nel Pozzo: lì si comincia senza niente)
	if not in_endless():
		var gifts := Upgrades.gifts(upgrades)
		for id in gifts:
			add_item(id, int(gifts[id]))


## Fine della spedizione: "completata", "fuga" o "sconfitta".
func end_expedition(how: String) -> void:
	if in_endless():
		_end_endless(how)
		return
	var dungeon := current_dungeon()
	last_trip = VillageNews.new_trip(dungeon_id, how, floor_number, how == "completata" and not completed.has(dungeon_id), expedition_seed)
	match how:
		"completata":
			var prize := int(dungeon.get("premio", 0))
			ghiande += prize
			return_message = Lang.t("%s completata! Premio: %d ghiande.") % [dungeon["name"], prize]
			completed[dungeon_id] = true
			retreats = 0
		"fuga":
			return_message = "Siete tornati al villaggio con tutto lo zaino."
		_ when BattleState.easy:
			return_message = "La squadra si è ritirata. In modalità facile non si perde niente."
		_:
			var lost := expedition_ghiande / 2
			ghiande -= lost
			var lost_items := 0
			# con la Cantina di radici lo zaino torna intero
			var keep := not Upgrades.effect(upgrades, "cantina").is_empty()
			for id in (inventory.keys() if not keep else []):
				var half := int(inventory[id]) / 2
				inventory[id] = int(inventory[id]) - half
				lost_items += half
				if inventory[id] <= 0:
					inventory.erase(id)
			return_message = Lang.t("La squadra si è ritirata: perse %d ghiande e %d oggetti.") % [lost, lost_items]
			retreats += 1
			if retreats % RETREATS_FOR_HINT == 0:
				return_message += " " + Lang.t("Se il bosco è troppo duro, nelle Opzioni c'è la difficoltà facile.")
	party_status.clear()
	day_time = fmod(day_time + DAY_PER_EXPEDITION, 1.0)
	check_story()


func current_dungeon() -> Dictionary:
	var base: Dictionary = GameData.dungeons()[dungeon_id]
	if not Endless.is_endless(base):
		return base
	var key := [expedition_seed, floor_number]
	if _endless_floor.get("key", []) != key:
		_endless_floor = {"key": key, "dungeon": Endless.floor_dungeon(base, GameData.dungeons(), floor_number, hash([expedition_seed, floor_number, "guardiano"]))}
	return _endless_floor["dungeon"]


## Vero durante una discesa nel Pozzo delle ife.
func in_endless() -> bool:
	return not _main.is_empty()


## L'eroe che scende nel pozzo: quello scelto, se si è unito, altrimenti il capo della squadra.
func endless_hero_id() -> String:
	var heroes: Array = _main.get("recruited", recruited)
	if endless_hero in heroes:
		return endless_hero
	var team: Array = _main.get("party", party_ids())
	return String(team[0] if not team.is_empty() else heroes[0])


## Si entra nel pozzo: i progressi veri si mettono da parte e l'eroe riparte dal livello 1, da solo,
## senza equipaggiamento, con lo zaino del pozzo.
func _enter_endless() -> void:
	var hero := endless_hero_id()
	_main = {"progress": progress, "party": party, "recruited": recruited, "inventory": inventory}
	progress = {hero: Progression.new_progress()}
	recruited = [hero]
	party = [hero]
	inventory = GameData.dungeons()[dungeon_id].get("zaino", {}).duplicate()


## Si esce dal pozzo: tornano i progressi veri (la crescita del pozzo non resta).
func _leave_endless() -> void:
	if _main.is_empty():
		return
	progress = _main["progress"]
	party = _main["party"]
	recruited = _main["recruited"]
	inventory = _main["inventory"]
	_main = {}


## Fine della discesa: si tengono le ghiande trovate e si segna il record.
func _end_endless(how: String) -> void:
	var reached := floor_number
	_leave_endless()
	var record := reached > endless_best
	endless_best = maxi(endless_best, reached)
	last_trip = VillageNews.new_trip(dungeon_id, how, reached, false, expedition_seed)
	return_message = Lang.t("Pozzo delle ife: piano %d raggiunto. Ghiande trovate: %d.") % [reached, expedition_ghiande]
	if record:
		return_message += " " + Lang.t("Nuovo record!")
	party_status.clear()
	day_time = fmod(day_time + DAY_PER_EXPEDITION, 1.0)
	check_story()


## Il guardiano di un piano del pozzo lascia un pezzo, indossato subito dall'eroe (solo per questa
## discesa). Restituisce l'id, o "" se non ce ne sono più.
func endless_gear() -> String:
	var hero := party_ids()[0] as String
	var p := hero_progress(hero)
	if not p.has("gear"):
		p["gear"] = {}
	var piece := Endless.gear_reward(GameData.dungeons()[dungeon_id], GameData.dungeons(), p["gear"], floor_number, hash([expedition_seed, floor_number, "pezzo"]))
	if piece != "":
		p["gear"][String(Equipment.piece(piece)["posto"])] = piece
	return piece


func is_last_floor() -> bool:
	return floor_number >= int(current_dungeon()["piani"])


func floor_seed() -> int:
	## Un seme diverso per ogni piano, derivato da quello della spedizione.
	return hash([expedition_seed, floor_number])


func next_battle_seed() -> int:
	battles_fought += 1
	return hash([expedition_seed, "battaglia", battles_fought])


func party_ids() -> Array:
	if party.is_empty():
		return GameData.combatants()["party"]
	return party


## Dungeon che si possono scegliere alla partenza: quelli senza requisito o con il requisito completato.
func available_dungeons() -> Array[String]:
	var result: Array[String] = []
	for id in GameData.dungeon_ids():
		var d: Dictionary = GameData.dungeons()[id]
		var needs := String(d.get("richiede", ""))
		var mission := String(d.get("richiede_missione", ""))
		var open: bool = (needs == "" or completed.has(needs)) and (mission == "" or Missions.delivered(missions, mission))
		# un dungeon già finito resta aperto, anche se un aggiornamento ne ha messo un altro prima
		if open or completed.has(id):
			result.append(id)
	return result


## Un eroe si unisce: parte dal suo livello iniziale, con le abilità di quel livello, ed entra in squadra se c'è posto.
func recruit(id: String) -> void:
	if id in recruited:
		return
	var data: Dictionary = GameData.combatants()["heroes"][id]
	recruited.append(id)
	var p := Progression.new_progress()
	# arriva al suo livello iniziale, o a quello medio della squadra se è più alto
	var total := 0
	for h in party_ids():
		total += int(hero_progress(h)["level"])
	var start := maxi(int(data.get("livello_iniziale", 1)), total / maxi(1, party_ids().size()))
	p["level"] = start
	p["nutrienti"] = (start - 1) * Progression.NUTRIENTI_PER_LEVEL
	# arriva già cresciuto: il suo Micelio si sblocca da solo nell'ordine consigliato
	# (all'Anello si può ridistribuire)
	Progression.auto_unlock(data, p)
	Progression.auto_equip(data, p, Progression.learned(data, p))
	progress[id] = p
	if party.size() < int(GameData.combatants().get("max_squadra", 3)):
		party.append(id)


## Mette o toglie un eroe dalla squadra. Il capo (Amanita) resta sempre. Restituisce un messaggio.
func toggle_party(id: String) -> String:
	var data: Dictionary = GameData.combatants()["heroes"][id]
	if data.get("capo", false):
		return Lang.t("%s guida la squadra: resta sempre.") % data["name"]
	if id in party:
		if party.size() <= 1:
			return "Serve almeno un eroe."
		party.erase(id)
		return Lang.t("%s resta al villaggio.") % data["name"]
	if party.size() >= int(GameData.combatants().get("max_squadra", 3)):
		return Lang.t("La squadra è piena: al massimo %d.") % int(GameData.combatants().get("max_squadra", 3))
	party.append(id)
	return Lang.t("%s entra in squadra.") % data["name"]


## Il prossimo momento della storia da raccontare, tolto dalla coda ({} se non ce ne sono).
func next_story() -> Dictionary:
	if story_pending.is_empty():
		return {}
	# il finale si racconta per ultimo, dopo le scene piccole arrivate insieme a lui
	var at := 0
	while at < story_pending.size() - 1 and _is_ending(story_pending[at]):
		at += 1
	var id: String = story_pending.pop_at(at)
	for m in GameData.story()["momenti"]:
		if m["id"] == id:
			return m
	return {}


func _is_ending(id: String) -> bool:
	return GameData.story()["momenti"].any(func(m: Dictionary) -> bool: return m["id"] == id and m.get("finale", false))


## Una risposta della storia (Choices): si segna e i suoi effetti arrivano subito, una volta sola.
## Restituisce cosa è cambiato, in una riga ("" se per ora non si vede niente).
func choose(id: String, picked: String) -> String:
	var said := Choices.option(id, picked)
	if said.is_empty() or choices.has(id):
		return ""
	choices[id] = picked
	var effects: Dictionary = said.get("effetti", {})
	var news: Array[String] = []
	var acorns := int(effects.get("ghiande", 0))
	if acorns > 0:
		ghiande += acorns
		news.append(Lang.t("+%d ghiande") % acorns)
	var bond: Array = effects.get("legame", [])
	if not bond.is_empty():
		var a := String(bond[0])
		var b := String(bond[1])
		var before := Bonds.grade(bonds, a, b)
		bonds[Bonds.key(a, b)] = Bonds.count(bonds, a, b) + int(bond[2])
		var now := Bonds.grade(bonds, a, b)
		# il filo con chi non è ancora nella squadra cresce lo stesso: si vedrà quando arriva
		if a in recruited and b in recruited:
			var heroes: Dictionary = GameData.combatants()["heroes"]
			var text: String = BOND_NEWS[now - 1] if now > before else "Il filo tra %s e %s è un po' più robusto."
			news.append(Lang.t(text) % [heroes[a]["name"], heroes[b]["name"]])
	return " ".join(news)


## Cosa si è lasciato accanto al germoglio: la colonna di art/village/accanto.png (l'ordine delle
## opzioni della scelta "germoglio"), -1 se non si è ancora deciso.
func keepsake() -> int:
	var ids := Choices.options("germoglio").map(func(o: Dictionary) -> String: return o["id"])
	return ids.find(String(choices.get("germoglio", "")))


## Una scena già vista com'è andata in questa partita, per rileggerla nel diario.
func told_lines(lines: Array) -> Array:
	return Choices.told(lines, choices, condition_met)


## Il bestiario: questi nemici sono entrati in battaglia (uno per voce dell'elenco, anche ripetuti).
func note_seen(kinds: Array) -> void:
	for kind in kinds:
		var entry: Dictionary = bestiary.get(kind, {"visti": 0, "sconfitti": 0})
		entry["visti"] = int(entry["visti"]) + 1
		bestiary[kind] = entry


func note_defeated(kinds: Array) -> void:
	for kind in kinds:
		var entry: Dictionary = bestiary.get(kind, {"visti": 1, "sconfitti": 0})
		entry["sconfitti"] = int(entry["sconfitti"]) + 1
		bestiary[kind] = entry


## Il consiglio di Nonna Morchella: per il primo dungeon non ancora completato.
func current_hint() -> String:
	var hints: Dictionary = GameData.story()["consigli"]
	# prima la strada principale, poi i dungeon aperti dalle missioni
	for optional in [false, true]:
		for id in available_dungeons():
			var is_optional: bool = GameData.dungeons()[id].has("richiede_missione")
			if not completed.has(id) and is_optional == optional and not Endless.is_endless(GameData.dungeons()[id]):
				return String(hints.get(id, ""))
	# alla fine, il consiglio per il Pozzo delle ife (se c'è) e poi quello di chiusura
	for id in available_dungeons():
		if Endless.is_endless(GameData.dungeons()[id]) and endless_best == 0:
			return String(hints.get(id, hints.get("fine", "")))
	return String(hints.get("fine", ""))


## Vera se la condizione di una battuta o di un momento è soddisfatta:
## "sempre", "inizio", "completato:<dungeon>", "missione:<id consegnata>", "livello:<N>" (livello di Amanita).
## Condizioni di storia, abitanti e missioni. Più condizioni insieme si uniscono con "&".
## ramo:<eroe>:<ramo> = il ramo del Micelio su cui l'eroe ha speso di più (vedi Progression.main_branch);
## legame:<eroe>:<eroe>:<grado> = il filo tra due eroi è cresciuto almeno fin lì (Bonds, da 1 a 3);
## unito:<eroe> = l'eroe è nel gruppo (in squadra o al villaggio); visto:<momento> = quel momento
## della storia è già stato raccontato; non:<condizione> = vera se l'altra è falsa;
## scelta:<id>:<opzione> = in quella scelta (Choices) si è risposto così;
## squadra:<eroe> = l'eroe è tra quelli che partono; stagione:<nome> = la stagione al villaggio;
## ritorno:, esito:, piano: e prima_volta riguardano l'ultima spedizione (VillageNews.trip_condition).
## `picks` = le risposte da
## guardare, se non sono quelle della partita (serve a rileggere le scene).
func condition_met(when: String, picks := choices) -> bool:
	if when.contains("&"):
		for part in when.split("&"):
			if not condition_met(part.strip_edges(), picks):
				return false
		return true
	if when == "sempre" or when == "inizio":
		return true
	if when.begins_with("non:"):
		return not condition_met(when.substr(4), picks)
	if when.begins_with("scelta:"):
		var answer := when.split(":")
		return answer.size() == 3 and String(picks.get(answer[1], "")) == answer[2]
	if when.begins_with("visto:"):
		var id := when.substr(6)
		return story_seen.has(id) and not id in story_pending
	if when.begins_with("unito:"):
		return when.substr(6) in recruited
	if when.begins_with("squadra:"):
		return when.substr(8) in party_ids()
	if when.begins_with("stagione:"):
		return season() == when.substr(9)
	if when.begins_with("ramo:"):
		var bits := when.split(":")
		if bits.size() != 3 or not bits[1] in recruited:
			return false
		var data: Dictionary = GameData.combatants()["heroes"][bits[1]]
		return Progression.main_branch(data, hero_progress(bits[1])) == bits[2]
	if when.begins_with("legame:"):
		var pair := when.split(":")
		return pair.size() == 4 and pair[1] in recruited and pair[2] in recruited and Bonds.grade(bonds, pair[1], pair[2]) >= int(pair[3])
	if when.begins_with("livello:"):
		return int(hero_progress(String(GameData.combatants()["party"][0]))["level"]) >= int(when.substr(8))
	if when.begins_with("completato:"):
		return completed.has(when.substr(11))
	if when.begins_with("missione:"):
		return Missions.delivered(missions, when.substr(9))
	return VillageNews.trip_condition(last_trip, when)


## Gli abitanti presenti al villaggio: quelli di sempre più quelli arrivati con le missioni o con
## la storia, meno chi in questo momento è via (campo "assente").
func present_villagers() -> Array[String]:
	var result: Array[String] = []
	var all := GameData.villagers()
	for id in all:
		if all[id].has("assente") and condition_met(String(all[id]["assente"])):
			continue
		var need = all[id].get("richiede", false)
		if need is String:
			if condition_met(need):
				result.append(String(id))
		elif not need or id in villagers:
			result.append(String(id))
	return result


## La battuta attuale di un abitante: dopo una spedizione prima parla di quella (una volta),
## poi passa alle altre.
func villager_line(id: String) -> String:
	var news := VillageNews.return_line(last_trip, id, condition_met)
	if news != "":
		return news
	var pool := villager_lines(id)
	if pool.is_empty():
		return ""
	var count := int(_talks.get(id, 0))
	_talks[id] = count + 1
	return pool[count % pool.size()]


## Le battute di un abitante adesso valide, dalle più nuove alle più vecchie; i commenti sulla
## squadra e sulla stagione vengono subito dopo la più nuova.
## Se c'è una battuta o un commento nuovo, la prossima chiacchierata ricomincia da lì.
func villager_lines(id: String) -> Array[String]:
	var pool: Array[String] = []
	var newest := 0  # quante frasi ha la voce più nuova
	for b in GameData.villagers()[id]["battute"]:
		if not condition_met(String(b["quando"])):
			continue
		var texts: Array = b["testo"] if b["testo"] is Array else [b["testo"]]
		var fresh: Array[String] = []
		for t in texts:
			fresh.append(String(t))
		newest = fresh.size()
		fresh.append_array(pool)
		pool = fresh
	if pool.is_empty():
		return pool
	var comments := VillageNews.comments(id, condition_met)
	if _last_newest.get(id, "") != pool[0]:
		_last_newest[id] = pool[0]
		_talks[id] = 0
	else:
		for i in comments.size():
			if not comments[i] in _last_comments.get(id, []):
				_talks[id] = newest + i
				break
	_last_comments[id] = comments
	var older := pool.slice(newest)
	pool.resize(newest)
	pool.append_array(comments)
	pool.append_array(older)
	return pool


## Missioni: eventi dal dungeon. Restituiscono i titoli delle missioni appena compiute.
func mission_defeat(enemy_id: String) -> Array[String]:
	return _titles(Missions.on_defeat(missions, enemy_id))


func mission_floor(dungeon: String, floor_number: int) -> Array[String]:
	return _titles(Missions.on_floor(missions, dungeon, floor_number))


func mission_found(id: String) -> void:
	Missions.on_found(missions, id)


## Consegna al Nodo: premio, sblocchi e, se c'è, il momento della storia. Restituisce un messaggio.
func deliver_mission(id: String) -> String:
	var m := Missions.deliver(missions, id)
	if m.is_empty():
		return ""
	var prize: Dictionary = m.get("premio", {})
	ghiande += int(prize.get("ghiande", 0))
	var parts: Array[String] = [Lang.t("+%d ghiande") % int(prize.get("ghiande", 0))]
	for item_id in prize.get("oggetti", {}):
		add_item(item_id, int(prize["oggetti"][item_id]))
		parts.append("%s x%d" % [GameData.items()[item_id]["name"], int(prize["oggetti"][item_id])])
	var unlocks: Dictionary = m.get("sblocca", {})
	if unlocks.has("abitante"):
		villagers.append(String(unlocks["abitante"]))
		parts.append(Lang.t("%s si trasferisce al villaggio") % GameData.villagers()[unlocks["abitante"]]["name"])
	if unlocks.has("dungeon"):
		parts.append(Lang.t("si apre %s") % GameData.dungeons()[unlocks["dungeon"]]["name"])
	check_story()
	return "%s: %s." % [m["titolo"], ", ".join(parts)]


func _titles(ids: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for id in ids:
		result.append(Lang.t("Missione compiuta: %s!") % Missions.by_id(id)["titolo"])
	return result


## Mette in attesa i momenti della storia non ancora visti la cui condizione (quando) e i cui
## requisiti (richiede) sono veri, nell'ordine di storia.json. Si chiama a inizio partita, al
## ritorno da una spedizione e a ogni consegna di missione.
func check_story() -> void:
	Missions.expire(missions, completed)
	for m in GameData.story()["momenti"]:
		if story_seen.has(m["id"]):
			continue
		if not condition_met(String(m["quando"])) or not condition_met(String(m.get("richiede", "sempre"))):
			continue
		story_seen[m["id"]] = true
		story_pending.append(m["id"])
		if m.has("unisce"):
			recruit(String(m["unisce"]))
		if m.has("abitante") and not m["abitante"] in villagers:
			villagers.append(String(m["abitante"]))


func hero_progress(id: String) -> Dictionary:
	if not progress.has(id):
		progress[id] = Progression.new_progress()
	return progress[id]


## Un eroe com'è adesso, a riposo: livello, corpo, Micelio, equipaggiamento e i legami con chi è in squadra.
func hero_combatant(id: String) -> Combatant:
	var c := Combatant.from_data(id, GameData.combatants()["heroes"][id], Combatant.Side.HEROES, hero_progress(id))
	if not in_endless():
		Bonds.apply(bonds, party_ids(), c)
	return c


## La squadra come Combatant, con livelli, punti spesi, PV e linfa attuali.
func build_party() -> Array[Combatant]:
	var data := GameData.combatants()
	var party: Array[Combatant] = []
	for id in party_ids():
		var c := hero_combatant(id)
		if party_status.has(id):
			c.hp = mini(c.max_hp, int(party_status[id]["hp"]))
			c.linfa = mini(c.max_linfa, int(party_status[id]["linfa"]))
		party.append(c)
	return party


## Salva PV e linfa della squadra dopo una battaglia vinta. Chi è a terra si rialza con 1 PV;
## tutti riprendono un po' di linfa (recupero.linfa_dopo_battaglia in combatants.json).
func store_party(party: Array, after_battle: bool = true) -> void:
	var bonus := int(current_dungeon().get("recupero", GameData.combatants().get("recupero", {})).get("linfa_dopo_battaglia", 0)) if after_battle else 0
	for c in party:
		party_status[c.id] = {"hp": maxi(1, c.hp), "linfa": mini(c.max_linfa, c.linfa + bonus)}


## Le abilità imparate da ogni eroe in squadra (per le abilità di esplorazione).
func learned_by_hero() -> Dictionary:
	var result := {}
	for id in party_ids():
		var data: Dictionary = GameData.combatants()["heroes"][id]
		result[id] = Progression.learned(data, hero_progress(id))
	return result


## Scendendo di piano la squadra riprende fiato: una parte di PV e linfa massimi.
func rest_between_floors() -> void:
	# il pozzo ha il suo recupero (si va da soli)
	var rest: Dictionary = current_dungeon().get("recupero", GameData.combatants().get("recupero", {}))
	for c in build_party():
		var hp := mini(c.max_hp, c.hp + int(c.max_hp * float(rest.get("pv_nuovo_piano", 0.0))))
		var linfa := mini(c.max_linfa, c.linfa + int(c.max_linfa * float(rest.get("linfa_nuovo_piano", 0.0))))
		party_status[c.id] = {"hp": hp, "linfa": linfa}


## Ricompense per `foes` nemici battuti. Restituisce i messaggi di chi sale di livello e dei
## legami che si stringono.
func reward(xp: int, acorns: int, foes := 1) -> Array[String]:
	ghiande += acorns
	expedition_ghiande += acorns
	var messages: Array[String] = []
	var data := GameData.combatants()
	var grown := {}  # livello raggiunto -> nomi
	for id in recruited:
		var hero: Dictionary = data["heroes"][id]
		var progress := hero_progress(id)
		# chi è rimasto al villaggio impara lo stesso qualcosa dai racconti: metà esperienza
		var training := not Upgrades.effect(upgrades, "allenamento").is_empty()
		var share := xp if id in party_ids() or training else xp / 2
		if Progression.add_xp(progress, share) == 0:
			continue
		var level := int(progress["level"])
		grown[level] = grown.get(level, []) + [String(hero["name"])]
	# chi arriva allo stesso livello sta nella stessa riga; quanti punti ha lo dice la squadra
	for level in grown:
		messages.append(Lang.t("Livello %d: %s! Ci sono Nutrienti e punti Micelio da spendere (%s).") % [level, ", ".join(PackedStringArray(grown[level])), _party_key()])
	if not in_endless():
		for risen in Bonds.grow(bonds, party_ids(), foes):
			var a: String = data["heroes"][risen[0]]["name"]
			var b: String = data["heroes"][risen[1]]["name"]
			messages.append(Lang.t(BOND_NEWS[int(risen[2]) - 1]) % [a, b])
	return messages


## Cosa si legge quando un legame sale di grado.
const BOND_NEWS := ["Tra %s e %s è spuntato un filo.", "Il filo tra %s e %s si fa treccia.", "%s e %s: ormai i loro fili sono un intreccio solo."]


## A che punto è la crescita della squadra, per il tutorial (Tutorial.fire): cosa c'è da spendere e
## cosa il giocatore ha già fatto da solo.
func growth_flags() -> Dictionary:
	var flags := {}
	var ids := party_ids()
	for id in recruited:
		var data: Dictionary = GameData.combatants()["heroes"][id]
		var progress := hero_progress(id)
		if not (progress.get("bonus", {}) as Dictionary).is_empty():
			flags["ha_nutrito"] = true
		if not (progress.get("micelio", []) as Array).is_empty():
			flags["ha_nodo"] = true
		if id in ids:
			if Progression.can_feed(progress):
				flags["nutrienti"] = true
			if Progression.can_grow_node(data, progress):
				flags["punto_micelio"] = true
	for a in ids:
		for b in ids:
			if a != b and Bonds.grade(bonds, a, b) >= 1:
				flags["legame"] = true
				if Bonds.grade(bonds, a, b) >= 2:
					flags["legame_stretto"] = true
	return flags


## Il tasto che apre la squadra, per i messaggi (nei test Options non c'è).
func _party_key() -> String:
	var options := get_node_or_null("/root/Options") if is_inside_tree() else null
	return String(options.key("squadra")) if options != null else "Tab"


func add_item(item_id: String, amount: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount


## Le migliorie che Mastro Coprino sa costruire adesso: alcune gli vengono in mente solo quando
## serve (campo "quando", come le condizioni della storia).
func available_upgrades() -> Array:
	return Upgrades.all().filter(func(u: Dictionary) -> bool: return condition_met(String(u.get("quando", "sempre"))))


## Le battute prima di un guardiano: tutte la prima volta, poi solo l'ultima del guardiano
## (per non rileggere tutto a ogni tentativo). Segna la scena come vista.
func boss_scene_lines(guardian: Dictionary) -> Array:
	var lines: Array = guardian.get("dialogo", [])
	var id := String(guardian.get("nemico", ""))
	if lines.is_empty():
		return []
	if boss_scenes.has(id):
		var boss_name := String(GameData.combatants()["enemies"][id]["name"])
		for i in range(lines.size() - 1, -1, -1):
			if String(lines[i][0]) == boss_name:
				return [lines[i]]
		return [lines[lines.size() - 1]]
	boss_scenes[id] = true
	return lines


## Le battute dopo aver battuto un guardiano: solo la prima volta ([] poi, o se non ne ha).
func boss_farewell(guardian: Dictionary) -> Array:
	if not boss_will_speak(guardian):
		return []
	boss_farewells[String(guardian["nemico"])] = true
	return guardian["dialogo_dopo"]


func boss_will_speak(guardian: Dictionary) -> bool:
	return not in_endless() and not boss_farewells.has(String(guardian.get("nemico", ""))) and not (guardian.get("dialogo_dopo", []) as Array).is_empty()


## In che stagione è il villaggio: autunno per tutta la prima parte, inverno dopo la Cima del
## faggio, primavera quando il germoglio è libero dai lacci.
func season() -> String:
	if completed.has("lacci"):
		return "primavera"
	return "inverno" if completed.has("faggio") else "autunno"


## Quanto è cresciuto il germoglio della Quercia al villaggio: 0 = non c'è, 1 = una fogliolina,
## 2 = stretto dai lacci, 3 = libero.
func sprout_stage() -> int:
	if completed.has("lacci"):
		return 3
	if not completed.has("conca"):
		return 0
	return 2 if condition_met("visto:ninnananna") else 1


## Ambra che lascia un guardiano la prima volta, se non ha un suo valore.
const GUARDIAN_AMBER := 2
## Fonte di rugiada nei dungeon: la squadra recupera parte dei PV e della linfa.
const SPRING_HP := 0.4
const SPRING_LINFA := 0.5


## Un pezzo di equipaggiamento in più (comprato o lasciato da un guardiano).
func add_gear(id: String) -> void:
	gear[id] = int(gear.get(id, 0)) + 1


## La prima volta che si batte un guardiano lascia un po' d'ambra (`ambra` del guardiano, di base 2).
## Restituisce quanta ne ha lasciata (0 se era già stato battuto, o nel Pozzo).
func guardian_amber(guardian: Dictionary) -> int:
	var id := String(guardian.get("nemico", ""))
	if in_endless() or id == "" or guardians_beaten.has(id):
		return 0
	guardians_beaten[id] = true
	var amount := int(guardian.get("ambra", GUARDIAN_AMBER))
	ambra += amount
	return amount


## Costruisce una miglioria se si può (ghiande e ambra bastano). Vero se è fatta.
func build_upgrade(id: String) -> bool:
	if not available_upgrades().any(func(u: Dictionary) -> bool: return u["id"] == id):
		return false
	if Upgrades.blocker(upgrades, id, ghiande, ambra) != "":
		return false
	var cost: Dictionary = Upgrades.info(id)["costo"]
	ghiande -= int(cost.get("ghiande", 0))
	ambra -= int(cost.get("ambra", 0))
	upgrades[id] = true
	return true


## Il pezzo che un guardiano lascia la prima volta che cade ("" se l'ha già lasciato o non ne ha).
## Si tiene anche se la spedizione va male: l'equipaggiamento non sta nello zaino.
func guardian_gear(enemy_id: String) -> String:
	if in_endless():
		return ""
	var id := Equipment.guardian_drop(enemy_id)
	if id == "" or gear.has(id):
		return ""
	add_gear(id)
	return id


func drink_spring() -> void:
	for c in build_party():
		var hp := mini(c.max_hp, c.hp + int(c.max_hp * SPRING_HP))
		var linfa := mini(c.max_linfa, c.linfa + int(c.max_linfa * SPRING_LINFA))
		party_status[c.id] = {"hp": maxi(1, hp), "linfa": linfa}
