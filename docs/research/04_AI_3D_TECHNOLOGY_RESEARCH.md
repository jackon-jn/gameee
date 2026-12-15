# AI 3D technology research for stylized fantasy architecture and props (2026-12-15)

Scope: which AI methods can help produce game-ready stylized fantasy architecture and props for Roblox, at zero extra cost, on one specific laptop. Read-only research; nothing installed, downloaded or changed.

Label key used in every section:
- **[V]** Verified fact: read on a primary page (GitHub README, license file, docs page) during this research. The fetcher summarizes pages with a small model, so figures are as reported; re-read the primary page before locking a budget.
- **[B]** Published benchmark: a number or claim the authors or vendor published about their own model. Vendor-measured, not independently reproduced.
- **[C]** Community report: forks, blogs, forum posts. Weak evidence.
- **[E]** Estimate: my reasoning. No evidence behind it.

No benchmark numbers were invented. Where a source did not give a figure, the table says "not stated".

## 0. Earlier findings and what changed

Earlier work read: `models-research-2026-12-13.md` (a reference note kept outside the repo) and the repo skill `roblox-blender-modelling` (SKILL.md plus its engine-comparison sheet, which compares an unguided agent run against a skill-guided run on one concept: 57,050 triangles in 7 MeshParts versus 16,332 in 2 MeshParts [V, from its results.json; it compares agent instructions, not AI mesh generators]).

Carried forward unchanged: Roblox limits (20,000 triangles per mesh, watertight, one material per mesh; textures "up to 4096" in one section and "1024 UV space" in another, still contradictory on the live page [V 2026-12-15]); headless Blender as backbone; image-to-3D only for organic one-offs; TRELLIS.2 needs 24 GB; Hunyuan3D 2.1 licence excludes EU, UK, South Korea.

New or corrected since 2026-12-13:
1. Roblox's **open-source Cube repo is research-only** (Cube3D Research-Only RAIL-MS License, "academic or research purposes only" [V]). It is not a usable local generator for a shipped game. The hosted Studio feature is a different thing (section 1.3).
2. Hunyuan3D 2.0 / 2mini / 2.1 VRAM figures are now pinned down per variant (section 1.1). None is published below 5 to 6 GB for shape only.
3. A community fork of TRELLIS.2 claims 8 GB fit and a Windows installer (section 1.1). Still above 4 GB.
4. Section 3 (LLM agents writing Blender code) is new: the main academic agents are research prototypes; one (LL3M) is discontinued.
5. Zero123++ weights are non-commercial; Era3D is AGPL-3.0; OpenLRM weights are non-commercial. Multi-view tools are therefore mostly not usable in a shipped pipeline except MV-Adapter (Apache-2.0).

## 1. Machine and limits

### Hardware (measured on the day) [V, from the task brief]
| Item | Value |
|---|---|
| CPU | Intel i5-11400H, 6 cores / 12 threads |
| RAM | 15.8 GB |
| GPU | NVIDIA RTX 3050 Ti Laptop, **4 GB VRAM**, driver 580.88 (CUDA 13.0 reported) |
| Disk | 93 GB free SSD |
| OS | Windows 11 Pro, no WSL, Python 3.13 only, Blender 5.3.1 |

Python 3.13 matters: most 3D-generation repos pin Python 3.10 to 3.11 and PyTorch 2.1 to 2.8 builds [V for TRELLIS.2 fork: Python 3.11, CUDA 12.8, Torch 2.8; InstantMesh: PyTorch >= 2.1, CUDA >= 12.1]. A separate Python 3.10/3.11 environment would be needed for any of them. [E]

### Roblox output limits [V, create.roblox.com specifications and texture-specifications, fetched 2026-12-15]
- "Individual meshes can not exceed 20,000 triangles." Watertight, no zero thickness, quads preferred, no n-gons.
- Textures: the page says both "up to 4096x4096" and "up to 1024x1024 pixel spaces for texture maps". Basic-texture guidance: 256 for 5 studs, 512 for 10, 1024 for 20.
- PBR through SurfaceAppearance (color, normal, roughness, metalness maps). One material per mesh.
- Consequence [E]: any AI mesh with 100k to 1M triangles must be decimated or retopologized to under 20k, usually under 5k for a modular piece, and its texture re-baked to one atlas. AI output is a source, not a deliverable.

