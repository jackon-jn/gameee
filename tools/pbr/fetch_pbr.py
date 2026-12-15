"""Download CC0 PBR sets (Poly Haven, ambientCG) as 1024x1024 Color/Normal(GL)/Roughness PNGs.

Usage: py -3 tools/pbr/fetch_pbr.py [SetName ...]   (default: every set below)
Output: C:/dev/references/cc0/<SetName>/<SetName>_{Color,Normal,Roughness}.png. Existing files are skipped.
Downloads are only decoded as images / zip members, never executed.
"""

import io
import json
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

from PIL import Image

OUT = Path("C:/dev/references/cc0")
SIZE = 1024
# SetName -> (source, asset id). Both sources are CC0 (polyhaven.com/license, docs.ambientcg.com/license).
SETS = {
    "ThatchRoof": ("polyhaven", "thatch_roof_angled"),
    "RedBrick": ("polyhaven", "red_bricks_02"),
    "VolcanicBasalt": ("ambientcg", "Rock031"),
    "BirchBark": ("ambientcg", "Bark009"),
    "OakBark": ("polyhaven", "jolcham_oak_bark_01"),
    "AutumnFoliage": ("polyhaven", "forest_leaves_03"),
    "WetCavernRock": ("ambientcg", "Rock035"),
    "GnarledBarkAlt": ("polyhaven", "bark_brown_01"),  # replaces Aev_GnarledBark roughness (moderation fail)
}
UA = {"User-Agent": "pbr-fetch/1.0"}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        return r.read()


def polyhaven(aid):
    f = json.loads(get(f"https://api.polyhaven.com/files/{aid}"))
    pick = lambda key: get(f[key]["1k"]["png"]["url"])  # noqa: E731
    return pick("Diffuse"), pick("nor_gl"), pick("Rough")


def ambientcg(aid):
    q = urllib.parse.urlencode({"type": "Material", "id": aid, "include": "downloadData"})
    a = json.loads(get(f"https://ambientcg.com/api/v2/full_json?{q}"))["foundAssets"][0]
    dl = a["downloadFolders"]["default"]["downloadFiletypeCategories"]["zip"]["downloads"]
    url = next(d["fullDownloadPath"] for d in dl if d["attribute"] == "1K-PNG")
    z = zipfile.ZipFile(io.BytesIO(get(url)))
    pick = lambda suf: z.read(next(n for n in z.namelist() if n.endswith(suf)))  # noqa: E731
    return pick("_Color.png"), pick("_NormalGL.png"), pick("_Roughness.png")


def main():
    names = sys.argv[1:] or list(SETS)
    for name in names:
        src, aid = SETS[name]
        page = f"https://polyhaven.com/a/{aid}" if src == "polyhaven" else f"https://ambientcg.com/a/{aid}"
        print(f"{name}: {src} {aid} {page}")
        d = OUT / name
        paths = [d / f"{name}_{k}.png" for k in ("Color", "Normal", "Roughness")]
        if all(p.exists() for p in paths):
            print("  exists, skipped")
            continue
        d.mkdir(parents=True, exist_ok=True)
        raws = (polyhaven if src == "polyhaven" else ambientcg)(aid)
        for p, raw, mode in zip(paths, raws, ("RGB", "RGB", "L")):
            if not p.exists():
                Image.open(io.BytesIO(raw)).convert(mode).resize((SIZE, SIZE), Image.LANCZOS).save(p)
                print("  wrote", p)


if __name__ == "__main__":
    main()
