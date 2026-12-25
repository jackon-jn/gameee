"""Models of the Royal Capital (docs/spec/HUB.md, pilot district). Sizes come from src/shared/CapitalLayout.luau.
Run: blender -b --python art/capital/build.py -- houses|gates|props|all [AssetName]   (a name only builds and renders it)
Writes art/export/capital_<group>.glb, art/renders/capital_<Asset>.png and tools/world/MapBuilder/CapitalCollision.json.
The helpers, the frame (front = +Y = Roblox local -Z, origin = centre of the base) and the checks are the village kit's.
Walls are flat: the painted Cap_* materials carry the stones and tiles, so geometry is spent on the outline only, and
PC and phone share one mesh."""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [HERE, os.path.join(ROOT, "tools"), os.path.join(ROOT, "art", "lib")]
import blender_village_kit as vk

# mesh suffix -> look in game: Stone CastleAshlar, Plaster CreamPlaster, Timber DarkTimber, Wood WoodPlanks,
# Roof SlateRoof, RoofRed TerracottaRoof, Paving PlazaPaving, Moss MossyCliff (preview colours below)
vk.PALETTE.update({"Stone": (190, 184, 168), "Plaster": (236, 226, 204), "Timber": (74, 47, 30), "Wood": (140, 98, 62),
                   "Roof": (75, 85, 99), "RoofRed": (181, 82, 59), "Paving": (205, 198, 182), "Moss": (74, 110, 52)})
vk.PREFIX = vk.VIEWS = "capital"
vk.COLLISION = os.path.join(ROOT, "tools", "world", "MapBuilder", "CapitalCollision.json")
vk.GROUPS.clear()
for group in ("houses", "gates", "props"):
    if (vk.ARGS or ["all"])[0] in (group, "all"):
        vk.GROUPS[group] = __import__(group).build
vk.main()
