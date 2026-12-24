# Funghesca · documento di design

Versione di lavoro. Il documento condiviso con le decisioni è "Funghesca · Basi del gioco"; questo file è la copia nel repository, da tenere allineata quando una decisione cambia.

## In una riga

RPG pixel art a tema funghi: si vive in un villaggio sicuro nel sottobosco e si parte per spedizioni in dungeon generati a piani, combattendo a turni e facendo crescere statistiche e abilità.

## Decisioni prese

| Tema | Decisione |
| --- | --- |
| Motore | Godot 4.6, GDScript, renderer Compatibility |
| Risoluzione | 640×360, tile 24px, telecamera ravvicinata (zoom 2×), scala intera |
| Struttura | Villaggio sicuro + dungeon a piani generati proceduralmente |
| Combattimento | A turni dentro l'esplorazione, sulla mappa (la schermata di battaglia separata resta come opzione) |
| Progressione | Un corpo in tre parti (cappello, gambo, radici) che cresce coi Nutrienti + un Micelio che si intreccia + i legami tra compagni + equipaggiamento sulle stesse tre parti |
| Palette | 32 colori, `art/palette/funghesca.hex` (23 da Libresca · Sottobosco, 9 aggiunti) |
| Piattaforme | PC (Windows, macOS, Linux), Steam e Steam Deck tramite GodotSteam |

## Il ciclo di gioco

1. **Villaggio.** Ci si prepara: si comprano oggetti, si sistemano statistiche e abilità, si scelgono richieste dalla bacheca e la squadra.
2. **Spedizione.** Si sceglie un dungeon e si scende piano dopo piano. Ogni piano è generato: stanze, corridoi, nemici, oggetti, una scala verso il basso.
3. **Ritorno.** Si torna con il bottino in tre modi: arrivando in fondo, usando un oggetto di fuga, oppure venendo sconfitti.
4. **Crescita.** Esperienza, oggetti e ghiande trasformano il villaggio e la squadra, e aprono dungeon nuovi.

## Il villaggio (zona sicura)

Il villaggio sorge attorno a un anello delle fate in una radura. Niente combattimenti, niente generazione: è una mappa disegnata a mano che cresce con il gioco.

| Luogo | A cosa serve |
| --- | --- |
| Anello delle fate | Ridistribuire Nutrienti e nodi del Micelio, cambiare la squadra |
| Bottega | Comprare e vendere consumabili e semi, con le ghiande |
| Dispensa | Una scorta di rugiada e linfa a ogni partenza (miglioria di Mastro Coprino) |
| Nodo del Micelio | Le missioni: chi ha bisogno d'aiuto lascia un messaggio nella rete (salvare qualcuno, recuperare un oggetto, raggiungere un piano, sconfiggere nemici) |
| Maestro del Micelio | Sblocca i nodi dell'albero del Micelio con le Spore rare |
| Serra | Coltiva i Simbionti (muschi, licheni, insetti) da equipaggiare |

Valute: **ghiande** per comprare, **Spore rare** per le abilità. Le Spore normali restano la risorsa di gruppo in combattimento.

**Implementato (prototipo).** La Radura dell'Anello (`data/village.json`, 50×34 caselle, su due strati: oggetti e terreno). Rifatta a dicembre 2026 perché era un grande spazio aperto: ora è un villaggio raccolto dentro il bosco. A nord la via del mercato con la Bottega e il Nodo del Micelio; siepi la separano dalla radura dell'Anello, una piazzetta lastricata tonda con Nonna Morchella accanto; ai lati vicoli tra macchie d'alberi, case con l'orto recintato (`f` staccionata, `g` orto); a sud la strada delle case e la tana delle spedizioni tra due boschetti. Fuori, a sud-ovest oltre un varco nella siepe, il laghetto (`w`, riva tonda disegnata a cerchi).

**Inizio della partita.** Si comincia al laghetto (`I`), con una battuta di Porcino. Passando il cancello (`x`) Mazza di tamburo lascia il suo posto e viene incontro: fa il giro della Bottega, del Nodo, della tana e dell'Anello (campo `giro` di `village.json`: guida, battute, tappe), poi torna alla tana e Nonna Morchella racconta l'inizio. La squadra parte un paio di passi dopo la guida e cammina alla sua stessa velocità (`Village.SCENE_STEP`); nelle scene nessuno calpesta l'Anello delle fate (`Village._path_to` gli gira intorno). `GameState.tour_done` (si salva; i salvataggi vecchi lo hanno già fatto).

**Scene.** Chi parla sta su una fila, girato verso lo schermo; la squadra si mette due file più giù, fianco a fianco e di schiena, come se la scena si guardasse da dietro (`VillageScenes._stage_cells`). Nessuno sull'Anello o sotto i cartelli. Sale sul palco chiunque abbia una battuta: gli ospiti dalla strada, gli abitanti lasciando il loro posto (e poi ci tornano), gli eroi in panchina (`_scene_cast`). Se non c'è posto per tutti, gli ultimi parlano da dove sono. Chi se ne va gira attorno alla squadra, e la scena dopo lo aspetta.

Tre aiuti nel campo `scena` dei momenti: `stacco` (lo schermo si fa buio, "La mattina dopo", e al villaggio è quell'ora: `SceneCard`), da mettere quando tra due scene di fila passa una notte; `guarda` (in quelle battute la telecamera va sul germoglio, che dal posto di Nonna Morchella non si vede); `escono` (da quale battuta un ospite se ne va). Il momento con `finale` si racconta sempre per ultimo, anche se nello stesso ritorno ci sono scene piccole.

Per rivedere tutta la storia a schermo c'è `tools/story_tour.gd`: un'istantanea per battuta e un resoconto di chi parla senza vedersi o sta sopra un altro. Dopo aver toccato scene o testi va rifatto, con `risposta=0`, `1` e `2`.

Si cammina con la squadra al seguito e si interagisce con **Invio** (o Spazio, o E) guardando una persona o un edificio, o stando su una casella speciale: sopra la testa compare cosa succederà ("parla", "entra in Bottega", "parti"). La Bottega vende gli oggetti per ghiande (prezzi in `data/items.json`; un oggetto con `richiede_missione` compare solo dopo quella missione, come il Pane di ghianda). All'Anello delle fate si spendono i Nutrienti, si scelgono le abilità e la squadra. La tana di partenza porta ai dungeon aperti. Il Nodo del Micelio tiene le missioni. Case-fungo e abitanti danno vita alla radura. Dispensa e Serra non ci sono ancora (la Serra dei Simbionti è stata sostituita dall'equipaggiamento).

**Il villaggio vive** (`VillageLayer`). L'ora del giorno (`GameState.day_time`, da 0 a 1, si salva) scorre piano mentre si sta al villaggio (un giorno ogni 8 minuti) e fa un salto a ogni spedizione: giorno, tramonto con la luce ambra, notte con il velo blu scuro, le finestre delle case e della Bottega accese, l'Anello e il Nodo che brillano e tante lucciole, poi l'alba. La notte è blu di luna, non nera (velo `STAGNO_NOTTE` 0,36 e poco buio): le luci (finestre, Bottega, Nodo, Anello, lucciole e una lanterna attorno alla squadra) si sommano ai colori con fusione additiva, così illuminano davvero. Dai comignoli esce il fumo, cadono foglie, gli abitanti si guardano intorno e ogni tanto fanno un saltello; di notte molti sonnecchiano (con le zeta). Nelle scene, sopra chi parla compare un fumettino con il segno della sua espressione (anche prima dei guardiani, in `EnemyLayer`). Nelle scene nessuno si mette sull'Anello o sopra un cartello, e chi arriva si dispone sulla stessa fila di chi parla, mai subito sopra o sotto un altro (`_free_spots_near`, `_scene_clutter`).

**Abitanti** (`data/abitanti.json`). Ognuno ha un posto nella mappa (una lettera in `village.json`) e battute legate ai progressi: si usa l'ultima la cui condizione è vera (`sempre`, `completato:<dungeon>`, `missione:<id>`). Si parla guardandoli e premendo Invio. Dall'inizio: Zia Vescia (bottega), Gallinaccio (custode del Nodo), Mazza di tamburo (guardia della tana). Arrivano con le missioni: Prataiolo e Chiodinetto.

**Il villaggio reagisce** (`VillageNews`, `data/reazioni.json`). Il gioco ricorda l'ultima spedizione (`GameState.last_trip`, si salva): dungeon, com'è finita, fin dove si è arrivati, se era la prima volta. Gli abitanti ne parlano in tre modi. I **saluti**: passando entro tre caselle, chi è sveglio si gira e dice una riga in un fumetto, senza fermare il gioco; uno a testa e al massimo quattro per spedizione, e a volte un eroe della squadra risponde. Il **ritorno**: la prima volta che gli si parla dopo una spedizione commentano com'è andata (una fuga, una sconfitta, il Pozzo, un dungeon rifatto), una volta sola; anche Nonna Morchella, prima del suo consiglio. Quando un dungeon si completa per la prima volta parlano invece le battute `completato:` di `abitanti.json`. I **commenti**: su chi è in squadra, su chi resta a casa e sul freddo che si avvicina, dalla Torbiera fino alla Cima del faggio (segni piccoli: la neve deve restare una sorpresa). Si mescolano alle altre battute e, quando la squadra cambia, passano davanti. Dopo una sconfitta nessuno rimprovera.

**Le stagioni** (`GameState.season()`). Il gioco comincia in autunno; battuta la Cima del faggio arriva l'inverno (prato e cespugli innevati, tetti bianchi, neve che cade, laghetto gelato), dopo i Lacci neri la primavera (petali, fiori). Nella radura cresce il **germoglio** (`sprout_stage()`: la fogliolina dopo la Conca, stretta dai lacci durante la ninnananna, tre foglie dopo Armilla). I fogli della grafica invernale sono i `*_neve.png`, da `tools/season_sprites.py`.

### Le migliorie di Mastro Coprino

Tra una spedizione e l'altra il villaggio cresce, e si vede. **Mastro Coprino** (un coprino: cappello alto, bianco e sfrangiato, con l'orlo che si scioglie in inchiostro e gocciola) arriva alla radura dopo la Lettiera e si mette accanto alla Bottega. Parlandogli si aprono i suoi progetti (`VillagePanel`, pagina `cantiere`): sette migliorie da pagare in **ghiande** e **ambra**, una volta sola, ognuna con un effetto per sempre e un pezzo nuovo nella mappa (logica in `Upgrades`, `scripts/village/upgrades.gd`; dati in `data/migliorie.json`; grafica in `art/village/migliorie.png` da `tools/make_art.py`). Appena finita, la miglioria compare con una nuvola di trucioli e Coprino dice due parole.

| Miglioria | Costo | Effetto | Nella mappa |
| --- | --- | --- | --- |
| Dispensa di ghiande | 80 gh., 4 ambra | ogni spedizione parte con una rugiada e una linfa dolce in più (non nel Pozzo) | un ceppo con lo sportello e i sacchi, accanto a Coprino a sinistra della Bottega |
| Lanterne di lucciole | 80 gh., 4 ambra | sui piani bui (Grotta, nebbia di spore) si vede a 3 passi invece di 2 | sei pali con la lanterna lungo i sentieri, accesi di notte |
| Bancone di Zia Vescia | 150 gh., 6 ambra | la Bottega costa il 15% in meno | il bancone con la tettoia di foglie accanto alla Bottega |
| Ceppo d'allenamento (dopo la Dispensa) | 200 gh., 8 ambra | chi resta al villaggio prende tutta l'esperienza, non metà | ceppo e fantoccio di muschio vicino alla tana |
| Cantina di radici (dopo le Lanterne) | 160 gh., 7 ambra | se la squadra si ritira lo zaino torna intero | una collinetta con la porta di radici |
| Focolare di sasso (dalla prima neve) | 260 gh., 9 ambra | nei posti gelati la linfa si perde tre volte più piano | un cerchio di sassi con il paiolo, sulla strada della tana |
| Posatoio della Ghiandaia (dopo la Cima del faggio) | 320 gh., 12 ambra | oggetti e scrigni nascosti segnati sulla minimappa a ogni piano (non nel Pozzo) | un ramo secco con un nido finto |

**L'ambra** (`GameState.ambra`) non sta nello zaino e non si perde mai. Viene dagli scrigni delle stanze d'ambra (2 o 3) e da ogni guardiano la prima volta che lo si batte (2, o `ambra` nel guardiano; `GameState.guardian_amber`, guardiani battuti in `guardians_beaten`). Nel simulatore (che costruisce appena ha ambra e 40 ghiande d'avanzo, e trova 7 stanze d'ambra su 10) le prime due migliorie arrivano dopo la Lettiera, il bancone dopo il Ceppo, le ultime due verso il Ruscello: si sentono lungo tutta la campagna, non tutte insieme. Gli effetti sono comodità, non potenza: nessuna tocca le statistiche degli eroi.

**Effetto sulla difficoltà** (simulatore `piani`, con e senza `senza_migliorie`, 80 campagne per parte dagli stessi semi): tentativi medi con / senza migliorie: Lettiera 1,80 / 1,80, Prato 3,20 / 2,94, Ceppo 1,98 / 1,80, Grotta 1,48 / 1,82, Ruscello 1,53 / 1,41, Torbiera 2,34 / 2,31, Radici 4,53 / 4,81; Radici completate 75 / 74 su 80, livello finale uguale (30,8). Le differenze stanno nel rumore: le migliorie risparmiano tempo e frustrazione (meno ghiande per le gocce, niente zaino perso, compagni in panchina al passo) ma non rendono il gioco più facile.

### Missioni del Micelio

Al **Nodo del Micelio** (il ceppetto luminoso a nord-est) arrivano le richieste del bosco, in `data/missioni.json`. Se ne tengono al massimo 3 in corso; quando l'obiettivo è raggiunto si torna al Nodo a consegnarla per il premio.

| Tipo | Obiettivo | Sul piano |
| --- | --- | --- |
| sconfiggi | N nemici di una specie, in qualsiasi dungeon | conta in battaglia |
| recupera | un oggetto su un piano preciso | l'oggetto brilla al centro di una stanza lontana dall'ingresso |
| soccorri | un abitante smarrito su un piano preciso | l'abitante con un "!" sopra: ci si cammina addosso |
| raggiungi | arrivare a un piano | si compie arrivando |

Le missioni compaiono quando i loro requisiti sono soddisfatti (dungeon completati, altre missioni consegnate). Premio: ghiande e oggetti. Alcune **sbloccano** qualcosa: un abitante che si trasferisce al villaggio, un dungeon (la Lanterna perduta apre la Grotta delle lucciole) o un momento della storia (`missione:<id>` in `storia.json`).

| Missione | Chi la chiede | Tipo | Requisiti | Sblocca |
| --- | --- | --- | --- | --- |
| Le prime spore | Gallinaccio | 3 Muffine | | |
| Il nipote smarrito | Zia Vescia | Prataiolo, Lettiera piano 3 | | Prataiolo e il Pane di ghianda in bottega |
| Formiche in fila | Gallinaccio | 5 Formiche | Lettiera | |
| La lanterna perduta | Mazza di tamburo | Ceppo piano 4 | Lettiera | Grotta delle lucciole |
| Ali di polvere | Gallinaccio | 4 Falene | Lanterna | |
| Acqua di torba | Prataiolo | Torbiera piano 3 | Ceppo | |
| Un fratellino nel grappolo | Chiodino | Chiodinetto, Torbiera piano 5 | Ceppo | Chiodinetto |
| Fino in fondo alla grotta | Mazza di tamburo | Grotta piano 5 | Lanterna | |
| Dodici missioni della seconda parte e Dove dorme Gambasecca | | vedi `data/missioni.json` | Orto, Faggio, Conca, Lacci | Prozio Secco |

## I dungeon

Quelli nel gioco (la storia che li lega è in `docs/storia.md`). La strada principale va dalla Lettiera ai Lacci neri: la prima parte fino alle Radici, con tre intermezzi (Prato, Ruscello, Orto), la seconda dalla Cima del faggio in poi. La Grotta è facoltativa e si apre con una missione:

