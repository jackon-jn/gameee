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
    # Kingdom sets (2026-12-16): terrain base-material overrides and two part variants.
    "Terrain_LeafyGrass": ("polyhaven", "grass_ground"),
    "Terrain_Limestone": ("polyhaven", "marble_cliff_04"),
    "Terrain_Pavement": ("polyhaven", "marble_tiles"),
    "Terrain_Sandstone": ("polyhaven", "sandstone_cracks"),
    "Terrain_Mud": ("polyhaven", "brown_mud"),
    "Terrain_Slate": ("polyhaven", "slate_floor_03"),
    "Terrain_Basalt": ("polyhaven", "rock_wall_08"),
    "Terrain_CrackedLava": ("polyhaven", "cracked_red_ground"),
    "Terrain_Asphalt": ("polyhaven", "burned_ground_01"),
    "Terrain_Cobblestone": ("polyhaven", "mossy_cobblestone"),
    "Aev_WhiteMarble": ("polyhaven", "marble_01"),
    "Aev_GothicBlackStone": ("polyhaven", "volcanic_rock_tiles"),
    "Terrain_Sand": ("polyhaven", "sand_01"),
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


def to_mode(img, mode):
    """Convert to mode; 16-bit greys (Poly Haven Rough) are scaled by 1/256, not clipped to 255."""
    if img.mode.startswith("I"):
        img = img.point(lambda v: v / 256, "L") if img.mode.startswith("I;16") else img.point(lambda v: v / 256).convert("L")
    return img.convert(mode)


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
                to_mode(Image.open(io.BytesIO(raw)), mode).resize((SIZE, SIZE), Image.LANCZOS).save(p)
                print("  wrote", p)


if __name__ == "__main__":
    main()
