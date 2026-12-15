# 01 — Windows environment audit

Measured 2026-12-15 on the asset-production PC with read-only commands (`Get-CimInstance`, `nvidia-smi`, `--version` calls, `wsl -l -v`). "Measured" rows come from those commands; "Estimate" rows are reasoning, not tests.

## Measured

| Item | Value |
|---|---|
| OS | Windows 11 Pro 10.0.26300 (build 26300), 64-bit |
| CPU | Intel Core i5-11400H, 6 cores / 12 threads, 2.7 GHz base |
| RAM | 15.8 GB total, 5.1 GB free at the time of reading (Studio, Chrome and Claude were open) |
| GPU (discrete) | NVIDIA GeForce RTX 3050 Ti Laptop GPU, **4096 MiB VRAM**, driver 580.88, `nvidia-smi` reports CUDA 13.0, 743 MiB in use idle, 64 °C idle |
| GPU (integrated) | Intel UHD Graphics (shared memory) |
| Storage | One 477 GB NVMe SSD, **93 GB free** on C: |
| WSL | Not installed (`wsl -l -v` returns `REGDB_E_CLASSNOTREG`) |
| Python | 3.13.17 only (`py -0p`); `python` on PATH is the Microsoft Store stub, use `py -3` |
| uv / uvx | 0.13.13 |
| Node / npm | 26.14.0 / 11.21.3 |
| Git / gh | 2.56.1 / 2.106.1 |
| Blender | 5.3.1 at `C:\Program Files\Blender Foundation\Blender 5.3\` (headless `-b --python` already used by `art/*/build.py`) |
| Roblox Studio | installed, 3 version folders under `%LOCALAPPDATA%\Roblox\Versions`; built-in Studio MCP server connected to Claude Code |
| Rojo / Lune / StyLua / Selene / luau-lsp | 7.7.1 / 0.11.1 / 2.6.0 / 0.32.0 / 1.70.1 (pinned in `rokit.toml`) |
| Claude Code | 2.1.347 |
| MCP servers | Roblox_Studio (connected). No Blender MCP registered |
| Local AI | none: no ComfyUI, no Hugging Face cache, no Ollama, no model weights |

## What this means

| Question | Answer | Basis |
|---|---|---|
| Local image-to-3D (TRELLIS.2, Hunyuan3D 2.x, TripoSR, SF3D) | **Not practical as a production step.** Published minimums are 5-6 GB (smallest) to 24 GB (TRELLIS.2); none publishes a 4 GB run. | 04_AI_3D_TECHNOLOGY_RESEARCH.md |
| Local image generation (FLUX.1-schnell Q4, SD1.5/SDXL) | Possible only with heavy CPU offload; slow. SD1.5-class fits 4 GB; FLUX Q4 weights alone are ~6.7 GB. | 04, Estimate |
| Blender procedural modelling + Cycles/EEVEE renders + texture bakes | **Practical.** This is the workload the machine handles well. A 2048² Cycles bake on a 4 GB GPU fits; heavy scenes fall back to CPU. | Measured (existing builds run), Estimate for bake sizes |
| Best runtime for AI experiments | Native Windows + `uv` virtual environments in a folder outside the repo. WSL2 adds install work and shares the same 4 GB GPU, so it buys nothing here. | Estimate |
| Max practical model size | ~3.5 GB of weights resident on the GPU; anything bigger needs CPU offload and 16 GB RAM is the next wall. | Estimate |
| Disk budget | Keep AI experiments under ~25 GB so ≥60 GB stays free for Studio, place files and bakes. | Estimate |
| Concurrency | One GPU job at a time (Blender bake **or** AI inference **or** Studio playtest). Two headless Blender CPU jobs at most while Studio runs. | Estimate from 6 cores / 16 GB |
| Thermal / stability | Laptop GPU idles at 64 °C; long bakes throttle. Run bakes in batches with breaks, never during a Studio playtest that is being measured. | Measured idle temp, Estimate otherwise |

## Missing capabilities and the plan for them

- **No local generative 3D** → the pipeline is procedural-first (Blender Python). AI geometry is optional and enters only through an adapter (see PROPOSED_ASSET_FACTORY_ARCHITECTURE.md).
- **No image model** → concept images come from the user's own concept art (the spawn reference) and from Blender renders of blockouts; a small FLUX/SD benchmark is allowed by the user (2026-12-15) if it earns its place.
- **No Blender MCP** → not needed for production; headless scripts are deterministic (03_MCP_AND_AUTOMATION_RESEARCH.md).