| Dungeon | Piani | Livelli nemici | Nemici | Mini-boss | Boss |
| --- | --- | --- | --- | --- | --- |
| Lettiera di foglie | 5 | 1-3 | Lumachino, Coleottero, Ragnetto, Lombrico, Muffina grigia | Cervo volante (piano 3) | Madre Muffa (piano 5, con una Muffina) |
| Prato delle ortiche (intermezzo) | 5 | 4-6 | Cavalletta, Lumachino, Coleottero, Bombo, Formica | Mantide (piano 3, con una Cavalletta) | La squadra di Poggio Dorato: Ovolo con Russola e Lattario (piano 5) |
| Ceppo cavo | 6 | 10-12 | Formica soldato, Tarlo, Ragnetto, Millepiedi, Coleottero | Capitana Formica (piano 3) | Tarlo Antico (piano 6, con due Tarli) |
| Grotta delle lucciole (facoltativa, dopo la Lanterna perduta) | 5 | 11-13 | Lucciola selvatica, Falena, Ragnetto, Millepiedi, Tritone di grotta | | Falena Regina (piano 5, con due Falene) |
| Ruscello di muschio (intermezzo) | 6 | 12-14 | Gerride, Girino grigio, Rana, Sanguisuga, Zanzara | Ditisco (piano 3, con un Gerride) | Gambero grigio (piano 6, con due Girini) |
| Orto dimenticato (intermezzo) | 5 | 16-18 | Forbicina, Afide, Dorifora, Bombo, Lombrico, Coleottero | Cetonia (piano 3, con due Afidi) | Grillotalpa (piano 5, con Forbicina e Lombrico) |
| Torbiera nebbiosa | 7 | 22-25 | Rana di torba, Zanzara, Muffina grigia, Sanguisuga, Lombrico | Rospo Grigio (piano 4) | Il Grigiore (piano 7, con due Muffine) |
| Radici profonde (atto 4) | 8 | 25-28 | Talpa, Radice grigia, Millepiedi, Tarlo, Sanguisuga, Muffina grigia | Talpa Anziana (piano 4) | Radice Madre (piano 8, con due Radici grigie) |
| Cima del faggio (atto 5) | 7 | 29-32 | Vespa, Processionaria, Cincia, Cerambice, Falena | Scoiattolo (piano 4, con due Cince) | Ghiandaia (piano 7, con una Cincia) |
| Conca di brina (atto 6, gelida) | 7 | 33-36 | Collembolo, Boreo, Opilione, Ghiacciolo | Ermellino (piano 4, con due Collemboli) | Galaverna (piano 7, con un Ghiacciolo) |
| Lacci neri (atto 7, buio) | 9 | 39-43 | Laccio, Sonnambulo, Elaterio, Pseudoscorpione, Tarlo | Chiodone (piano 3) e Eco della Quercia (piano 6) | Armilla (piano 9, con due Lacci) |

La **Grotta** è buia (`"buio": true`): anche nelle stanze si vede solo a due caselle, come nei corridoi. Le lucciole abbagliano (ritardano il turno), le falene spargono polvere che rallenta, il tritone si rigenera. Nelle **Radici** le talpe scavano e tornano più forti, le radici grigie stringono e avvelenano.

Ogni dungeon ha il suo aspetto (terreno, decorazioni e colore di sfondo in `aspetto`). Le muffe temono il fuoco (×1,5), le rane e le sanguisughe gli resistono.

**Il gelo** (`"freddo": true`, la Conca). Fuori dagli scontri non si recupera vita camminando, e ogni 12 passi ognuno perde un punto di linfa (`FieldCombat.calm_turn`, `COLD_EVERY`). La Brace dell'Esca usata sulla mappa scalda per tutto il piano, l'atmosfera *Sole d'inverno* lo spegne, il Focolare lo rallenta. Non toglie mai vita: è fretta, non punizione. Con la schermata di battaglia classica il gelo non c'è, perché lì camminando non si recupera comunque.

**Battute dei guardiani sconfitti** (`dialogo_dopo`). La prima volta che cade, un guardiano resta in piedi un momento e si parla ancora, poi se ne va (`GuardianScenes`).

Idee per dopo: muffe che si propagano sul piano, lucciole da portare con sé per illuminare la Grotta.

Regole delle spedizioni:

