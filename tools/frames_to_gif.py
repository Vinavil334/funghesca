#!/usr/bin/env python3
"""Unisce i PNG di tools/capture.gd in una GIF. Uso: frames_to_gif.py CARTELLA USCITA.gif [ogni_n]"""
import sys
from pathlib import Path
from PIL import Image

folder, out = Path(sys.argv[1]), sys.argv[2]
every = int(sys.argv[3]) if len(sys.argv) > 3 else 2
files = sorted(folder.glob("*.png"))[::every]
frames = [Image.open(f).convert("RGB") for f in files]
frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(1000 / 60 * every), loop=0, optimize=True)
print(out, len(frames), "fotogrammi")