## 2. Candidate tables

Verdict key: **Runs** = published figures fit 4 GB; **Offload** = needs offload or quantization, with who claims it; **No** = published minimum exceeds 4 GB with no credible reduction.

Release dates below are the latest dated item on the repo page; the fetcher could not read last-commit dates, so "last commit" is **not verified** for all rows.

### 2.1 Image-to-3D / text-to-3D (open weights, local)

| Candidate | URL | Latest dated item | License; commercial / distributed game | VRAM published | Windows | Output | Verdict for 4 GB |
|---|---|---|---|---|---|---|---|
| TRELLIS.2 (Microsoft) | github.com/microsoft/TRELLIS.2 | roadmap items Dec 2025; releases page empty; last commit not verified | MIT for model and code; nvdiffrast / nvdiffrec dependencies carry their own licenses (check). Commercial OK [V] | "at least 24GB" [V]; H100: 3 s at 512^3, 17 s at 1024^3, 60 s at 1536^3 [B] | "tested only on Linux" [V]; fork below | GLB with PBR (base color, roughness, metallic, opacity), UV baked; example decimates to 1,000,000 triangles [V] | **No** upstream. Fork claims 8 GB (see 2.1a) |
| TRELLIS.2 stableprojectorz fork | github.com/IgorAherne/TRELLIS.2-stableprojectorz | not stated | MIT stated; same dependency caveat | fork claims "fit better into 8GB gpus, even with 1024^3 voxels"; no figures [C] | one-click Windows installer (Python 3.11, CUDA 12.8, Torch 2.8); manual guide "not fully tested" [V/C] | same GLB | **No** (8 GB claim > 4 GB; low-VRAM SEO pages claim 8 GB at 512^3 [C]) |
| TRELLIS (v1) | github.com/microsoft/TRELLIS | 2025-03-25 | MIT (submodules diffoctreerast, FlexiCubes differ) [V] | "at least 16GB" [V] | Linux tested only [V] | mesh, Gaussians, radiance field; GLB | **No** |
| Hunyuan3D-2.0 / 2mini / 2mv | github.com/Tencent-Hunyuan/Hunyuan3D-2 | 2.0: 2025-01-21; mini and mv: 2025-03-18; Turbo: 2025-03-19; Paint Turbo 2025-04-01 [V] | Tencent Hunyuan Community license: excludes EU, UK; the 2.1 text also excludes South Korea; >1M MAU needs Tencent license [V for 2.1 text; 2.0 EU/UK exclusion per search result] | shape about 6 GB; shape + texture about 16 GB [V]. ComfyUI docs: 2mini 5 GB, standard shape 6 GB, full 12 GB [C/docs]. Mini = 0.6B shape model [V] | README says Windows supported; community WinPortable, 2GP forks [V] | untextured mesh (shape); separate Paint model textures it | **No** officially (6 GB minimum). `Hunyuan3D-2GP` fork claims shape under 6 GB with profiles 4/5 [C]; no 4 GB claim found |
| Hunyuan3D-2.1 | github.com/Tencent-Hunyuan/Hunyuan3D-2.1 | released 2025-06-13 [V] | Community license: territory excludes **EU, UK, South Korea** (Section 1.l) so use there is "unlicensed"; >1M MAU needs a Tencent license; may not use outputs to improve other AI models; Tencent claims no rights in outputs; commercial use not prohibited inside the territory [V, LICENSE text] | shape 10 GB, texture 21 GB, both 29 GB [V]; `--low_vram_mode` flag exists, no figure given [V] | "supports MacOS, Windows, Linux"; install steps are bash [V] | shape mesh + PBR texture | **No** |
| Hunyuan3D 2.5 | technical report only (2025-06-23) [V] | - | no weights listed on the repo page [V] | - | - | - | n/a |
| Hunyuan3D 3.0 and later | tencent.com article; no open weights found | launched 2025-09-16 as a hosted tool [C, search] | not a local model | - | - | - | **Does not exist locally**. I found no 3.x weights and nothing newer than 3.0 |
| TripoSG | github.com/VAST-AI-Research/TripoSG | 2025-04 (scribble variant); 2025-03 (1.5B model) [V] | MIT [V]. Commercial OK | "at least 8GB" [V] | not mentioned (conda + pip) [V] | mesh GLB, `--faces` cap (example 5000); no texture [V] | **No** (8 GB minimum) |
| Step1X-3D | github.com/stepfun-ai/Step1X-3D | 2025-06-26 [V] | Apache-2.0 [V] | geometry + texture 27 GB, with labels 29 GB; no low-VRAM mode [V] | not mentioned; CUDA 12.4 Linux-style [V] | untextured then textured GLB | **No** |
| Hi3DGen / Stable3DGen | github.com/Stable-X/Hi3DGen | not stated | MIT; authors removed NVIDIA library dependencies so it "can be used commercially" [V] | not stated | not stated | geometry from images through normal maps [from name/citation; README does not describe it] | **Unknown** (not stated; TRELLIS-family so likely >8 GB [E]) |
| TripoSR | github.com/VAST-AI-Research/TripoSR | not shown | MIT [V] | "about 6GB" default, single image [V] | not mentioned; torchmcubes build issues [V] | vertex-colored mesh, or baked texture with `--bake-texture`; no triangle spec [V] | **Offload** at best: 6 GB default vs 4 GB. No lower-VRAM claim found. Smallest and oldest (2024); coarse low-detail meshes [E] |
| Stable Fast 3D | github.com/Stability-AI/stable-fast-3d | not shown (43 commits) | Stability AI Community License (updated 2024-07-05): free commercial use only under USD 1,000,000 annual revenue, then enterprise license; registration required; you own outputs "to the extent permitted by applicable law" [V] | "about 6GB" default [V] | experimental; needs Visual Studio 2022, matching PyTorch/CUDA [V] | GLB with UV unwrap and predicted material parameters; remesher option none/triangle/quad with target vertex count [V] | **No / marginal** (6 GB vs 4 GB) |
| SPAR3D | github.com/Stability-AI/stable-point-aware-3d | not shown (14 commits) | LICENSE.md not read; same vendor, assume Stability Community License [E] | README gives two conflicting figures: 10.5 GB default and about 7 GB in low-VRAM mode (`SPAR3D_LOW_VRAM=1`), plus a "6GB" sentence [V] | experimental, VS 2022 [V] | GLB; editable point cloud; remesh options; UV and PBR not described in the README [V] | **No** (7 GB lowest published) |
| InstantMesh | github.com/TencentARC/InstantMesh | not shown | Apache-2.0 [V] | not stated; conda, CUDA >= 12.1 [V] | no Windows steps [V] | OBJ vertex colors; `--export_texmap` for a texture map (slow) [V] | **Unknown / likely No** [E]. Two-GPU split suggests >4 GB |
| Wonder3D | github.com/xxlong0/Wonder3D | 2024-12-22 (Wonder3D++) [V] | MIT, "with an acknowledgement" [V] | not stated | separate `main-windows` branch; "many complaints" about the reconstruction step [V] | 6 views of normal + color at 256 x 256, then NeuS/instant-nsr-pl reconstruction [V] | **Unknown** |
| Unique3D | github.com/AiuniAI/Unique3D | not shown | MIT [V] | not stated | batch installer for Windows py311 cu121, "Windows support" unchecked in checklist [V] | textured mesh from single image | **Unknown** |
| OpenLRM | github.com/3DTopia/OpenLRM | 2024-03-13 [V] | code Apache-2.0; **weights CC BY-NC 4.0, cannot be used commercially** [V] | not stated | not stated | mesh / video | **Excluded: non-commercial weights** |
| MeshAnything (V1/V2) | github.com/buaacyw/MeshAnything | release notes undated | repo license file not read ("SLab" badge); verify before use | about 7 GB, 30 s on A6000 [V] | Linux tested only [V] | artist-style low-poly mesh from mesh or point cloud; V1 max 800 faces; V2 max 1600 faces (V2 in a separate repo) [V] | **No** (7 GB). Also cannot hit architecture detail with 800 to 1600 faces [E] |
| SAM 3D Objects (Meta) | github.com/facebookresearch/sam-3d-objects | checkpoints 2025-11-19; weights update 2026-06-01/02 [V] | "SAM License" (text not read; commercial status unverified) | not stated (setup doc not read) | not stated | Gaussian splat PLY + texture, pose, layout; not a game mesh directly [V] | **Unknown** |
| Roblox Cube open weights | github.com/Roblox/cube | cube3d-v0.5 2025-07; CubePart update 2026-05 [V] | **Cube3D Research-Only RAIL-MS License: academic or research purposes only, not commercial** [V, LICENSE text] | recommend 16 GB, 24 GB with `--fast-inference` [V] | not tested; may need CUDA toolkit [V] | untextured OBJ; texture "upcoming"; CubePart splits a mesh by a parts schema [V] | **No** and **license-excluded** |

