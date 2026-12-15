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
| Combattimento | A turni con linea di iniziativa, in una schermata di battaglia separata |
| Progressione | Livelli con punti Nutrienti + albero del Micelio + Simbionti |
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
| Dispensa | Deposito: ciò che sta qui non si perde mai |
| Bacheca delle richieste | Missioni nei dungeon (salvare qualcuno, recuperare un oggetto, raggiungere un piano) con ricompense |
| Maestro del Micelio | Sblocca i nodi dell'albero del Micelio con le Spore rare |
| Serra | Coltiva i Simbionti (muschi, licheni, insetti) da equipaggiare |

Valute: **ghiande** per comprare, **Spore rare** per le abilità. Le Spore normali restano la risorsa di gruppo in combattimento.

**Implementato (prototipo).** La Radura dell'Anello (`data/village.json`): si cammina con Porcino al seguito. La Bottega vende gli oggetti per ghiande (prezzi in `data/items.json`, si parte con 30 ghiande). All'Anello delle fate si spendono i Nutrienti di ogni eroe (Invio) e si possono riprendere (R). La tana di partenza porta alla Lettiera di foglie. Dispensa, bacheca, Micelio e Serra non ci sono ancora.

## I dungeon

| Regione | Piani | Carattere |
| --- | --- | --- |
| Lettiera di foglie | 5 | Introduzione, nemici insetto |
| Tronco cavo | 8 | Corridoi stretti, nemici che ritardano i turni |
| Stagno | 8 | Campo sempre Umido, nemici d'acqua |
| Radici antiche | 10 | Piani grandi, muffe che si propagano |
| Grotta bioluminescente | 12 | Buio: si vede solo vicino alle lucciole |

Regole delle spedizioni:

- **Piani generati.** Stanze e corridoi su griglia con un seme: stesso seme, stesso piano (utile per test e bug). La scala è sempre lontana dall'ingresso.
- **Un passo, un turno.** Sulla mappa ci si muove a caselle; i nemici si muovono quando ti muovi tu. Tenendo premuto si continua a camminare.
- **Vista ravvicinata.** Tile da 24px, personaggi su una casella 24×24, telecamera con zoom 2× che segue il personaggio: si vedono circa 13×7 caselle attorno a te, come nei roguelike a squadra classici.
- **Esplorazione.** Entrando in una stanza la si vede tutta, pareti comprese; in corridoio si vede solo per 2 caselle. Le zone già viste ma lontane restano in penombra.
- **Minimappa.** In alto a destra mostra solo ciò che hai già esplorato, con la tua posizione e la scala quando l'hai trovata. Con M diventa grande al centro dello schermo.
- **Umidità.** Al posto della fame: scende a ogni passo; a zero il fungo si secca e perde vita. Si ricarica con la rugiada. Si lega alla meccanica Umido e Secco del combattimento.
- **Zaino limitato.** Pochi posti: decidere cosa portare a casa fa parte del gioco.
- **Punti di riposo.** A metà dei dungeon lunghi un piano sicuro con un piccolo mercante e la possibilità di tornare.
- **Sconfitta gentile.** Si torna al villaggio, si perdono gli oggetti dello zaino e metà delle ghiande portate, si tengono livelli ed esperienza. La Dispensa è sempre al sicuro.

## Combattimento

Linea di iniziativa: una barra mostra i prossimi 6-8 turni; le azioni pesanti spingono più avanti il turno di chi le usa.

Lo scontro avviene in una schermata di battaglia separata: si entra toccando un nemico sulla mappa del dungeon (o venendo toccati), si torna sulla mappa a battaglia finita.

Come funziona nel prototipo:

- **Nemici sulla mappa.** 5 per piano, mai nella stanza di partenza. A ogni tuo passo si muovono di una casella: chi ti vede ti insegue, gli altri vagano. Se uno ti arriva accanto, o lo urti, parte la battaglia. I nemici entro 3 caselle si uniscono (massimo 3).
- **Linea di iniziativa.** Ogni combattente ha un'attesa; agisce chi arriva prima a zero. Dopo l'azione l'attesa riparte da `costo × 10 / Ifa`: con Ifa doppia si agisce circa il doppio delle volte. In alto si vedono i prossimi 8 turni.
- **Comandi.** Attacca, Abilità, Oggetti, Riparo. Danno = Forza × potenza × (0,85–1,15) − Cappello/2, minimo 1. Tutti i numeri stanno in `data/actions.json` e `data/items.json`.
- **Spore.** Risorsa della squadra, massimo 5: ogni Attacca (e Colpo pesante) ne dà una, le abilità più forti le spendono.
- **Abilità.** Ogni eroe ne impara sei salendo di livello e ne porta al massimo quattro in battaglia, scelte all'Anello delle fate (le nuove entrano da sole se c'è posto). Le abilità "di spore" fanno danno con la Spora invece che con la Forza. Elenco completo in `data/actions.json`.

| Livello | Amanita (attacco, veleno) | Porcino (difesa, supporto) |
| --- | --- | --- |
| 1 | Colpo pesante: danno ×1,8, turno dopo più lontano | Radici: il turno del nemico slitta (75 + Spora×2 tick) |
| 1 | Spore velenose: veleno per 3 turni | Cappello largo: Cappello +3 a tutta la squadra |
| 2 | Pioggia di spore: 3 spore, colpisce tutti i nemici | Micelio curativo: 2 spore, cura un alleato |
| 3 | Ardore: Forza +3 per 3 turni, turno rapido | Odore di tartufo: Esca per 3 turni, i nemici colpiscono solo lui |
| 5 | Infestazione: avvelena tutti i nemici | Terra smossa: poco danno a tutti e turni che slittano |
| 7 | Fioritura tossica: danno doppio su chi è avvelenato | Rete micelica: 3 spore, cura tutta la squadra |

