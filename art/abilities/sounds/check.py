"""Checks the built sounds: python3 check.py (after build.py). Length, level, clicks, and that each sits where SoundBank says."""
import re
import subprocess
import sys

import numpy as np

from build import BANK, OUT, ROLES, SR, is_loop, loudness, wavfile

bad, sheets = [], {}
for role, n, volume, stop, start in re.findall(r"@(\w+) SHEET_(\d+), ([\d.]+), [\d.]+, [\d.]+, ([\d.]+), ([\d.]+)", re.sub(
        r"\t(\w+) = \{\n((?:\t\t.*\n)+)", lambda m: re.sub(r"\t\t\{", f"@{m[1]}", m[2]), BANK.read_text())):
    if n not in sheets:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(OUT / f"abilities_{n}.mp3"), "-f", "f32le", "-ac", "1", "-"], capture_output=True, check=True)
        sheets[n] = np.frombuffer(raw.stdout, "<f4").astype(float)
    a, b, volume = int(float(start) * SR), int(float(stop) * SR), float(volume)
    x = sheets[n][a:b]
    heard = loudness(x) * volume
    want = ROLES[role][0]
    if not 0.05 < (b - a) / SR < 4.5:
        bad.append((role, "length", (b - a) / SR))
    if volume >= 1.4 or not 0.7 * want < heard < 1.3 * want:
        bad.append((role, "level", volume, round(heard, 3), want))
    if is_loop(role):
        if abs(x[0] - x[-1]) > 0.12 or np.sqrt(np.mean(x[:4000] ** 2)) < 0.02 * np.abs(x).max():
            bad.append((role, "seam", x[0], x[-1]))
    elif np.abs(sheets[n][b + 900 : b + 6000]).max() > 0.01 or max(abs(x[0]), abs(x[-1])) > 0.1:
        bad.append((role, "edge", x[0], x[-1]))
    power = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    if power[(f > 2500) & (f < 4500)].sum() > 0.75 * power.sum() and not role.startswith(("glass", "ice", "mirrors")):
        bad.append((role, "shrill"))
print(*bad, sep="\n")
print("sounds with a problem:", len(bad))
sys.exit(bool(bad))