Notes:
- 2.1a: the TRELLIS.2 fork is the only candidate with an explicit 8 GB claim. A 4 GB card would still be below it. TRELLIS.2 also has GGUF/MLX conversions: `trellis.cpp` (C++/GGML, CUDA + Vulkan) with GGUF weights [C]; the MLX 8-bit build targets Apple and its authors warn geometry and textures "can differ from the source-precision model" [C]. No source shows a 4 GB run.
- No source in this research reports Hunyuan3D, TRELLIS, TripoSG or SF3D running on a 4 GB card. Absence of evidence, not proof it fails. [V for search result]
- Hunyuan3D 2.1's territorial clause is the reason it cannot be the default for a team whose members may live in the EU/UK/Korea. Whether either developer is in those regions is unknown to me; ask. [E]

### 2.2 Hosted options (not local; "free tier, restricted" unless noted)

| Option | URL | Limits [V unless marked] | Ownership / commercial | Verdict |
|---|---|---|---|---|
| Roblox Studio Assistant `/generate` (Cube 3D hosted) and `GenerationService:GenerateModelAsync` | create.roblox.com/docs/parts/model-generation; devforum.roblox.com/t/3828156 | Needs the "Assistant Mesh Generation" beta feature and Editable Mesh/Image APIs enabled. Model output cap 1024 tokens. Optional max triangle count and `SuggestedSize` bounding box. Only two schemas on the docs page: Car5 (5 MeshParts), Body1 (1 MeshPart). No stated triangle default or texture resolution; textures "less baked-in lighting"; no PBR mentioned. Mesh Generation API: "no cost", 30 generations per minute per experience, soft limit, may become paid later. Studio generations are saved to inventory; in-experience generations are session-only [V] | The pages I read do not state ownership or license of outputs [V: absent]. Training data from 3.5 million assets, including free Creator Store assets, excluding experience and inventory assets [V]. Treat as "free, restricted by beta and unclear terms" | Usable now for blockout and silhouette checks; do not ship without reading Roblox's terms and checking a sample |
| Hugging Face ZeroGPU Spaces (Hunyuan3D, TRELLIS, SF3D, TripoSG demos) | huggingface.co/docs/hub/spaces-zerogpu | Daily GPU quota: unauthenticated 2 min, free account 5 min, PRO 40 min; resets 24 h after first use; default job 60 s [V]. Which Spaces exist and remain up: not checked | Depends on the Space's model license (Hunyuan territory clause applies to the user) | Free tier, restricted: a few meshes per day. Fine as a quality probe on sample images |
| Meshy / Tripo / Rodin etc. | see earlier note | Meshy free outputs are CC BY 4.0; paid plans give private commercial rights [V from earlier note]; Tripo's rights statements conflicted [V] | not cleared on free plans | Free tier, restricted; excluded from "zero cost" |
| Hunyuan 3D 3.0 hosted tool (Tencent) | tencent.com announcement (search result) | Reported as free to use at launch (2025-09) [C]; current limits not verified | Tencent platform terms not read | Free tier, restricted; unverified |