- **Nemici.** Hanno un livello che sale con i piani (Lettiera: dal livello 1 al 3), con statistiche, esperienza e ghiande che crescono. Le specie entrano in gioco piano dopo piano.

| Nemico | Da piano | Carattere |
| --- | --- | --- |
| Lumachino | 1 | Lento e coriaceo, Bava che rallenta |
| Coleottero | 1 | Veloce, Carica forte |
| Ragnetto | 2 | Velocissimo, Morso velenoso |
| Lombrico | 3 | Tanti PV, si Rintana (si cura e para) quando è ferito |
| Muffina grigia | 4 | Spora alta, Nube di muffa che avvelena tutta la squadra |

- **IA dei nemici.** Si curano quando sono sotto metà vita, non ripetono un potenziamento già attivo, avvelenano chi non lo è ancora, rispettano l'Esca; altrimenti colpiscono l'eroe con meno vita.
- **Mini-boss e boss.** Ogni dungeon ha i suoi guardiani (`guardiani` in `data/dungeons.json`): stanno fermi, hanno un livello in più, un alone dorato sulla mappa e una seconda fase sotto metà vita (mosse nuove, potenziamento, linfa piena). Nella Lettiera di foglie il **Cervo volante** fa la guardia al piano 3 nella stanza più lontana e lascia un bottino; la **Madre Muffa** blocca la scala del piano 5 con due Muffine di scorta e, in seconda fase, scatena la Pioggia grigia.
- **Recupero.** Dopo ogni vittoria +2 linfa; scendendo di piano si recupera un quarto dei PV e metà della linfa.
- **Stati.** Veleno (danno a inizio turno), Difesa+ (Cappello in più), Forza+ (Forza in più), Esca (attira i colpi dei nemici), Lento (turno spinto indietro), Riparo (dimezza il prossimo colpo). Sono mostrati con un'etichetta sotto ogni combattente.
- **Oggetti.** Goccia di rugiada (+15 PV), Linfa dolce (+5 linfa), Seme scoppiettante (12 danni, solo in battaglia), Muschio morbido (toglie il veleno, +5 PV). Usarne uno costa un turno corto (80). Si trovano sui piani (quanti e quali lo dice `data/dungeons.json`), e si raccolgono passandoci sopra. Lo zaino si apre anche sulla mappa con I o Tab per curarsi tra uno scontro e l'altro.
- **Squadra.** Amanita e Porcino (in `data/combatants.json`). Punti vita e linfa restano tra una battaglia e l'altra; chi cade si rialza con 1 PV dopo una vittoria.
- **Seme di ritorno.** Oggetto di fuga, solo dalla mappa: si torna al villaggio tenendo tutto.
- **Ghiande.** I nemici ne lasciano qualcuna e sul piano ci sono mucchietti da raccogliere. Arrivare in fondo alla Lettiera di foglie (5 piani) dà un premio in più.
- **Compagno.** Porcino segue Amanita sulla mappa, un passo dietro. Camminandogli addosso ci si scambia di posto.
- **Sconfitta.** Si torna al villaggio perdendo metà delle ghiande raccolte nella spedizione e metà di ogni pila di oggetti nello zaino. Livelli ed esperienza restano.

Idee a tema: Spore come risorsa di gruppo, stati che si propagano (Infestazione), campo Umido o Secco, azioni combinate (Simbiosi).

## Statistiche e progressione

| Statistica | Effetto |
| --- | --- |
| Vigore | Punti vita |
| Linfa | Energia per le abilità personali |
| Forza | Danno fisico |
| Cappello | Difesa |
| Spora | Danno delle abilità di spore; rinforza veleno (+Spora/4), cure (+Spora/2), difese (+Spora/6), Forza+ (+Spora/5) e rallentamenti (+Spora×2). Gli oggetti non ne dipendono |
| Ifa | Velocità, frequenza dei turni |

- Ogni livello: crescita fissa per specie (`crescita` in `data/combatants.json`, anche decimale) + 3 punti Nutrienti liberi. Esperienza per salire: 10 + livello × 8. Un punto vale +3 Vigore, +2 Linfa o +1 nelle altre (logica in `scripts/battle/progression.gd`).
- **Bilanciamento (simulato, 300 spedizioni con scelte semi casuali).** Alla prima spedizione il Cervo volante cade nel 68% dei casi e la Madre Muffa nel 51%; alla seconda quasi tutte le squadre arrivano in fondo. A fine prima spedizione si è intorno al livello 4-5. I dungeon successivi partiranno da un `livello_base` più alto.
- Albero del Micelio per personaggio, sbloccato con Spore rare.
- 2-3 slot di Simbionti al posto dell'equipaggiamento.
- Ridistribuzione libera all'Anello delle fate.

## Personaggi e mondo

Specie giocabili: Amanita (attacco, veleno), Porcino (difesa), Chiodino (supporto, micelio), Fungo dell'esca (fuoco, area). Minaccia: una muffa grigia o una siccità che secca il bosco.

Domande aperte: protagonista, durata (5, 10 o 20 ore), nemici visibili o casuali.
