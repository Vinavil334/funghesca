# Funghesca

RPG pixel art a tema funghi e sottobosco: un villaggio sicuro, spedizioni in dungeon generati a piani, combattimento a turni, statistiche e abilità da far crescere.

![Il villaggio](docs/img/anteprima-villaggio.gif)

![Anteprima della spedizione nel dungeon](docs/img/anteprima-dungeon.gif)

## Stato

Prototipo giocabile con una storia dall'inizio alla fine (canovaccio in [docs/storia.md](docs/storia.md)): sette dungeon in quattro atti e due intermezzi con il villaggio rivale di Poggio Dorato (più la Grotta delle lucciole, facoltativa e buia), cinque eroi di cui tre in squadra, momenti dei rapporti tra i personaggi, abilità usabili anche sulla mappa, Nonna Morchella che racconta, missioni dal Nodo del Micelio, abitanti del villaggio. Ogni fungo ha una sagoma sua. Villaggio con bottega e anello delle fate per spendere i Nutrienti, spedizioni con i compagni al seguito, mini-boss e boss con seconda fase, ghiande, livelli e un corpo in tre parti da nutrire, un Micelio di fili che si intrecciano per ogni eroe, legami tra compagni, nemici che crescono di piano in piano, piani generati, vista ravvicinata con tile da 24px, funghetto che cammina in 4 direzioni, stanze che si rivelano, minimappa del piano esplorato, nemici che ti inseguono, battaglie a turni con linea di iniziativa, abilità, stati, Spore di squadra e zaino. Grafica segnaposto.

![Battaglia](docs/img/battaglia.png)

![I funghi, ognuno con la sua sagoma](docs/img/funghi.png)

![La squadra rivale di Poggio Dorato](docs/img/rivali.png)

![Le missioni al Nodo del Micelio](docs/img/missioni.png)

## Avvio

1. Installa [Godot 4.6](https://godotengine.org/download/) (versione standard, non .NET).
2. Apri la cartella del progetto da Godot, oppure `godot --path .`.
3. Dal titolo: Continua, Carica partita o Nuova partita (tre slot; la partita si salva da sola al villaggio). In Opzioni (anche dalla pausa) lingua (italiano o inglese), velocità del testo, volume, schermo intero e tasti da cambiare. F11 o Alt+Invio per lo schermo intero, Esc per la pausa. Al villaggio: frecce o WASD per muoverti, Invio (o Spazio, o E) guardando una persona o un edificio per parlare o entrare (Bottega, Anello delle fate dove scegliere la squadra con T, spendere i Nutrienti, scegliere le 4 abilità e indossare copricapo, amuleto e radici (dalla Bottega o lasciati dai guardiani), con Q/E per l'eroe e sinistra/destra per la colonna, M per il Micelio delle abilità dove si sbloccano le abilità nuove con i punti Micelio, tana delle spedizioni dove scegliere il dungeon). Al Nodo del Micelio si accettano e consegnano le missioni. Invio anche per le battute dei dialoghi, Maiusc per correre, I per lo zaino, Tab per la squadra (statistiche e abilità; M apre il Micelio anche in spedizione). Nel dungeon: M per la mappa grande, F per le abilità di esplorazione (Odore di tartufo trova gli scrigni nascosti, Riflesso dorato le stanze segrete, la Brace brucia le radici secche), I per lo zaino (il Seme di ritorno riporta al villaggio), Tab per la squadra. J apre il diario (missioni, storia, bestiario). Tutti i comandi sono anche nel menu di pausa (Esc). Si gioca anche col controller (A conferma, B indietro, X zaino, Y squadra, Start pausa). La scala porta al piano successivo.
4. In battaglia: su/giù per scegliere l'azione, Invio o Spazio per confermare, sinistra/destra per il bersaglio, Esc per tornare indietro.

Test: `godot --headless --path . --script res://tests/run_tests.gd`

## Crediti

Il font del testo, Sottobosco, è disegnato per il gioco (`tools/make_font.py`). Altri font, con licenza SIL Open Font License (testi in `art/fonts`): [Fredoka](https://github.com/hafontia/Fredoka-One) (The Fredoka Project Authors), [Jersey 10](https://github.com/scfried/soft-type-jersey) (The Soft Type Project Authors). Tutto il resto (grafica, personaggi, storia) è originale del progetto.

## Documenti

- [Design](docs/design.md)
- [Storia (canovaccio)](docs/storia.md)
- [Palette](art/palette/funghesca.png): 32 colori, derivata da Libresca · Sottobosco
- [Istruzioni per Claude](CLAUDE.md)