## 3. Concept and multi-view images

### 3.1 What runs on 4 GB

| Item | Source and status | Verdict |
|---|---|---|
| ComfyUI on Windows | official portable build exists (not fetched this time; widely documented) [E] | Runs (software). Model fit decides the rest |
| SD 1.5 (about 2 GB fp16 weights) with ControlNet and IP-Adapter | common 4 GB use; not verified this session | **Runs** with `--lowvram` [E / C] |
| SDXL (about 6.5 GB fp16 weights) | not verified this session | **Offload** only (`--lowvram`, fp8 or GGUF UNet); slow [E] |
| FLUX.1-schnell, Apache-2.0 [model card; license read in earlier work] | GGUF Q4_K file is about 6.7 GB so does not fit 4 GB alone; a Q4 guide uses ComfyUI `--lowvram` to stream weights from RAM [C]; the leejet GGUF card says stable-diffusion.cpp runs FLUX "with a GPU that has 6GB or even 4GB of VRAM" [V claim by that repo, no timing]; a community post reports schnell NF4 on a 3 GB GTX 1060 with no timing given [C, vague]; 2060 6 GB NF4-style: 512x768 in about 30 s [C] | **Offload** (who claims: leejet stable-diffusion.cpp card, unverified timing). With 15.8 GB RAM, expect a minute or more per image [E] |

