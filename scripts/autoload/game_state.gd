extends Node
## Stato che sopravvive tra villaggio e spedizioni nei dungeon.
## Per ora tiene solo il minimo per il prototipo della mappa.

## Seme della spedizione in corso: stesso seme, stessi piani (utile per i test e i bug).
var expedition_seed: int = 0
## Piano corrente della spedizione, da 1.
var floor_number: int = 1


func start_expedition(seed_value: int = -1) -> void:
	expedition_seed = seed_value if seed_value >= 0 else randi()
	floor_number = 1


func floor_seed() -> int:
	## Un seme diverso per ogni piano, derivato da quello della spedizione.
	return hash([expedition_seed, floor_number])
