# 07 Reference analysis: the spawn concept image

Source: one painted concept image of the spawn hub (kept outside the repo, never copied here; this file only describes it). Read 2026-12-15. It is an AI-style painting, so it is a mood and shape reference, not a blueprint.

**Every number below is an estimate by eye.** Stud sizes assume a Roblox character 5 studs tall (the people in the image are about 1/6 to 1/7 of a door height, so a door reads about 8 studs). Hex colours are sampled by eye from the image and labelled "est.". Nothing here was measured with a tool.

How to read the tables: "Build must" is what a Roblox build has to do to read the same from a third-person camera (about 12-20 studs behind the character, 60-70 degree vertical FOV on desktop, small phone screen).

## 1. Composition

The camera sits south of the plaza at roughly 25-30 m (estimate: 80-100 studs) height, looking north. The gazebo sits dead centre, tower behind it, castle and tree in the right distance, volcano left. Foreground is a cobble path and lawn with figures. Light comes from the upper right (golden hour, low sun behind the tree), so shadows fall to the lower left. Depth reads in four layers: foreground props, plaza and houses, mid meadows, blue distant mountains.

## 2. Zone by zone

### 2.1 Gazebo and floating book (centre)

| Item | Estimate |
|---|---|
| Shape language | Round open pavilion: stacked circular steps (3), ring of columns, flat gold entablature ring, two crossed half-arches rising to a point (reads like a gold-edged dome skeleton), finials. Everything is curves and verticals; no corners except the step corners and plinths |
| Proportions (est.) | Dais radius 13 studs, 3 steps of about 1 stud rise; 8 columns about 14 studs tall (0.9 stud radius at base) so a character is about 1/3 of column height; arches peak about 22 studs; book hovers 10-14 studs above the arch peak, about 12 studs wide when open |
| Materials, colours (est.) | Ivory stone #D9CFB8 with warm grey shadows #8F8672; gold trim #D8A94A on entablature, column bands, arch edges; blue banners #1F3E7A with gold emblem; book cover warm brown #8A5A2B, pages cream #F1E3BD |
| Lighting cues | Gold glow column of light rising from the grimoire, spiral ribbons of light around the book, floating page sparks. Warm rim light on the right edges of columns, cool blue-grey in the shade |
| Build must | Columns need base, shaft with a slight taper, capital and gold band (silhouette in 3 parts). Arches must be real geometry. Banners hang between columns. Book is a mesh with two cover boards and a page block, hover and glow through Neon/particles, not painted light |
| Painting cheats | Light spiral and glow are painted over the geometry. We keep a thin beam (Beam/ParticleEmitter, low density) and never let bloom cover the arches |

### 2.2 Spawn pads and plaza

| Item | Estimate |
|---|---|
| Shape language | Large disc of grey cobble, ring of lighter edge stones, radial paths out. Six gold rune circles (ring plus inner glyph) with a thin light pillar each |
| Proportions (est.) | Plaza radius 40 studs (REBUILD_PLAN §3); pad ring r 24; each pad about 8 studs across, light pillar 12-16 studs tall and 1.5 wide; cobble stones about 2 x 1.5 studs; paths 12 studs wide |
| Materials, colours (est.) | Cobble #9B9486 with darker joints #6E685C, edge stones #BDB5A2; lawn #6FA23F, bright yellow-green in light, #3F6E2E in shade; gold rings #E6B64E |
| Lighting cues | Pads glow warm gold, bright at their ring, fading up the pillar |
| Build must | Cobble as tiling material plus a few hero stones at edges; pads are a rune-ring mesh with an Emissive/Neon ring only (no big neon plates); pillars as narrow Beam, additive, short |
| Painting cheats | Pad pillars are drawn taller and more opaque than a mobile GPU should afford. Use 2-3 beams per pad at most |

### 2.3 West quarter: forge, potion shop, quest board

| Item | Estimate |
|---|---|
| Shape language | Half-timbered buildings: stone ground floor, plaster infill with dark timber frame, steep slate roof (forge) or brown shingle roof (potion shop), open front with a lean-to awning and posts, chimney stack. Big hanging sign (anvil and hammer on a cream board) |
| Proportions (est.) | Forge about 28 wide x 24 deep, eaves 12 studs, ridge 24-26 studs; roof pitch about 50-55 degrees; open bay 12 studs wide; chimney 4 x 4 studs, 6 above the ridge. Potion shop about 18 x 16, ridge about 18. Quest board about 8 wide x 7 tall on two posts |
| Materials, colours (est.) | Slate roof #5F6670 to #7A808A; timber #4A2F1E; plaster #E4D8BC; stone footing #9A917E; potion sign bottle green #54C24A; enchanting flame violet #B04CFF |
| Lighting cues | Furnace glows orange #FF8A2A inside the open bay; violet flame on the pedestal; lanterns beside doors |
| Build must | Visible timber frame in relief (0.4-0.8 stud thick beams), a jetty or awning to break the facade, roof overhang at least 2 studs, ridge cap, chimney. Interior light as Neon-free PointLights plus emissive window panes |
| Painting cheats | Interiors are lit and detailed beyond what a roof/wall box can show. We model a shallow bay (6 studs deep) with the furnace and anvil as props |

### 2.4 East quarter: tavern, guild hall, training yard

| Item | Estimate |
|---|---|
| Shape language | Same half-timber grammar but terracotta roofs, a bigger guild hall with a shield-shaped crest sign (book on blue), arched door, steps, stone ground floor, lit warm windows in rows. Tavern has a striped awning and a roast sign. Fenced yard: split-rail fence, round archery targets on tripods, scarecrow dummies, a weapon rack |
| Proportions (est.) | Guild hall about 36 x 24, eaves 14, ridge 30 (biggest building); door 6 x 10 studs (guild hall's is the one oversized door); windows 3 x 4 studs; tavern about 24 x 20, ridge 22; targets 5 studs diameter; dummies 6 studs tall; fence 3.5 studs high |
| Materials, colours (est.) | Terracotta roof #B5503A with lighter wear #C9694B; timber #4B3020; plaster #E9DDC2; crest blue #2A4C8F with gold border; dirt #8B6B45; lit windows #FFC46B |
| Lighting cues | Warm window light reads as small bright rectangles; strongest contrast in the image sits at guild-hall windows against the shaded wall |
| Build must | Windows are recessed 0.5-1 stud with sill and shutters; glow comes from an emissive pane plus a PointLight at night/dusk only; crest is a geometry-plus-texture sign, not a flat decal; fence posts are meshes with a rail, not parts glued at random |
| Painting cheats | Many figures and floating combat numbers are UI/VFX, ignore. Window lights are too bright in the shade; ours are lower so they do not bloom |

### 2.5 Map kiosk

| Item | Estimate |
|---|---|
| Shape language | Waist-high stone lectern with a sloped top and a floating glowing map above (blue-green world map on a thin gold frame) |
| Proportions (est.) | Lectern 6 x 4 studs footprint, 4 studs tall; map panel about 6 x 4 studs tilted 30-40 degrees, hovering 1 stud |
| Materials, colours (est.) | Stone #A9A18E; map blues #3FA0C8 and greens #6BBF59, frame #D8A94A |
| Build must | Real lectern mesh, map as a SurfaceGui or emissive textured plane with a thin frame; readable at 20 studs. A character must be able to stand at it (clear 6 studs in front) |

### 2.6 Far book tower

| Item | Estimate |
|---|---|
| Shape language | Massive tapering round-square tower, stacked tiers separated by string courses, pointed-arch windows in columns, buttressed base with a huge arched warm-lit door, flanking statues of armoured knights on plinths, wide stair. Top is lost in cloud |
| Proportions (est.) | In the image it is about 6x the guild hall's height; REBUILD_PLAN puts it near (-80,-190), about 170 studs tall, base about 70 studs wide, door about 14 x 24 studs, statues about 18 studs |
| Materials, colours (est.) | Stone #A39A88 with darker window recesses #4C463C, soft warm light at the door #FFC878, cloud #F4E8D4 |
| Lighting cues | Atmospheric perspective: lighter and lower contrast than the foreground, warm side facing the sun |
| Build must | 3-4 tiers with step-ins so the silhouette is not a cylinder; window bands as geometry; door as a hero module. At 170 studs it must be an own mesh set (SLIM or Streaming optional), cloud puffs as flat particles/parts above it |
| Painting cheats | It towers over the hub at an impossible near distance. We place it ~170 studs away and accept it reads smaller; scale it up rather than move it closer |

### 2.7 Volcano

| Item | Estimate |
|---|---|
| Shape language | Single cone with a notched rim, dark basalt body, orange lava veins, black-grey smoke column drifting right, pines at the foot |
| Proportions (est.) | Roughly 1500+ studs away and 700-900 studs tall in the plan (-1500,-1500); in the image about 1/3 of the tower's height |
| Colours (est.) | Basalt #5A4A46, lava #FF7A2A, smoke #5E5A58 to #9A948C, haze blue #A9B7C9 on lower slopes |
| Build must | Terrain or large mesh with painted-vertex or Material bands; lava veins as emissive decals; smoke as a slow particle column. Skyline tag, no collision needed |

### 2.8 Castle with waterfall and river

| Item | Estimate |
|---|---|
| Shape language | Cluster of pale towers with tall blue-grey conical spires, on a rocky cliff, a thin waterfall dropping down the cliff face to a winding river through green meadows. Reads as a fairy-tale silhouette, vertical and spiky against a lighter sky |
| Proportions (est.) | Castle about 400 studs tall at (450,-1350); waterfall about 250 studs; river 20-30 studs wide in the hub area (REBUILD_PLAN: y = 4) |
| Colours (est.) | Wall #D8D0C0, spires #6F86A8, cliff #8F8068, water #8CC8D8 with white foam #F2F8F8 |
| Build must | Far silhouette set: low-poly towers with spires, strong value contrast against sky; waterfall as a vertical mesh plus mist particle. Haze must lighten it |

### 2.9 World tree and floating ruins

| Item | Estimate |
|---|---|
| Shape language | Huge flat-topped golden canopy, thick twisting trunk, golden light rays; floating arches and platforms drifting beside it, with a glowing orb |
| Proportions (est.) | Plan puts it at (1400,-1300); canopy about 600 studs wide, floating ruins 30-60 studs each |
| Colours (est.) | Canopy #F5C93C to #FFE27A, trunk #6B4A2A, ruin stone #BDB29A |
| Build must | Canopy as layered cards or a displaced sphere with emissive-leaning leaf colour; trunk as a mesh; ruins as small mesh set with slow Hover. Must stay gold against a pale sky: it is the sun-side accent |
| Painting cheats | The tree is lit like a light source. We make it Neon-free, warm-tinted leaves plus a Bloom-friendly glow plane behind it at 20-30% only |

### 2.10 Mountains and griffins

| Item | Estimate |
|---|---|
| Mountains | Blue-grey layered ridges (#7F93AE, #A5B5CA, farthest #C7D2E0), snow caps on the farthest left, pine forest hills in front (#2F5E3A). At least 3 value layers; lighter and bluer each step |
| Griffins | 4 in the sky: one large near the top centre (wings spread, brown-gold body #A8742E), others small and distant. They add motion and scale. Build: simple animated mesh or Beam-free flyer, 8-14 studs wingspan far field; optional, after the hub is done |

## 3. Where the painting cheats and what we do

| Cheat | Our rule |
|---|---|
| Tower, castle and tree are close and huge | Place them far, scale up, keep them in the same view as the plaza (REBUILD_PLAN §3) |
| Painted god-rays, bloom and glow | Lighting (SunRays low, Bloom small), a few beams, never over modelled detail |
| Dense small figures and floating UI | Ignore; NPC count is gameplay's job |
| Soft painted detail everywhere | Detail only on silhouette, doors, signs, ornaments; texture does the rest |
| Perfect wear and clutter | Props are placed by rule (see ART_BIBLE), not scattered |

## 4. The 10 traits that define the look, ranked

1. Ivory carved stone against dark timber: the value pairing that repeats everywhere.
2. Golden-hour key light from the upper right, long warm highlights, cool blue shadows.
3. Strong tiered silhouettes: tower, gazebo, spired castle, steep roofs.
4. Steep layered roofs, slate grey on the west, terracotta red on the east, with big overhangs.
5. One gold-ornamented civic hero (the gazebo) with gold limited to few edges.
6. Royal blue as the single cool accent (banners, crests, signs, roof of far castle).
7. Floating ancient book and rune light as the magic signature, rare and clean.
8. Layered depth: warm foreground, hazy blue-green far fields, clear value steps.
9. Warm window light against shaded walls, giving a lived-in town.
10. Saturated but not neon greens in grass and hedges; flowers as small colour dots.