I did not find a verified timing for any of these on a 3050 Ti 4 GB. A 4 GB card makes FLUX workable but slow; SD 1.5 is the realistic fast path.

### 3.2 Multi-view models

| Candidate | URL | Latest item | License | VRAM | Notes |
|---|---|---|---|---|---|
| Zero123++ | github.com/SUDO-AI-3D/zero123plus | v1.2 (undated) | code Apache-2.0; **weights CC BY-NC 4.0** (no commercial product pipeline; generated outputs free to use) [V] | base example about 5 GB; depth ControlNet about 5.7 GB [V] | 6 views at fixed azimuths 30, 90 ... 330 degrees; v1.2 elevations 20 and -10 degrees, FOV 30 [V]. 5 GB figure > 4 GB: **Offload** at best; license makes it risky |
| MV-Adapter | github.com/huanngzh/MV-Adapter | 2025-06-26 (ICCV 2025 acceptance) [V] | Apache-2.0 [V] | image-to-multiview about 14 GB (SDXL); SD2.1 variants: text-geometry below 6 GB, image-geometry below 10 GB, texture below 10 GB [V] | 6 views, textured GLB texture generation, PBR not mentioned, ComfyUI repo exists [V]. **No** for 4 GB |
| Era3D | github.com/pengHTYX/Era3D | 2024-10-16 [V] | **AGPL-3.0**: downstream products that include code or weights must be open-sourced [V] | not stated | multi-view color + normal; orthogonal-only model keeps the front view aligned to the input but only suits inputs with minimal perspective distortion [V]. Excluded by license for a closed pipeline |
| Wonder3D | see 2.1 | 2024-12-22 | MIT | not stated | 6 views color + normals at 256 x 256 [V] |

### 3.3 Can independently generated front, side and back images be trusted to describe the same geometry?

Answer: **No** [E, reasoning; supported by how the multi-view tools above are built, not by a head-to-head test].

- A text/image diffusion model sampled three times (front, side, back) produces three plausible pictures with no shared 3D state. Counts of arches, window positions, roof pitch, plank layout and proportions drift from view to view. Nothing in the process enforces that front height equals side height. [E]
- What makes views consistent in the published tools: a fixed set of camera poses and one joint generation (Zero123++ generates all six views as one tiled image at fixed azimuth/elevation [V]); a model that attends across views and is trained with camera conditioning (Era3D row-wise attention across views [V, from its description]; MV-Adapter "adapts" a text-to-image model into a multi-view generator, mechanism in the paper arXiv 2412.03632 which I did not read [V for existence only]); orthographic rather than perspective views to remove focal ambiguity (Era3D orthogonal model [V]); normal maps as a second modality (Wonder3D, Era3D [V]).
- Even these produce 256 to a few hundred pixel views, and the README of each only claims multi-view consistency in general. None reports architecture-specific accuracy. [V for absence]
- Practical rule [E]: use generated multi-views as a mood/silhouette check, not as measurements. For architecture, write dimensions (width, height, depth, module size, bay count) in a spec first, build an orthographic line drawing or blockout from it, then use image models only for texture or ornament. A blockout rendered from a fixed camera can be fed to ControlNet depth/canny so the image follows real geometry. [E; ControlNet-from-geometry is standard practice, not tested here]

