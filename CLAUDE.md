# Funghesca

RPG pixel art a tema funghi e sottobosco, in Godot 4.6 con GDScript. Progetto personale di Giulio, pensato per poter uscire su Steam.

Il design sta in `docs/design.md`, la storia in `docs/storia.md`: leggili prima di aggiungere meccaniche o contenuti, e aggiornali quando una decisione cambia.

## Comandi

Il binario di Godot si chiama `godot` in questi esempi; usa il percorso locale se diverso.

- Test: `godot --headless --path . --script res://tests/run_tests.gd` (esce con 0 se passano)
- Import degli asset (dopo un clone o nuovi file): `godot --headless --path . --import`
- Avviare il gioco: `godot --path .`
- Eseguibile Windows: `godot --headless --path . --export-release "Windows" build/windows/Funghesca.exe` (preset in `export_presets.cfg`, include già `data/*.json`; servono i modelli di esportazione 4.6.3 in `~/.local/share/godot/export_templates/4.6.3.stable/`, basta `windows_release_x86_64.exe`). `build/` non si committa.
- Rigenerare la grafica segnaposto: `python3 tools/make_art.py` (Pillow)
- Vedere il gioco senza editor (serve un display, anche `xvfb-run`): `godot --path . --rendering-driver opengl3 --script res://tools/capture.gd -- /tmp/frames 1234`, poi `python3 tools/frames_to_gif.py /tmp/frames anteprima.gif 3`. Usalo per controllare a occhio le modifiche visive. Opzioni dopo il seme: `villaggio` (giro del villaggio invece della spedizione), `dungeon=ceppo`, `piano=N` (l'ultimo piano ha il boss), `livello=N` (eroi al livello N), `completati=lettiera,ceppo` (storia avanti: arrivano i compagni), `missioni=prime_spore` (missioni accettate), `consegnate=cugino_smarrito` (missioni già consegnate), `dungeon=pozzo` (il Pozzo delle ife, con `piano=N`), `esplora` (usa le abilità di esplorazione prima di camminare), `titolo` (schermata del titolo), `schermata` (scontri nella schermata di battaglia classica invece che sulla mappa). Le registrazioni non toccano il salvataggio vero (`GameState.autosave = false`).

Esegui i test dopo ogni modifica alla logica in `scripts/`. Quando cambi numeri di nemici, abilità o crescita, controlla il bilanciamento con `godot --headless --path . --script res://tools/balance_sim.gd -- 200` (gioca 200 campagne intere, circa otto minuti: lancialo in background e intanto lavora; più copie in parallelo su core diversi) e confronta con la sezione Bilanciamento di `docs/design.md`. Il simulatore gioca gli scontri sulla mappa come il gioco (`schermata` per la battaglia classica), compra e indossa anche l'equipaggiamento (`senza_equip` per giocare senza); `facile` gioca in modalità facile, `confronta=<guardiano>` gioca 20 volte quello scontro sulla mappa e nella schermata dallo stesso punto e stampa azioni e danni (`traccia=N` mostra i primi N giro per giro), `pozzo` simula il Pozzo delle ife (ogni eroe da solo, `eroe=<id>` per uno). Prova anche `bravo` (giocatore esperto) e `bravo punti=forza` (tutti i Nutrienti su una statistica, il min-maxing): il gioco deve restare una sfida anche lì. Quando cambi un Micelio prova anche `bravo ramo=0`, `ramo=1`, `ramo=2` (ogni eroe punta prima su quel ramo): ogni build deve reggere.

## Struttura

- `scripts/autoload/`: singleton globali (`Palette`, `GameState`, `WindowKeys` per lo schermo intero con F11 / Alt+Invio, `Options` per volume, velocità del testo, tasti e accessibilità (testo grande `UiFont.large`, modalità facile `BattleState.easy`, filtro per daltonici `ColorFilter` in `scripts/ui/color_filter.gd`), salvati in `user://impostazioni.cfg`, `Transition` per la schermata di caricamento: cambia scena sempre con `Transition.change_scene(percorso, titolo)`, mai `change_scene_to_file`)
- `scripts/settings/key_bindings.gd` (`KeyBindings`): tasti dei comandi (logica pura: assegnare con scambio, tasti fissi, `InputMap`). Nei nodi usa le azioni (`zaino`, `squadra`, `abilita_mappa`, `mappa`, `micelio`, `corri`, `su`...) e `Options.key(azione)` nei suggerimenti, mai tasti scritti nel codice
- `scripts/settings/pad_bindings.gd` (`PadBindings`): comandi fissi del controller e tasti fissi dei pannelli (`eroe_prec`/`eroe_succ` Q/E, `scegli_squadra` T, `ridistribuisci` R); `UiDraw.hints` e `Options.key` mostrano i pulsanti del pad quando si gioca col controller
- `scripts/ui/options_panel.gd` (`OptionsPanel`): opzioni, dal titolo e dalla pausa (anche la lingua)
- `scripts/settings/lang.gd` (`Lang`): lingue del gioco. L'italiano è la chiave, `data/lang/en.json` la traduzione inglese; `Lang.t(frase)` traduce, `UiFont.draw` e `GameData` traducono da soli (nei dati non si traducono le stringhe minuscole senza spazi: sono id)
- `scripts/ui/journal.gd` (`Journal`, logica pura) e `scripts/ui/journal_panel.gd` (`JournalPanel`): il diario (J) con missioni, storia e bestiario
- `scripts/dungeon/`: logica dei piani (`DungeonGenerator`, `DungeonFloor`) e scena della spedizione (`DungeonRun`, `FloorView`, `PlayerAvatar`, `Minimap`)
- `scripts/battle/`: battaglia (`BattleState`, `Combatant` = logica; `BattleScreen` = grafica e input; `GameData` = lettura di `data/*.json`)
- `scripts/battle/field_combat.gd` (`FieldCombat`, logica, sopra `MapBattle` in `scripts/battle/map_battle.gd`), `scripts/battle/field_ai.gd` (`FieldAI`, le scelte di compagni e nemici) e `scripts/dungeon/field_combat_view.gd` (`FieldCombatView`, grafica, animazioni e menu): il combattimento dentro l'esplorazione, il modo di base in tutto il gioco (`Options.battle_mode = Options.FIELD`; `Options.SCREEN` = la schermata di battaglia classica, `scripts/battle/battle_screen.gd`). Ogni azione del capo è un giro e ne decide la durata (un passo vale mezzo turno, un'abilità il suo `costo`); gli altri agiscono secondo Ifa, costi, rallentamenti e anticipi (`begin_round`, `actions_this_round`, `spend`), o si muovono o agiscono. Urtare un nemico lo attacca, Invio apre le azioni con gittata e area (`gittata`, `area` in actions.json: ogni abilità nuova le deve avere), i compagni combattono da soli. Il giro sta in `DungeonRun._field_round`. Spiegato in `docs/design.md` (Combattimento sulla mappa)
- `scripts/dungeon/dungeon_generator.gd` (`DungeonGenerator`): piani a griglia di celle (stanze, incroci, roccia), schemi classico/anello/crocevia/salone, anelli, stanze fuse, angoli rosicchiati, colonne; tutto letto da `forma` in `dungeons.json` con `configure`. Spiegato in `docs/design.md` (Come si genera un piano). Per vederli senza giocare: `godot --headless --path . --script res://tools/dungeon_maps.gd -- /tmp/mappe.png dungeon=<id>` (anche `schema=<schema>`, `semi=1,2,3`)
- `scripts/dungeon/floor_enemies.gd`: nemici sulla mappa (logica, con i comportamenti `mappa` di combatants.json: insegue, pattuglia, agguato, timido; nemici rari da `raro` in dungeons.json, la tana da `tana`), disegnati da `EnemyLayer`
- `scripts/dungeon/floor_items.gd`: oggetti sul piano (logica)
- `scripts/dungeon/endless.gd` (`Endless`): il Pozzo delle ife, dungeon senza fondo dopo il finale (`"infinito": true` in `dungeons.json`): ogni piano costruito da un dungeon della campagna (`GameState.current_dungeon()` lo restituisce già pronto), si scende da soli dal livello 1 e i progressi veri tornano all'uscita (`GameState.in_endless()`)
- `scripts/dungeon/special_floor.gd` (`SpecialFloor`): il piano fatto a mano di ogni dungeon (`piano_speciale` in `dungeons.json`, mappa come righe di testo con la legenda nel `_nota`)
- `scripts/dungeon/floor_features.gd` (`FloorFeatures`): scrigni nascosti, stanza segreta dietro le radici secche, fonte (logica; `forma` e `speciali` in `dungeons.json`, grafica in `art/dungeon/features.png`)
- `scripts/ui/`: interfaccia sulla mappa (`Toast`, `InventoryPanel`, `DialoguePanel` per i dialoghi con ritratto); `UiDraw` (cornici, targhette, selezione, tasti, carta della bacheca) e `UiFont` (font e dimensioni nitide) usati da tutti i pannelli
- `art/fonts/`: font con licenza OFL: Fredoka per il testo (con antialiasing, il gioco si disegna alla risoluzione della finestra), Jersey 10 pixel per i titoli
- `art/fx/fx.png`: effetti animati di battaglia, generati da `tools/fx_sprites.py`
- `scripts/dungeon/field_skills.gd`: abilità usabili sulla mappa (logica), aperte con F da `FieldSkillPanel` in `scripts/ui/`
- `scripts/dungeon/follower_trail.gd`: la fila dei compagni sulla mappa (logica pura, usata da spedizione e villaggio)
- `scripts/village/`: villaggio, scena principale (`Village`, `VillageLayer` disegna anello, edifici, case e abitanti, l'ora del giorno, fumo, foglie e lucciole, `VillagePanel` bottega/anello/partenza/Nodo del Micelio). Le scene si dispongono con `Village._stage_cells`: chi parla su una fila girato verso lo schermo, la squadra due file sotto di schiena
- `scripts/village/missions.gd`: missioni del Micelio (logica pura sullo stato `GameState.missions`: accettare, avanzare, consegnare)
- `scripts/battle/equipment.gd` (`Equipment`): equipaggiamento (logica pura): copricapo, amuleto e radici da `data/equipaggiamento.json`, bonus nelle statistiche (`Progression.stat_value`), tratti in battaglia (`Combatant.traits`, applicati in `BattleState`), Bottega e pezzi lasciati dai guardiani. Icone in `art/items/gear.png` da `tools/gear_sprites.py`
- `scripts/battle/progression.gd`: livelli, esperienza, punti Nutrienti, Micelio delle abilità (punti, sblocco con livello e nodo precedente, passivi), abilità equipaggiate, livello dei nemici e guardiani per piano (logica pura)
- `scripts/ui/micelio_panel.gd` (`MicelioPanel`): la schermata del Micelio delle abilità, aperta con M dall'Anello delle fate e dalla squadra (Tab) in spedizione
- `scripts/autoload/game_state.gd`: stato della partita tra villaggio e spedizioni (ghiande, zaino, progressi, esito); `save_game` / `load_game`
- `scripts/save/save_game.gd`: salvataggio (logica pura, tre slot, `SaveGame.slot_path`); si salva solo al villaggio. Un campo nuovo di `GameState` che fa parte della partita va aggiunto a `SaveGame.FIELDS` (e a `OPTIONAL_FIELDS` se i salvataggi vecchi non lo hanno)
- `scripts/ui/party_panel.gd` (Tab: la squadra con statistiche e abilità, anche in spedizione)
- `scripts/ui/title_screen.gd` (`scenes/title.tscn`, scena principale) e `scripts/ui/pause_menu.gd` (Esc sulla mappa)
- `data/`: statistiche di eroi e nemici (`combatants.json`), abilità (`actions.json`), Micelio delle abilità di ogni eroe (`miceli.json`: tre rami di nodi con livello e costo, passivi, ordine consigliato), oggetti (`items.json`), dungeon (`dungeons.json`: piani, nemici per piano, livelli, guardiani con la scena di dialogo prima della battaglia, oggetti, premio), mappa del villaggio (`village.json`: strato `layout` con edifici, abitanti, staccionate, orti e acqua, strato `terreno` con sentieri e piazza, `giro` con la guida e le tappe del giro iniziale), storia (`storia.json`: momenti con battute e condizioni combinabili con `&`, anche `unito:<eroe>` e `ramo:<eroe>:<ramo>` per la build del Micelio, chi si unisce, `scena` con chi arriva camminando e chi se ne va, battute con l'espressione opzionale come terzo elemento, consigli di Nonna Morchella), missioni (`missioni.json`), abitanti del villaggio (`abitanti.json`: posto nella mappa e battute legate ai progressi). Una nuova abilità o un nuovo oggetto si aggiunge qui; gli effetti possibili sono elencati nel campo `_nota` e applicati in `BattleState._apply_effects`
- `art/dungeon/`, `art/characters/`, `art/items/`: grafica segnaposto generata da `tools/make_art.py`
- `tools/`: script di supporto (grafica, registrazione dell'anteprima). Le sagome dei funghi (eroi e abitanti) stanno in `tools/mushroom_sprites.py`, una funzione per specie: un fungo nuovo ha una forma sua, non solo colori diversi. Le espressioni dei ritratti (`<nome>_volti.png`: normale, felice, arrabbiato, preoccupato, sorpreso) vengono dalle stesse funzioni con `mushroom_sprites.portrait`. Le icone degli oggetti stanno in `tools/item_sprites.py` (ombreggiate con `shade()`, luce dall'alto a sinistra; disegno in circa 16x16 al centro dei 24x24, perché sul pavimento si disegnano 1:1, mai scalate)
- `art/icon/`: icona (`icon.png`, `icon.ico` per l'exe) e immagine di avvio (`splash.png`), generate da `tools/make_icon.py`
- `scenes/`: scene `.tscn`
- `tests/`: test senza dipendenze, script che estende `SceneTree`
- `art/palette/`: la palette ufficiale (`.hex`, `.gpl`, anteprima `.png`)
- `docs/`: design e immagini

## Regole

- Lingua: commenti, testi di gioco e documenti in italiano. Nomi di file, classi, funzioni e variabili in inglese.
- Traduzione: il testo nuovo si scrive in italiano; le frasi con segnaposto vanno tradotte prima di riempirle (`Lang.t("Hai trovato %d ghiande.") % n`), le parole dei suggerimenti in `UiDraw.hints` si traducono da sole. Dopo aver aggiunto testo lancia `python3 tools/i18n.py en`, scrivi le traduzioni vuote in `data/lang/en.json` e controlla con `python3 tools/i18n.py en --check` (un test fallisce se manca qualcosa). Nel codice confronta id, mai nomi o testi mostrati.
- GDScript tipizzato: `var x: int`, `:=`, tipi di ritorno sulle funzioni.
- Logica di gioco separata dai nodi: classi `RefCounted` pure (come `DungeonGenerator`) che si possono testare da riga di comando. I nodi disegnano e leggono l'input.
- Casualità sempre da un `RandomNumberGenerator` con seme esplicito, mai `randi()` globale dentro la logica: un piano o uno scontro devono essere riproducibili.
- Testo sempre con `UiFont.draw` / `UiFont.draw_multiline` (mai `ThemeDB.fallback_font`): sceglie font e dimensione. Niente frecce o simboli Unicode nel testo (i font non li hanno): si disegnano con `UiDraw.arrow`, `check`, `sparkle`. Pannelli nuovi con `UiDraw.panel`, così hanno la stessa cornice.
- Colori solo dalla `Palette` (autoload), mai valori esadecimali negli script. Il contorno degli sprite è `PRUGNA_NOTTE`, mai nero puro.
- Pixel art: 640×360 logici (stretch `canvas_items`, scala intera: il testo si disegna alla risoluzione vera), tile 24px, personaggi 24×24, telecamera del dungeon a zoom 2×, filtro Nearest, posizioni intere.
- Dati di gioco (nemici, abilità, oggetti) come risorse `.tres` o JSON in `data/`, non scritti nel codice.
- Gioco originale: meccaniche di genere sì, ma personaggi, nomi, grafica e musica nostri, mai copiati da giochi esistenti.
- Non committare `.godot/`, build o credenziali Steam.
- Quando si crea un preset di esportazione, aggiungere `data/*.json` ai file non-risorsa da includere, altrimenti il gioco esportato non trova i dati.
- Gli script lanciati con `--script` vengono compilati prima degli autoload: lì non usare tipi che dipendono da `GameState` o `Palette` (carica le scene a runtime, senza tipizzarle).
