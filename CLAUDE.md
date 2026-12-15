# Funghesca

RPG pixel art a tema funghi e sottobosco, in Godot 4.6 con GDScript. Progetto personale di Giulio, pensato per poter uscire su Steam.

Il design sta in `docs/design.md`: leggilo prima di aggiungere meccaniche, e aggiornalo quando una decisione cambia.

## Comandi

Il binario di Godot si chiama `godot` in questi esempi; usa il percorso locale se diverso.

- Test: `godot --headless --path . --script res://tests/run_tests.gd` (esce con 0 se passano)
- Import degli asset (dopo un clone o nuovi file): `godot --headless --path . --import`
- Avviare il gioco: `godot --path .`

Esegui i test dopo ogni modifica alla logica in `scripts/`.

## Struttura

- `scripts/autoload/`: singleton globali (`Palette`, `GameState`)
- `scripts/dungeon/`: generazione dei piani (`DungeonGenerator`, `DungeonFloor`) e prototipo della mappa
- `scenes/`: scene `.tscn`
- `tests/`: test senza dipendenze, script che estende `SceneTree`
- `art/palette/`: la palette ufficiale (`.hex`, `.gpl`, anteprima `.png`)
- `docs/`: design e immagini

## Regole

- Lingua: commenti, testi di gioco e documenti in italiano. Nomi di file, classi, funzioni e variabili in inglese.
- GDScript tipizzato: `var x: int`, `:=`, tipi di ritorno sulle funzioni.
- Logica di gioco separata dai nodi: classi `RefCounted` pure (come `DungeonGenerator`) che si possono testare da riga di comando. I nodi disegnano e leggono l'input.
- Casualità sempre da un `RandomNumberGenerator` con seme esplicito, mai `randi()` globale dentro la logica: un piano o uno scontro devono essere riproducibili.
- Colori solo dalla `Palette` (autoload), mai valori esadecimali negli script. Il contorno degli sprite è `PRUGNA_NOTTE`, mai nero puro.
- Pixel art: 640×360, tile 16px, filtro Nearest, posizioni intere.
- Dati di gioco (nemici, abilità, oggetti) come risorse `.tres` o JSON in `data/`, non scritti nel codice.
- Gioco originale: meccaniche di genere sì, ma personaggi, nomi, grafica e musica nostri, mai copiati da giochi esistenti.
- Non committare `.godot/`, build o credenziali Steam.
