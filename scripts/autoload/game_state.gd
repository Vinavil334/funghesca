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


func new_game() -> void:
	var data := GameData.combatants()
	started = true
	inventory = data.get("starting_inventory", {}).duplicate()
	ghiande = int(data.get("starting_ghiande", 0))
	progress.clear()
	for id in party_ids():
		progress[id] = Progression.new_progress()
	party_status.clear()


func ensure_started() -> void:
	if not started:
		new_game()


func start_expedition(seed_value: int = -1, dungeon: String = "lettiera") -> void:
	ensure_started()
	dungeon_id = dungeon
	expedition_seed = seed_value if seed_value >= 0 else randi()
	floor_number = 1
	party_status.clear()
	battles_fought = 0
	expedition_ghiande = 0


## Fine della spedizione: "completata", "fuga" o "sconfitta".
func end_expedition(how: String) -> void:
	var dungeon := current_dungeon()
	match how:
		"completata":
			var prize := int(dungeon.get("premio", 0))
			ghiande += prize
			return_message = "%s completata! Premio: %d ghiande." % [dungeon["name"], prize]
		"fuga":
			return_message = "Siete tornati al villaggio con tutto lo zaino."
		_:
			var lost := expedition_ghiande / 2
			ghiande -= lost
			var lost_items := 0
			for id in inventory.keys():
				var half := int(inventory[id]) / 2
				inventory[id] = int(inventory[id]) - half
				lost_items += half
				if inventory[id] <= 0:
					inventory.erase(id)
			return_message = "La squadra si è ritirata: perse %d ghiande e %d oggetti." % [lost, lost_items]
	party_status.clear()


func current_dungeon() -> Dictionary:
	return GameData.dungeons()[dungeon_id]


func is_last_floor() -> bool:
	return floor_number >= int(current_dungeon()["piani"])


func floor_seed() -> int:
	## Un seme diverso per ogni piano, derivato da quello della spedizione.
	return hash([expedition_seed, floor_number])


func next_battle_seed() -> int:
	battles_fought += 1
	return hash([expedition_seed, "battaglia", battles_fought])


func party_ids() -> Array:
	return GameData.combatants()["party"]


func hero_progress(id: String) -> Dictionary:
	if not progress.has(id):
		progress[id] = Progression.new_progress()
	return progress[id]


## La squadra come Combatant, con livelli, punti spesi, PV e linfa attuali.
func build_party() -> Array[Combatant]:
	var data := GameData.combatants()
	var party: Array[Combatant] = []
	for id in party_ids():
		var c := Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES, hero_progress(id))
		if party_status.has(id):
			c.hp = mini(c.max_hp, int(party_status[id]["hp"]))
			c.linfa = mini(c.max_linfa, int(party_status[id]["linfa"]))
		party.append(c)
	return party


## Salva PV e linfa della squadra dopo una battaglia vinta. Chi è a terra si rialza con 1 PV;
## tutti riprendono un po' di linfa (recupero.linfa_dopo_battaglia in combatants.json).
func store_party(party: Array) -> void:
	var bonus := int(GameData.combatants().get("recupero", {}).get("linfa_dopo_battaglia", 0))
	for c in party:
		party_status[c.id] = {"hp": maxi(1, c.hp), "linfa": mini(c.max_linfa, c.linfa + bonus)}


## Scendendo di piano la squadra riprende fiato: una parte di PV e linfa massimi.
func rest_between_floors() -> void:
	var rest: Dictionary = GameData.combatants().get("recupero", {})
	for c in build_party():
		var hp := mini(c.max_hp, c.hp + int(c.max_hp * float(rest.get("pv_nuovo_piano", 0.0))))
		var linfa := mini(c.max_linfa, c.linfa + int(c.max_linfa * float(rest.get("linfa_nuovo_piano", 0.0))))
		party_status[c.id] = {"hp": hp, "linfa": linfa}


## Ricompense di una battaglia vinta. Restituisce i messaggi di salita di livello
## e delle abilità imparate (che entrano in battaglia da sole se c'è posto).
func reward(xp: int, acorns: int) -> Array[String]:
	ghiande += acorns
	expedition_ghiande += acorns
	var messages: Array[String] = []
	var data := GameData.combatants()
	var actions := GameData.actions()
	for id in party_ids():
		var hero: Dictionary = data["heroes"][id]
		var progress := hero_progress(id)
		var before := int(progress["level"])
		if Progression.add_xp(progress, xp) == 0:
			continue
		messages.append("%s sale al livello %d!" % [hero["name"], progress["level"]])
		var learned := Progression.newly_learned(hero, before, int(progress["level"]))
		Progression.auto_equip(hero, progress, learned)
		for a in learned:
			messages.append("%s impara %s!" % [hero["name"], actions[a]["name"]])
	return messages


func add_item(item_id: String, amount: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount
