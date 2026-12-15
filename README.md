# Funghesca

RPG pixel art a tema funghi e sottobosco: un villaggio sicuro, spedizioni in dungeon generati a piani, combattimento a turni, statistiche e abilità da far crescere.

![Prototipo della mappa del dungeon](docs/img/prototipo-dungeon.png)

## Stato

Prototipo iniziale: generazione dei piani del dungeon e movimento a caselle con grafica provvisoria.

## Avvio

1. Installa [Godot 4.6](https://godotengine.org/download/) (versione standard, non .NET).
2. Apri la cartella del progetto da Godot, oppure `godot --path .`.
3. Frecce per muoverti, R per un nuovo piano, la scala porta al piano successivo.

Test: `godot --headless --path . --script res://tests/run_tests.gd`

## Documenti

- [Design](docs/design.md)
- [Palette](art/palette/funghesca.png): 32 colori, derivata da Libresca · Sottobosco
- [Istruzioni per Claude](CLAUDE.md)
