# Funghesca

RPG pixel art a tema funghi e sottobosco: un villaggio sicuro, spedizioni in dungeon generati a piani, combattimento a turni, statistiche e abilità da far crescere.

![Il villaggio](docs/img/anteprima-villaggio.gif)

![Anteprima della spedizione nel dungeon](docs/img/anteprima-dungeon.gif)

## Stato

Prototipo giocabile con una storia dall'inizio alla fine (canovaccio in [docs/storia.md](docs/storia.md)): sette dungeon in quattro atti e due intermezzi con il villaggio rivale di Poggio Dorato (più la Grotta delle lucciole, facoltativa e buia), cinque eroi di cui tre in squadra, momenti dei rapporti tra i personaggi, abilità usabili anche sulla mappa, Nonna Morchella che racconta, missioni dal Nodo del Micelio, abitanti del villaggio. Ogni fungo ha una sagoma sua. Villaggio con bottega e anello delle fate per spendere i Nutrienti, spedizioni con i compagni al seguito, mini-boss e boss con seconda fase, ghiande, livelli con abilità da imparare e scegliere, nemici che crescono di piano in piano, piani generati, vista ravvicinata con tile da 24px, funghetto che cammina in 4 direzioni, stanze che si rivelano, minimappa del piano esplorato, nemici che ti inseguono, battaglie a turni con linea di iniziativa, abilità, stati, Spore di squadra e zaino. Grafica segnaposto.

![Battaglia](docs/img/battaglia.png)

![I funghi, ognuno con la sua sagoma](docs/img/funghi.png)

![La squadra rivale di Poggio Dorato](docs/img/rivali.png)

![Le missioni al Nodo del Micelio](docs/img/missioni.png)

## Avvio

1. Installa [Godot 4.6](https://godotengine.org/download/) (versione standard, non .NET).
2. Apri la cartella del progetto da Godot, oppure `godot --path .`.
3. Si parte nel villaggio: frecce o WASD per muoverti, camminando su un luogo si apre il suo pannello (Bottega, Anello delle fate dove scegliere la squadra con T, spendere i Nutrienti e scegliere le 4 abilità, con Q/E per l'eroe e sinistra/destra per la colonna, tana delle spedizioni dove scegliere il dungeon). Al Nodo del Micelio si accettano e consegnano le missioni. Si parla con Nonna Morchella e con gli abitanti camminandoci addosso, Invio per le battute, I o Tab per lo zaino. Nel dungeon: M per la mappa grande, F per le abilità di esplorazione, I o Tab per lo zaino (il Seme di ritorno riporta al villaggio). La scala porta al piano successivo.
4. In battaglia: su/giù per scegliere l'azione, Invio o Spazio per confermare, sinistra/destra per il bersaglio, Esc per tornare indietro.

Test: `godot --headless --path . --script res://tests/run_tests.gd`

## Crediti

Font pixel con licenza SIL Open Font License (testi in `art/fonts`): [Jersey 10 e Jersey 15](https://github.com/scfried/soft-type-jersey) (The Soft Type Project Authors), [Pixelify Sans](https://github.com/eifetx/Pixelify-Sans) (The Pixelify Sans Project Authors). Tutto il resto (grafica, personaggi, storia) è originale del progetto.

## Documenti

- [Design](docs/design.md)
- [Storia (canovaccio)](docs/storia.md)
- [Palette](art/palette/funghesca.png): 32 colori, derivata da Libresca · Sottobosco
- [Istruzioni per Claude](CLAUDE.md)
