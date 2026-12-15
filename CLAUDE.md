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
- Vedere il gioco senza editor (serve un display, anche `xvfb-run`): `godot --path . --rendering-driver opengl3 --script res://tools/capture.gd -- /tmp/frames 1234`, poi `python3 tools/frames_to_gif.py /tmp/frames anteprima.gif 3`. Usalo per controllare a occhio le modifiche visive. Opzioni dopo il seme: `villaggio` (giro del villaggio invece della spedizione), `dungeon=ceppo`, `piano=N` (l'ultimo piano ha il boss), `livello=N` (eroi al livello N), `completati=lettiera,ceppo` (storia avanti: arrivano i compagni), `missioni=prime_spore` (missioni accettate), `consegnate=cugino_smarrito` (missioni già consegnate), `esplora` (usa le abilità di esplorazione prima di camminare).

Esegui i test dopo ogni modifica alla logica in `scripts/`. Quando cambi numeri di nemici, abilità o crescita, controlla il bilanciamento con `godot --headless --path . --script res://tools/balance_sim.gd -- 200` (gioca 200 campagne intere, una decina di secondi) e confronta con la sezione Bilanciamento di `docs/design.md`.

## Struttura

- `scripts/autoload/`: singleton globali (`Palette`, `GameState`)
- `scripts/dungeon/`: logica dei piani (`DungeonGenerator`, `DungeonFloor`) e scena della spedizione (`DungeonRun`, `FloorView`, `PlayerAvatar`, `Minimap`)
- `scripts/battle/`: battaglia (`BattleState`, `Combatant` = logica; `BattleScreen` = grafica e input; `GameData` = lettura di `data/*.json`)
- `scripts/dungeon/floor_enemies.gd`: nemici sulla mappa (logica), disegnati da `EnemyLayer`
- `scripts/dungeon/floor_items.gd`: oggetti sul piano (logica)
- `scripts/ui/`: interfaccia sulla mappa (`Toast`, `InventoryPanel`, `DialoguePanel` per i dialoghi con ritratto); `UiDraw` (cornici, targhette, selezione, tasti, carta della bacheca) e `UiFont` (font e dimensioni nitide) usati da tutti i pannelli
- `art/fonts/`: font pixel con licenza OFL (Jersey 15 per il testo, Jersey 10 per i titoli, Pixelify Sans per le scritte piccole), senza antialiasing
- `art/fx/fx.png`: effetti animati di battaglia, generati da `tools/fx_sprites.py`
- `scripts/dungeon/field_skills.gd`: abilità usabili sulla mappa (logica), aperte con F da `FieldSkillPanel` in `scripts/ui/`
- `scripts/dungeon/follower_trail.gd`: la fila dei compagni sulla mappa (logica pura, usata da spedizione e villaggio)
- `scripts/village/`: villaggio, scena principale (`Village`, `VillageLayer` disegna anello, edifici, case e abitanti, `VillagePanel` bottega/anello/partenza/Nodo del Micelio)
- `scripts/village/missions.gd`: missioni del Micelio (logica pura sullo stato `GameState.missions`: accettare, avanzare, consegnare)
- `scripts/battle/progression.gd`: livelli, esperienza, punti Nutrienti, abilità imparate ed equipaggiate, livello dei nemici e guardiani per piano (logica pura)
- `scripts/autoload/game_state.gd`: stato della partita tra villaggio e spedizioni (ghiande, zaino, progressi, esito)
- `data/`: statistiche di eroi e nemici (`combatants.json`), abilità (`actions.json`), oggetti (`items.json`), dungeon (`dungeons.json`: piani, nemici per piano, livelli, guardiani, oggetti, premio), mappa del villaggio (`village.json`), storia (`storia.json`: momenti con battute, chi si unisce, consigli di Nonna Morchella), missioni (`missioni.json`), abitanti del villaggio (`abitanti.json`: posto nella mappa e battute legate ai progressi). Una nuova abilità o un nuovo oggetto si aggiunge qui; gli effetti possibili sono elencati nel campo `_nota` e applicati in `BattleState._apply_effects`
- `art/dungeon/`, `art/characters/`, `art/items/`: grafica segnaposto generata da `tools/make_art.py`
- `tools/`: script di supporto (grafica, registrazione dell'anteprima). Le sagome dei funghi (eroi e abitanti) stanno in `tools/mushroom_sprites.py`, una funzione per specie: un fungo nuovo ha una forma sua, non solo colori diversi
- `scenes/`: scene `.tscn`
- `tests/`: test senza dipendenze, script che estende `SceneTree`
- `art/palette/`: la palette ufficiale (`.hex`, `.gpl`, anteprima `.png`)
- `docs/`: design e immagini

## Regole

- Lingua: commenti, testi di gioco e documenti in italiano. Nomi di file, classi, funzioni e variabili in inglese.
- GDScript tipizzato: `var x: int`, `:=`, tipi di ritorno sulle funzioni.
- Logica di gioco separata dai nodi: classi `RefCounted` pure (come `DungeonGenerator`) che si possono testare da riga di comando. I nodi disegnano e leggono l'input.
- Casualità sempre da un `RandomNumberGenerator` con seme esplicito, mai `randi()` globale dentro la logica: un piano o uno scontro devono essere riproducibili.
- Testo sempre con `UiFont.draw` / `UiFont.draw_multiline` (mai `ThemeDB.fallback_font`): sceglie il font e arrotonda la dimensione a una nitida. Pannelli nuovi con `UiDraw.panel`, così hanno la stessa cornice.
- Colori solo dalla `Palette` (autoload), mai valori esadecimali negli script. Il contorno degli sprite è `PRUGNA_NOTTE`, mai nero puro.
- Pixel art: 640×360, tile 24px, personaggi 24×24, telecamera del dungeon a zoom 2×, filtro Nearest, posizioni intere.
- Dati di gioco (nemici, abilità, oggetti) come risorse `.tres` o JSON in `data/`, non scritti nel codice.
- Gioco originale: meccaniche di genere sì, ma personaggi, nomi, grafica e musica nostri, mai copiati da giochi esistenti.
- Non committare `.godot/`, build o credenziali Steam.
- Quando si crea un preset di esportazione, aggiungere `data/*.json` ai file non-risorsa da includere, altrimenti il gioco esportato non trova i dati.
- Gli script lanciati con `--script` vengono compilati prima degli autoload: lì non usare tipi che dipendono da `GameState` o `Palette` (carica le scene a runtime, senza tipizzarle).