## 4. AI-assisted procedural modelling (LLM/VLM writing Blender Python or Geometry Nodes)

| Work | Source | Date | Status for production | Evidence |
|---|---|---|---|---|
| BlenderGym | arxiv.org/abs/2504.01786, blendergym.github.io, CVPR 2025 | 2025-04 | Benchmark, not a tool | 245 start/goal scene pairs, five tasks (object placement, lighting, procedural materials, blend shapes, procedural geometry editing); 13 VLMs vs 10 human Blender users; "substantial performance gap" to humans; failures include missing subtle visual differences and not producing executable scripts for complex tasks [V from search abstract; exact scores not read] |
| LL3M (Large Language 3D Modelers) | arxiv.org/abs/2508.08228, github.com/threedle/ll3m | 2025-08 | **Research prototype, discontinued**: repo says the paper's model "has been retired" and the LL3M server discontinued; hosted service needed an account with 5 requests/day; Blender 4.4 only; academic/evaluation license agreement present [V] | Multi-agent loop: planner, coder, critic reading renders, verifier, BlenderRAG documentation retrieval [V from abstract summary]. Not usable as shipped |
| BlenderAlchemy | github.com/ithaka/BlenderAlchemy (URL returned 404) | - | Not verified | Repo not found at that address; not assessed |
| MeshCoder | arxiv.org/abs/2508.14879, NeurIPS 2025, github.com/ZhaoyangLyu/MeshCoder (status/license not read) | 2025-08 | Research prototype | Point cloud to editable Blender Python via shape tokenizer + fine-tuned Llama-3.2-1B (LoRA); about 1M objects, 41 categories; authors state organic shapes remain underdeveloped [V]. It reconstructs from point clouds, so it needs a 3D input first |
| BlenderWorld | arxiv.org/pdf/2610.23986 | 2026-10 | Benchmark (page too large to read; abstract only seen in a title) | "Benchmarking Visual Agents for 3D Creation from Real-World References": directly relevant, but I could not read results [not verified] |
| ShapeCraft, L3GO, 3D-GPT, SceneCraft | arxiv.org/pdf/2510.17603 (ShapeCraft), arxiv.org/pdf/2402.09052 (L3GO) | 2024-2025 | Research | Appeared in search results only; not read. Listed so they are not re-searched |
| Blender MCP (community) and the official Blender connector | see 2026-12-13 note | 2026 | Production-usable as a tool, not as a "generator" | Lets Claude run Blender Python and view renders; quality comes from the model and the loop, not from a trained 3D model [V from earlier note] |

Production-usable vs prototype: **no published agent in this list is a drop-in production tool.** What is usable today is the *pattern* (a strong LLM writes Blender Python, renders, looks, fixes) through tools already available here (Claude plus headless Blender or Blender MCP). That is the same loop LL3M describes, without its server. [E]

Does "concept image -> designed parametric procedural geometry" beat direct image-to-3D for architecture? **I found no controlled study.** Evidence for and against:
- For: image-to-3D benchmarks cited by the vendors (Hunyuan3D 2.1, Step1X-3D, TripoSG, per the Seed3D paper) measure semantic or perceptual alignment, close to one another; the search found no hard-surface or CAD-style benchmark. A 2026 blog suggests Hi3DGen for sharp geometry; low rigor [B / C].
- For: MeshAnything V1/V2 reach only 800 to 1600 faces and recommend high-quality input meshes [V]; the generators output unconstrained meshes whose planarity, thickness and modular tiling are not guaranteed; hard-surface metrics are missing [V for absence].
- Against: BlenderGym shows VLMs still trail humans in scripted editing [V]; LL3M is discontinued [V].
- Conclusion [E, reasoning]: for modular architecture the parametric route wins on dimensions, tiling, UV density and the 20k limit, because those constraints are what code encodes and generators ignore. Mark this as a hypothesis until a local test compares one arch or pillar both ways.

