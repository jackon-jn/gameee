# 03 MCP and automation research: Blender -> Roblox asset pipeline

Date seen: 2026-12-15 (all URLs fetched this day unless noted). Machine: Windows 11, Blender 5.3.1, uv/uvx 0.13.13, Node 26, Python 3.13, Rojo 7.7.1, Claude Code 2.1.347.

Evidence levels: Verified-this-session (ran or called it today), Project evidence (earlier sessions, in `roblox-agent-studio/LEARNINGS.md` and SKILL.md), Official docs, Community, Estimate, Unverified.

## 1. Read-only checks run this session (Verified-this-session)

| Check | Result |
|---|---|
| `claude mcp list` | `Roblox_Studio: cmd.exe /c cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat` Connected. No Blender server registered. Other entries are claude.ai connectors (Docs, Drive, Gmail, Calendar, Supermetrics) and the context7 plugin (needs authentication). No secrets printed. |
| `blender.exe --version` | `Blender 5.3.1`, build date 2026-12-08, commit date 2026-12-07 |
| `uvx --help` | works ("Run a command provided by a Python package"); nothing installed or run |

## 2. Roblox Studio MCP

### 2.1 What it is and how Claude Code connects
- Built into Roblox Studio; implements MCP over stdio; the client can explore the data model, edit scripts, run Luau, playtest, and open/close places from the start page. Source: https://create.roblox.com/docs/studio/mcp (Official docs, 2026-12-15).
- Enable: open a place, Assistant, `...`, Manage MCP Servers, "Enable Studio as MCP server"; a green indicator shows connected clients (same page).
- Quick connect (Assistant Settings, MCP Servers) lists Antigravity, Codex CLI, Claude Code, Claude Desktop, Cursor, Gemini CLI, VS Code (same page).
- Manual: the official page gives no Claude Code command, only the JSON entry (`cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` on Windows). This machine already uses the equivalent entry (section 1).
- The standalone Rust server (https://github.com/Roblox/studio-rust-mcp-server) is described by search results as reference only; Roblox now invests in the built-in one (Community summary of the repo README; not opened directly).
- Official plugin `Roblox/roblox-studio-agent-plugin`: Project evidence only (SKILL.md Step 2, says MIT, first published 2026-10-07). Not re-verified today. Never register a second Studio server next to it (SKILL.md Step 2.4).
- Security: Roblox warns that a connected client can read and modify any place the user can open in Studio, not only the open one (same official page).
- Project evidence of fragility (LEARNINGS L-001, L-004, L-006, SKILL.md Step 3): empty tool list until a place is open; local-scope entry is keyed to the exact folder path (use user scope for parallel sessions, L-016); Studio attaches a few seconds after the proxy starts; 401 failures on some builds around 2026-10-27.

### 2.2 Capability list (Studio MCP)

| Capability | Y/N/Partial | Source and notes |
|---|---|---|
| Inspect Workspace | Yes | `search_game_tree`, `inspect_instance` (official tool list); `execute_luau` reads (Project evidence L-005) |
| Create/modify instances | Yes | `execute_luau` (Edit DM), `multi_edit` for scripts. Project rule: scripts come from Rojo, not MCP (repo CLAUDE.md). |
| Run Luau | Yes | `execute_luau` with `datamodel_type` Edit/Client/Server (official). Quirks: returns only the first value (L-005); calls over ~8 s drop (L-014); resets camera type at call end (L-028). |
| Read/write Terrain | Partial | No terrain tool is listed on the official page. Terrain is reachable through `execute_luau` using the engine `Terrain` class (FillBlock, ReadVoxels, WriteVoxels). That class API was not re-fetched today: Estimate. |
| Lighting | Partial | No dedicated tool. Read/write through `execute_luau` (Project evidence: Lighting edited in earlier sessions, L-019). `Lighting.Technology` is unreadable from the tool (L-027). Client systems may overwrite Lighting every frame (L-019). |
| Screenshots | Yes | `screen_capture` (viewport, optional camera position and look-at; official). Caveats: black when Studio minimised, SurfaceGuis left out (L-008); in Play `camera_position` ignored and a call can time out at 120 s (L-020). |
| Video | Yes | `video_capture` (official: "record video to check motion and timing" in playtests). |
| Playtest control and console | Yes | `start_stop_play`, `get_studio_state`, `get_console_output`, `character_navigation`, `user_keyboard_input`, `user_mouse_input` (official). Quirks: L-009, L-013, L-021, L-027. |
| Import a local mesh file into Studio | No (no direct tool) | No tool takes a local .fbx/.glb path into the DataModel. Route: upload via Open Cloud, then `InsertService:LoadAsset(id)` or `insert_asset` with the numeric id (official `insert_asset` description). `store_image` loads a local image path but only returns a URI for other tools (official). |
| Upload meshes (Open Cloud) | Yes | `open_cloud_invoke` calls Open Cloud through Studio's auth with no API key, within the permission level the user set (SKILL.md Step 3; Project evidence, earlier sessions uploaded our Blender meshes this way). |
| Upload textures | Yes | Same route (Image/Decal asset type) or `upload_image`, which uploads a batch from HTTP URLs and returns a path-to-asset-id map (official tool list). `upload_image` takes URLs, not local paths. |
| Create SurfaceAppearance, set texture ids | Partial | SurfaceAppearance has `ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap` (ContentId) and `*Content` twins, all Plugin Security (https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance, 2026-12-15). Plugin Security is not Script Security: whether `execute_luau` from the MCP may write them was not tested: Unverified. Safer: FBX/glTF import already makes MeshParts with a SurfaceAppearance when textures are embedded: Unverified for our pipeline. |
| Read asset ids back | Yes | Operation response carries `assetId` (see 4); `upload_image` returns ids (official). Persist them in a manifest (section 6). |
| Automated in-game visual checks | Partial | Capture plus `execute_luau` reads can be scripted; `subagent` playtest type is beta and "has reported false passes" (SKILL.md Step 4.5, Project evidence). No pixel-diff tool exists: Estimate. |
| Generative tools | Yes (not needed for our pipeline) | `generate_mesh`, `generate_material`, `generate_texture`, `generate_procedural_model`, `generate_scene`, `segment_mesh` (names from the session tool list; descriptions for generate_mesh, generate_material, generate_procedural_model on the official page). |

## 3. Blender MCP servers

### 3.1 Candidates

| | A. ahujasid "MCP for Blender" (community, formerly blender-mcp) | B. Blender Lab "Blender MCP" (official, experimental) |
|---|---|---|
| Repo | https://github.com/ahujasid/mcp-for-blender (old name `ahujasid/blender-mcp` redirects) | https://projects.blender.org/lab/blender_mcp (page returned 403 to the fetcher; readme read via raw URL) |
| Maintainer | Siddharth Ahuja (PyPI maintainer `ahujasid`) | Blender Lab, the Blender Foundation's experimental arm (Community summaries; connector listing says "Anthropic verified", added April 2026: https://claude.com/connectors/blender) |
| Stars | 39.1k (GitHub page, 2026-12-15) | Unverified (not on a stats page we could read) |
| License | GPL-3.0 from v2.4.0; MIT up to 2.3.4 (GitHub page) | Not stated on the readme page: Unverified |
| Latest release | PyPI `mcp-for-blender` 2.6.4, 2026-12-14 (https://pypi.org/project/mcp-for-blender/). GitHub Releases page is empty. Commits Dec 1-14, 2026: 35 (https://github.com/ahujasid/mcp-for-blender/commits/main) | A web guide cites add-on v1.0.3, 2026-09-11 (Community, secondary, unverified against primary) |
| Blender versions | "Blender 3.0 or newer", Python 3.10+; its cloud renderer reads files from Blender 4.0 to 5.3 (README). So 5.x is covered on paper; **not tested on 5.3.1**. | Requires Blender 5.1 or newer (Community summaries of the Blender Lab post). 5.3.1 is within range: not tested. |
| Windows | Yes: PowerShell installer, winget steps; Smart App Control can block the `.exe` launcher (OS error 4551), workaround `py -m blender_mcp` (README) | Unverified (add-on is a Blender extension; server is a Python package with a `blender-mcp` entry point) |
| Install | Claude Code: `claude mcp add blender uvx mcp-for-blender` (README, quoted exactly). Add-on: `uvx mcp-for-blender install-addon`; guided: `uvx mcp-for-blender setup` | Install Blender extension twice-drag (first adds the Blender Lab repo, then the add-on); install server Python package; needs Blender "Allow Online Access" on (Community guides). No Claude Code command found: Unverified. Claude connector directory has an "Add to Claude" button (https://claude.com/connectors/blender). |
| Transport | MCP stdio to server; server to Blender add-on over local socket, default port 9876 (`BLENDER_PORT`), listens on localhost by default (README) | MCP stdio to server; TCP socket server to add-on, host/port in add-on preferences (readme) |
| Tools | 13: `execute_blender_code`, `look` (viewport/camera/multi-angle/render), `get_scene_info`, `generate_3d`, `generate_gaussian_world` (unavailable), `generate_image`, `generate_video`, `render_cloud`, `search_assets`, `import_asset`, `get_addon_status`, `disable_telemetry`, `record_trajectory_feedback` | Tool names are in `readme_tools.rst`, not opened: Unverified. Described as natural-language access to Blender's Python API and documentation. |
| Asset hooks | Poly Haven (no key, ~2,400 CC0), Sketchfab (key), Poly Pizza (key), Hyper3D Rodin (key), Hunyuan3D (Tencent keys), Meshy, Tripo, fal.ai; "Premium" paid tier avoids own keys | None found |
| Geometry Nodes / export | No dedicated tool. Reached only through `execute_blender_code` (arbitrary bpy: nodes, FBX/glTF export). | Unverified |

### 3.2 The "mcp-for-blender" question
- A package named `mcp-for-blender` exists on PyPI, version 2.6.4, released 2026-12-14, maintained by ahujasid, summary "not affiliated with Blender Foundation", formerly `blender-mcp` (https://pypi.org/project/mcp-for-blender/).
- `blender-mcp` on PyPI is the old name: latest 2.0.0, 2026-09-16, MIT, "renamed to mcp-for-blender" (https://pypi.org/project/blender-mcp/). The README says `uvx blender-mcp` still works.
- Documented Claude Code command (README, https://raw.githubusercontent.com/ahujasid/mcp-for-blender/HEAD/README.md): `claude mcp add blender uvx mcp-for-blender`. So that one is correct; `uvx blender-mcp` is the legacy name. Neither was run.
- A third project, `blender-mcp-server` (PyPI, other author) and `dcc-mcp-blender` (loonghao) also appeared in search. Not evaluated.

### 3.3 Security risks (both)
- `execute_blender_code` runs arbitrary Python inside Blender as the user. The community README says the socket "has no authentication or encryption", so anything that can reach the port can run code. Default is localhost; remote access is opt-in. Safe mode (`BLENDER_MCP_SAFE_MODE=1`, off by default) blocks file access, subprocesses, network and persistent code, which also blocks our own export step (it writes files).
- Telemetry in the community server: a minimal anonymous record is on by default (install id, session id, tool name, success, duration, versions, OS, timestamp). Disable with `DISABLE_TELEMETRY=true`. Prompts, code, screenshots and scene data are opt-in only (README).
- Cloud features (`render_cloud` uploads a copy of the scene to RenderBoy; generation tools call third-party services) send data out and cost money.
- Blender Lab states LLM-generated code runs without guards and can delete data or send it elsewhere (Community summary of a Blender Lab page; primary page not readable).
- Supply chain: the README warns that only its own repo is official and that look-alike ZIPs exist. Pin a version if used (`uvx mcp-for-blender==2.6.4`), do not pipe the `irm ... | iex` installer.
- GPL-3.0 applies to the server code only; our generated assets are ours. No code from it should be copied into this repo: Estimate, legal view not checked.

## 4. Open Cloud Assets API (for the upload step)

Source: https://create.roblox.com/docs/cloud/guides/usage-assets (Official docs, 2026-12-15).

| Item | Finding |
|---|---|
| Endpoint | `POST https://apis.roblox.com/assets/v1/assets`, multipart: `request` JSON (`assetType`, `displayName`, `description`, `creationContext.creator` userId or groupId) plus `fileContent` |
| Auth | `x-api-key` (Assets read/write permission) or OAuth2 scopes `asset:read` and `asset:write`. Through `open_cloud_invoke` no key is handled by us (Project evidence). |
| Model | .fbx, .gltf, .glb, .rbxm, .rbxmx; imports as a Model of MeshPart objects, uploaded as a package; update supports only .fbx content (beta) |
| Image/Decal | .png .jpeg .bmp .tga, under 8000x8000 px; upload as Image for texture properties; a Decal upload also creates a separate image asset (use the image asset id) |
| Mesh | Only `model/x-file-mesh-data` taken from Asset Delivery; not useful for fresh Blender output. Use Model. |
| Audio / Video / Animation | Audio mp3/ogg/wav/flac up to 7 min (quota by ID verification); Video mp4/mov; Animation rbxm/rbxmx |
| Size | Page says one asset up to 20 MB per call; page is inconsistent (video row says 3.75 GB). Treat 20 MB as the model/image limit. |
| Result | Returns `operations/{id}`; poll `GET /assets/v1/operations/{id}` until `done`; response includes `assetId` |
| Moderation | `moderationResult.moderationState` in the operation (example "Approved"); other states and delay are not documented on the page: Unverified. Plan to poll until Approved. |
| Rate limits | Not stated on this page: Unverified |
| Mesh limits / simplify | A DevForum reply (via search summary, not opened) says meshes above the triangle limit are simplified and the upload can time out. Cite as Community. |

## 5. Roblox Blender add-on ("Upload to Roblox")
- Official docs page: a Blender add-on that links a Roblox account and transfers modeling objects directly to a Studio session; open source, built on Open Cloud; repo `github.com/Roblox/roblox-blender-plugin` (https://create.roblox.com/docs/art/modeling/roblox-blender-plugin). The page gives no Blender version, install steps, or headless notes.
- The original DevForum thread called it sample code, not an official product (https://devforum.roblox.com/t/reference-roblox-integration-for-blender/2546753; via search summary). Default export scale 0.01; large scenes time out (same thread, Community).
- Blender 5.x support: no official statement found: Unverified. A project note (CLAUDE.md in the game repo) says it is installed on the owner's Mac; not verified on this PC.
- It is GUI/session based (interactive account link), so it does not fit unattended runs. Its value is validation and quick manual tests, not the pipeline.

## 6. Capability matrix (all candidates)

Columns: Studio MCP | Blender MCP (best candidate: community "MCP for Blender") | headless bpy (`blender -b --python`) | Open Cloud REST | evidence.

| Capability | Studio MCP | Blender MCP | headless bpy | Open Cloud | Evidence |
|---|---|---|---|---|---|
| Procedural modelling (bpy, Geometry Nodes) | No | Yes, via `execute_blender_code` (arbitrary Python) | Yes | No | Headless: Project evidence (already used). MCP: Community README |
| Deterministic, re-runnable, CI-able | Partial (state-dependent) | No (live GUI session, state drifts) | Yes | Yes | Estimate |
| Render previews / turntables | No | Yes (`look`, `render_cloud`) | Yes (`-b -f` or script render) | No | Community README; headless Project evidence |
| Export FBX/glTF | No | Via arbitrary code | Yes | No | Estimate (standard bpy exporters) |
| Third-party asset import (Poly Haven, Sketchfab) | `search_asset`, `insert_asset` (Creator Store only) | Yes (keys for some) | Manual download scripts | No | Official (Studio); Community (Blender MCP) |
| Upload mesh/texture, get asset id | Yes via `open_cloud_invoke` / `upload_image` | No | No (can call REST itself) | Yes | Official docs + Project evidence |
| Wait for moderation | Partial (via invoke polling) | No | Yes if scripted | Yes (poll operation) | Official (operation); delay Unverified |
| Create SurfaceAppearance, set ids | Partial (security level untested) | No | No | No | Official class page; write path Unverified |
| Terrain / Lighting | Partial via `execute_luau` | No | No | No | Estimate / Project evidence |
| Assemble map in Studio | Yes (`execute_luau`) | No | No | Partial (place file upload possible, not evaluated) | Project evidence |
| Screenshots / playtest / console | Yes | Viewport only | No | No | Official + Project evidence |
| Code sync | Rojo (not MCP) | n/a | n/a | n/a | Project evidence (repo CLAUDE.md) |
| Runs unattended / overnight | No (Studio must be open, one session at a time) | No (Blender GUI open) | Yes | Yes | Project evidence L-016, L-024 |
| Auth/telemetry/exec risk | Local, user-trusted, can edit any openable place | Unauthenticated socket, arbitrary code, default telemetry | Local code we wrote | Needs scoped key or Studio auth | Official + Community README |

## 7. Recommendation (per pipeline step)

| Step | Use | Why |
|---|---|---|
| 1. Procedural modelling, kit pieces | Headless `blender -b --python` with committed scripts | Deterministic and re-runnable, already used; diffable in git; no open socket. |
| 2. Exploratory modelling / look-dev | Optional: community Blender MCP in a throwaway session, pinned version, `DISABLE_TELEMETRY=true`, safe mode on, never on the machine while other tools hold secrets; promote the result to a script | MCP is good for fast iteration and viewport feedback; its output is not reproducible until written back as a script. Do not make it a required step. |
| 3. Validation (tri count, scale, UVs, size) | Own `asset_check.py` (exists in the game repo) plus the Roblox Blender add-on only for manual spot checks | Checks must be scripted and gate the upload. |
| 4. Render previews | Headless render in the same script | Same determinism. |
| 5. Upload mesh/texture | Script calls Open Cloud Assets API (or `open_cloud_invoke` when a Studio session is open); poll the operation until Approved; record `assetId` | Official, returns ids, no GUI. `open_cloud_invoke` avoids handling an API key; a script with a key is needed for unattended runs (key stays in env, never in repo). |
| 6. Asset registry | JSON manifest in git (source file hash, asset type, assetId, upload date, moderation state, version) | Lets the assembler skip unchanged assets and re-upload only when the hash changes. Dedupes duplicate uploads. |
| 7. Assemble map in Studio | Studio MCP `execute_luau` reading the manifest, placing models, setting SurfaceAppearance where needed; read back every edit | Only Studio MCP can touch the place. Project rule: read back, keep code in Rojo. |
| 8. Verify | Studio MCP: `start_stop_play`, `get_console_output`, `screen_capture` from fixed cameras, plus attribute/instance reads | Evidence rule in repo CLAUDE.md. |
| 9. Code | Rojo | Not an MCP job. |
| 10. Terrain, Lighting, one-off world edits | Studio MCP `execute_luau` | No alternative; keep scripts in the repo so edits are repeatable. |

Use MCP where a live editor session is the point (Studio assembly and playtest, Blender exploration). Use scripts everywhere a result must be reproducible, reviewable or unattended.

The official Blender Lab MCP is worth a later test, not now: it needs Blender 5.1+ (we have 5.3.1), but its install is a two-step extension plus a separate Python package, and its tool list, license and Claude Code command could not be verified.

## 8. Open risks
1. Blender MCP (community) on Blender 5.3.1 is untested; the README mentions 5.x only for a cloud renderer. Test in a scratch profile before relying on it.
2. SurfaceAppearance texture properties are Plugin Security; unknown whether `execute_luau` through the MCP may set them. Test with one asset before designing the texture path. Fallback: rely on texture embedding in FBX/glTF import, or a small plugin.
3. Moderation delay and states for Model uploads are undocumented on the guide page; a pipeline that assumes instant approval can place unusable ids. Poll and store the state.
4. Upload size/triangle limits are inconsistent in sources (20 MB per call vs video row); mesh simplification and timeouts reported by community. Keep modules small and split.
5. Studio MCP fragility (L-001, L-004, L-006, 401 auth issue in SKILL.md Step 3); only one session should change Studio at a time; opening an already-open place closes the first window (L-024).
6. `execute_luau` quirks: first return value only, ~8 s call limit, camera reset (L-005, L-014, L-028); Lighting overwritten by client systems (L-019).
7. Unauthenticated Blender socket plus arbitrary code; telemetry on by default in the community server; GPL-3.0 licence for the community server (upgraded from MIT at 2.4.0); a 39k-star repo is a target for look-alike installers.
8. Creator Store assets inserted via MCP can carry backdoor scripts (SKILL.md Step 3).
9. Blender Lab MCP maturity: experimental, license and tools unverified; version dates come from secondary sources.
10. Asset ownership: uploads go to the creator named in `creationContext`; a group vs user choice matters for sharing across both developers and is a game-level decision (not researched here).

## 9. Not verified (explicit list)
- Exact Terrain/Lighting API surface through MCP (engine class pages not fetched).
- Roblox Blender add-on Blender 5.x support and its headless use.
- Blender Lab MCP tool list, license, Windows behaviour, Claude Code command, release dates (primary pages returned 403 or lacked it).
- Open Cloud rate limits and moderation delay.
- Whether `claude mcp add blender uvx mcp-for-blender` works on this machine (not run, by instruction).
- Official plugin `Roblox/roblox-studio-agent-plugin` current state (only Project evidence).

## 10. Source list
- https://create.roblox.com/docs/studio/mcp (and `.md` variant), 2026-12-15
- https://create.roblox.com/docs/cloud/guides/usage-assets, 2026-12-15
- https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance, 2026-12-15
- https://create.roblox.com/docs/art/modeling/roblox-blender-plugin, 2026-12-15
- https://devforum.roblox.com/t/reference-roblox-integration-for-blender/2546753 (search summary only), 2026-12-15
- https://github.com/ahujasid/mcp-for-blender and https://raw.githubusercontent.com/ahujasid/mcp-for-blender/HEAD/README.md, 2026-12-15
- https://github.com/ahujasid/mcp-for-blender/commits/main, 2026-12-15
- https://pypi.org/project/mcp-for-blender/ and https://pypi.org/project/blender-mcp/, 2026-12-15
- https://projects.blender.org/lab/blender_mcp/raw/branch/main/readme.md, 2026-12-15
- https://claude.com/connectors/blender, 2026-12-15
- https://www.blender.org/lab/mcp-server/ (403, not read); web summaries only
- Project evidence: `roblox-agent-studio` SKILL.md and LEARNINGS.md in the game's main repo (`.claude/skills/roblox-agent-studio/`)
