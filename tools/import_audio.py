#!/usr/bin/env python3
"""Porta musica e suoni scaricati in art/audio: taglia il silenzio iniziale, pareggia il volume, scrive OGG.

Uso: python3 tools/import_audio.py <cartella dei file scaricati> [musica/prato ...]      (serve ffmpeg)
Con dei nomi prepara solo quelli, così gli altri file restano identici.

La cartella contiene i pacchetti aperti, con i nomi di FILES. Da dove si scaricano e con che licenza
sta in `fonti` di data/audio/suoni.json. Solo CC0 o CC-BY, mai licenze che vietano di ridistribuire:
il repository è pubblico.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "art/audio"
# volume medio in LUFS dei brani e degli ambienti; i suoni brevi si pareggiano sul picco
MUSIC_LUFS = -18.0
AMBIENCE_LUFS = -30.0
EFFECT_PEAK = -3.0

FILES = {
    "musica/villaggio": "m/townrpg.wav",
    "musica/lettiera": "wl/*Level_130bpm_Main Loop - Master.mp3",
    "musica/prato": "dungeon/exploration.mp3",
    "musica/ceppo": "dungeon/deliberate_concealment.flac",
    "musica/grotta": "dungeon/crystal_cave.mp3",
    "musica/ruscello": "dungeon/lush_mossy_grotto.mp3",
    "musica/orto": "dungeon/lazy_day.mp3",
    "musica/torbiera": "dungeon/the_swamps.mp3",
    "musica/radici": "dungeon/enchanted_forest_of_min.ogg",
    "musica/faggio": "dungeon/amber_forest_clarinet.mp3",
    "musica/conca": "dungeon/cold_sanctuary.mp3",
    "musica/lacci": "dungeon/musicbox3_sad_tune.ogg",
    "musica/pozzo": "dungeon/forest_whisper.ogg",
    "musica/guardiano": "wl/*Boss_155bpm_Main Loop - Master.mp3",
    "ambienti/bosco": "m/ambience.mp3",
    "suoni/passo_1": "steps/leaves01.ogg",
    "suoni/passo_2": "steps/leaves02.ogg",
    "suoni/fendente_1": "ken/rpg/chop.ogg",
    "suoni/fendente_2": "ken/rpg/bookPlace2.ogg",
    "suoni/fuoco_1": "sfx80/spell_fire_07.ogg",
    "suoni/fuoco_2": "sfx80/spell_fire_06.ogg",
    "suoni/spore_1": "rpgsp/bubble.wav",
    "suoni/spore_2": "rpgsp/bubble2.wav",
    "suoni/terra_1": "sfx80/stones_01.ogg",
    "suoni/terra_2": "sfx80/stones_04.ogg",
    "suoni/acqua": "rpgsp/bubble3.wav",
    "suoni/cura": "heal/Cure4.wav",
    "suoni/potenzia": "heal/Cure2.wav",
    "suoni/difesa": "ken/rpg/dropLeather.ogg",
    "suoni/sconfitto": "ken/ui/drop_004.ogg",
    "suoni/raccogli": "ken/ui/pluck_001.ogg",
    "suoni/ghiande": "sfx80/item_wood_02.ogg",
    "suoni/scrigno": "sfx80/item_wood_03.ogg",
    "suoni/scale": "ken/rpg/doorOpen_1.ogg",
    "suoni/pagina_1": "ken/rpg/bookFlip2.ogg",
    "suoni/pagina_2": "ken/rpg/bookFlip3.ogg",
    "suoni/menu_muovi": "ken/ui/click_005.ogg",
    "suoni/menu_conferma": "ken/ui/drop_002.ogg",
    "suoni/menu_indietro": "ken/ui/back_004.ogg",
    "suoni/livello": "ken/jin/jingles_PIZZA16.ogg",
    "suoni/vittoria": "ken/jin/jingles_PIZZA10.ogg",
    "suoni/sconfitta": "ken/jin/jingles_PIZZA07.ogg",
    "suoni/allarme": "ken/jin/jingles_PIZZA03.ogg",
}

# brani che non nascono in ciclo: (inizio, durata) in secondi di un numero intero di battute; la coda
# che resta dopo si somma all'inizio, così l'ultimo accordo finisce di suonare mentre si ricomincia
LOOPS = {
    "musica/villaggio": (1.0, 64.1),
    "musica/prato": (1.08, 226.909),      # 416 battiti a 110
    "musica/ceppo": (0.0, 155.87),        # 540 crome, tempi misti
    "musica/grotta": (0.0, 48.0),         # 80 battiti a 100
    "musica/ruscello": (0.02, 137.143),   # 288 battiti a 126
    "musica/orto": (0.02, 240.0),         # 288 battiti a 72
    "musica/torbiera": (0.025, 147.278),  # fino all'ultima croma
    "musica/radici": (0.0, 157.0),        # tempo libero: si riprende dentro l'ultima nota che sfuma
    "musica/faggio": (0.02, 104.727),     # 192 battiti a 110
    "musica/conca": (0.02, 118.857),      # 208 battiti a 105
}


def find(root, name):
    """Il file `name` in una delle sottocartelle del suo pacchetto."""
    pack, _, rest = name.rpartition("/")
    hits = [p for p in sorted((root / pack).rglob(rest)) if "__MACOSX" not in p.parts]
    if not hits:
        sys.exit("Manca %s in %s" % (name, root))
    return hits[0]


def measure(path, filters, key):
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", filters, "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    return float(re.findall(key + r"\s*(-?[\d.]+)", log)[-1])


def convert(source, target, kind, loop=None):
    if kind == "suoni":
        gain = EFFECT_PEAK - measure(source, "aformat=channel_layouts=mono,volumedetect", "max_volume:")
        trim = "silenceremove=start_periods=1:start_threshold=-36dB"
        filters, extra = "aformat=channel_layouts=mono,volume=%.2fdB,%s" % (gain, trim), ["-q:a", "4"]
    else:
        # niente tagli: l'inizio e la fine di un brano in ciclo combaciano così come sono
        goal = MUSIC_LUFS if kind == "musica" else AMBIENCE_LUFS
        # mai oltre il picco: niente limitatore, che sposterebbe l'attacco del ciclo
        gain = min(goal - measure(source, "ebur128", r"I:"), -1.0 - measure(source, "volumedetect", "max_volume:"))
        filters, extra = "volume=%.2fdB" % gain, ["-q:a", "4"]
    inputs = ["-i", str(source)]
    if loop:
        start, length = loop
        # tagli sui campioni decodificati: cercando con -ss un MP3 perde l'inizio del pezzo
        inputs = ["-i", str(source)] * 2
        head = "[0:a]atrim=start=%s:duration=%s,asetpts=PTS-STARTPTS[testa];" % (start, length)
        # la coda si spegne negli ultimi 10 ms: se il file finisce di netto si sentirebbe uno schiocco
        tail = "[1:a]atrim=start=%s,asetpts=PTS-STARTPTS,areverse,afade=d=0.01,areverse[coda];" % (start + length)
        filters = head + tail + "[testa][coda]amix=duration=first:normalize=0," + filters
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-vn", "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-filter_complex", filters,
                    "-ar", "44100", *extra, "-c:a", "libvorbis", str(target)], check=True)


def main():
    root = Path(sys.argv[1])
    names = sys.argv[2:] or list(FILES)

    def work(name):
        target = OUT / (name + ".ogg")
        convert(find(root, FILES[name]), target, name.split("/")[0], LOOPS.get(name))
        return "%-26s %4d KB" % (name, target.stat().st_size // 1024)

    with ThreadPoolExecutor() as pool:
        for line in pool.map(work, names):
            print(line)


if __name__ == "__main__":
    main()