## 5. Where AI geometry helps most

Role definitions: **final** = used as shipped mesh after cleanup; **bake source** = high-poly detail baked to normal/AO of a clean low mesh; **ornament source** = detail pieces kitbashed into hand-built forms; **silhouette reference** = look-at image/mesh to design from; **reconstruction start** = rough form traced and rebuilt in Blender.

| Asset class | Best AI role [E] | Why |
|---|---|---|
| Architecture modules (pillars, arches, walls, roofs, timber frames, gazebo) | **No AI geometry as final.** Concept/silhouette reference only; procedural Blender builds | Needs exact grid, tiling, thickness, shared texel density. Generators produce unclean, non-modular meshes; no vendor reports hard-surface accuracy |
| Giant tower / distant landmarks | Silhouette reference; AI mesh as **distant-view start** only | Far view hides topology; detail can come from textures. Split into several sub-20k meshes by hand |
| Organic rocks, boulders, rubble | **Bake source** or reconstruction start | Irregular shape is what generators do acceptably; then decimate (under 20k, usually under 2k) and bake normals. Free-form rocks can also come from Blender noise displacement with no AI |
| Trees, roots | Reconstruction start / ornament source; leaf cards hand-made | Gnarly trunks from an AI mesh then retopology; foliage as alpha cards |
| Hero props (open magic book, anvil, training dummy) | **Bake source** and **ornament source**; hand-built low mesh | Small, high-visibility; a generated high-poly adds carved detail while a clean 1k to 3k tri mesh carries the shape |
| Ornaments (carved corbels, finials, gargoyles, rune plaques) | **Ornament source** | Single-image generators do best on small, compact, asymmetric-but-simple forms |
| Textures and trim sheets | Concept image to PBR tiling via image models plus manual tiling | Not geometry; SD 1.5 class models run on 4 GB [E] |

## 6. What runs on this machine

| Verdict | Items | Basis |
|---|---|---|
| **Runs (published figures fit 4 GB)** | SD 1.5 + ControlNet + IP-Adapter in ComfyUI with `--lowvram` [E/C: not verified here]; Blender 5.3.1 headless/MCP; all Claude-driven Blender scripting | No VRAM need beyond Blender |
| **Runs with offload (claimed, slow)** | FLUX.1-schnell Q4 GGUF via ComfyUI `--lowvram` or stable-diffusion.cpp (leejet card claims 4 GB; Q4 file is about 6.7 GB; no timing found) [C]; SDXL with offload [E] | Weights stream from 15.8 GB RAM; expect long generation |
| **Marginal / not verified** | TripoSR (6 GB default), Stable Fast 3D (6 GB), Zero123++ (5 GB) | Published numbers exceed 4 GB by 1 to 2 GB; no offload claim found. These are the only candidates near the line |
| **Does not run** | TRELLIS.2 (24 GB; fork claims 8 GB), TRELLIS (16 GB), Hunyuan3D 2.1 (10 GB shape), Hunyuan3D 2.0/2mini shape (5 to 6 GB), Step1X-3D (27 GB), TripoSG (8 GB), SPAR3D (7 GB lowest), MeshAnything (7 GB), MV-Adapter (6 to 14 GB), Cube open weights (16 to 24 GB) | Published minimum above 4 GB |
| **Excluded by license regardless of hardware** | Roblox Cube open weights (research only); OpenLRM weights (non-commercial); Zero123++ weights (non-commercial); Era3D (AGPL-3.0); Hunyuan family if any creator is in EU/UK/South Korea; Stable Fast 3D/SPAR3D above USD 1M revenue | License texts [V] |
| **Hosted, no local hardware** | Roblox Studio `/generate`; HF ZeroGPU Spaces (2 to 5 minutes of GPU per day) | Free tier, restricted |

## 7. Recommendation

