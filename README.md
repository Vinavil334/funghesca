# Funghesca

RPG pixel art a tema funghi e sottobosco: un villaggio sicuro, spedizioni in dungeon generati a piani, combattimento a turni, statistiche e abilità da far crescere.

![Il villaggio](docs/img/anteprima-villaggio.gif)

![Anteprima della spedizione nel dungeon](docs/img/anteprima-dungeon.gif)

## Stato

Prototipo giocabile: villaggio con bottega e anello delle fate per spendere i Nutrienti, spedizione di 5 piani con Porcino al seguito, mini-boss e boss con seconda fase, ghiande, livelli con abilità da imparare e scegliere, nemici che crescono di piano in piano, piani generati, vista ravvicinata con tile da 24px, funghetto che cammina in 4 direzioni, stanze che si rivelano, minimappa del piano esplorato, nemici che ti inseguono, battaglie a turni con linea di iniziativa, abilità, stati, Spore di squadra e zaino. Grafica segnaposto.

![Battaglia](docs/img/battaglia.png)

## Avvio

1. Installa [Godot 4.6](https://godotengine.org/download/) (versione standard, non .NET).
2. Apri la cartella del progetto da Godot, oppure `godot --path .`.
3. Si parte nel villaggio: frecce o WASD per muoverti, camminando su un luogo si apre il suo pannello (Bottega, Anello delle fate dove spendere i Nutrienti e scegliere le 4 abilità con Q/E per l'eroe e sinistra/destra per la colonna, tana di partenza), I o Tab per lo zaino. Nel dungeon: M per la mappa grande, I o Tab per lo zaino (il Seme di ritorno riporta al villaggio). La scala porta al piano successivo.
4. In battaglia: su/giù per scegliere l'azione, Invio o Spazio per confermare, sinistra/destra per il bersaglio, Esc per tornare indietro.

Test: `godot --headless --path . --script res://tests/run_tests.gd`

## Documenti

- [Design](docs/design.md)
- [Palette](art/palette/funghesca.png): 32 colori, derivata da Libresca · Sottobosco
- [Istruzioni per Claude](CLAUDE.md)
