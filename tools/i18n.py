#!/usr/bin/env python3
"""Raccoglie le frasi da tradurre e aggiorna data/lang/<lingua>.json.

Uso: python3 tools/i18n.py en          aggiunge le frasi nuove (vuote) e dice quante mancano
     python3 tools/i18n.py en --check  esce con 1 se manca qualcosa o i segnaposto non tornano

Le frasi sono l'italiano stesso: le stringhe dei dati (data/*.json, tranne id, note e mappe)
e le stringhe del codice (scripts/) che sembrano testo per il giocatore. Una frase in più nel
file non fa danni; una che manca resta in italiano.
"""
import glob
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
# chiavi dei dati che non sono testo
SKIP_KEYS = {"sprite", "quando", "richiede", "mappa", "layout", "terreno", "aspetto", "bersaglio", "tipo",
             "id", "icona", "scena", "colore", "sfondo"}
# file del codice che non mostrano testo
SKIP_FILES = {"scripts/battle/game_data.gd", "scripts/dungeon/dungeon_generator.gd", "scripts/save/save_game.gd",
              "scripts/settings/lang.gd", "scripts/autoload/palette.gd"}
NOT_TEXT = re.compile(r'is_action|get_node|InputMap|load\(|res://|user://|push_error|print\(|named\(|class_name|signal ')


def id_like(s):
    return " " not in s and s == s.lower()


def data_strings():
    found = []

    def walk(value, key=""):
        if isinstance(value, dict):
            for k, v in value.items():
                if k.startswith("_") or k in SKIP_KEYS:
                    continue
                walk(v, k)
        elif isinstance(value, list):
            for v in value:
                walk(v, key)
        elif isinstance(value, str) and re.search(r"[A-Za-zÀ-ú]", value) and not id_like(value):
            found.append(value)

    for f in sorted(glob.glob(str(ROOT / "data/*.json"))):
        walk(json.load(open(f, encoding="utf-8")))
    return found


def script_strings():
    found = []
    for f in sorted(glob.glob(str(ROOT / "scripts/**/*.gd"), recursive=True)):
        rel = str(Path(f).relative_to(ROOT))
        if rel in SKIP_FILES:
            continue
        for line in open(f, encoding="utf-8"):
            stripped = line.strip()
            if stripped.startswith("#") or NOT_TEXT.search(line):
                continue
            code = line.split(" # ")[0]
            hint_line = "hints" in code or "hint" in code or "pairs" in code or "Lang.t(" in code
            for m in LIT.finditer(code):
                s = m.group(1).replace('\\"', '"').replace("\\n", "\n")
                if not re.search(r"[A-Za-zÀ-ú]{2,}", s):
                    continue
                if id_like(s) and not hint_line:
                    continue
                found.append(s)
    return found


def placeholders(s):
    return sorted(re.findall(r"%[sd]", s))


def main():
    lang = sys.argv[1] if len(sys.argv) > 1 else "en"
    check = "--check" in sys.argv
    path = ROOT / f"data/lang/{lang}.json"
    current = json.load(open(path, encoding="utf-8")) if path.exists() else {}
    keys = []
    for s in data_strings() + script_strings():
        if s not in keys:
            keys.append(s)
    missing = [k for k in keys if not current.get(k)]
    bad = [k for k, v in current.items() if v and not k.startswith("_") and placeholders(k) != placeholders(v)]
    if check:
        for k in missing[:20]:
            print("manca:", k)
        for k in bad:
            print("segnaposto diversi:", k)
        print(f"{len(keys)} frasi, {len(missing)} da tradurre, {len(bad)} con segnaposto sbagliati")
        sys.exit(1 if missing or bad else 0)
    out = {"_nota": current.get("_nota", f"Traduzioni ({lang}): chiave = frase italiana. Generato e controllato da tools/i18n.py.")}
    for k in keys:
        out[k] = current.get(k, "")
    for k, v in current.items():  # le frasi tolte dal gioco restano, non fanno danni
        if k not in out:
            out[k] = v
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(out, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"{len(keys)} frasi, {len(missing)} da tradurre")


if __name__ == "__main__":
    main()