### Primary (do this)
**Concept image -> written spec with measured dimensions -> parametric Blender Python (Claude-driven, headless) -> render check -> export under 20k triangles.**
- Reasons: the only method on the list that is installed, free, runs on this machine, has no license risk, and gives dimension, tiling and UV control that Roblox's limits demand (earlier note section 2 and this note section 4).
- Add an agent-style loop (script, render from fixed cameras, look, fix) as the skill already prescribes. Do not depend on LL3M, MeshCoder or other research agents.
- Concept images from SD 1.5 + ControlNet fed with a Blender blockout render (so images follow real proportions), or from Roblox Studio `/generate` as a free silhouette probe.

### Fallback (when the primary is too slow or a form is organic)
**Hosted image-to-3D on a free ZeroGPU Space or Roblox's `/generate`, used only as bake source, ornament source or rock/root start, then manually retopologized in Blender.**
- Hunyuan3D 2.1 / TRELLIS.2 hosted demos give the best geometry quality in published comparisons (vendor-reported) but are limited to minutes per day [V quota, B quality].
- Check license per tool before keeping any output: Hunyuan territory clause, Stability revenue threshold, Roblox output terms unknown.

### Experimental (only after a small test)
1. TripoSR or Stable Fast 3D locally on 4 GB with CPU offload (published need 6 GB) for rock bake sources.
2. TRELLIS.2 community fork (8 GB claim) if a cloud or friend's GPU appears; not on this laptop.
3. FLUX.1-schnell Q4 for hero concept art if SD 1.5 results look weak.
4. A hypothesis test: same pillar or arch built (a) by Claude's Blender script and (b) by a hosted image-to-3D, compared on dimension accuracy, tiling, triangle count and clean-up time.

### Not recommended
Anything excluded in section 6; MeshAnything (face cap); multi-view tools as a measurement source (section 3.3).

## 8. Unverified list and risks

- Last-commit dates were not readable for most repos; "latest dated item" is from READMEs.
- No local benchmark was run. No 4 GB timings exist in this note.
- Roblox Studio `/generate` output ownership and license: not found on the docs pages I read; the hosted tool's triangle default and texture size are unstated.
- Hunyuan 3.x: nothing below 3.0 found as open weights; newer hosted versions not verified.
- BlenderWorld (arXiv 2610.23986) and several agent papers (ShapeCraft, L3GO, 3D-GPT, SceneCraft) not read in full.
- SAM 3D Objects license, TRELLIS.2 non-MIT dependency terms (nvdiffrast, nvdiffrec), MeshAnything license: not read.

## 9. Source list (primary)
- github.com/microsoft/TRELLIS.2 ; github.com/microsoft/TRELLIS ; github.com/IgorAherne/TRELLIS.2-stableprojectorz
- github.com/Tencent-Hunyuan/Hunyuan3D-2 ; github.com/Tencent-Hunyuan/Hunyuan3D-2.1 (and its LICENSE) ; huggingface.co/tencent/Hunyuan3D-2mini ; github.com/deepbeepmeep/Hunyuan3D-2GP
- github.com/VAST-AI-Research/TripoSR ; github.com/VAST-AI-Research/TripoSG
- github.com/Stability-AI/stable-fast-3d (+ LICENSE.md) ; github.com/Stability-AI/stable-point-aware-3d
- github.com/TencentARC/InstantMesh ; github.com/xxlong0/Wonder3D ; github.com/AiuniAI/Unique3D ; github.com/3DTopia/OpenLRM ; github.com/pengHTYX/Era3D ; github.com/SUDO-AI-3D/zero123plus ; github.com/huanngzh/MV-Adapter
- github.com/buaacyw/MeshAnything ; github.com/stepfun-ai/Step1X-3D ; github.com/Stable-X/Hi3DGen ; github.com/facebookresearch/sam-3d-objects
- github.com/Roblox/cube (+ LICENSE) ; create.roblox.com/docs/parts/model-generation ; devforum.roblox.com/t/3828156 ; create.roblox.com/docs/art/modeling/specifications and /texture-specifications
- huggingface.co/docs/hub/spaces-zerogpu
- arxiv.org/abs/2504.01786 (BlenderGym) ; arxiv.org/abs/2508.08228 and github.com/threedle/ll3m (LL3M) ; arxiv.org/abs/2508.14879 (MeshCoder)
- huggingface.co/leejet/FLUX.1-schnell-gguf (4 GB claim, stable-diffusion.cpp)
