# Gameeee art kits (Blender)

World meshes for the Spawn Hub and the Wilds, made by scripts so they can be rebuilt. Style (user, 2026-12-14): stylized chunky shapes (bevels, trims, layered base/body/cap) with realistic PBR surfaces from Roblox materials.

Run a kit: `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --python art/<kit>/build.py`
Output: `art/export/<kit>.glb` (upload folder, gitignored) and preview renders in `art/renders/` (gitignored).

## Conventions (art/lib/common.py)
- 1 Blender unit = 1 stud, Z up; the GLB exporter writes Y up, so Blender +Y becomes Roblox -Z.
- One mesh per material, named `<Asset>_<Material>` (for example `House_A_Roof`). The asset's origin is the centre of its base. Assets are laid out on a grid in the file; Studio groups the meshes by `<Asset>` again.
- UVs are box-projected at world scale: 1 UV unit = `UV_STUDS` studs, so a Roblox material tiles evenly over any size.
- At most 20,000 triangles per mesh (Roblox limit); aim for 8,000 or fewer.
- Every edge a player sees up close is bevelled; long silhouettes get small irregularities.

## Material suffixes and their Roblox material
The kit sets only a preview colour; the Studio placement script sets `Material` and `Color` from the suffix.

| Suffix | Roblox material | Colour (RGB) |
|---|---|---|
| Stone | Limestone | 196,178,148 |
| DarkStone | Slate | 112,104,96 |
| Cobble | Cobblestone | 150,136,118 |
| Plaster | Plaster | 232,220,196 |
| Timber | WoodPlanks | 86,58,40 |
| Wood | Wood | 140,100,64 |
| Roof | ClayRoofTiles | 62,92,108 |
| RoofRed | ClayRoofTiles | 150,70,52 |
| Gold | Metal | 214,170,72 |
| Iron | Metal | 52,50,54 |
| Glow | Neon | 255,196,110 |
| Rune | Neon | 120,220,255 |
| Cloth / ClothBlue | Fabric | 150,40,46 / 40,70,130 |
| Bark | Wood | 92,66,46 |
| Leaf / LeafDark / LeafAutumn / Pine | LeafyGrass | 96,150,64 / 58,104,52 / 204,128,52 / 46,88,60 |
| Rock | Rock | 128,124,116 |
| Moss | Grass | 92,120,60 |
| Snow | Snow | 236,240,248 |
| Grass | Grass | 110,160,70 |
| Petal / PetalGlow | SmoothPlastic / Neon | 230,120,160 / 150,230,255 |
| Water | Glass | 70,150,170 |
