# 05 Free asset sources and licenses

Scope: zero-cost source assets for a stylized high-fantasy Roblox game (warm ivory carved stone, dark timber, royal blue accents, antique gold trim, chunky shapes, PBR). Assets are modified in Blender, then uploaded to Roblox as MeshPart + SurfaceAppearance, in a public game.

Date seen for every source below: 2026-12-15 unless stated. Labels: **Verified** = read in the official license or docs page; **Community** = forum, third-party guide or search snippet; **Estimate** = my inference. This is research, not legal advice.

## 1. Rules that apply to every source

1. **Roblox upload.** Roblox IP FAQ: "If you want to use an IP in your game, you must have explicit permission from the rights holder." (Verified, https://create.roblox.com/docs/ip-licensing/faq). The Roblox Terms of Use page returned 403 to my fetch, so the exact upload warranty wording is not verified. A DevForum post quotes the Terms as requiring that your user content "does not and will not infringe, violate, or misappropriate any third-party right" (Community, https://devforum.roblox.com/t/protecting-creativity-by-understanding-intellectual-property/2559638). Estimate: uploading is safe only for content we may sublicense and modify, which in practice means CC0 or a license that explicitly allows embedding in a finished product.
2. **Attribution has no clean home on Roblox.** A DevForum thread reports Roblox's rules restrict off-site links in game content to a few sites, so CC-BY credit lines are awkward (Community, https://devforum.roblox.com/t/better-guidelines-or-support-for-uploading-licensed-assets-that-require-appropriate-credit/587565). Estimate: if we ever need credit, use an in-game Credits screen plus the experience description plus a repo `CREDITS.md`, and prefer to avoid CC-BY entirely.
3. **CC-BY-SA risk (Verified text, https://creativecommons.org/licenses/by-sa/4.0/legalcode.en).** If You "Share Adapted Material You produce", the Adapter's License "must be a Creative Commons license with the same License Elements, this version or later". Adapted Material is anything "derived from or based upon the Licensed Material". A modified mesh or retextured version is Adapted Material. Section 2(a)(5)(C) forbids applying effective technological measures that restrict the licensed rights. Estimate: uploading a modified CC-BY-SA mesh to Roblox, where it is served to players and its raw data can be extracted, arguably "shares" it under terms we cannot make CC-BY-SA. Whether the whole game becomes a derivative is disputed (Community, OpenGameArt forum threads). We do not need to resolve this: **avoid CC-BY-SA and GPL assets**.
4. **Redistribution of raw files.** Our repo is public. CC0 permits committing raw source files. Quaternius QAL and BlenderKit Royalty Free forbid redistributing the assets themselves, so raw originals must not be committed (see per-site notes). Safe rule for the repo: commit only our own derived `.blend` (or generation scripts) built from CC0 sources, and keep non-CC0 originals outside the repo.
5. **Record provenance for every imported asset**: source URL, author, license name and license URL, date downloaded, our modifications. One row in a repo `docs/ASSET_PROVENANCE.md` (Estimate: needed to answer a takedown or license question later).

## 2. Per-site license facts

| Site | License scope | Commercial | Modify | Roblox upload | Attribution | Raw redistribution |
|---|---|---|---|---|---|---|
| Poly Haven | Per-site: all assets CC0 | Yes | Yes | Yes (CC0) | Not required | Allowed |
| ambientCG | Per-site: all assets CC0 1.0 | Yes | Yes | Yes (CC0) | Not required | Allowed |
| Kenney | Per-site for game assets: CC0 | Yes | Yes | Yes (CC0) | Not required | Not addressed on page; CC0 allows it |
| KayKit | Per-pack; itch page states CC0 | Yes | Yes | Yes (CC0) | Not required | CC0 allows it |
| Quaternius | Per-kit: CC0 or QAL | Yes | Yes | Yes if CC0 or QAL (see below) | Not required | QAL forbids; CC0 kits allow |
| OpenGameArt | Per-asset: mixed | Depends | Depends | Only CC0 / OGA-BY with care | Depends | Depends |
| BlenderKit | Per-asset: Royalty Free or CC0 | Yes | Yes | Likely yes, see note | RF: none | RF: no resale in same form |
| Poly Pizza | Per-model: mostly CC-BY, some CC0 | Yes | Yes | CC0 only | CC-BY needs credit | Per model |
| Sketchfab | Per-model, uploader chooses | Depends | Depends | CC0 only | Depends | Per model |

### Poly Haven
- License page: https://polyhaven.com/license (Verified). "Our assets are all licensed as CC0"; "You can use our assets for any purpose"; credit not needed; may redistribute. Site content (logos, avatars, example renders, text) is not CC0. Terms of Service forbid web scraping or data mining of the site without permission, so download by hand or with their documented API, not by crawling.
- Content: HDRIs, PBR texture sets, some 3D models. HDRIs are useful only for Blender preview lighting (we do not upload them).

### ambientCG
- License page: https://docs.ambientcg.com/license/ (Verified). "All ambientCG assets are provided under the Creative Commons CC0 1.0 Universal License"; "You can include the raw files in your project, for example a video game"; credit welcome, not required.
- Content: large PBR material library (stone, plaster, wood, metal, fabric, ground) with color, normal (OpenGL and DirectX variants), roughness, displacement, AO. The most useful single source of terrain and material source maps.

### Kenney
- License: https://kenney.nl/support (Verified). "all game assets on the asset pages are public domain licensed (CC0)"; "free to use them, even in commercial projects"; attribution not required; do not reuse the Kenney logo on its own. Verify the license file inside each downloaded pack.
- Content check: the 3D list I fetched did not show a medieval pack (City Kit Roads, Industrial, Mini Shop, Road Block Kit). Kenney has older fantasy-themed kits from memory (Castle Kit, Fantasy Town Kit, Nature Kit); I did not verify they are still listed (Estimate).

### KayKit (Kay Lousberg)
- Page: https://kaylousberg.itch.io/kaykit-medieval-builder-pack (Verified). "all included game assets are public domain" (CC0), "Free for personal and commercial use, no attribution required." That pack is legacy; the hex part moved to "KayKit Medieval Hexagon". The main site https://kaylousberg.com/game-assets lists Medieval Hexagon, Dungeon Remastered, Halloween Bits, Adventurers, Skeletons, RPG Tools but showed only a copyright footer, no license text. Check the license file in each pack download before use; do not assume CC0 for paid or Patreon-only variants (Estimate).
- Content: 200+ stylized medieval scenery assets in the legacy builder pack (buildings, walls, roads, water tiles). FBX, OBJ, GLTF.

### Quaternius
- FAQ: https://quaternius.com/faq.html (Verified): "each kit uses either CC0 or the QAL License"; attribution not necessary; QAL "does not allow direct reselling".
- QAL text: https://quaternius.com/license.html (Verified). Allowed: commercial use, copy, modify, include in a finished product; no attribution. Forbidden: "Resell or redistribute the Assets themselves", including modified versions, and packaging them "as a standalone asset, asset pack, stock file, template". Allowed: "distributing a completed Product that merely incorporates the Assets."
- Roblox implication (Estimate): a MeshPart uploaded privately and used in a game is a Product that incorporates the asset, but a public repo that commits the raw QAL files is redistribution. Prefer kits marked CC0; for QAL kits keep raw files out of git and out of any Creator Store model we publish.
- The pack index https://quaternius.com/packs.html returned 404. Pack names (Medieval Village MegaKit, Stylized Nature MegaKit, Fantasy props) are from memory and not verified.

### OpenGameArt (OGA)
- FAQ https://opengameart.org/content/faq and https://opengameart.org/content/oga-by-30-faq both returned 403 to my fetcher. What I confirmed via search snippets only (Community): licenses on site are CC0, CC-BY 3.0/4.0, CC-BY-SA 3.0/4.0, OGA-BY 3.0, GPL 2/3, LGPL; OGA-BY 3.0 is CC-BY 3.0 without the clause about technical measures that prevent redistribution; the FAQ describes it as not a legal document; forum users disagree on whether CC-BY-SA spreads to a whole game.
- Per-asset, so filter by license. Use only CC0 (the site has a CC0 filter). Treat everything else as Avoid for this project. OGA-BY is the least bad non-CC0 option because it drops the DRM clause, but still needs credit (Estimate).
- Quality is uneven and authors are many, so poor candidate for a unified look.

### BlenderKit (free tier)
- License page: https://www.blendkit.com/docs/licenses/ (old host www.blenderkit.com redirects, 301) (Verified for the quoted parts). Royalty Free: "Everything you download is available for commercial use"; allows commercial use "without mentioning the author"; "doesn't allow for re-sale of the asset in the same form" and not "even if modified"; both licenses "allow you to sell higher-level-derivative works". CC0: authors waive rights, reuse for any purpose.
- The page has no text on free-plan limits or on game embedding. Not verified: whether free-plan assets are Royalty Free or CC0 per asset (shown on each asset page), and whether the add-on requires login. Assume per-asset check and record the license shown on the asset page.
- Roblox note (Estimate): Royalty Free permits incorporation into a derivative game, but uploading a mesh to Roblox lets Roblox serve it; the license forbids resale "in the same form", which a game does not do. Low risk, higher than CC0. Prefer CC0-tagged assets and keep raw files out of the public repo.

### Extra libraries
- **Poly Pizza** (https://poly.pizza): a 2026 third-party guide says "Mostly CC-BY, some CC0, shown per model" and that it hosts ~10,600 models including the archived Poly by Google set (Community, https://app.cinevva.com/guides/free-3d-model-sites). Bundles by Kay Lousberg show CC0 per model. Site FAQ returned 404, so there is no verified site-wide statement. Use CC0 models only.
- **Sketchfab downloadable models**: https://sketchfab.com/licenses describes only the Store licenses (Standard, Editorial) and states the licensor grants the license. Free downloads carry per-model Creative Commons licenses (from memory, not verified here). Use CC0 only; CC-BY-ND/NC are unusable (no modification, no commercial).
- **itch.io CC0 asset tags** (https://itch.io/game-assets/tag-cc0): many authors, license set per page. Same rule: read each page, CC0 only (Community, search result listing).

## 3. Which source gives what

Rating is for our look (chunky stylized + PBR). Content claims marked (verified) were seen on a page today; the rest are from memory and must be confirmed on download (Estimate).

| Need | Best source | Notes |
|---|---|---|
| Modular medieval architecture | KayKit Medieval Builder / Hexagon (verified exists); Quaternius medieval kits (unverified list) | Chunky low-poly, flat or atlas color. Walls, roofs, towers. No ivory-stone PBR, so re-texture. |
| Timber framing | KayKit buildings (half-timber style, Estimate); we build our own beams in Blender | Beams are simple boxes with bevels: faster to build than to normalize. |
| Roof modules | KayKit / Quaternius roofs as shape reference | Re-do our own with royal-blue tile trim. |
| Market props (crates, barrels, stalls, carts) | KayKit, Quaternius, Kenney props | Easy to normalize. Best use of free packs. |
| Magical props (crystals, runes, orbs, banners) | Few good CC0 sets; build in Blender | Use emissive mask map for glow. |
| Vegetation | Quaternius nature (CC0 or QAL per kit), KayKit forest (hex pack variants), Kenney Nature Kit (Estimate) | Check each kit license. Convert leaf cards to AlphaMode Transparency. |
| Rocks | Quaternius / KayKit rock sets; Poly Haven scanned rocks are too dense | Scanned meshes need heavy decimation; stylized sets are cheaper. |
| Terrain / PBR materials | ambientCG, Poly Haven textures | CC0, 1K to 4K. Use as sources, then bake to our trim sheets. |
| Decorative patterns | ambientCG fabric, tile, ornament maps; hand-made SVG-to-texture in Blender | For gold trim, draw our own pattern so no third-party design is baked in. |
| HDRIs | Poly Haven | Blender lookdev only; never uploaded. |

## 4. Can different authors share one look?

Short answer: not directly. KayKit, Quaternius and Kenney each have a house style (color-per-vertex or tiny atlas, different bevel widths, different unit scales, different mesh density). Placed next to each other they read as three games. (Estimate from experience, not measured.) They can share one look only after normalization, and only for props and fillers. Architecture, the landmark pieces and anything seen at hero distance should be our own kit.

### Normalization strategy
1. **Pick one scale contract.** One Blender unit = 1 stud-equivalent convention from the project (see the repo's roblox-blender-modelling skill: record real dimensions and pixels per metre before building). Rescale each import to real-world size first, then to the studs convention. Apply scale and rotation on all objects.
2. **Strip the original materials.** Delete every imported material and image. Keep only geometry and UVs that survive step 4.
3. **Palette remap.** Define 6 to 8 palette slots: ivory stone, dark timber, royal blue, antique gold, plus a few neutrals (iron, rope, leaf green, earth). Assign each face group to a slot by the old material or by vertex color. The remap is done by script, one table per source pack: old material name to slot.
4. **Re-texture to our trim sheets.** Re-unwrap in Blender and map to our shared trim/atlas PBR textures (one stone sheet, one timber sheet, one metal/gold sheet, one fabric sheet). This gives one material per mesh as Roblox requires and a matching texel density. Original UVs are not worth keeping for atlas-color packs.
5. **Shape rules.** Same bevel width for the same physical edge role (for example 0.04 m on structural stone edges, 0.02 m on small props; values to be set by art direction, not from a source). Add bevels where packs have hard 90-degree edges. Remove micro-detail the pack added that our trim sheet will fake.
6. **Shading.** Apply a single weighted-normal or auto-smooth rule (for example smooth shading with edges above 30 degrees sharp; the angle is Estimate to be tuned on a test asset).
7. **Audit.** Render all normalized assets in one lineup with one HDRI and compare side by side before approving a source. Reject a source if the lineup still shows its own style.

Cost note (Estimate): the normalization of a prop is about the effort of building it from a box blockout, so pull a pack only if you need 20 or more pieces from it.

## 5. Use / Use with care / Avoid

**Use**
- Poly Haven: HDRIs for preview only, CC0 textures as sources.
- ambientCG: CC0 PBR source maps for stone, wood, plaster, fabric, ground.
- KayKit packs that state CC0 (Medieval Builder legacy page and its successor): props and building shape references. Keep a copy of the license text per pack.
- Kenney CC0 packs for generic props and placeholders.
- Quaternius kits marked CC0.

**Use with care**
- Quaternius QAL kits: allowed in the game, but never commit the raw files or ship them as a standalone Model.
- BlenderKit Royalty Free assets: fine for the game, check per asset license; no resale in the same form; keep raw files out of the repo.
- Poly Pizza and Sketchfab: CC0 models only; license shown per model.
- Scanned Poly Haven models: legal, but very dense; usually costlier to fix than to rebuild.
- Any pack whose license file differs from its web page (KayKit main site shows no license text).

**Avoid**
- CC-BY-SA and GPL/LGPL assets from OpenGameArt or anywhere else (share-alike, unresolved effect on a served game).
- CC-BY on a Roblox game unless we accept an in-game credits screen (attribution placement not clearly supported).
- CC-BY-NC and CC-BY-ND (no commercial use, no modification).
- Sketchfab Standard/Editorial store licenses (single seat, no standalone redistribution; editorial bans commercial use) and paid marketplace packs.
- Any asset with unclear license, or from a site that forbids scraping if we would need to scrape it.

## 6. Unverified or not fetched
- OpenGameArt FAQ and OGA-BY FAQ (403). Roblox Terms of Use (403). Poly Pizza FAQ (404). Quaternius pack index (404). BlenderKit free-plan license mapping. All stated above as Community or Estimate.