- **Piani generati.** Stanze e corridoi su griglia con un seme: stesso seme, stesso piano (utile per test e bug). La scala è sempre in una stanza lontana dall'ingresso. Come funziona il generatore: vedi *Come si genera un piano* qui sotto.
- **Un passo, un turno.** Sulla mappa ci si muove a caselle; i nemici si muovono quando ti muovi tu. Tenendo premuto si continua a camminare.
- **Nemici diversi sulla mappa** (campo `mappa` in `combatants.json`). Quelli che *inseguono* (lumachini, muffine, millepiedi, lucciole, falene) vagano e ti vengono incontro appena ti vedono. Le *pattuglie* (formiche, coleotteri, tarli, cavallette, bombi, zanzare, gerridi) fanno avanti e indietro nella loro stanza e ti inseguono solo da vicino (4 caselle): si possono aggirare. Gli *agguati* (ragnetti, lombrichi, rane, sanguisughe, tritoni, talpe, radici grigie) stanno fermi e non si vedono finché non arrivi a 2 caselle, poi saltano fuori con un "!". Se la squadra è 6 livelli sopra i nemici del piano, scappano tutti: rigiocare un dungeon vecchio non fa perdere tempo.
- **Nemici rari** (`raro` in `dungeons.json`, 15% per piano tranne l'ultimo): lo Scarabeo dorato (Lettiera, Prato, Ceppo, Grotta) e la Lumaca opalina (Ruscello, Torbiera, Radici). Luccicano, scappano appena ti vedono e dopo 14 passi si dileguano: bisogna chiuderli in un angolo. Sono duri da scalfire (cappello alto) ma valgono molta esperienza, molte ghiande e un bottino (`bottino` nei dati: linfa dolce, semi scoppiettanti, pane di ghianda).
- **Vista ravvicinata.** Tile da 24px, personaggi su una casella 24×24, telecamera con zoom 2× che segue il personaggio: si vedono circa 13×7 caselle attorno a te, come nei roguelike a squadra classici.
- **Esplorazione.** Entrando in una stanza la si vede tutta, pareti comprese, più quello che si vede in linea d'aria: fino a 8 caselle da una stanza (dentro i corridoi che partono, nelle stanze irregolari), fino a 4 da un corridoio; muri e colonne coprono (`DungeonFloor.visible_cells`, `SIGHT_ROOM`, `SIGHT_CORRIDOR`). Combattendo sulla mappa la squadra vede insieme (anche quello che vedono i compagni). Le zone già viste ma lontane restano in penombra.
- **Minimappa.** In alto a destra mostra solo ciò che hai già esplorato, con la tua posizione e la scala quando l'hai trovata. Con M diventa grande al centro dello schermo.
- **Umidità.** Al posto della fame: scende a ogni passo; a zero il fungo si secca e perde vita. Si ricarica con la rugiada. Si lega alla meccanica Umido e Secco del combattimento.
- **Zaino limitato.** Pochi posti: decidere cosa portare a casa fa parte del gioco.
- **Punti di riposo.** A metà dei dungeon lunghi un piano sicuro con un piccolo mercante e la possibilità di tornare.
- **Sconfitta gentile.** Si torna al villaggio, si perdono gli oggetti dello zaino e metà delle ghiande portate, si tengono livelli ed esperienza. La Dispensa è sempre al sicuro.

### Come si genera un piano

`DungeonGenerator` (logica pura, seme esplicito) segue l'idea dei roguelike a squadra classici, studiata dalle analisi pubbliche di come li generano e riscritta da noi:

1. **Griglia di celle.** La mappa (48×32 di base) si divide in celle, scelte da sole in base a quante stanze servono (circa una volta e mezza) e a quanto devono essere grandi; `griglia` le fissa a mano. Ogni cella sarà una **stanza**, un **incrocio** (una casella dove i corridoi si incontrano) o **roccia**.
2. **Schema del piano** (`schemi`, estratto a ogni piano con un peso):
   - *classico*: stanze in celle a caso, incroci nelle altre;
   - *anello*: le celle del bordo formano un giro chiuso, al centro una stanza raggiunta da uno o più raggi (si può sempre tornare indietro dall'altra parte);
   - *crocevia*: al centro una rete di incroci, le stanze sul bordo si aprono solo verso il centro (molte scelte, si gira tanto);
   - *salone*: quattro celle al centro diventano un'unica stanza enorme, con colonne o ceppi.
3. **Collegamenti.** Un cammino casuale che preferisce tenere la direzione unisce tutte le celle, quindi il piano è sempre connesso; poi `anelli` (probabilità per ogni coppia di celle vicine) aggiunge strade alternative, così non si è costretti a una fila di stanze.
4. **Niente vicoli ciechi.** Gli incroci con un solo collegamento si tolgono finché non ce ne sono più: ogni corridoio porta da qualche parte.
5. **Stanze fuse** (`fusione`): due stanze vicine e collegate a volte diventano una stanza grande.
6. **Scavo.** Ogni stanza sta nella sua cella con almeno una casella di roccia attorno; ogni corridoio esce da un lato, piega una volta in un punto a caso dello spazio tra le celle ed entra dal lato della vicina.
7. **Ritocchi.** `corridoi_larghi` (di base 0,15): un tratto dritto di corridoio diventa largo due caselle; `slarghi` (di base 0,5): in un tratto lungo almeno 4 si apre uno slargo di 2-3 caselle. Si allarga solo nella roccia, mai accanto a una stanza, e una casella rimasta isolata si richiude (niente nicchie cieche). Servono al combattimento sulla mappa: nei corridoi stretti i compagni restavano chiusi dietro al capo (vedi Combattimento sulla mappa). Con questi valori i tratti larghi una casella scendono dal 63% al 37% dei corridoi. `imperfezioni`: angoli rosicchiati (mai dove arriva un corridoio), così le stanze non sono tutte rettangoli; `strutture`: colonne in fila o ceppi sparsi nelle stanze grandi (pilastri alti due caselle, staccati tra loro: non chiudono mai il passaggio).
8. **Ingresso e scala.** Si parte vicino al centro di una stanza a caso; la scala va in una stanza fra le più lontane (almeno due terzi della distanza massima, mai meno di 10 passi). Se il piano non va bene si riprova con un seme derivato; gli ultimi tentativi usano lo schema classico, che riesce sempre.

Poi, sopra il piano: nemici e oggetti nelle stanze (mai in quella d'ingresso), guardiano, nemico raro, **tana** e cose speciali.

**Tana** (`tana` in `dungeons.json`: probabilità, nemici, oggetti; dal Ceppo in poi, mai sui piani con un guardiano né nel Pozzo): una stanza con nemici nascosti e qualche oggetto in vista. Quando la squadra entra saltano fuori tutti insieme ("Una tana!"). È un rischio scelto: gli oggetti invogliano, ma si può girare alla larga.

Schemi per dungeon: Lettiera solo classico; Prato classico con qualche salone (radure); Ceppo classico e anello (gli anelli del tronco); Grotta classico e crocevia con molti angoli rosicchiati; Ruscello classico e anello; Torbiera soprattutto salone, con stanze spesso fuse; Radici crocevia, anello e classico, con molte strade alternative. Per vedere i piani senza giocare: `godot --headless --path . --script res://tools/dungeon_maps.gd -- /tmp/mappe.png dungeon=grotta` (anche `schema=anello`, `semi=1,2,3`).

### Piani dei dungeon finali (forme e stanze speciali)

I dungeon della seconda metà non sono tutti uguali: in `dungeons.json` il campo `forma` cambia la griglia del generatore (la Torbiera ha poche stanze grandi e nebbiose, il Ruscello è lungo e stretto con tante stanzette, le Radici sono un labirinto grande) e `speciali` decide cosa si nasconde nei piani (logica in `scripts/dungeon/floor_features.gd`, `FloorFeatures`, grafica in `art/dungeon/features.png`):

- **Scrigni nascosti** (`scrigni` per piano): non si vedono finché non si è a due caselle (un luccichio) o finché Porcino non usa **Odore di tartufo**. Dentro ghiande e un oggetto del dungeon (`scrigno` in `dungeons.json`).
- **Stanza segreta** (probabilità `stanza_segreta`): una stanzetta 3×3 dietro la roccia, chiusa da **radici secche** che non si attraversano. Il **Riflesso dorato** di Ovolo dice che c'è una stanza nascosta e la segna sulla mappa; la **Brace** del Fungo dell'esca brucia le radici vicine (3 caselle). Lo scrigno della stanza segreta è più ricco (due oggetti, ghiande doppie).
- **Fonte** (probabilità `fonte`): un piccolo stagno di rugiada che restituisce il 40% dei PV e metà della linfa, una volta sola.

Sono enigmi leggeri che premiano chi usa le abilità di esplorazione e chi porta in squadra l'eroe giusto. Valori attuali: uno scrigno per piano in Grotta, Ruscello, Torbiera e Radici, stanza segreta dal 40% (Grotta, Ruscello) al 60% (Radici), fonte dal 30% al 20%. Più generosi rendevano i boss finali troppo facili.

### Il ritmo: ogni piano ha una cosa sua

Con settanta piani il rischio più grande è la ripetizione. `tools/rhythm.gd` guarda i piani come li prepara il gioco e dice quali non hanno niente di loro: a dicembre 2026 erano 26, quasi tutti nella seconda metà (quattro nelle Radici, quattro nei Lacci), con la stessa pianta, gli stessi nemici mescolati e lo stesso giro lungo. La regola adesso: **dopo il primo piano di un dungeon, ogni piano è una cosa sola e diversa**: un guardiano, il piano fatto a mano, o un *piano proprio* (`piani_propri` in `dungeons.json`; un test lo controlla). Il primo piano presenta il posto e resta semplice.

Il numero dei piani non è cambiato, perché missioni e storia parlano di piani precisi: si accorcia la **pianta**. Un *piano breve* ha 5 o 6 stanze: il giro scende da circa 150 passi a circa 60, con gli stessi nemici e oggetti, quindi con la stessa esperienza. Nei dungeon lunghi si alternano un piano con un luogo, uno breve e il guardiano.

Un piano proprio ha un nome (accanto al numero e sul cartello delle scale), un annuncio e una o più di queste cose: nemici scelti, pianta, atmosfera fissa, **luogo**. Nel Pozzo non ci sono.

| Dungeon | Piano | Nome | Cosa ha | Nemici |
| --- | --- | --- | --- | --- |
| Lettiera di foglie | 2 | I mucchi di foglie | mucchi di foglie da frugare | tutti |
| Prato delle ortiche | 4 | Il campo dei soffioni | soffioni | Cavalletta, Bombo, Lumachino |
| Ceppo cavo | 2 | La dispensa delle formiche | la dispensa | Formica soldato, Ragnetto |
| Ceppo cavo | 4 | La segatura | pianta breve | Tarlo, Millepiedi, Coleottero |
| Grotta delle lucciole | 2 | Le lucine smarrite | tre lucine | tutti |
| Grotta delle lucciole | 4 | Il soffitto d'ali | pianta breve | Falena, Lucciola selvatica |
| Ruscello di muschio | 2 | L'approdo | la foglia barchetta | tutti |
| Ruscello di muschio | 4 | La secca | pianta breve | Girino grigio, Rana di torba, Sanguisuga |
| Orto dimenticato | 2 | La guardia di paglia | lo spaventapasseri | tutti |
| Torbiera nebbiosa | 2 | Il coro delle rane | pianta breve | Rana di torba, Zanzara |
| Torbiera nebbiosa | 3 | Il lumino che scappa | il fuoco fatuo | tutti |
| Torbiera nebbiosa | 5 | Il pascolo di muffa | sempre Brulichio | Muffina grigia, Lombrico |
| Radici profonde | 2 | Le gallerie | buche delle talpe | tutti |
| Radici profonde | 3 | La stretta | pianta breve | Radice grigia, Sanguisuga |
| Radici profonde | 5 | La città delle talpe | buche delle talpe | Talpa, Tarlo, Millepiedi |
| Radici profonde | 6 | La vena d'acqua | pianta breve, sempre Piano di rugiada | Sanguisuga, Muffina grigia, Millepiedi |
| Cima del faggio | 2 | Il nido degli scambi | lo scambio | tutti |
| Cima del faggio | 3 | Il ramo maestro | sempre Cielo aperto | Cinciallegra, Cerambice, Falena |
| Cima del faggio | 5 | Il ramo cavo | pianta breve | Vespa, Processionaria |
| Conca di brina | 2 | La pozza gelata | ghiaccio | tutti |
| Conca di brina | 3 | Il crinale | pianta breve, sempre Nevicata | Boreo, Opilione di brina |
| Conca di brina | 5 | La pista delle pulci | ghiaccio | Collembolo, Ghiacciolo |
| Lacci neri | 2 | Quelli che dormono | due dormienti | tutti |
| Lacci neri | 4 | La fessura | pianta breve | Pseudoscorpione, Tarlo |
| Lacci neri | 5 | La camerata | due dormienti | Chiodino assonnato, Laccio nero |
| Lacci neri | 7 | Il legno che ricorda | sempre Legno che brilla | Elaterio, Laccio nero, Pseudoscorpione |

**I luoghi** (`FloorPlace`, logica pura; `PlaceEffects`, cosa succede; battute in `luoghi` di `eventi.json`; disegni in `tools/place_sprites.py`). Ognuno sta in un dungeon solo e ha una regola sua. Quelli che si urtano chiedono due volte: la prima qualcuno spiega, la seconda succede.

- **Mucchi di foglie** (Lettiera): cinque da frugare camminandoci sopra. Ghiande, un oggetto o, tre volte su dieci, qualcuno che dormiva.
- **Soffioni** (Prato): a soffiarci si vede il piano per 12 caselle attorno, oltre le pareti.
- **La dispensa delle formiche** (Ceppo): la scorta in fila. Una cosa si prende senza problemi; alla seconda saltano fuori due formiche, tutto il piano viene a cercare la squadra e il resto sparisce.
- **Lucine smarrite** (Grotta): ognuna allarga la luce di una casella; trovate tutte e tre il piano non è più buio.
- **La foglia barchetta** (Ruscello, si urta): porta subito al piano dopo. Si rinuncia a quello che c'era qui.
- **Lo spaventapasseri** (Orto, si urta): girato, i nemici scappano per 40 passi. Una volta sola.
- **Il fuoco fatuo** (Torbiera): sta sempre qualche passo avanti e porta a uno scrigno ricco nella stanza più lontana.
- **Le buche delle talpe** (Radici): due buche collegate; una sbuca in una stanzetta senza porte con uno scrigno ricco. Non funzionano durante uno scontro.
- **Il nido degli scambi** (Faggio, si urta): vuole una cosa comune e lascia una castagna calda o una tisana di tiglio.
- **Il ghiaccio** (Conca): sulla pozza si scivola fino in fondo. Durante uno scontro no.
- **I dormienti** (Lacci, si urta): slegarne uno costa il 15% della linfa di tutti; lui lascia quello che ha e va a casa.

**Effetto sulla difficoltà** (simulatore `piani bravo`, 27 campagne per parte dagli stessi semi, tentativi medi per dungeon). Tutte le campagne finiscono, i livelli sono gli stessi e le differenze vanno nei due sensi: la difficoltà resta quella di prima. Il simulatore non usa la barchetta, e gli altri profili non sono stati riprovati.

| Dungeon | Tentativi prima | Tentativi dopo |
| --- | --- | --- |
| Lettiera | 1,26 | 1,22 |
| Prato | 1,82 | 1,63 |
| Ceppo | 1,22 | 1,41 |
| Grotta | 1,00 | 1,00 |
| Ruscello | 1,00 | 1,00 |
| Orto | 1,00 | 1,15 |
| Torbiera | 1,22 | 1,30 |
| Radici | 1,44 | 1,22 |
| Faggio | 1,33 | 1,33 |
| Conca | 1,30 | 1,22 |
| Lacci | 1,33 | 1,56 |

### Eventi dei piani (atmosfere, trappole, Gambasecca, stanza d'ambra)

Perché due piani dello stesso dungeon non sembrino uguali, ogni piano generato tira a sorte qualche evento (logica in `FloorEvents`, `scripts/dungeon/floor_events.gd`; dati e battute in `data/eventi.json`; quanto spesso nel campo `eventi` di ogni dungeon). Tutto viene dal seme del piano, mai sui piani fatti a mano. Gli eroi commentano con un **fumetto** sopra la testa (`SpeechBubbles`, `scripts/ui/speech_bubbles.gd`): carta come i biglietti della bacheca, la battuta si scrive lettera per lettera e il gioco non si ferma. Ogni battuta ha la sua versione per eroe (la dice il primo dell'elenco che è in squadra): Chiodino parla al plurale, Ovolo si dà arie, Porcino è asciutto.

- **Atmosfera** (probabilità `atmosfera`, una al massimo, il nome compare accanto al numero del piano): *Nebbia di spore* (si vede a due passi, come la Torbiera), *Piano di rugiada* (fuori dagli scontri si recupera un PV ogni 2 passi invece di 4), *Fioritura* (tre oggetti in più per terra), *Brulichio* (due nemici in più, esperienza del piano ×1,5: un rischio che paga).
- **Atmosfere e trappole di un posto** (`tipi_atmosfere`, `tipi_trappole` in `eventi`; quelle senza elenco pescano tra le comuni). Faggio: *Cielo aperto* (stanze e scala già sulla minimappa) e la *folata* che posa la squadra in un'altra stanza, sempre raggiungibile. Conca: *Nevicata* (si vede poco), *Sole d'inverno*, il *ghiaccio sottile* che cede e il *mucchio di neve* che beve linfa. Lacci: *Legno che brilla* (niente buio) e il *laccio* che beve linfa. Il **Tocco grigio** di Grigino, sulla mappa, disfa tutte le trappole e le radici secche del piano.
- **Trappole di spore** (`trappole` = [minimo, massimo] per piano): nascoste sul pavimento, mai nella stanza dell'ingresso né davanti alla scala. Una su due si nota passandoci accanto (l'eroe lo dice), **Odore di tartufo** le mostra tutte; quelle scoperte hanno quattro angoli rosa che pulsano. Le fa scattare solo il capo. *Vescia scoppiona*: ogni eroe perde il 10% della vita. *Fungo urlatore*: per 24 passi tutti i nemici del piano vengono a cercare la squadra. *Muschio cedevole*: si cade al piano di sotto perdendo l'8% della vita (mai sul piano del guardiano o sull'ultimo). Una trappola non mette mai a terra nessuno: lascia sempre almeno un PV.
- **Gambasecca** (probabilità `mercante`, mai sui piani con un guardiano): una gambasecca viaggiatrice con lo zaino di foglie, ferma in una stanza che non è né quella dell'ingresso né quella della scala. Urtandola saluta e apre la bisaccia: quattro oggetti presi dalla sua merce e dallo scrigno del dungeon, una o tre copie ciascuno, al prezzo della Bottega ×1,5 arrotondato a 5. Durante uno scontro si nasconde e lo dice. Mentre è in corso la missione *Dove dorme Gambasecca* non si incontra: la stanno cercando tutti. Serve a chi è a corto di rugiada a metà spedizione, ma costa: le ghiande spese qui non vanno alla Bottega.
- **Stanza d'ambra** (`stanza_dorata` in `speciali`, generatore a parte così i piani di prima restano identici): una stanzetta dietro una **porta di resina**, con la **chiave d'ambra** per terra nella stanza più lontana dalla porta a piedi. Dentro lo **scrigno d'ambra**: quanto uno scrigno segreto più 2 o 3 pezzi d'**ambra**, la moneta delle migliorie del villaggio (`GameState.ambra`). Se non c'è una stanza adatta per la chiave la porta resta aperta.

Valori (atmosfera · trappole · mercante · stanza d'ambra): Lettiera 25% · 0-1 · 12% · 15%; Prato 30% · 0-2 · 15% · 20%; Ceppo 30% · 1-2 · 15% · 25%; Grotta 25% · 1-2 · 20% · 25%; Ruscello 30% · 1-3 · 15% · 25%; Torbiera 35% · 1-3 · 15% · 30%; Radici 35% · 2-3 · 20% · 30%; Orto 40% · 1-3 · 20%; Faggio 45% · 2-3 · 20%; Conca 50% · 1-3 · 20%; Lacci 45% · 2-4 · 25%. Lettiera, Prato e Ceppo hanno ora anche loro uno `scrigno` (per la stanza d'ambra), ma niente scrigni nascosti.

**Effetto sulla difficoltà** (simulatore `piani`, che fa scattare le trappole che non ha notato, compra una rugiada da Gambasecca quando ha ghiande d'avanzo e subisce le atmosfere; confronto con `senza_eventi`, 80 campagne per parte dagli stessi semi): tentativi medi per dungeon con eventi / senza: Lettiera 1,85 / 1,90, Prato 2,96 / 3,08, Ceppo 1,94 / 2,02, Grotta 1,60 / 1,80, Ruscello 1,48 / 1,49, Torbiera 2,29 / 2,57, Radici 4,68 / 4,59; Radici completate 75 / 74 su 80. Gli eventi non cambiano la difficoltà: quello che tolgono le trappole (circa 25 PV di squadra a trappola, una ogni 7 piani) lo restituiscono mercante, fioritura e rugiada. Cambiano il ritmo e le scelte, che era lo scopo.

### Chiacchiere in cammino

A inizio piano, dopo la battuta sull'atmosfera, a volte la squadra scambia due parole (`Chatter`, logica pura; `data/chiacchiere.json`: `dove`, `quando`, `fino_a` = da quando non ha più senso, `battute`; le dice `PartyTalk`). Si sceglie col seme del piano tra quelle adatte a dungeon, squadra e progressi, e ognuna si sente una volta (`GameState.chats_heard`). Uno scontro la interrompe, e allora si potrà risentire. Non ci sono nell'ultimo piano, nel Pozzo e finché Porcino sta spiegando.

### Piani speciali fatti a mano

Ogni dungeon ha un piano disegnato a mano (`piano_speciale` in `dungeons.json`: numero del piano, nome, annuncio e la mappa come righe di testo; logica in `SpecialFloor`, `scripts/dungeon/special_floor.gd`). Legenda: `#` roccia, `.` pavimento, `@` ingresso, `>` scala, `e` nemico, `*` oggetto, `c` scrigno, `h` scrigno nascosto, `s` fonte, `r` radici secche (quello che c'è dietro diventa una stanza segreta). Il nome compare sul cartello delle scale e accanto al piano, l'annuncio come avviso all'arrivo. Mai sul piano del guardiano. I test controllano che scala, nemici, oggetti e scrigni siano raggiungibili (o dietro le radici).

| Dungeon | Piano | Nome |
| --- | --- | --- |
| Lettiera di foglie | 4 | Il cerchio di foglie |
| Prato delle ortiche | 2 | Il labirinto d'erba |
| Ceppo cavo | 5 | Le gallerie dei tarli |
| Grotta delle lucciole | 3 | Il lago delle lucciole |
| Ruscello di muschio | 5 | Il guado dei sassi |
| Torbiera nebbiosa | 6 | Il santuario nella nebbia |
| Radici profonde | 7 | Il cuore delle radici (due scrigni dietro le radici) |
| Orto dimenticato | 4 | I filari |
| Cima del faggio | 6 | La biforcazione |
| Conca di brina | 6 | Il lago gelato |
| Lacci neri | 8 | La camera dei piccoli |

## Combattimento

Linea di iniziativa: una barra mostra i prossimi 6-8 turni; le azioni pesanti spingono più avanti il turno di chi le usa.

Si combatte sulla mappa del dungeon, dentro l'esplorazione, senza aprire nessuna schermata (vedi Combattimento sulla mappa, sotto): è il modo di base da dicembre 2026. Da Opzioni, Combattimento, "Schermata" si torna alla battaglia classica a turni in una schermata separata, quella descritta qui: si entra toccando un nemico sulla mappa (o venendo toccati) e si torna sulla mappa a battaglia finita. Le regole di danni, stati, spore, abilità e oggetti sono le stesse nei due modi.

Come funziona la battaglia nella schermata:

- **Nemici sulla mappa.** 5 per piano, mai nella stanza di partenza. A ogni tuo passo si muovono di una casella: chi ti vede ti insegue, gli altri vagano. Se uno ti arriva accanto, o lo urti, parte la battaglia. I nemici entro 3 caselle si uniscono (massimo 3).
- **Linea di iniziativa.** Ogni combattente ha un'attesa; agisce chi arriva prima a zero. Dopo l'azione l'attesa riparte da `costo × 10 / Ifa`: con Ifa doppia si agisce circa il doppio delle volte. In alto si vedono i prossimi 8 turni.
- **Comandi.** Attacca, Abilità, Oggetti, Riparo. Danno = Forza × potenza × (0,85–1,15) − 60% della Scorza, minimo 1. Tutti i numeri stanno in `data/actions.json` e `data/items.json`.
- **Spore.** Risorsa della squadra, massimo 5: ogni Attacca (e Colpo pesante) ne dà una, le abilità più forti le spendono.
- **Abilità: il Micelio che si intreccia.** Ogni eroe ha un suo Micelio (`data/miceli.json`): tre fili di sei nodi che scendono dal suo gambo sottoterra e, scendendo, si scambiano di posto come una treccia. I nodi sono abilità o passivi. Un nodo cresce spendendo **punti Micelio** (uno per ogni livello dopo il primo) se l'eroe ha il **livello richiesto** e se **un nodo vicino** è già cresciuto. I nodi alla base di uno o due fili sono già cresciuti (le abilità di partenza). Non si può avere tutto: si sceglie una strada. Ogni eroe porta al massimo quattro abilità in battaglia; una nuova entra da sola se c'è posto, altrimenti si sceglie quale lasciare a riposo. Le abilità "di spore" fanno danno con la Spora invece che con la Forza.
  - **Intrecci** (`intrecci`): dove due fili si toccano c'è un nodo di tutti e due, tre per eroe (livelli 6, 11 e 17, costi 2, 3 e 4). Ci si arriva dall'uno o dall'altro (`tra`, `dopo` = la profondità) e da lì **si può passare sull'altro filo**, senza ripartire dalla base. Ogni intreccio dà una regola che mescola i due fili: chi colpisce forte e avvelena ha Attacca che avvelena, chi protegge e cura fa cure che lasciano anche Scorza.
  - **Il cuore** (`cuore`): in fondo, dove i tre fili si incontrano. Livello 24, costo 4, si apre con due intrecci cresciuti. È il tratto che dice chi è diventato quell'eroe.
  - **Dove**: all'Anello delle fate con M (lì si può anche ridistribuire tutto con R), e in spedizione da Tab, poi M, per spendere subito i punti di un livello nuovo.
  - **Schermata** (`MicelioPanel`): la terra in sezione. In alto l'erba con l'eroe e i compagni, sotto i fili che scendono tra sassi e lombrichi; quello cresciuto è vivo e ci corre la linfa, quello che manca è un tratteggio. Le frecce seguono i fili, non una griglia. A destra un foglio con il nodo scelto. Tra i gambi, appena sotto l'erba, i fili dei legami.
  - **Una build pensata per ognuno**: l'ordine `consigliato` di ogni eroe (usato per i compagni che arrivano già cresciuti) segue il suo carattere, ma ogni filo regge da solo (vedi Bilanciamento).

| Eroe | Intrecci | Cuore |
| --- | --- | --- |
| Amanita | Filo avvelenato (Attacca avvelena), Sangue caldo (linfa da ogni nemico battuto), Contagio (il veleno passa al vicino) | Cerchio delle streghe |
| Porcino | Zolle addosso (spine), Terra che nutre (si riposa a ogni turno), Sotto il cappello (chi cura ha anche Scorza) | Vecchio tronco (una volta resta in piedi) |
| Chiodino | Passamano (linfa da Attacca), Chiodi lucenti (Attacca rallenta), Mani leste (aiuti più svelti) | Mai da soli (gli effetti durano di più) |
| Esca | Scintille (il fuoco passa al vicino), Tizzone (Attacca brucia), Fumo di casa (cure più forti) | Fuoco che resta |
| Ovolo | Orgoglio ferito (sotto metà vita colpisce di più), Colpo di sole (danno a chi è rallentato), Scudo lucido (comincia al riparo) | Vero Ovolo |
| Grigino | Quello che cade (ogni nemico battuto cura la squadra), Muffa paziente (danno a chi ha meno Scorza), Silenzio buono (linfa a ogni turno) | Niente si spreca |

I tre fili di ogni eroe (Grigino ha Disfare, Terriccio e Silenzio), con i nodi fino alla quinta profondità:

| Eroe | Ramo 1 | Ramo 2 | Ramo 3 |
| --- | --- | --- | --- |
| Amanita | Cappello rosso: colpi di Forza (Colpo pesante, Ardore, Gambo robusto, Volva vorace, Schianto rosso) | Spore velenose: veleno su tutti (Spore velenose, Infestazione, Fioritura tossica, Spore dense, Nube letale) | Cuore di spora: spore e squadra (Pioggia di spore, Pelle di volva, Polvere rossa, Cuore di spora, Anello rosso) |
| Porcino | Radici: rallentare e colpire con la terra (Radici, Terra smossa, Radici profonde, Frana, Scossa del bosco) | Cappello: proteggere (Cappello largo, Odore di tartufo, Cappello spesso, Scudo di terra, Fortezza) | Micelio: curare (Micelio curativo, Rete micelica, Linfa di bosco, Rete della vita, Rinascita) |
| Chiodino | Grappolo: tanti colpi (Grappolo, Assalto del grappolo, Gambi sottili, Grappolo infinito, Mille chiodi) | Fili: tempo e linfa (Filo di linfa, Spinta del micelio, Mille fili, Fili lunghi, Tempo del micelio) | Luce: abbagliare e curare i veleni (Corsa svelta, Ricucire, Spore lucenti, Riflessi, Accecare) |
| Esca | Brace: un bersaglio, fuoco forte (Brace, Rogo, Fiamma viva, Fuoco fatuo, Fiamma della Quercia) | Incendio: fuoco su tutti (Vampata, Fumo, Incendio, Ceneri calde, Cuore della Quercia) | Focolare: scaldare la squadra (Brace eterna, Calore del focolare, Legno stagionato, Braci protettive, Fuoco sacro) |
| Ovolo | Lama d'oro: duello (Fendente dorato, Doppio inchino, Polso d'oro, Trionfo, Lama del sole) | Portamento: attirare e reggere i colpi (Portamento, Guscio d'uovo, Volva d'oro, Corona d'oro, Sfida) | Riflesso: luce e velocità (Riflesso dorato, Abbaglio, Ifa dorata, Bagliore, Alba dorata) |

- **Nemici.** Hanno un livello che sale con i piani (Lettiera: dal livello 1 al 3), con statistiche, esperienza e ghiande che crescono. Le specie entrano in gioco piano dopo piano.

| Nemico | Da piano | Carattere |
| --- | --- | --- |
| Lumachino | 1 | Lento e coriaceo, Bava che rallenta |
| Coleottero | 1 | Veloce, Carica forte |
| Ragnetto | 2 | Velocissimo, Morso velenoso |
| Lombrico | 3 | Tanti PV, si Rintana (si cura e para) quando è ferito |
| Muffina grigia | 4 | Spora alta, Nube di muffa che avvelena tutta la squadra |

- **IA dei nemici.** Si curano quando sono sotto metà vita, non ripetono un potenziamento già attivo, avvelenano chi non lo è ancora, rispettano l'Esca; altrimenti colpiscono l'eroe con meno vita.
- **Mini-boss e boss.** Ogni dungeon ha i suoi guardiani (`guardiani` in `data/dungeons.json`). Prima della battaglia c'è una scena (`dialogo`): la telecamera scivola a metà strada tra Amanita e il guardiano e si parla con i ritratti; ai tentativi dopo il primo resta solo l'ultima battuta del guardiano (le scene viste si salvano in `GameState.boss_scenes`). I guardiani stanno fermi, hanno un livello in più, un alone dorato sulla mappa e una seconda fase sotto metà vita (mosse nuove, potenziamento, linfa piena). Nella Lettiera di foglie il **Cervo volante** fa la guardia al piano 3 nella stanza più lontana e lascia un bottino; la **Madre Muffa** blocca la scala del piano 5 con due Muffine di scorta e, in seconda fase, scatena la Pioggia grigia.
- **Recupero.** Dopo ogni vittoria +2 linfa; scendendo di piano si recupera un quarto dei PV e metà della linfa.
- **Stati.** Veleno (danno a inizio turno), Difesa+ (Cappello in più), Forza+ (Forza in più), Esca (attira i colpi dei nemici), Lento (turno spinto indietro), Riparo (dimezza il prossimo colpo). Sono mostrati con un'etichetta sotto ogni combattente.
- **Oggetti.** Goccia di rugiada (+15 PV), Linfa dolce (+5 linfa), Seme scoppiettante (12 danni, solo in battaglia), Muschio morbido (toglie il veleno, +5 PV). Usarne uno costa un turno corto (80). Si trovano sui piani (quanti e quali lo dice `data/dungeons.json`), e si raccolgono passandoci sopra. Lo zaino si apre anche sulla mappa con I per curarsi tra uno scontro e l'altro. Con Tab si apre la squadra: PV, linfa, esperienza, statistiche e abilità di ogni eroe, e si possono mettere o togliere abilità anche in spedizione.
- **Squadra.** Fino a tre eroi, scelti all'Anello (T). Amanita guida sempre. Chiodino si unisce dopo la Lettiera, il Fungo dell'esca dopo il Ceppo cavo, al loro livello iniziale o a quello medio della squadra se è più alto. Chi resta al villaggio prende metà esperienza. Punti vita e linfa restano tra una battaglia e l'altra; chi cade si rialza con 1 PV dopo una vittoria.
- **Seme di ritorno.** Oggetto di fuga, solo dalla mappa: si torna al villaggio tenendo tutto.
- **Ghiande.** I nemici ne lasciano qualcuna e sul piano ci sono mucchietti da raccogliere. Arrivare in fondo a un dungeon dà un premio (25, 50, 100).
- **Compagni.** Gli altri della squadra seguono Amanita in fila sulla mappa (`FollowerTrail`). Camminando addosso al primo ci si scambia di posto.
- **Sconfitta.** Si torna al villaggio perdendo metà delle ghiande raccolte nella spedizione e metà di ogni pila di oggetti nello zaino. Livelli ed esperienza restano.

### Combattimento sulla mappa

Il modo di base, in tutti i dungeon (guardiani, piani fatti a mano e Pozzo delle ife compresi), sul modello dei dungeon a turni: non si apre nessuna battaglia, si combatte dove si sta. In Opzioni, Combattimento: "Sulla mappa" (`Options.FIELD`, di base) o "Schermata" (`Options.SCREEN`, la battaglia classica; salvato in `opzioni/modo_combattimento`).

Storia: la prima versione (tappa 1 dello studio) apriva uno scontro tattico sul posto, con zoom 1× e movimento a più caselle. Giulio l'ha provata: meglio tenere zoom e sprite dell'esplorazione, non partire attaccati al nemico, e non avere proprio una modalità battaglia. Da qui la prova nella Lettiera, rifinita con animazioni e giocata "come in produzione"; poi esteso a tutto il gioco con il tempo dei turni, l'IA nuova e il bilanciamento qui sotto.

- **Turni e tempo.** Ogni azione del capo è un giro: un passo, un attacco, un'abilità, un oggetto, Riparo o Passa. Il giro dura quanto quell'azione: **un passo vale mezzo turno** (`FieldCombat.STEP_COST`, 50), un'abilità il suo `costo` (Colpo pesante 170, Riparo 60, un oggetto 80). Poi agiscono i compagni, poi i nemici nello scontro, poi gli altri nemici girano per il piano come sempre.
- **Velocità.** Il tempo si conta in tick, come l'attesa della battaglia. Chi non è il capo riceve a ogni giro il tempo del giro (`gain`), meno quello perso per un rallentamento, più quello di un anticipo; con un turno intero di tempo (`delay_for(100)`, che dipende dall'Ifa) può agire o muoversi, con il tempo di un passo solo muoversi (`turn_kind`: FULL, STEP, NONE), al massimo tre turni per giro. Ogni turno si paga (`spend`): un'azione il suo costo in tick della sua Ifa, un passo `step_ticks`. **La squadra cammina insieme**: per gli eroi un passo costa sempre 50 tick, come il passo del capo, quindi i compagni tengono il passo qualunque sia la loro Ifa; l'Ifa decide quante volte si agisce, non quanto si corre. I nemici camminano col loro passo (50 tick della loro Ifa). I rallentamenti (`ritardo`) tolgono tempo come nella battaglia (Radici 75 + Spora×2, ma mai più di 0,6 turni di chi li subisce e la metà per ogni volta di fila, `BattleState.shift_amount`), gli anticipi ne danno; un rallentamento sul capo allunga il suo giro dopo, cioè dà più tempo agli altri. Finito lo scontro il tempo di tutti torna quello iniziale.

  Prima (fino a dicembre 2026) serviva un turno intero di Ifa anche solo per fare un passo: Porcino (Ifa 7) faceva un passo ogni due o tre del capo e "restava fermo" quando arrivava un nemico. Il simulatore sui piani veri lo misura come giri passati prima che un compagno dia una mano: da 2,6 a 2,4 in media (gli scontri durano 3-3,5 giri).
- **Muoversi o agire.** In un turno si fa una cosa sola, per tutti: un passo oppure un'azione. Il capo sceglie; compagni e nemici agiscono se qualcosa è a tiro, altrimenti fanno un passo verso il bersaglio, girando intorno a chi sta in mezzo (`MapBattle._approach_distances`; `approach_steps` dice quanti passi servono, o che la strada è chiusa). Chi deve muoversi ma ha un avversario accanto lo colpisce invece di passargli davanti.
- **Comandi.** Camminare addosso a un nemico lo attacca (Attacca, in mischia). Invio apre il menu delle azioni del capo: Attacca, le sue abilità con gittata e area, Oggetti, Riparo, Passa; abilità e oggetti si puntano con il cursore sulla mappa. Durante uno scontro anche il tasto dello zaino apre gli Oggetti, e usarne uno costa un turno; fuori dagli scontri lo zaino resta quello di sempre. Mentre il menu è aperto le caselle dove un nemico dello scontro può colpire al prossimo giro (un passo più la sua gittata più lunga) sono appena tinte di rosa: si vede dove è prudente non fermarsi.
- **Tattica dei compagni.** L'ultima voce del menu, "Compagni: liberi / vicini", non costa un turno. Liberi (di base): vanno incontro ai nemici e combattono da soli. Vicini: restano a due caselle dal capo (`FieldCombat.LEASH`), colpiscono chi arriva e non inseguono chi è lontano; utile per tenere la squadra unita in una stanza o per non svegliare altri nemici. Si salva con la partita (`GameState.companion_tactic`); `balance_sim` la prova con `tattica=vicini`.
- **Gittata e area.** Ogni abilità ha `gittata` (caselle, 0 = su di sé, 1 = mischia) e `area` (`{"forma": quadrato|croce|cerchio|linea|singolo, "raggio": n}`) in `actions.json`, mostrate nel menu. Per mirare serve la linea di vista (muri e colonne la bloccano). Le regole usate per tutte le abilità:
  - colpi di Forza in mischia; alcuni arrivano a 2 (Bava, Lingua, Salto d'erba, Pattinare) o a 3 (Radici, Riflesso dorato, Abbagliare, Accecare, Bagliore, Scavare);
  - colpi di Spora e cure su un alleato a gittata 4 (Rogo e le strette a 3);
  - aree sui nemici: 3×3 a gittata 3-4 (nubi, polveri, Fumo, Frana, Spore lucenti), 5×5 per le più forti (Incendio, Tempesta di polvere, Cuore della Quercia), a croce (Pioggia di spore, Salto schiacciante, Schizzo, Grappolo sul nemico e chi gli sta accanto), in linea (Vampata, Volo in picchiata, Carica della colonna, Piena), oppure intorno a sé (Terra smossa, Scossa del bosco, Mille chiodi, Abbaglio, Silenzio, Terremoto, Ronzio);
  - aiuti alla squadra in un cerchio intorno a sé, di raggio 3 (2 per Cappello largo, 4 per Rete della vita): i compagni lontani non li prendono. Le descrizioni dicono "i compagni vicini", "i nemici nell'area".
- **Chi entra nello scontro.** Un nemico che la squadra vede e che vede un eroe entro 6 caselle (`FieldCombat.ENGAGE_RANGE`) entra nello scontro: chi non si vede non attacca; chi viene colpito da lontano entra subito. Rari, timidi, nemici spaventati o surclassati non entrano (scappano come prima, ma si possono inseguire e colpire). Con un nemico nello scontro compaiono le barre della vita; quando l'ultimo cade, "Via libera!".
- **IA dei compagni** (`FieldAI.best_move`). Durante uno scontro combattono da soli: per ogni abilità e ogni casella a tiro stimano il valore in "PV equivalenti" (danno atteso su chi sta nell'area, un colpo che abbatte vale di più; veleno e bruciature per i turni che durano; rallentamenti per i colpi che il nemico non farà; cure per i PV che servono davvero, molto di più sotto metà vita; potenziamenti e difese per chi non li ha già; linfa a chi ne ha poca), lo dividono per il costo in tempo e tolgono la linfa e le spore spese (di più negli scontri facili, così le tengono per i guardiani). Poi:
  - **guardano un passo avanti**: per ogni casella a un passo stimano la mossa migliore da lì, che vale meno perché il passo costa mezzo turno (valore × costo / (costo + 50)); se conviene fanno quel passo (per prendere due nemici con un'area, avere la linea di vista, mettersi a tiro);
  - **chi è ferito** (sotto il 60% dei PV) toglie a ogni casella il danno che gli avversari ci possono portare al prossimo giro (`FieldAI.danger_at`, pesato da quanto è ferito): si allontana se può ancora agire da più lontano. Chi fa da esca non scappa;
  - **avvicinarsi**: se nessun nemico è accanto, la mossa migliore si confronta con il danno per turno di un Attacca dopo i passi che servono (danno / (1 + passi × 0,5)); se avvicinarsi rende di più si cammina. Se la strada è chiusa (un compagno davanti in un corridoio) fanno quello che possono da dove sono invece di restare fermi;
  - **aiutano con misura** (`FieldAI.measured`): potenziamenti, difese, esca e spinte valgono solo per i turni in cui serviranno (`_useful_turns`: non quelli che passano prima di arrivare a contatto, né quelli dopo la fine prevista dello scontro, che contro un guardiano si stima lungo il doppio). Ogni aiuto di fila dello stesso compagno vale la metà del precedente, finché non dà un colpo (`FieldCombat.helps`). Le cure non cambiano. Prima un aiuto valeva per tutta la sua durata anche coi nemici a sei caselle, e i compagni restavano indietro a potenziarsi.
  
  Un filo di caso tra mosse quasi uguali. Finito lo scontro tornano in fila (mai due sulla stessa casella): chi è rimasto indietro fa due caselle per ogni passo del capo se la strada è dritta (`FollowerTrail.catch_up`), così al prossimo scontro parte vicino.
- **IA dei nemici** (`FieldAI.enemy_move`). Restano istintivi: scelgono l'azione come nella battaglia (aggressività, cure sotto metà vita, veleno su chi non ce l'ha, rispettano l'Esca) e il bersaglio pesato per minaccia, ma solo tra gli eroi non molto più lontani del più vicino. Le aree le puntano dove prendono più eroi e non le sprecano dove non arrivano: allora attaccano chi hanno accanto o si avvicinano. Chi sa curare gli alleati (il Lattario) cura, il più delle volte, il nemico vicino sotto metà vita che ne ha più bisogno. Se la strada verso il bersaglio è chiusa (un altro nemico davanti in un corridoio) usano la mossa più utile che hanno da lì, invece di aspettare.
- **Guardiani.** Quando un guardiano vede la squadra entro 4 caselle (o viene urtato o colpito), parte la sua scena; poi entra nello scontro e la scorta salta fuori accanto a lui. Livelli in più, seconda fase, bottino, equipaggiamento e "La scala è libera!" come nella battaglia a parte. Chi fa la guardia alla scala aspetta lì, ma se lo si colpisce da lontano si fa avanti, al massimo di tre caselle (`FieldCombat.GUARD_LEASH`); finché è in piedi la scala resta chiusa, anche se lui si è spostato (`stairs_closed`).
- **Ricompense.** Ogni nemico sconfitto si dissolve in una nuvola e dà subito esperienza, ghiande, missioni e bottino (messaggio in basso; le salite di livello in un messaggio a parte). Chi sale di livello è più forte già dal turno dopo.
- **Recupero.** Fuori dagli scontri, ogni 4 turni camminando gli eroi in piedi recuperano 1 PV (`FieldCombat.REGEN_EVERY`). I PV e la linfa che un tratto ridà a ogni turno (Polpa soda, amuleti...) camminando si mostrano solo col numero, senza fermare il passo (`FieldCombatView.show_recovery`); durante uno scontro hanno la loro pausa come il resto. Scendendo di piano si recupera come sempre, e chi era a terra si rialza con 1 PV.
- **Sconfitta.** Se cade il capo guida il primo compagno in piedi (si scambiano sprite e posto); al piano dopo torna a guidare Amanita. La squadra si ritira solo quando cadono tutti.
- **Animazioni.** Scatto in avanti per la mischia, saltello e globo che vola per i colpi a distanza, effetti di `art/fx/fx.png` (gli stessi della battaglia), lampo chiaro, lampeggio e contraccolpo di chi viene colpito, scossa della telecamera, numeri e stati sopra le teste.
- **Leggere un turno a colpo d'occhio** (dicembre 2026, Giulio chiedeva un combattimento più leggibile, senza scritte da interfaccia generica). Tutto riusa la carta, la corteccia e la palette dei pannelli:
  - chi sta agendo ha quattro angolini sul suo pavimento (miele per gli eroi, corallo per i nemici) e, nella squadra in basso, la riga accesa;
  - le abilità compaiono su una targhetta di carta in alto, con il ritratto piccolo e il nome di chi le usa (nastro miele per gli eroi, rosa per i nemici); "In guardia!" quando uno scontro comincia, "Via libera!" quando finisce;
  - i numeri usano il carattere pixel dei titoli, con il bordo scuro: chiari sui nemici, corallo sugli eroi, color miele con "Debole!" sulle debolezze, grigi con "Resiste"; i colpi grossi (debolezza, un terzo della vita, colpo che abbatte) sono più grandi, fermano l'azione per un attimo e scuotono di più. I numeri già in aria salgono per far posto ai nuovi;
  - la barra della vita lascia per un attimo in miele la parte appena persa, poi si svuota; sotto, un segnetto colorato per ogni stato (veleno, bruciatura, difesa, forza, ifa, esca, lento);
  - mirando, sopra chi sta nell'area compare il danno da-a (rosa se può bastare ad abbatterlo) o la cura;
  - la squadra in basso a sinistra sta su una tavoletta di corteccia con il ritratto di ognuno, la vita anche in numero e la linfa.
- **Codice.** Logica in `FieldCombat` (`scripts/battle/field_combat.gd`, sopra `MapBattle` per posizioni, gittata, aree e scelta della casella, e `BattleState` per danni, stati e spore) e `FieldAI` (`scripts/battle/field_ai.gd`). Grafica, animazioni e input in `FieldCombatView` (`scripts/dungeon/field_combat_view.gd`); il giro lo fa `DungeonRun._field_round`. `passo` in `combatants.json` era per la prima versione e non si usa.
- **Limiti noti.** Scavare della Talpa colpisce da tre caselle ma la talpa non si sposta davvero sotto terra.

- **Bilanciamento sulla mappa** (dicembre 2026, `tools/balance_sim.gd -- 200 salta=grotta`, ora gioca sulla mappa di base). Il simulatore mette gli scontri in una stanza 16×10 con una colonna, nemici a 5-7 caselle, i guardiani della scala fermi; i compagni e i nemici usano `FieldAI`, il capo goffo sceglie la mossa come nella schermata e fa un passo verso dove arriva, il capo bravo sceglie come i compagni. Tra uno scontro e l'altro si recuperano 6 PV camminando. `confronta=<guardiano>` rigioca 20 volte uno scontro sulla mappa e nella schermata dallo stesso punto (vittorie, azioni, danni, chi cade) e `traccia=N` lo stampa giro per giro: così si sono trovati i difetti dell'IA (nemici fermi quando la loro area non arrivava, eroi bloccati dietro un compagno, cure su sé stessi che facevano allontanare, compagni che sprecavano turni lontano dai nemici).

  Cosa è cambiato rispetto alla schermata: sulla mappa gli eroi perdono tempo ad avvicinarsi (da qui il passo a mezzo turno) e il capo, che va avanti, prende più colpi; le aree dei nemici prendono meno eroi. Ritocchi: Madre Muffa vita 70 e forza 8 (erano 52 e 7), Capitana Formica vita 66 e forza 9 (72 e 10), Tarlo Antico vita 95, Cappello 6, una sola scorta e due livelli in più (115, 7, due scorte, tre livelli), Galleria Cappello +4 (era +5), Gambero grigio vita 85 e forza 12 (75 e 10), Il Grigiore vita 100 (90), Ditisco vita 110 (100), Radice Madre vita 120 (110).

  | Dungeon | Goffo | Bravo | Bravo tutto Forza | Ramo 1 | Ramo 2 | Ramo 3 | Facile (goffo) |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 1,7 | 1,1 | 1,1 | 1,1 | 1,1 | 1,1 | 1,0 |
  | Prato | 2,0 | 1,5 | 1,8 | 1,5 | 1,5 | 1,5 | 1,1 |
  | Ceppo | 1,7 | 1,9 | 2,6 | 2,2 | 2,6 | 1,8 | 1,0 |
  | Ruscello | 1,7 | 1,2 | 1,4 | 1,1 | 1,3 | 1,0 | 1,0 |
  | Torbiera | 3,0 | 1,4 | 1,5 | 1,1 | 1,2 | 1,4 | 1,2 |
  | Radici | 3,4 | 1,3 | 2,0 | 1,2 | 1,3 | 1,4 | 1,4 |

  Guardiani al primo incontro, bravo (goffo): Cervo volante 97% (93%), Madre Muffa 92% (39%), Mantide 80% (70%), Poggio Dorato 74% (30%), Capitana Formica 48% (65%), Tarlo Antico 74% (76%), Ditisco 93% (73%), Gambero grigio 89% (67%), Rospo Grigio 82% (27%), Il Grigiore 86% (38%), Talpa Anziana 81% (26%), Radice Madre 94% (29%). Il min-maxing in Forza resta peggio dei punti divisi (Ceppo 2,6, Radici 2,0). La build di supporto (ramo 2: veleno, protezione, tempo) è la più lenta al Ceppo, gli altri rami reggono. Il bravo finisce gli ultimi dungeon un po' più in fretta dell'obiettivo (1,2-1,4) mentre il goffo fatica (3,0-3,4): un giocatore vero sta in mezzo, quindi i guardiani finali non sono stati rinforzati oltre. Pozzo delle ife (`-- 100 pozzo`), piano medio goffo / bravo: Amanita 16 / 31, Porcino 38 / 52, Chiodino 13 / 22, Fungo dell'esca 17 / 23, Ovolo 40 / 49; da soli il muro più frequente è il Tarlo Antico.

- **Bilanciamento sui piani veri** (dicembre 2026, `tools/balance_sim.gd -- 50 piani salta=grotta`, 50 campagne per profilo, i rami 30). Sui piani generati il gioco è più duro che nell'arena: il 39% degli scontri nasce in un corridoio, i danni si sommano da uno scontro all'altro e si arriva dal guardiano già feriti. Ritocchi: Mantide vita 68 e forza 9 (erano 75 e 10), Ovolo rivale vita 64 (70), Capitana Formica vita 60 e forza 8 (66 e 9), Ditisco vita 100 (110), Gambero grigio forza 11 (12), Talpa Anziana vita 108 e forza 12 (120 e 13), Radice Madre vita 112 (120), Radici profonde 5 nemici per piano e tana al 25% (6 e 30%), modalità facile vita ×0,6, forza ×0,65, spora ×0,7 (×0,7, ×0,75, ×0,8).

  | Dungeon | Goffo | Bravo | Bravo tutto Forza | Ramo 1 | Ramo 2 | Ramo 3 | Facile (goffo) |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 1,8 | 1,3 | 1,3 | 1,5 | 1,5 | 1,5 | 1,1 |
  | Prato | 3,0 | 2,0 | 2,2 | 1,8 | 1,8 | 1,8 | 1,3 |
  | Ceppo | 1,8 | 1,8 | 2,1 | 1,9 | 1,8 | 1,8 | 1,2 |
  | Ruscello | 2,8 | 1,9 | 2,5 | 1,3 | 1,6 | 1,9 | 1,2 |
  | Torbiera | 3,0 | 1,3 | 1,7 | 1,3 | 1,7 | 1,3 | 1,2 |
  | Radici | 5,2 | 1,8 | 1,8 | 1,2 | 2,0 | 1,9 | 1,6 |

  (I rami sono stati provati prima degli ultimi ritocchi a Radici, quindi lì sono un po' pessimisti.) Guardiani al primo incontro, bravo: Cervo volante 82%, Madre Muffa 90%, Mantide 63%, Ovolo rivale 47%, Capitana Formica 55%, Tarlo Antico 95%, Ditisco 62%, Gambero grigio 83%, Rospo Grigio 93%, Il Grigiore 90%, Talpa Anziana 56%, Radice Madre 84%. Il bravo sta tra 1,3 e 2,0 tentativi, il facile sotto 1,6, il min-maxing in Forza resta peggio dei punti divisi (Ruscello 2,5: il Gambero grigio lo ferma). Il goffo, che sceglie quasi a caso, regge fino alla Torbiera (circa 3) ma sbatte contro Radice Madre (Radici 5,2, 45 campagne su 50 la finiscono): resta il limite di sotto, e per chi fatica c'è la modalità facile. `piani bloccati` (2-10 su 300 piani) sono piani che il simulatore non finisce entro 5.000 passi: resta da capire se è il suo esploratore che gira a vuoto o un piano difficile da attraversare.

- **Bilanciamento con la seconda parte** (dicembre 2026, `piani salta=grotta`). Profili con 8 campagne (bravo, goffo, tutto Forza) o 4 (rami e facile): i numeri dicono dove sta un muro, non i decimi. I rami, Forza e facile sono stati provati un attimo prima degli ultimi ritocchi.

  | Dungeon | Goffo | Bravo | Bravo tutto Forza | Ramo 1 | Ramo 2 | Ramo 3 | Facile (goffo) |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 1,8 | 1,8 | 1,8 | 1,5 | 1,5 | 1,5 | 1,0 |
  | Prato | 3,1 | 1,4 | 1,8 | 2,5 | 1,5 | 1,5 | 1,5 |
  | Ceppo | 1,8 | 1,9 | 2,1 | 1,3 | 2,3 | 1,5 | 1,0 |
  | Ruscello | 2,4 | 2,0 | 2,3 | 1,5 | 1,8 | 2,8 | 1,0 |
  | Orto | 2,0 | 1,6 | 1,3 | 1,0 | 1,8 | 1,3 | 1,8 |
  | Torbiera | 3,4 | 1,8 | 2,0 | 1,0 | 1,8 | 1,3 | 1,0 |
  | Radici | 5,1 | 1,1 | 1,3 | 1,0 | 1,0 | 1,0 | 1,8 |
  | Faggio | 5,1 | 2,0 | 2,1 | 2,0 | 1,3 | 1,5 | 3,0 |
  | Conca | 3,3 | 2,1 | 3,5 | 1,8 | 2,0 | 2,0 | 1,0 |
  | Lacci | 4,0 | 1,9 | 2,6 | 1,0 | 1,5 | 1,3 | 3,8 |

  Il bravo finisce la campagna al livello 42-44. Il goffo, che sceglie quasi a caso, a difficoltà normale si ferma tra le Radici e il Faggio (6 campagne su 8 finiscono le Radici, 2 il Faggio, nessuna i Lacci); in facile la finisce sempre. Per questo dopo tre ritirate di fila il messaggio di ritorno ricorda la difficoltà facile (`GameState.retreats`). I Lacci restano dal livello 39: dal 38 Armilla cadeva sempre al primo incontro, dal 39 circa quattro volte su dieci. Grigino da solo nel Pozzo arriva in media al piano 15-18, come Chiodino e l'Esca.

- **Bilanciamento di fine dicembre** (`piani`, campagna intera con la Grotta, dopo i guardiani con una regola loro, gli aiuti con misura e le scelte nella storia). Prima e dopo i ritocchi, tentativi medi di chi arriva a ogni dungeon: 24 campagne per goffo, bravo e tutto Forza, 22 (prima) e 24 (dopo) in facile, 24 per il medio, 16 dopo per rami e squadre. Tra parentesi quante campagne del goffo finiscono il dungeon, quando non sono tutte (al massimo 8 tentativi l'uno).

  | Dungeon | Goffo prima | Goffo | Medio | Bravo prima | Bravo | Tutto Forza | Facile prima | Facile |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 1,6 | 1,7 | 1,3 | 1,2 | 1,3 | 1,3 | 1,0 | 1,1 |
  | Prato | 1,8 | 2,0 | 1,8 | 1,5 | 1,6 | 1,5 | 1,1 | 1,1 |
  | Ceppo | 1,6 | 1,8 | 1,3 | 1,2 | 1,4 | 1,4 | 1,0 | 1,0 |
  | Grotta | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 |
  | Ruscello | 1,2 | 2,0 | 1,1 | 1,0 | 1,2 | 1,4 | 1,0 | 1,0 |
  | Orto | 1,9 | 1,6 | 1,0 | 1,1 | 1,0 | 1,1 | 1,1 | 1,0 |
  | Torbiera | 2,5 | 2,0 | 1,1 | 1,2 | 1,0 | 1,4 | 1,0 | 1,0 |
  | Radici | 3,8 (23) | 3,5 | 1,5 | 1,2 | 1,3 | 1,3 | 1,1 | 1,0 |
  | Faggio | 7,3 (6) | 7,0 (13) | 1,7 | 1,7 | 1,5 | 1,6 | 1,1 | 1,0 |
  | Conca | 8,0 (0) | 7,2 (3) | 1,5 | 1,3 | 1,3 | 1,4 | 1,9 | 1,0 |
  | Lacci | | 8,0 (0) | 2,1 | 1,2 | 1,5 | 1,4 | 3,8 | 1,9 |

  Cosa stonava, e cosa è cambiato:
  - **I guardiani della scala stavano fermi.** Se nessuno era a tiro passavano il turno, mentre la squadra li colpiva da lontano: il Gambero grigio perdeva così due turni su tre, l'Ovolo rivale più di metà. Per questo i boss di fine dungeon cadevano quasi sempre al primo incontro, spesso più facili dei guardiani di metà strada. Ora si fanno avanti (vedi Guardiani, sopra). Al primo incontro, bravo, prima e dopo: Ovolo 87% e 65%, Tarlo Antico 100% e 79%, Gambero grigio 100% e 87%, Radice Madre 100% e 90%.
  - **Ruscello** dal livello 14 (era 12) e **Orto** dal 17 (16): ci si arrivava già più forti dei nemici, anche dalla Grotta.
  - **Talpa Anziana** (vita 100, tre livelli in più invece di quattro) e **Scoiattolo** (vita 114, forza 10, una Cincia invece di due) erano due muri: il goffo ci lasciava quasi tutte le sue sconfitte in quei dungeon. Più morbidi anche **Ghiandaia** (vita 108, forza 10) ed **Ermellino** (vita 112, forza 10).
  - **Galaverna** (vita 142, Ifa 11, tre livelli in più) e **Falena Regina** (vita 64, forza 8) cadevano sempre.
  - **Modalità facile** senza l'aumento dei nemici `maturi`: prima i Lacci chiedevano quasi quattro tentativi.

  Altri profili dopo i ritocchi: rami del Micelio 1,0-1,8 fino alla Conca e 1,8-2,2 ai Lacci; squadre Grigino con Esca ed Esca con Ovolo 1,0-1,6, ai Lacci 1,4 e 2,1. Chi salta la Grotta (12 campagne, bravo e medio) trova il Ruscello a 1,3 e 1,6 tentativi. Pozzo delle ife, piano medio goffo / bravo sui piani veri (20 discese a eroe), prima e dopo uguali entro due piani: Amanita 23 / 34, Porcino 32 / 39, Chiodino 18 / 28, Esca 20 / 25, Ovolo 35 / 41, Grigino 20 / 19. Le regole nuove dei guardiani non lo hanno cambiato.

  Da guardare giocando: Grotta, Orto e Torbiera si finiscono quasi sempre al primo colpo se si gioca bene (Grotta anche se si gioca male); Falena Regina, Cetonia, Grillotalpa ed Eco della Quercia cadono quasi sempre. Il goffo a difficoltà normale non finisce la storia: si ferma tra Faggio e Conca, e il gioco gli ricorda la modalità facile. Grigino da solo nel Pozzo si ferma spesso al Tarlo Antico, e cambiare l'ordine dei suoi nodi non aiuta.

### Guardiani con una regola loro

Tutti e 21 i guardiani cambiano allo stesso modo: sotto metà vita (Ovolo al 40%) prendono un aumento di statistiche e una mossa in più. Quello che li distingue sono le mosse, e tre gruppi se le dividono: le muffe (Madre Muffa, il Grigiore, Radice Madre), le corazze (Cervo volante, Ditisco, Cetonia) e chi scava (Tarlo Antico, Talpa Anziana, Grillotalpa). Il primo di ogni gruppo resta semplice, perché è quello che insegna; gli altri prendono **una regola a testa, legata al posto**. A dicembre 2026 Giulio ha scelto i primi tre.

Le regole stanno in `GuardianRules` (`scripts/battle/guardian_rules.gd`, logica pura dentro `FieldCombat`) con i numeri nel campo `regola` di `combatants.json`; i disegni in `tools/guardian_sprites.py`; le battute con cui la squadra le spiega, la prima volta, in `guardiani` di `eventi.json`.

- **Il Grigiore: la muffa.** Parte con cinque caselle di muffa attorno e a ogni giro ne cresce altra (metà se il capo fa solo un passo), fino a un massimo e a 5 caselle da lui. Con poca muffa colpisce molto più piano di prima, con tutta un po' più forte: il numero in percentuale sotto la barra della vita dice quanto. Un colpo di **fuoco** la brucia nella sua area, o tutto attorno al bersaglio se ne prende uno solo; si può puntare anche solo sulla muffa. Dove è bruciata, per tre giri non ricresce. Senza fuoco si vince lo stesso, perché la muffa ha un massimo.
- **Radice Madre: le radici.** Finché una delle due Radici grigie della sua scorta è in piedi, i colpi e gli stati rimbalzano ("Protetta"). Le stesse radici però la legano: protetta, colpisce più piano. Caduta l'ultima è scoperta. In seconda fase ne ricresce una e si ricomincia. Una Radice grigia di passaggio che entra dopo nello scontro non la protegge.
- **Il Ditisco: sott'acqua.** Un turno su tre sparisce, e le bolle salgono sotto un eroe. Esce dopo un'azione del capo, o due passi: c'è sempre il tempo di togliersi dalle caselle con l'acqua mossa (le bolle e le quattro attorno). Chi resta viene travolto. Sott'acqua non si colpisce, e veleno e fuoco si fermano. I compagni si spostano da soli. Al posto del Tuffo ha Dalle bolle.

Nella schermata classica non c'è il pavimento: vale solo la protezione delle radici (senza la ricrescita), il Grigiore e il Ditisco combattono come prima.

**Effetto sulla difficoltà.** Stesso scontro rigiocato con e senza regola (`bravo confronta=<guardiano> banco=regole`, 240 per parte, nell'arena a squadra fresca). Per restare vicini a prima, Radice Madre ha meno vita (80 invece di 112, 6,5 a livello invece di 9).

| Guardiano | Vittorie prima | Vittorie dopo | Danno subito prima | Danno subito dopo |
| --- | --- | --- | --- | --- |
| Il Grigiore | 99% | 100% | 329 | 353 |
| Radice Madre | 100% | 100% | 321 | 350 |
| Il Ditisco | 100% | 100% | 57 | 74 |

(Ritocchi fatti dopo queste misure: la vita di Radice Madre da 82 a 80 e la potenza di Dalle bolle da 1,6 a 1,3, quindi i due valori finali sono un po' più bassi.) Sui piani veri (`piani bravo`, 27 campagne per parte, gli stessi semi, numeri finali) tutte le campagne finiscono; al primo incontro il Grigiore cade 20 volte su 21 (prima 19 su 21), Radice Madre 20 su 21 (prima 22 su 22), il Ditisco 27 su 27 (come prima). Tentativi medi: Ruscello 1,00 (1,00), Torbiera 1,26 (1,30), Radici 1,30 (1,22). I dungeon dopo non hanno regole nuove, ma i semi divergono: Faggio 1,26 (1,33), Conca 1,22 (1,22), Lacci 1,81 (1,56). Pozzo e altri profili non riprovati.

Restano da decidere, se queste piacciono:

- **Cetonia**: le elitre rimandano i colpi da davanti; va presa di fianco.
- **Talpa Anziana**: fa crollare pezzi di soffitto che chiudono le strade.
- **Grillotalpa**: traccia un solco dritto, e al giro dopo colpisce chi è rimasto in riga.

### Il primo piano guidato

Il combattimento sulla mappa si impara giocando, non leggendo: niente schermate di spiegazione, niente pausa. Porcino, che ha già fatto spedizioni, accompagna Amanita e dice la cosa giusta nel momento in cui serve, in un fumetto sopra la testa (lo stesso degli eventi dei piani). Sotto, un **bigliettino** di carta appuntato con una spina mostra solo i tasti di quello che ha appena detto (`TutorialNote`, `scripts/ui/tutorial_note.gd`; tasti presi dai comandi veri, o dal controller). Il bigliettino resta nove secondi e si toglie da solo.

I passi stanno in `data/tutorial.json` (logica in `Tutorial`, `scripts/dungeon/tutorial.gd`), ognuno parte da una cosa che succede:

| Passo | Quando | Cosa insegna |
| --- | --- | --- |
| Camminare | si entra nel primo piano | si cammina, i compagni vengono dietro, si corre |
| Attaccare | comincia il primo scontro | si urta il nemico per colpirlo |
| Curarsi | tocca al capo con meno del 40% di vita | la rugiada dallo zaino, tra le mosse |
| Le mosse | due turni dopo il primo nemico | Invio apre le mosse, il gioco aspetta |
| Fin dove arriva | si aprono le mosse | gittata e costo: le mosse forti prendono più tempo |
| Prendere la mira | si prende la mira | caselle gialle e numero del danno sopra il nemico |
| Le caselle rosa | si aprono le mosse stando dentro il rosa | le caselle di pericolo del prossimo giro |
| I compagni | tre turni dopo "Le mosse", con un compagno | i compagni fanno da soli, la voce Compagni |
| Dopo lo scontro | finisce il primo scontro | si recupera camminando, si raccoglie |

Al massimo un passo ogni due turni del capo, così c'è il tempo di provare quello che si è appena sentito; i passi legati al menu partono subito, perché il giocatore è lì. Ogni passo si vede una volta sola per partita (`GameState.tutorial_seen`, nel salvataggio) e resta negli **Appunti** del diario (J), con la battuta e i tasti, da rileggere. Il tutorial parte solo in una partita che comincia (nessun dungeon completato), solo negli scontri sulla mappa e mai nel Pozzo. Se in squadra non c'è Porcino, le stesse cose le dice Amanita tra sé.

### La prima mezz'ora: imparare a crescere

Corpo, Micelio e legami arrivano quasi insieme: al livello 2, dopo quattro o cinque nemici, ci sono già Nutrienti e un punto Micelio, e il primo filo spunta dopo dodici nemici. Prima lo diceva solo una riga in basso con quattro numeri. Ora li spiega Porcino, con gli stessi passi di `tutorial.json`, **una lezione per piano al massimo** (`lezione`), camminando e senza nemici attorno:

| Lezione | Quando | Poi, nel pannello |
| --- | --- | --- |
| Crescere | la prima volta che ci sono Nutrienti | Il corpo (cosa fanno cappello, gambo e radici), Un altro che ha fame (Q/E, e all'Anello si ricomincia), Gli anelli di crescita (al primo che si chiude) |
| Sotto l'erba | da un piano dopo, con un nodo pronto | I tre fili, Dove i fili si incrociano (dopo il primo nodo) |
| Un filo tra noi | da un piano dopo ancora, al primo legame | I legami (salire sull'erba e scegliere un compagno) |

- **Nei pannelli** le parole stanno su un biglietto col ritratto (`PanelGuide`, `scripts/ui/panel_guide.gd`), nello spazio che all'inizio è vuoto. Non ferma i comandi e si toglie da solo quando si è fatto quello che dice.
- **Chi ci arriva da solo non si sente spiegare quello che ha già fatto** (`saputo`): il passo va dritto negli Appunti. Le condizioni le calcola `GameState.growth_flags`.
- **Un germoglio** accanto al ritratto, nel riquadro della squadra in spedizione, dice chi ha qualcosa da spendere: vale per tutta la partita.
- L'avviso di livello è uno solo per chi sale insieme, senza i conti: quelli stanno nella squadra.

### Come si provano IA e bilanciamento

Tre strumenti, tutti in `tools/balance_sim.gd`, dal più veloce al più fedele:

1. **Arena** (di base). Ogni piano sono tre scontri estratti a caso più il guardiano, in una stanza 16×10 con una colonna. Veloce (una campagna in 3-5 secondi): serve per le prove grandi (200 campagne per ogni profilo di giocatore) e per il banco di prova.
2. **Banco di prova dell'IA** (`bravo confronta=tutti banco=<variante>`). A ogni guardiano incontrato la prima volta, lo stesso scontro si rigioca 20 volte con la variante dell'IA accesa e 20 spenta, partendo dallo stesso punto (stessa squadra, stessi PV, stesso zaino). Il confronto è a coppie, quindi il rumore delle campagne diverse sparisce: bastano 30 campagne (circa 22.000 scontri) per vedere differenze di un punto percentuale. Si guarda: vittorie, danno subito per scontro, azioni e danno per azione. `banco=regole` accende e spegne invece le regole dei guardiani (`GuardianRules`), e `confronta=` accetta più nomi separati da virgole: finiti quelli, si passa alla campagna dopo. Una variante si tiene solo se migliora in tutte le copie lanciate con semi diversi (`semi_da=0`, `1000`, `2000`).
3. **Piani veri** (`piani`). Le spedizioni si giocano sui piani generati come nel gioco: il capo esplora le stanze più vicine (circa il 70%) e raccoglie gli oggetti che vede, i nemici girano coi loro comportamenti ed entrano nello scontro quando vedono la squadra, il giro è quello di `DungeonRun._field_round`. Gli scontri nascono dove capitano (corridoi, porte, stanze) e i danni si accumulano da uno scontro all'altro. Più lento (circa 25 secondi a campagna) ma più vicino a una partita vera. Stampa anche le metriche degli scontri: giri per scontro, quota di scontri nei corridoi, danno subito, come passano i loro turni compagni e nemici (azione, passo, attesa, fermi lontano dai nemici) e dopo quanti giri un compagno dà la prima mano. `diagnosi=N` stampa i casi di chi resta fermo (posizione, vicini, nemico più vicino, mossa scelta).

Profili di giocatore: goffo (sceglie le mosse quasi a caso, cura tardi), bravo (il capo sceglie con la stessa IA dei compagni), `medio` (cresce e si veste come il bravo, ma una mossa del capo su due è a caso: il più vicino a una persona vera), `punti=forza` (min-maxing), `ramo=0/1/2` (ogni eroe punta su un solo ramo del Micelio), `facile`, `squadra=esca,ovolo` (altri compagni al posto di Porcino e Chiodino). Alle scelte della storia si risponde a caso. `pozzo piani` gioca il Pozzo sui piani veri. Per ogni dungeon si stampa anche chi ferma la squadra (`cade su`). Nei grafici di prova si confrontano sempre gli stessi semi.

Come si è lavorato sull'IA (dicembre 2026): Giulio ha notato che Porcino, quando vede un nemico, resta fermo e aiuta solo dopo un po'. Il simulatore sui piani veri ha mostrato due cause: i compagni con poca Ifa camminavano più lenti del capo (vedi Velocità) e nei corridoi larghi una casella restavano chiusi dietro di lui, rinunciando anche alle mosse che potevano fare da lì. Corretti il tempo e la regola dell'avvicinamento, poi ogni idea nuova è passata dal banco:

| Variante | Vittorie con / senza | Danno subito con / senza | Esito |
| --- | --- | --- | --- |
| Guardare un passo avanti (`guarda_avanti`) | 93,2% / 92,1% | 194 / 206 | tenuta |
| Concentrare i colpi sui nemici più pericolosi (`fuoco`) | 93,7% / 94,1% | 187 / 184 | scartata |
| Stare sparpagliati contro i nemici con attacchi ad area (`sparpagliati`) | 92,5% / 93,4% | 199 / 192 | scartata |

(Le tre righe: 30 campagne bravo, 13 guardiani, 20 + 20 scontri ciascuno, circa 22.000 scontri per riga.)

Aiuti con misura (dicembre 2026): Giulio ha notato che i compagni partono lontani e usano troppe mosse di supporto. Le metriche nuove di `piani` (mosse dei compagni divise in colpi, cure e aiuti, aiuti di fila e da lontano, distanza dal capo a inizio scontro) lo confermano; `ia=aiuti` gioca come prima. Tre campagne bravo e due goffe per parte, dagli stessi semi:

| | Prima | Dopo |
| --- | --- | --- |
| Aiuti sulle mosse dei compagni, goffo | 71-87% | 40-43% |
| Aiuti nei primi due giri, goffo | 82-85% | 59-63% |
| Tentativi per 10 dungeon, bravo | 12, 12, 13 | 14, 13, 15 |

Sui guardiani (`banco=misura`, cinque guardiani, 300 scontri per parte): vittorie 97% con misura, 99% senza; danno subito 222 contro 212. Il prezzo è piccolo e si tiene: i compagni combattono invece di potenziarsi. Provato anche: contare per intero la strada fino ai nemici (meno aiuti ancora, ma più danni dai guardiani) e stimare lunghi il doppio tutti gli scontri (nei primi giri tornavano troppi aiuti).

Idee a tema: Spore come risorsa di gruppo, stati che si propagano (Infestazione), campo Umido o Secco, azioni combinate (Simbiosi).

## Statistiche e progressione

Ripensata a dicembre 2026 (Giulio: "ora che il gioco ha un'anima"). Un fungo non ha una tabella di sei numeri: ha un corpo. Le statistiche sono le stesse di prima, ma stanno dove crescono.

| Parte | Statistiche | Anelli di crescita (6, 18, 36 e 60 Nutrienti spesi lì) |
| --- | --- | --- |
| **Cappello** | **Scorza** (difesa; nei dati è ancora `cappello`), **Spora** (danno delle abilità di spore; rinforza veleno +Spora/4, cure +Spora/2, difese +Spora/6, Forza+ +Spora/5, rallentamenti +Spora×2; gli oggetti non ne dipendono) | Pelle liscia (veleno e fuoco a metà), Lamelle piene (una spora a inizio scontro), Cappello calato (comincia al riparo), Spore tenaci (gli effetti durano un turno in più) |
| **Gambo** | **Vigore** (punti vita), **Forza** (danno dei colpi) | Polpa soda (1 PV a turno), Slancio (primo colpo +30%), Duro da abbattere (una volta resta in piedi con 1 PV), Fibra antica (sotto metà vita +25%) |
| **Radici** | **Linfa** (energia delle abilità), **Ifa** (velocità, frequenza dei turni) | Radici pronte (primo turno subito), Radici bagnate (4 linfa a inizio scontro), Niente sprechi (abilità -1 linfa), Sete (4 linfa da ogni nemico battuto) |

Sono anche i tre posti dell'equipaggiamento (copricapo, amuleto, radici), e nella scheda stanno accanto alla loro parte.

- Ogni livello: crescita fissa per specie (`crescita` in `data/combatants.json`, anche decimale) + 3 Nutrienti liberi. Esperienza per salire: 10 + livello × 8 + livello². Un gradino vale +3 Vigore, +2 Linfa o +1 nelle altre (logica in `scripts/battle/progression.gd`).
- **Gradini che costano di più.** I primi 12 gradini di una statistica costano 1 Nutriente, i successivi 12 ne costano 2, poi 3. Prima i punti oltre la soglia valevano di nascosto un terzo: ora il costo si vede prima di spendere, e l'anello della parte cresce comunque.
- **I Nutrienti si spendono dove si è**: dalla squadra (Tab) anche in spedizione. Per riaverli indietro serve l'Anello delle fate (R).
- **Tratti** (`Traits`, `scripts/battle/traits.gd`): le regole in più di anelli, intrecci, legami ed equipaggiamento hanno gli stessi nomi, si sommano e si applicano in `BattleState`, uguali sulla mappa e nella schermata classica.
- **Legami** (`Bonds`, `data/legami.json`): tra due eroi che combattono insieme spunta un filo. Cresce con i nemici battuti insieme: 12 per il **Filo** (una piccola statistica a tutti e due), 60 per la **Treccia** (raddoppia), 160 per l'**Intreccio** (un tratto). Vale solo se sono in squadra tutti e due, e non nel Pozzo, dove si scende da soli. Quindici coppie, ognuna con il suo nome e una riga su di loro; si vedono nel Micelio, sotto l'erba. Le scene della storia possono aspettare un legame (`legame:<a>:<b>:<grado>`).
- **Salvataggi di prima**: `Progression.migrate` converte i punti già spesi in gradini al prezzo nuovo e ridà i Nutrienti che avanzano, i nodi cresciuti restano, i legami partono dai nemici già nel bestiario (`Bonds`).
- **Livelli:** la campagna principale porta la squadra dal livello 1 a circa 30. Ogni eroe ha un Micelio di 22 nodi (18 sui fili, tre intrecci e il cuore), ne fa crescere circa la metà e porta 4 abilità in battaglia: più si sale, più le scelte contano.
- **Bilanciamento (simulato con `tools/balance_sim.gd`, 200 campagne, ritentando finché un dungeon non è completato).** Dopo le prime prove vere il gioco era troppo facile (Amanita con tutti i punti in Forza abbatteva quasi tutto in un colpo), quindi:
  - **Nemici più forti**: vita ×1,7, forza ×1,4, spora ×1,15 (dopo l'equipaggiamento; prima ×1,55 e ×1,3, e prima ancora del Micelio ×1,4, ×1,2, ×1,1) (`"nemici"` in `combatants.json`), che entrano piano piano e sono pieni dal livello 8 dei nemici, così la Lettiera resta un tutorial gentile.
  - **Gradini sempre più cari** (sopra): chi divide i Nutrienti tra tre statistiche ne compra parecchi di più di chi mette tutto su una (a livello 30, 87 Nutrienti: 61 gradini contro 41). (Fino a dicembre 2026 c'era una soglia nascosta, uno per livello.)
  - **La Scorza conta di più**: ogni colpo perde il 60% della difesa del bersaglio (prima il 50%).
  - **Nemici meno prevedibili**: non colpiscono sempre l'eroe con meno vita. Scelgono a caso, ma pesato: chi ha fatto più danni (o curato di più) in questa battaglia attira molti più colpi, poi chi li ha appena colpiti e chi è quasi a terra; chi è al riparo attira la metà. Un attaccante di vetro, tutto Forza e niente Vigore, diventa il bersaglio preferito.

  Tre giocatori simulati: **goffo** (mosse semi casuali, punti a caso), **bravo** (cura sotto il 40%, la mossa con più danno atteso sul nemico più debole) e **bravo tutto in Forza** (`bravo punti=forza`, il min-maxing). Campagna principale (`-- 200 salta=grotta`), tentativi medi per dungeon e guardiani battuti al primo incontro dal giocatore bravo:

  | Dungeon | Goffo | Bravo | Bravo tutto Forza | Guardiani (bravo) |
  | --- | --- | --- | --- | --- |
  | Lettiera | 1,7 | 1,3 | 1,3 | Cervo volante 92%, Madre Muffa 76% |
  | Prato | 1,4 | 1,5 | 1,6 | Mantide 99%, squadra di Poggio Dorato 46% |
  | Ceppo | 1,9 | 1,5 | 1,8 | Capitana Formica 73%, Tarlo Antico 79% |
  | Ruscello | 2,6 | 2,0 | 2,5 | Ditisco 82%, Gambero grigio 33% |
  | Torbiera | 2,4 | 2,3 | 2,6 | Rospo Grigio 87%, Grigiore 20% |
  | Radici | 1,8 | 1,7 | 1,6 | Talpa Anziana 96%, Radice Madre 49% |

  Prima di questi cambi il giocatore bravo finiva quasi ogni dungeon al primo tentativo (1,0-1,5) e batteva tutti i guardiani tranne il Grigiore più del 90% delle volte. Ora i boss sono muri veri, soprattutto Gambero grigio e Grigiore: si ritenta con qualche livello in più, oggetti e una squadra pensata. Il min-maxing non conviene più: tutto in Forza va come o peggio di punti divisi. Obiettivo per i prossimi ritocchi: giocatore bravo tra 1,3 e 2,3 tentativi, boss tra il 20% e l'80%.

  **Dopo il Micelio delle abilità.** Il simulatore ora sblocca i nodi come un giocatore: il bravo segue l'ordine consigliato e porta in battaglia le abilità più nuove, il goffo sblocca a caso tra i nodi aperti; tutti spendono i punti anche in spedizione. Così si è visto che il vecchio simulatore sottovalutava il giocatore bravo (non cambiava mai le 4 abilità di partenza): con le abilità migliori in mano la campagna finiva quasi tutta al primo tentativo. Ritocchi: Volva vorace (potenza 1,6 a 1,35, assorbe il 30%), Grappolo infinito e Assalto del grappolo (0,45 a 0,4 a colpo) che dominavano, nemici un po' più forti (sopra), Radici profonde dal livello 23 invece che 22 e i suoi due guardiani con due livelli in più invece di uno. Con `ramo=N` ogni eroe punta prima tutto sul ramo N, per vedere che ogni build regge:

  | Dungeon | Goffo | Bravo | Bravo tutto Forza | Ramo 1 | Ramo 2 | Ramo 3 |
  | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 1,9 | 1,5 | 1,5 | 1,5 | 1,5 | 1,5 |
  | Prato | 1,8 | 1,6 | 1,7 | 1,6 | 1,6 | 1,6 |
  | Ceppo | 2,5 | 1,5 | 1,7 | 1,4 | 1,8 | 1,4 |
  | Ruscello | 2,7 | 1,5 | 1,8 | 1,2 | 1,6 | 1,1 |
  | Torbiera | 2,5 | 1,5 | 1,8 | 1,5 | 1,4 | 1,3 |
  | Radici | 2,6 | 1,2 | 1,3 | 1,3 | 1,2 | 1,6 |

  Guardiani battuti al primo incontro dal giocatore bravo: Cervo volante 93%, Madre Muffa 61%, Mantide 87%, squadra di Poggio Dorato 51%, Capitana Formica 66%, Tarlo Antico 94%, Ditisco 88%, Gambero grigio 57%, Rospo Grigio 95%, Grigiore 59%, Talpa Anziana 91%, Radice Madre 85%. Nessun ramo è una trappola e nessuno rompe il gioco (tra 1,1 e 1,8 tentativi); il min-maxing in Forza resta un po' peggio dei punti divisi.

  **Tre guardiani più duri** (cadevano al primo incontro più del 90% delle volte): Rospo Grigio (vita 90, forza 11, in seconda fase anche Forza +3, due livelli in più), Tarlo Antico (vita 115, forza 10, cappello 7, tre livelli in più), Talpa Anziana (vita 120, forza 13, scorta talpa e millepiedi, cinque livelli in più). La Talpa usava per errore la Scossa del bosco di Porcino (le due mosse avevano lo stesso id, ora ha di nuovo il suo Terremoto). Al primo incontro ora cadono così: Rospo Grigio 70% (goffo 34%), Tarlo Antico 76% (goffo 25%), Talpa Anziana 82% (goffo 57%). Tentativi del giocatore bravo: Ceppo 1,6, Torbiera 1,7, Radici 1,3; del goffo 2,7, 3,1 e 2,9.

  **Scrigni, stanze segrete e fonti** (dungeon finali): con due scrigni per piano e fonti frequenti i boss finali diventavano troppo facili, quindi uno scrigno per piano e fonti tra il 20% e il 30%. Il simulatore trova metà degli scrigni nascosti, entra nella stanza segreta solo con l'Esca in squadra e beve alla fonte. Tentativi del bravo: Ruscello 1,4, Torbiera 1,6, Radici 1,4 (goffo 2,4, 3,0, 2,9). Guardiani al primo incontro, bravo (goffo): Ditisco 90% (85%), Gambero grigio 71% (20%), Rospo Grigio 67% (39%), Talpa Anziana 73% (60%), Radice Madre 88% (15%), Grigiore 70% (29%). La Radice Madre era poco sopra l'obiettivo per il bravo: ora ha vita 110 (era 90) e tre livelli in più invece di due. Al primo incontro la batte il 78% dei bravi, l'80% di chi mette tutto in Forza e l'11% dei goffi; tentativi alle Radici: bravo 1,5, goffo 3,1.
- **Equipaggiamento** (deciso a dicembre 2026, al posto dei Simbionti della Serra): tre posti per eroe, **copricapo**, **amuleto** e **radici** (`data/equipaggiamento.json`, logica pura in `Equipment`, `scripts/battle/equipment.gd`). Ogni pezzo dà statistiche (anche in meno: la Scaglia di corteccia rallenta) e a volte un tratto in battaglia: `rigenera` (PV a ogni proprio turno), `linfa_turno`, `spore_inizio` (spore della squadra a inizio battaglia), `veleno_dimezzato`, `spine` (chi colpisce con la Forza si punge), `rapido_inizio` (il primo turno arriva subito). Ogni pezzo è unico: la Bottega ne vende 9 (tre all'inizio, gli altri dopo Lettiera, Prato, Ceppo e Ruscello, da 30 a 170 ghiande) e gli altri 13 li lascia un guardiano la prima volta che cade (`guardiano` nel pezzo; lo si tiene anche se la spedizione va male, perché non sta nello zaino). Si indossa all'Anello delle fate (terza colonna, Invio passa al pezzo dopo), si guarda nella squadra (Tab). I pezzi indossati stanno nel progresso dell'eroe (`gear`), quelli posseduti in `GameState.gear`.

  | Posto | Bottega | Guardiani |
  | --- | --- | --- |
  | Copricapo | Cappuccio di ghianda, Petalo di papavero, Fronda di felce, Scaglia di corteccia | Corno di cervo volante (Cervo volante), Elmo di chela (Gambero grigio), Corona di nebbia (Grigiore) |
  | Amuleto | Sasso forato, Goccia d'ambra, Cuore di muschio | Seme d'ortica (Mantide), Conchiglia dorata (Poggio Dorato), Lucciola in ampolla (Falena Regina), Gemma di torba (Rospo Grigio) |
  | Radici | Ife intrecciate, Radichette svelte, Zoccolo di terra | Zampette di formica (Capitana Formica), Radice della Quercia (Tarlo Antico), Zampe di ditisco (Ditisco), Artigli di talpa (Talpa Anziana), Radice viva (Radice Madre, dopo il finale) |

  **Bilanciamento con l'equipaggiamento** (100 campagne, `salta=grotta`). Con i primi bonus il giocatore bravo tornava a finire tutto al primo tentativo (1,0-1,2), quindi: bonus tagliati di circa un terzo, pezzi unici (la Bottega vende ognuno una volta), nemici a vita ×1,7 e forza ×1,4 (erano ×1,55 e ×1,3), Ceppo dal livello 10, Ruscello dal 12 e Torbiera dal 19 (uno in più ciascuno). Il simulatore compra i pezzi (il bravo i migliori, il goffo a caso) tenendo 40 ghiande di scorta e li indossa; `senza_equip` gioca senza.

  | Dungeon | Goffo | Bravo | Bravo senza equip. | Bravo tutto Forza | Ramo 1 | Ramo 3 |
  | --- | --- | --- | --- | --- | --- | --- |
  | Lettiera | 2,0 | 1,6 | 1,6 | 1,6 | 1,6 | 1,6 |
  | Prato | 1,9 | 1,4 | 1,9 | 1,4 | 1,4 | 1,4 |
  | Ceppo | 2,9 | 1,7 | 2,3 | 2,2 | 1,6 | 2,0 |
  | Ruscello | 2,7 | 1,5 | 1,6 | 1,5 | 1,1 | 1,1 |
  | Torbiera | 2,6 | 1,8 | 1,8 | 2,0 | 1,8 | 1,6 |
  | Radici | 3,2 | 1,4 | 1,3 | 1,6 | 1,6 | 1,8 |

  Guardiani al primo incontro, bravo con equipaggiamento: Cervo volante 86%, Madre Muffa 56%, Mantide 91%, Poggio Dorato 64%, Capitana Formica 56%, Tarlo Antico 81%, Ditisco 85%, Gambero grigio 65%, Rospo Grigio 49%, Grigiore 73%, Talpa Anziana 88%, Radice Madre 68%. Tutto in Forza: Capitana Formica 21% e Grigiore 28%, il min-maxing resta rischioso. L'equipaggiamento aiuta soprattutto al Prato e al Ceppo e non rompe il gioco: tutti i profili restano tra 1,1 e 2,3 tentativi (il goffo un po' più su di prima). Il Ruscello resta il dungeon più facile per chi segue un ramo del Micelio, come già prima dell'equipaggiamento.
- **Bilanciamento con corpo, intrecci e legami** (dicembre 2026, campagna intera con i dungeon della seconda parte, simulata sulla mappa a piccoli blocchi: 6 campagne a profilo per goffo, bravo e regole di prima, 4 per gli altri; sono pochi, i numeri dicono l'ordine di grandezza). Prima misura: ogni profilo bravo finiva tutto al primo tentativo. Le cause erano due:
  - **Nemici tenuti fermi.** Con abbastanza Ifa e linfa la squadra rallentava il nemico a turno e lui non agiva quasi mai (0,4 azioni a scontro contro Armilla). Ora un rallentamento toglie al massimo 0,6 turni e vale la metà per ogni volta di fila, finché il nemico non agisce; chi dà una spinta in avanti non spinge sé stesso. Vale per tutti, anche per i nemici.
  - **Linfa senza fondo.** La linfa a ogni turno di un legame e di un anello bastava a non restare mai a secco: ora la danno a inizio scontro (`linfa_inizio`). Mille fili costa 8 linfa e ne ridà 3.
  - In più i nemici crescono di pari passo (`nemici.maturi` in `combatants.json`): dal livello 8 al 46 si aggiungono fino a 0,8 al moltiplicatore della vita, 0,4 alla forza e 0,35 alla spora. Scoiattolo, Ghiandaia, Ermellino e Talpa Anziana un po' più gentili, Eco della Quercia e Armilla un po' più duri.

  Tentativi medi per dungeon (dove tutti fanno 1,0-1,3 sono saltati: Lettiera, Prato, Ceppo, Grotta, Ruscello e Orto):

  | Dungeon | Goffo prima | Goffo | Bravo prima | Bravo | Tutto Forza | Tutto Ifa | Ramo 1 | Ramo 2 | Ramo 3 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | Torbiera | 2,5 | 2,2 | 1,5 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 |
  | Radici | 2,5 | 2,2 | 1,2 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 | 1,0 |
  | Faggio | 5,0 | 6,0 | 1,3 | 1,7 | 1,0 | 1,0 | 1,2 | 2,0 | 1,8 |
  | Conca | 3,2 | 5,5 | 4,7 | 1,2 | 1,2 | 2,2 | 1,8 | 1,0 | 1,5 |
  | Lacci | 7,3 | 7,0 | 2,7 | 1,2 | 1,5 | 1,8 | 1,2 | 1,0 | 1,0 |

  Ogni build regge e nessuna domina. Restano due cose da guardare quando si gioca davvero: fino all'Orto chi gioca bene vince quasi sempre al primo colpo (era così già prima), e in fondo chi gioca bene fatica un po' meno di prima. La manopola è `maturi`.

  Pozzo delle ife (12 discese a eroe), piano medio goffo / bravo: Amanita 23 / 32, Porcino 35 / 38, Chiodino 17 / 27, Esca 18 / 22, Ovolo 35 / 39, Grigino 19 / 17. Gli eroi sono più vicini tra loro di prima (Porcino e Ovolo arrivavano a 56 e 49 da bravi, Chiodino a 17).
- Ridistribuzione libera all'Anello delle fate.
- **Pozzo delle ife** (dungeon infinito, deciso a dicembre 2026; `pozzo` in `dungeons.json` con `"infinito": true`, logica pura in `Endless`, `scripts/dungeon/endless.gd`). Si apre dopo le Radici profonde (momento della storia "Il pozzo sotto la Quercia"). Si scende **da soli**, con un eroe scelto alla partenza (sinistra/destra), **dal livello 1, senza compagni né equipaggiamento**, con lo zaino del pozzo (2 Gocce di rugiada e un Seme di ritorno). I progressi veri si mettono da parte (`GameState._main`) e tornano all'uscita: la crescita del pozzo non resta, si tengono solo le ghiande trovate; il piano più profondo è il record (`endless_best`, si salva). Durante la discesa non si salva.
  - Ogni 5 piani il pozzo prende aspetto, nemici e guardiani di un dungeon della campagna (Lettiera, Prato, Ceppo, Grotta, Ruscello, Torbiera, Radici, poi si ricomincia). Il livello dei nemici cresce a ogni piano e sempre più in fretta: 1 + 0,65 × (piano − 1) + 0,012 × (piano − 1)², così anche l'eroe più forte prima o poi cede.
  - Da soli i nemici sono più deboli (`nemici_ridotti`: vita ×0,5, forza ×0,5, spora ×0,55; i guardiani `guardiani_ridotti` ×0,4/×0,42/×0,45, senza scorta e senza livelli in più), nei primi 10 piani si combatte un nemico alla volta, poi al massimo due; scendendo di piano si recupera di più (75% di PV e linfa, 3 linfa dopo ogni battaglia).
  - Ogni 5 piani un guardiano custodisce la scala e lascia un pezzo di equipaggiamento, indossato subito: uno dei più forti che il tratto raggiunto permette (`Endless.gear_reward`).
  - I punti Nutrienti nel pozzo si spendono dalla squadra (Tab), il Micelio come sempre con M.
  - Bilanciamento (`balance_sim.gd -- 100 pozzo [bravo]`, ogni eroe da solo finché cade): piano medio raggiunto, goffo / bravo: Amanita 13 / 29, Porcino 35 / 49, Chiodino 11 / 15, Fungo dell'esca 14 / 32, Ovolo 38 / 51. Si cade soprattutto sui piani normali, non su un guardiano in particolare. Porcino e Ovolo da soli reggono di più (tanto Cappello, si curano); Chiodino, che vive in gruppo, è la discesa più difficile.
- **Accessibilità** (Opzioni): **Testo grande** (elenchi, dialoghi ed etichette passano a un font liscio e più grande; i titoli restano uguali, `UiFont.large`), **Difficoltà facile** (nemici a vita ×0,6, forza ×0,65, spora ×0,7 e senza l'aumento dei nemici `maturi`, `"facile"` in `combatants.json`, `BattleState.easy`; se la squadra si ritira non si perde niente; si cambia quando si vuole) e **Colori per daltonici** (`ColorFilter`, un filtro sopra tutto lo schermo che corregge i colori per protanopia, deuteranopia o tritanopia). In facile il giocatore goffo finisce ogni dungeon in 1,0-1,1 tentativi, i Lacci in 1,9.

## Interfaccia e grafica

- **Risoluzione.** Il gioco è pensato a 640×360 ma si disegna alla risoluzione della finestra (stretch `canvas_items`, scala intera): gli sprite restano pixel art ingranditi (filtro Nearest), il testo usa tutti i pixel dello schermo e si legge bene anche a schermo intero (F11 o Alt+Invio, la scelta si ricorda).
- **Stile delle scritte** (dicembre 2026, Giulio: si leggevano, ma sembravano appiccicate sopra il gioco). Regola: ogni scritta sta su una cosa del bosco (carta, legno, corteccia), i disegni dell'interfaccia sono pixel art con i pixel grandi come quelli della mappa (scala 2), a gradini, mai cerchi o poligoni lisci. I nomi dei personaggi non galleggiano: compaiono solo su chi si ha davanti, o nel dialogo. I pezzi nascono in `tools/ui_sprites.py` (`art/ui`): `UiDraw.patch` disegna le cornici che si allungano (`pannello`, `foglio`, `tavoletta`, `fumetto`, `tasto`, `nastro`), `UiDraw.symbol` i simboli, `UiDraw.emote` i segni di chi parla.
- **Font** (`art/fonts`): **Sottobosco**, disegnato per Funghesca un pixel alla volta (`tools/make_font.py`: ogni lettera è un disegno nel file), in due tagli, normale per testo, dialoghi e titoli, piccolo per etichette e suggerimenti. Un suo pixel è un pixel logico, quindi si usa solo a 16 e ai multipli interi (32 per i cartelli, 64 per il titolo). Una lettera nuova si aggiunge lì; un test controlla che non ne manchi nessuna. Con **Testo grande** il testo passa a Fredoka (OFL), liscio e più grande. I numeri dei danni sono in Jersey 10 (OFL). `UiFont` sceglie font e dimensione. Le frecce dei tasti e i simboli (spunta, stellina) si disegnano con `UiDraw`, perché i font non li hanno.
- **Pannelli** (`UiDraw`): cornice di corteccia col muschio sul bordo e due funghetti che ci crescono sopra, titolo su un foglietto strappato tenuto da una puntina, riga scelta con la barretta miele e una foglia che indica, tasti dei comandi come tasselli di legno.
- **Bacheca del Nodo del Micelio**: le missioni sono bigliettini appuntati con una puntina colorata (rossa nuova, azzurra in corso, verde fatta); quella scelta si legge come una lettera, con la firma di chi la manda e un timbro.
- **Dialoghi**: un foglio cucito a un ramo (muschio, funghetti e foglie ci crescono sopra), la battuta scritta a inchiostro, il ritratto in una fetta di ceppo e il nome su una tavoletta inchiodata al ramo. Le battute possono avere un'espressione (terzo elemento: `felice`, `arrabbiato`, `preoccupato`, `sorpreso`): i funghi hanno un ritratto per ognuna (`art/characters/<nome>_volti.png`, occhi, sopracciglia e bocca da `tools/mushroom_sprites.py`) e il ritratto fa un gesto (saltella, trema, fa un balzo); un fumettino accanto al ritratto, e uno uguale sopra la testa di chi parla sulla mappa, mostra il segno (puntini, stella, segno della rabbia, goccia, punto esclamativo: `UiDraw.emote`). Il testo si scrive lettera per lettera (velocità dalle Opzioni: lenta 30, normale 60, veloce 120 lettere al secondo, o subito); Invio lo mostra tutto, poi passa alla battuta dopo: una foglia che dondola dice che ce n'è un'altra. Ogni frase deve stare in quattro righe (c'è un test).
- **Nomi e cartelli sulla mappa** (`VillageLayer`): i posti hanno un cartello di legno su un paletto; le persone un foglietto col nome e `[Invio] Parla`, solo quando le si guarda. La telecamera ingrandisce la mappa due volte, quindi lì le parole si disegnano a metà. In alto a sinistra una tavoletta col nome del posto e le ghiande (`PlaceSign`).
- **Scene** (`"scena"` nei momenti di `storia.json`): quando c'è una storia da raccontare si comincia accanto a Nonna Morchella; chi arriva (un compagno nuovo, i rivali di Poggio Dorato) entra camminando dalla tana delle spedizioni e si ferma vicino alla squadra; gli ospiti alla fine se ne vanno da dove sono venuti, anche a metà dialogo (`"escono"`).
- **Terreni** (`tools/terrain_tiles.py`, dicembre 2026). Prima tutti i dungeon avevano lo stesso pavimento a puntini e le stesse pareti, ricolorati. Ora ognuno ha i suoi materiali: foglie cadute e terra con le radici (Lettiera), erba e siepi (Prato), venature, nodi e anelli del legno (Ceppo), lastre crepate con il muschio che fa luce (Grotta), greto, acqua fonda e cascatelle (Ruscello), solchi e muretti di mattoni (Orto), sfagno e pozze (Torbiera), radici intrecciate (Radici), corteccia liscia e chioma d'autunno (Faggio), dune di neve e ghiaccio (Conca), cordoni neri (Lacci). Regole: il pavimento resta calmo (due toni vicini e pochi particolari), la parete è più lavorata; i disegni attraversano le caselle (toppe da 4x4 che si ripetono senza giunte); i bordi tra parete e pavimento sono irregolari. Il laghetto della Radura si disegna un pixel alla volta, con la riva che ondeggia.
- **Sfondi della battaglia classica** (`tools/battle_sprites.py`, `art/battle/<terreno>.png`, dicembre 2026). Prima la schermata classica aveva un solo bosco viola a forme lisce per tutti i dungeon. Ora ogni terreno ha la sua scena ad altezza di fungo: la radura tra i tronchi (Lettiera), ortiche e margherite alte come alberi (Prato), l'interno del tronco con la luce da un nodo caduto (Ceppo), la galleria con i fili di lucciole (Grotta), la cascata (Ruscello), il muretto al tramonto (Orto), gli alberi morti nella nebbia (Torbiera), gli archi di radici (Radici), i rami alti col bosco d'autunno sotto (Faggio), gli abeti innevati (Conca), il legno marcio che fa luce tra i cordoni (Lacci). Il pavimento è lo stesso dell'esplorazione, visto di sbieco; i pixel sono grandi come sulla mappa (scala 2). Regole: dietro a chi combatte niente particolari chiari e minuti, in basso il pavimento va in ombra perché ci stanno nomi e barre, il primo piano solo negli angoli. Nell'aria si muove qualcosa di diverso per posto (`BattleBackdrop.AIRS`: lucciole, foglie, neve, spruzzi). Nel Pozzo delle ife lo sfondo segue il dungeon del piano.
- **Nemici** (`tools/forest_sprites.py`, `tools/winter_sprites.py`): da lontano si deve capire che animale è. Ognuno ha un muso con l'occhio, una posa sua (accovacciato, inarcato, appeso alle ali) e la luce dall'alto a sinistra; niente ovali con le zampe attaccate sotto.
- **Oggetti sul pavimento**: le icone (`tools/item_sprites.py`) sono ombreggiate con la luce dall'alto a sinistra, con un riflesso, e si disegnano a grandezza vera (scalarle a 16px perdeva pixel). Sotto oggetti, scrigni, nemici e squadra c'è la stessa ombra ovale (`EnemyLayer.draw_shadow`: bordo tenue e nucleo più scuro, in inchiostro profondo) che li stacca anche dai pavimenti scuri delle Radici e della Torbiera.
- **Camminata**: un passo ogni 0,24 secondi, con Maiusc si corre (0,12). Così non si finisce addosso a un nemico per sbaglio.
- **Squadra** (Tab, `PartyPanel`; Q/E cambia eroe): il corpo dell'eroe disegnato in sezione con le tre parti, i loro anelli e le statistiche (`GrowthDraw`), le abilità accanto. Sinistra e destra passano dal corpo alle abilità, Invio nutre la statistica scelta o mette e toglie un'abilità, M apre il Micelio. All'Anello delle fate la stessa scheda ha anche l'equipaggiamento e R per riavere i Nutrienti.
- **Comandi**: una pagina nel menu di pausa.
- **Diario** (J, L3 sul pad, o Diario nel menu di pausa; `Journal` logica pura, `JournalPanel` grafica): un quaderno, due fogli a righe scritti a inchiostro (l'elenco a sinistra, la voce scelta a destra), con tre pagine. Missioni (in corso e fatte, con avanzamento e premio), Storia (il consiglio attuale di Nonna Morchella e i momenti già visti, con il `titolo` di `storia.json`; Invio li fa rivedere), Bestiario (i nemici incontrati, nell'ordine dei dati, con sprite, la descrizione `bestiario` di `combatants.json`, debolezze, comportamento sulla mappa, dove vive, bottino e quanti ne hai battuti). Il bestiario si riempie in `GameState.bestiary` (`visti`, `sconfitti`), salvato con la partita.
- **Lingua** (Opzioni > Lingua): italiano o inglese; la prima volta si sceglie dalla lingua del sistema. L'italiano è anche la chiave: `data/lang/en.json` traduce ogni frase. `Lang.t()` traduce, `UiFont.draw` traduce da solo, `GameData` traduce i dati quando li legge (non le stringhe minuscole senza spazi, che sono id). Le frasi con segnaposto si traducono prima di riempirle: `Lang.t("Hai trovato %d ghiande.") % n`. I nomi propri dei funghi restano in italiano; gli altri hanno un nome inglese (Nonna Morchella è Granny Morchella, la Lettiera è Leaf Litter, il Micelio è Mycelium). `python3 tools/i18n.py en` aggiunge le frasi nuove, `--check` dice cosa manca.
- **Battaglia**: dopo ogni mossa dei nemici una pausa breve (`BattleScreen.ENEMY_PAUSE`, 0,85 secondi) per vedere cosa è successo, senza premere Invio (lo chiedeva Giulio a dicembre 2026). Le frasi lunghe vanno a capo, nel registro e nel riepilogo. Gli eroi mostrano PV e linfa (numero e barra). A fine battaglia un riepilogo (esperienza, ghiande, livelli e punti Micelio da spendere, missioni, largo 440 e a capo da solo) aspetta Invio. Ogni azione ha un effetto animato (fendente, colpo, fiamma, spore, cura, scudo, frecce di potenziamento, spirale di rallentamento, terra, acqua) da `art/fx/fx.png`; chi attacca si carica schiacciandosi e scatta, chi è colpito arretra; spore, brace e acqua volano come globi verso i bersagli.

- **Musica e suoni** (dicembre 2026, brani scelti da Giulio): Giulio non vuole audio generato, solo opere belle a licenza libera. Stile acustico e raccolto: flauti, corde, legni e percussioni, un'atmosfera per posto. Hanno un brano loro il villaggio (anche nel titolo), ognuno degli undici dungeon e il Pozzo delle ife; i guardiani ne hanno uno comune. Il bosco di sottofondo si sente solo all'aperto e nella bella stagione: villaggio, Lettiera, Prato, Orto, Cima del faggio. I PV e la linfa che si recuperano a ogni turno non suonano (Giulio li trovava di troppo); le altre cure sì. Quando un guardiano parla la musica tace, comincia con lo scontro e poi torna quella del posto. Si accettano solo CC0 e CC BY, citate in **Crediti** (dal titolo). Dati in `data/audio/suoni.json`.
- **Finale** (`EndingScreen`): cinque quadri della stessa radura, un secolo che passa, con la Quercia che cresce e le stagioni che cambiano. Si avanza con Invio; dopo si torna al villaggio e si continua a giocare.
- **Avvisi** (`Toast`): scritti su una striscia di corteccia larga quanto le parole; se ne arrivano due insieme il secondo aspetta, e quelli lunghi restano di più.

- **Titolo** (`scenes/title.tscn`, `TitleScreen`): la prima schermata, con la squadra che cammina sul sentiero. Continua (l'ultimo salvataggio), Carica partita e Nuova partita (scelta tra tre slot, con livello, dungeon completati e ghiande; chiede conferma se sovrascrive), Opzioni, Esci.
- **Pausa** (Esc sulla mappa, `PauseMenu`): Riprendi, Diario, Comandi, Opzioni, Schermo intero, Torna al titolo, Esci.
- **Controller**: si gioca anche col pad, con comandi fissi (`PadBindings`): croce o levetta sinistra per camminare e scegliere, A conferma, B indietro, Start pausa, X zaino, Y squadra, RB abilità di esplorazione, Select mappa grande e Micelio, RT (tenuto) per correre; nei pannelli LB/RB cambiano eroe, X mette in squadra, Y ridistribuisce. Appena si preme un pulsante del pad, i suggerimenti a schermo e la pagina Comandi mostrano i pulsanti invece dei tasti; un tasto della tastiera li rimette.
- **Icona e avvio**: icona del gioco (Amanita in un tondo di muschio) nella finestra e nell'eseguibile, immagine di avvio con il titolo e tre eroi sul sentiero (`tools/make_icon.py`).
- **Schermata di caricamento** (`Transition`): tra titolo, villaggio e dungeon lo schermo si scurisce, compare il nome del posto con un funghetto che cammina, la scena si carica in un altro thread e poi si schiarisce. Anche scendendo le scale compare il cartello con il piano nuovo. Mentre lo schermo è coperto i tasti non arrivano al gioco.
- **Opzioni** (`OptionsPanel`, dal titolo e dalla pausa): lingua, velocità del testo, volume generale, musica ed effetti (0-10 ciascuno), schermo intero, testo grande, difficoltà, colori per daltonici (vedi Accessibilità), tasti. Nella pagina dei tasti si sceglie un comando e si preme il tasto nuovo; se è già usato i due comandi si scambiano. Si possono cambiare movimento (oltre alle frecce, che restano), corsa, zaino, squadra, abilità di esplorazione, mappa, Micelio e diario; Invio, Esc, frecce, Spazio, E, Q, R, T e F11 sono fissi. `KeyBindings` (logica pura, `scripts/settings/key_bindings.gd`) tiene l'assegnazione, l'autoload `Options` la applica a `InputMap` e salva tutto in `user://impostazioni.cfg`. I suggerimenti dei pannelli mostrano il tasto scelto.

Idee per dopo: icone delle abilità, transizioni tra villaggio e dungeon.

## Salvataggio

`SaveGame` (logica pura) scrive in uno di tre slot (`user://salvataggio.save` per il primo, che è quello dei salvataggi vecchi, poi `salvataggio_2.save` e `salvataggio_3.save`) in testo di Godot (`var_to_str`, tiene i tipi). Si salva da solo al villaggio: all'arrivo (anche dal ritorno di una spedizione), alla chiusura di ogni pannello, dopo ogni momento della storia, uscendo dal menu di pausa o chiudendo la finestra. Una spedizione in corso non si salva: chi esce a metà riparte dall'ultimo ritorno al villaggio, come nei dungeon a piani del genere. Dentro: ghiande, progressi degli eroi, zaino, squadra, dungeon completati, storia, missioni, abitanti. Il campo `versione` serve a leggere i salvataggi vecchi quando lo stato cambierà. Continua carica lo slot salvato più di recente. I campi in `OPTIONAL_FIELDS` possono mancare nei salvataggi vecchi. Le impostazioni (lingua, schermo intero, volume, velocità del testo, tasti) stanno a parte in `user://impostazioni.cfg` e valgono per tutti gli slot.

## Personaggi e mondo

Storia, personaggi e arco dei dungeon: `docs/storia.md` (canovaccio). In breve: il Micelio di Valdombra si strappa dopo la caduta della Vecchia Quercia e il Grigiore, una muffa grigia, avanza dove la rete tace.

| Eroe | Ruolo | Abilità (livello) |
| --- | --- | --- |
| Amanita | Attacco, veleno | Colpo pesante, Spore velenose (1), Pioggia di spore (2), Ardore (3), Infestazione (5), Fioritura tossica (7) |
| Porcino | Difesa, supporto | Radici, Cappello largo (1), Micelio curativo (2), Odore di tartufo (3), Terra smossa (5), Rete micelica (7) |
| Chiodino | Supporto: linfa, velocità, turni | Filo di linfa, Spinta del micelio (1), Grappolo (2), Corsa svelta (3), Ricucire (5), Assalto del grappolo (7, quattro colpi) |
| Fungo dell'esca | Fuoco, area | Brace, Vampata (1), Fumo (2), Rogo (4), Brace eterna (6), Incendio (8) |
| Ovolo | Colpi forti, controllo, guida | Fendente dorato, Portamento (1), Doppio inchino (3), Riflesso dorato (5), Guscio d'uovo (8), Corona d'oro (12), Trionfo (16) |
| Grigino | Indebolire, rallentare, nutrire | Tocco grigio, Manciata di terra (1), poi tre rami: Disfare, Terriccio, Silenzio |

Abilità dei livelli alti: Amanita Volva vorace (10, risucchio), Nube letale (14), Cuore di spora (18); Porcino Scudo di terra (10, difesa a tutti), Rete della vita (14, cura e pulisce tutti), Frana (18); Chiodino Mille fili (10), Spore lucenti (14, rallenta e abbassa la difesa a tutti), Grappolo infinito (18, sei colpi); Fungo dell'esca Calore del focolare (11), Fuoco fatuo (14), Cuore della quercia (18).

### Abilità fuori dal combattimento

Alcune abilità servono anche sulla mappa del dungeon (tasto **F**): le usa chi le ha imparate, anche se non è tra le 4 portate in battaglia, pagando la sua linfa. Così la linfa diventa una scelta anche tra una battaglia e l'altra.

| Abilità | Eroe | Sulla mappa |
| --- | --- | --- |
| Ardore | Amanita | Per 15 passi i nemici scappano invece di inseguire (si possono ancora affrontare urtandoli) |
| Micelio curativo | Porcino | Cura tutta la squadra (12 + Spora/2), 4 linfa |
| Odore di tartufo | Porcino | Segna gli oggetti del piano sulla minimappa |
| Filo di linfa | Chiodino | Segna la scala sulla minimappa |
| Brace | Fungo dell'esca | Fa luce: niente buio per tutto il piano (Grotta); brucia le radici secche vicine |
| Riflesso dorato | Ovolo | Segna le stanze del piano sulla minimappa, anche la stanza segreta |

Odore di tartufo mostra anche gli scrigni nascosti. Logica in `scripts/dungeon/field_skills.gd`, dati nel campo `esplorazione` di `data/actions.json`. Idee per dopo: le radici di Porcino che fanno da ponte.

Nemici con meccaniche proprie: la squadra rivale (Lattario cura, Russola rallenta), il Gambero grigio rompe i cappelli, colpi multipli (Millepiedi), risucchio di vita (Zanzara, Sanguisuga), difesa abbassata (Tarlo), potenziamenti di gruppo (Formiche).

Al villaggio **Nonna Morchella** racconta la storia: al ritorno da un dungeon completato il nuovo momento parte da solo, poi parlandole (Invio guardandola) dà un consiglio sul prossimo dungeon. Testi in `data/storia.json`.

**Scelte nella storia** (dicembre 2026; `Choices`, `data/scelte.json`). Sei volte in tutta la partita Amanita può rispondere in due o tre modi: sul foglio dei dialoghi compaiono la domanda e le risposte, su e giù per scorrerle, Invio per dirne una. Regole: nessuna risposta è sbagliata, nessuna chiude una strada o dà un vantaggio vero in battaglia, e ognuna si rivede più avanti in una scena, un legame o un disegno. Esc non sceglie e per 0,4 secondi Invio non vale, così chi scorre in fretta non risponde per sbaglio. Quello che cambia subito (un filo, le ghiande) si legge su una striscia sopra il foglio. Nel diario la scena si rilegge com'è andata.

| Scelta | Quando | Risposte | Che cosa cambia |
| --- | --- | --- | --- |
| `cugino` | dopo il Prato | aspettare Ovolo / batterlo ancora | legame con Ovolo +12, oppure 30 ghiande da Russola; come Ovolo chiede di unirsi |
| `promessa` | livello 9 | fermarsi prima di saltare / far correre Porcino | legame con Porcino +15 in tutti e due i casi; la scena della piena, una chiacchierata in cammino |
| `silenzio` | battuto il Grigiore | cantargli la sera / fargli ascoltare i lombrichi | cosa si ricorda Grigino quando arriva, una chiacchierata al Faggio o nella Conca |
| `posto_letto` | arriva Grigino | dorme da Amanita / col grappolo | legame +12 con chi lo ospita; la notte della ninnananna |
| `armilla` | battuta Armilla | invitarla alla radura / andare da lei la domenica | la scena dopo i Lacci; il ventesimo anno del finale (nel primo caso Armilla si siede all'ombra) |
| `germoglio` | dopo i Lacci | una panca / una lanterna / niente | si vede accanto al germoglio al villaggio e nei quadri del finale, dove invecchia con la Quercia |

Una partita salvata prima delle scelte non ha risposte: valgono i testi di sempre, e la scelta del germoglio arriva lo stesso perché è un momento a sé.

**Dialoghi che reagiscono alla partita.** Le condizioni di `storia.json` e `abitanti.json` si combinano con `&` e, oltre a `livello:N`, `completato:`, `missione:`, conoscono `unito:<eroe>` (l'eroe è in squadra) e `ramo:<eroe>:<ramo>` (il ramo del Micelio dove l'eroe ha speso più punti, almeno 4 e senza pari: `Progression.main_branch`). Così ci sono scene di legame tra gli eroi a livelli diversi (Amanita e Chiodino, Porcino e l'Esca, Chiodino e Ovolo, l'Esca e Nonna Morchella, la notte prima delle Radici), una scena per ogni ramo di ogni eroe (l'eroe si accorge di cosa sta diventando) e battute degli abitanti che commentano la build.
