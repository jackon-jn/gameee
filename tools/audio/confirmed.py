#!/usr/bin/env python3
"""Lists where each sound id the owner confirmed is wired in the game (run from the repo root). Fails if one is missing."""

import pathlib
import re
import sys

CONFIRMED = """138946861322309 121043273864795 91529000620312 1836964211 1844859347 1846795485 80194136724318 9118150178
1840525342 9119447936 9126203855 9125647212 9116970949 9112764891 9112780462 9112794090 9112766543 9120557693 9120606601
9116496581 9125394114 9114625552 9113203961""".split()

mix = pathlib.Path("src/shared/AudioMix.luau").read_text(encoding="utf-8")
missing = 0
print("| Asset id | Cue | File |\n|---|---|---|")
for asset in CONFIRMED:
    cues = re.findall(r'^\t(\w+) = "rbxassetid://%s"' % asset, mix, re.M)
    if not cues:
        missing += 1
    print("| %s | %s | src/shared/AudioMix.luau |" % (asset, ", ".join(cues) or "MISSING"))
sys.exit("%d confirmed ids are not wired" % missing if missing else 0)
