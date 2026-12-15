extends Node
## Stato che sopravvive tra villaggio, spedizioni e battaglie.

## Seme della spedizione in corso: stesso seme, stessi piani (utile per i test e i bug).
var expedition_seed: int = 0
## Piano corrente della spedizione, da 1.
var floor_number: int = 1
## Esperienza accumulata dalla squadra (i livelli arriveranno dopo).
var xp: int = 0
## Punti vita e linfa della squadra tra una battaglia e l'altra: id -> {hp, linfa}.
## Vuoto = squadra in piena forma.
var party_status: Dictionary = {}
## Zaino della squadra: id oggetto -> quantità.
var inventory: Dictionary = {}
## Contatore delle battaglie, per dare a ognuna un seme diverso ma riproducibile.
var battles_fought: int = 0


func start_expedition(seed_value: int = -1) -> void:
	expedition_seed = seed_value if seed_value >= 0 else randi()
	floor_number = 1
	party_status.clear()
	battles_fought = 0
	inventory = GameData.combatants().get("starting_inventory", {}).duplicate()


func floor_seed() -> int:
	## Un seme diverso per ogni piano, derivato da quello della spedizione.
	return hash([expedition_seed, floor_number])


func next_battle_seed() -> int:
	battles_fought += 1
	return hash([expedition_seed, "battaglia", battles_fought])


func party_ids() -> Array:
	return GameData.combatants()["party"]


## La squadra come Combatant, con i PV e la linfa attuali.
func build_party() -> Array[Combatant]:
	var data := GameData.combatants()
	var party: Array[Combatant] = []
	for id in party_ids():
		var c := Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES)
		if party_status.has(id):
			c.hp = party_status[id]["hp"]
			c.linfa = party_status[id]["linfa"]
		party.append(c)
	return party


## Salva PV e linfa della squadra. Chi è a terra si rialza con 1 PV.
func store_party(party: Array) -> void:
	for c in party:
		party_status[c.id] = {"hp": maxi(1, c.hp), "linfa": c.linfa}


func add_item(item_id: String, amount: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount
