# 09 Tool comparison and recommendations

Written 2026-12-15 from docs/research/01 and 03-06 only; no new web research. Machine: i5-11400H, 15.8 GB RAM, RTX 3050 Ti Laptop **4096 MiB VRAM**, Windows 11, Blender 5.3.1, no WSL (01). Rule: cost is zero. Roblox Studio and Claude Code are not open source; they are the prerequisites already in use and are not candidates. A free trial is not free and counts as paid.

## 1. Criteria and weights

| Criterion | Weight | What a 5 means |
|---|---|---|
| Final quality in Roblox | 20 | Clean, bevelled, on-grid, reads at 30 studs, under 20k tris, takes PBR |
| Repeatability | 15 | Same inputs give the same output; diffable in git; CI-able |
| Cost = 0 | 15 | Free forever, no key, no quota, no trial |
| Licence safety | 15 | Commercial, modifiable, uploadable to Roblox, no attribution or share-alike trap |
| Runs on this PC | 15 | Fits 4 GB VRAM / 16 GB RAM, Windows, Python 3.13 or no Python |
| Automation by an AI agent | 10 | Headless, scriptable, results checkable without a GUI |
| Learning curve | 10 | 5 = trivial; 1 = weeks of study |

Score 1-5 per criterion; total = sum(weight x score) / 5, so the maximum is 100.

## 2. Hard failures (override the score)

A candidate with any of these is **excluded from the core stack**, whatever its score. It may appear only as an owner-approved experiment (section 5).

| Hard failure | Candidates hit (source) |
|---|---|
| Non-commercial or research-only licence | Roblox Cube open weights (04), OpenLRM weights, Zero123++ weights |
| Share-alike / AGPL that follows the product | Era3D (AGPL-3.0), CC-BY-SA and GPL assets (04, 05) |
| Region exclusion | Hunyuan3D 2.x / 2.1 (EU, UK; 2.1 also South Korea) (04) |
| Published minimum above 4 GB VRAM | TRELLIS.2 (24 GB), TRELLIS (16), Hunyuan3D (6-29), TripoSG (8), Step1X-3D (27), SPAR3D (7), MeshAnything (7), MV-Adapter (6-14), TripoSR (about 6), Stable Fast 3D (about 6) (04) |
| Paid, or free tier is not commercially clear | Quad Remesher (06), Meshy free tier (CC BY 4.0), Tripo free tier (conflicting rights) (04) |

Whether the owner or omivie lives in an excluded region is unknown to me (04 says ask); it does not change the VRAM failure.

## 3. Candidate stacks

Scores: Q quality, R repeatability, C cost, L licence, P runs on PC, A automation, E easy to learn.

| # | Stack | Q | R | C | L | P | A | E | Total | Hard failure? |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Headless Blender Python (bmesh) + own checks + Open Cloud upload (03, 06) | 4 | 5 | 5 | 5 | 5 | 5 | 3 | **92** | no |
| 2 | CC0 textures (ambientCG, Poly Haven) + Blender bake (05, 06) | 4 | 4 | 5 | 5 | 5 | 4 | 4 | **89** | no |
| 3 | Blender Geometry Nodes driven by bpy | 4 | 4 | 5 | 5 | 5 | 3 | 2 | 83 | no |
| 4 | Material Maker (MIT, v1.8) for tileable PBR (06) | 3 | 4 | 5 | 5 | 4 | 3 | 3 | 78 | no |
| 5 | CC0 kitbash: KayKit, Quaternius CC0, Kenney, normalised (05) | 3 | 3 | 5 | 4 | 5 | 3 | 4 | 77 | no |
| 6 | Community Blender MCP (GPL-3.0 server, telemetry on by default, unauthenticated socket) (03) | 3 | 2 | 5 | 3 | 5 | 4 | 4 | 73 | no (exploration only) |
| 7 | Roblox Studio generate_mesh / generate_material / generate_texture (hosted, beta) (03, 04) | 3 | 2 | 5 | 2 | 5 | 4 | 5 | 72 | no, but output terms not stated |
| 8 | SD 1.5 + ControlNet + IP-Adapter in ComfyUI for concept images (04) | 3 | 3 | 5 | 3 | 4 | 3 | 3 | 69 | no; weight licence not read |
| 9 | TRELLIS.2 | 5 | 3 | 5 | 4 | 1 | 3 | 2 | 69 | **yes: 24 GB** |
| 10 | TripoSR local | 2 | 3 | 5 | 5 | 1 | 3 | 2 | 60 | **yes: about 6 GB** |
| 11 | Hunyuan3D 2.x | 4 | 3 | 5 | 2 | 1 | 3 | 2 | 59 | **yes: VRAM, region** |
| 12 | Stable Fast 3D | 3 | 3 | 5 | 3 | 1 | 3 | 2 | 58 | **yes: about 6 GB** |

Not scored: Roblox Cube open weights, OpenLRM, Zero123++, Era3D, Meshy/Tripo free tiers, Quad Remesher (hard failure alone). Blender Lab MCP: tool list, licence and Claude Code command not verified (03), so not scorable.

Reading the table:
- Stack 1 wins because it is the only one that is installed, deterministic and licence-free, and it matches what Roblox's limits reward (exact grid, one UV set, under 20k tris).
- Stack 9 scores high on quality and still fails: a high score does not rescue a hard failure.
- Stacks 6 and 7 stay below the line for production because their results are not reproducible (6) or their terms are not stated (7).

## 4. Recommendations

| Role | Stack | Used for |
|---|---|---|
| **Primary** | 1 (headless Blender Python in art/factory) + 2 (CC0 textures baked or tiled) + Studio MCP `open_cloud_invoke` and `execute_luau` for upload and assembly (03 §7) | All modules, heroes, environment, far landmarks, all materials |
| **Secondary** | 5 (CC0 kitbash, normalised) for generic props only; 4 (Material Maker) if a procedural stone or wood generator beats picking from ambientCG; trimesh for checks outside Blender (06 §4, install later, needs approval) | Barrels, crates, tents if a CC0 set matches; textures |
| **Lightweight fallback** | The existing `art/lib/common.py` helpers (`Asset.box`, `cyl`, `ico`, `check`, `export_glb`, Workbench render) with Roblox built-in Materials and Color only: no bake, no GN, no external textures, no new Python packages | Any time a spike fails, the GPU is busy, or a deadline needs a blockout with bevels |
| **Experimental** | TripoSR, Stable Fast 3D (6 GB published, may fit with CPU offload: unproven), a quantised SD/FLUX image model, Studio `generate_mesh` as a silhouette probe | Section 5; never in the core path |

Pipeline step tools (from 03 §7, unchanged): modelling by headless bpy; Blender MCP only as a throwaway, pinned (`mcp-for-blender==2.6.4`), `DISABLE_TELEMETRY=true`, safe mode on, results written back as scripts; validation by our own checks; upload via `open_cloud_invoke`; asset registry in the committed manifest; assembly and verification by Studio MCP; code by Rojo.

## 5. Experiment (owner allowed a small local benchmark, 2026-12-15)

- Where: a folder outside the repo (for example `C:\dev\experiments\ai3d\`), `uv` virtual environment with Python 3.11 (04: most repos pin 3.10-3.11; the PC has only 3.13). Nothing is committed. Disk cap about 25 GB (01).
- What: TripoSR and Stable Fast 3D with CPU offload; optionally an SD 1.5 or FLUX Q4 image for concept input. One GPU job at a time, never during a Studio measurement.
- Three assets, each also built by route A in Blender: (1) a medium rock, (2) a gnarled root or stump, (3) a carved corbel.
- Compare per asset: dimension accuracy against the spec, triangles after cleanup, minutes to a mesh that passes the factory checks, UV/tiling, licence of the output. Stop at the first model that does not start; record the error.
- Pass rule: a generative route earns a place only if it reaches a passing mesh in less total time than route A **and** its licence and weights are cleared in writing in the manifest. Otherwise the result is "no" and is logged in LEARNINGS, not retried.
- Stability Community Licence (SF3D): free commercial use only under USD 1,000,000 revenue and registration required (04); note it before use.

## 6. Not verified

- Any 4 GB timing for any model (none published, none run).
- Blender MCP (community) on Blender 5.3.1; Blender Lab MCP licence and tools.
- Roblox Blender add-on on 5.x and headless; the factory does not depend on it.
- SD 1.5 and FLUX weight licences for our use (FLUX.1-schnell is Apache-2.0 per the model card seen in earlier work; SD 1.5 not read).
- Open Cloud upload rate limits and moderation delay (03).
- Scores are judgements by the author, not measurements; weights are a proposal for the owner to change.

## 7. Cost check (the zero-cost rule)

| Item | Cost | Why it is allowed |
|---|---|---|
| Blender 5.3.1, Python 3.13, uv, Node, Rojo, Lune, StyLua, Selene, luau-lsp | 0 | Already installed (01); open source tools |
| Roblox Studio, Claude Code | already in use | Not open source; prerequisites, not candidates, no new spend |
| Studio MCP `open_cloud_invoke` | 0 | No API key handled by us (03); uploads cost no Robux in the pages read, not otherwise verified |
| trimesh (MIT) | 0 | Optional, install needs approval (06) |
| Community Blender MCP, Material Maker, ComfyUI | 0 | Optional; MCP is GPL-3.0 (server code only, 03) |
| Any "free trial", free tier with commercial ban, or paid upgrade | not allowed | Meshy, Tripo, Quad Remesher, Hugging Face PRO |
| Hugging Face ZeroGPU (2-5 GPU minutes a day) | 0 | Quality probe only; model licences still apply (04) |
