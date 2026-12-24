--!strict
-- Painted light for weapon effects: thin meshes whose vertices are moved every frame (a crescent that opens and closes
-- to a point, a stab, a burst) with the pictures of Paint in a weapon's colours. Each texture holds the same picture in
-- STAGES stages of tearing, one above the other; `tear` moves the mesh's texture coordinates to the next. No uploads.
-- Published servers need Experience Settings > Security > "Allow Mesh / Image APIs"; without it Sheets.new returns nil
-- and WeaponFx leaves the plain trails on.
local AssetService = game:GetService("AssetService")

local WeaponStyles = require(game:GetService("ReplicatedStorage").Shared.WeaponStyles)

local Paint = require(script.Parent.Paint)

local Sheets = {}

export type Kind = "slash" | "wires" | "star" | "line" | "rift"
export type Sheet = { mesh: EditableMesh, part: MeshPart, grid: Grid, stage: number, busy: boolean }
type Images = { color: EditableImage, mask: EditableImage }
type Grid = { mesh: EditableMesh, ids: { number }, uvs: { number }, at: { Vector2 } }

local WIDTH, HEIGHT = 256, 128 -- texture pixels of one stage: along the stroke, from its rim inward
local STAGES = 7 -- the last one is nearly gone
local COLS, ROWS = 40, 6 -- mesh cells
local DEPTH = 0.3 -- vertices stay within -1..1 in X and Y and within this in Z, so the part's bounds never change
local GLOW = 2.2 -- EmissiveStrength: less looks flat, more burns out to white
local SLICE = 0.004 -- seconds of painting per frame: equipping never hitches
local WHITE = Color3.new(1, 1, 1)
local MIDDLE: { [string]: boolean } = { line = true, rift = true } -- painted from the middle line out to both sides

-- Paint --------------------------------------------------------------------------------------------------------------

local function paint(id: string, kind: Kind): Images
	local style = WeaponStyles.DATA[id]
	local glow = { style.glow.R, style.glow.G, style.glow.B }
	local deep = { style.deep.R, style.deep.G, style.deep.B }
	local pixel: Paint.Pixel = (Paint :: any)[kind]
	local size = Vector2.new(WIDTH, HEIGHT * STAGES)
	local pixels, shines = buffer.create(WIDTH * HEIGHT * STAGES * 4), buffer.create(WIDTH * HEIGHT * STAGES * 4)
	local at, began = 0, os.clock()
	for stage = 0, STAGES - 1 do
		local torn = stage / STAGES
		for py = 0, HEIGHT - 1 do
			for px = 0, WIDTH - 1 do
				local alpha, step = pixel(px / WIDTH, py / (HEIGHT - 1), torn)
				local r, g, b, shine = Paint.mix(step, glow, deep)
				buffer.writeu8(pixels, at, r * 255)
				buffer.writeu8(pixels, at + 1, g * 255)
				buffer.writeu8(pixels, at + 2, b * 255)
				buffer.writeu8(pixels, at + 3, math.clamp(alpha, 0, 1) * 255)
				buffer.writeu32(shines, at, 0xFF000000 + math.floor(shine * 255) * 0x10101)
				at += 4
			end
			if os.clock() - began > SLICE then
				task.wait()
				began = os.clock()
			end
		end
	end
	local color = AssetService:CreateEditableImage({ Size = size })
	color:WritePixelsBuffer(Vector2.zero, size, pixels)
	local mask = AssetService:CreateEditableImage({ Size = size })
	mask:WritePixelsBuffer(Vector2.zero, size, shines)
	return { color = color, mask = mask }
end

local painted: { [string]: Images } = {}
local painting: { [string]: boolean } = {}

local function imagesOf(id: string, kind: Kind): Images
	local key = `{id}|{kind}`
	while painting[key] do
		task.wait()
	end
	if not painted[key] then
		painting[key] = true
		local ok, result = pcall(paint, id, kind)
		painting[key] = nil
		if not ok then
			error(result)
		end
		painted[key] = result
	end
	return painted[key]
end

-- Mesh ---------------------------------------------------------------------------------------------------------------

-- Clients get a small memory budget for editable meshes: about eight growable ones, but well over eighty fixed-size
-- copies. So the grid is built once per texture layout and every sheet is a fixed-size copy (same ids).
local grids: { [boolean]: Grid } = {}

local function gridOf(mirrored: boolean): Grid
	if grids[mirrored] then
		return grids[mirrored]
	end
	local mesh = AssetService:CreateEditableMesh()
	local ids, uvs, at = {}, {}, {}
	local normal = mesh:AddNormal(Vector3.zAxis)
	local color = mesh:AddColor(WHITE, 1)
	for i = 0, COLS do
		for j = 0, ROWS do
			local u, v = i / COLS, j / ROWS
			-- spread over the full bounds first, so the part is made at its final size
			table.insert(
				ids,
				mesh:AddVertex(Vector3.new(u * 2 - 1, v * 2 - 1, if (i + j) % 2 == 0 then DEPTH else -DEPTH))
			)
			local across = if mirrored then math.abs(v * 2 - 1) else v
			local place = Vector2.new(0.01 + u * 0.98, (0.01 + across * 0.98) / STAGES)
			table.insert(at, place)
			table.insert(uvs, mesh:AddUV(place))
		end
	end
	local function face(a: number, b: number, c: number)
		local f = mesh:AddTriangle(ids[a], ids[b], ids[c])
		mesh:SetFaceUVs(f, { uvs[a], uvs[b], uvs[c] })
		mesh:SetFaceNormals(f, { normal, normal, normal })
		mesh:SetFaceColors(f, { color, color, color })
	end
	for i = 0, COLS - 1 do
		for j = 0, ROWS - 1 do
			local a = i * (ROWS + 1) + j + 1
			local b = a + ROWS + 1
			face(a, b, b + 1)
			face(a, b + 1, a + 1)
		end
	end
	grids[mirrored] = { mesh = mesh, ids = ids, uvs = uvs, at = at }
	return grids[mirrored]
end

local function build(id: string, kind: Kind, parent: Instance): Sheet
	local images = imagesOf(id, kind)
	local grid = gridOf(MIDDLE[kind] == true)
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(grid.mesh), { FixedSize = true })
	local part =
		AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = "WeaponFx"
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.DoubleSided = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = WHITE
	part.Transparency = 1
	local maps = { ColorMap = Content.fromObject(images.color), EmissiveMask = Content.fromObject(images.mask) }
	local surface = AssetService:CreateSurfaceAppearanceAsync(maps :: any)
	surface.AlphaMode = Enum.AlphaMode.Transparency
	surface.EmissiveStrength = GLOW
	surface.Parent = part
	part.Parent = parent
	return { mesh = mesh, part = part, grid = grid, stage = 0, busy = false }
end

-- A new sheet for weapon `id`, or nil when the engine refuses (see the top comment). Yields.
function Sheets.new(id: string, kind: Kind, parent: Instance): Sheet?
	local ok, result = pcall(build, id, kind, parent)
	if not ok then
		warn(`[WeaponFx] no painted effects: {result}`)
		return nil
	end
	return result
end

-- Frees the meshes and textures of weapon `id` (destroying the parts is up to the caller).
function Sheets.free(id: string, sheets: { Sheet })
	for _, sheet in sheets do
		sheet.mesh:Destroy()
	end
	for _, kind in { "slash", "wires", "star", "line", "rift" } do
		local images = painted[`{id}|{kind}`]
		if images then
			painted[`{id}|{kind}`] = nil
			images.color:Destroy()
			images.mask:Destroy()
		end
	end
end

-- How far the picture is torn, 0 (whole) .. 1.
function Sheets.tear(sheet: Sheet, torn: number)
	local stage = math.clamp(math.floor(torn * STAGES), 0, STAGES - 1)
	if stage == sheet.stage then
		return
	end
	sheet.stage = stage
	local down = Vector2.new(0, stage / STAGES)
	for k, uv in sheet.grid.uvs do
		sheet.mesh:SetUV(uv, sheet.grid.at[k] + down)
	end
end

-- Shapes (unit size: the part's Size and CFrame place them) -------------------------------------------------------------

-- 0 at both ends, 1 at two thirds: the stroke's thickness along its length.
local function taper(u: number): number
	return u ^ 1.3 * (1 - u) ^ 0.6 * 3.27
end

-- A crescent from `tail` to `head` (0..1 of `sweep` radians, centred on +X), `width` thick at its widest.
function Sheets.arc(sheet: Sheet, tail: number, head: number, sweep: number, width: number)
	local mesh, ids, k = sheet.mesh, sheet.grid.ids, 0
	for i = 0, COLS do
		local u = i / COLS
		local angle = (tail + (head - tail) * u - 0.5) * sweep
		local x, y = math.cos(angle), math.sin(angle)
		local thick = taper(u) * width
		for j = 0, ROWS do
			k += 1
			local v = j / ROWS
			local r = 1 - thick * v
			-- the inside lifts off the plane, so the slash keeps a body when seen from its edge
			mesh:SetPosition(ids[k], Vector3.new(x * r, y * r, (v - 0.3) * thick * 0.35))
		end
	end
end

-- A flat ring; the picture runs from radius `from` to radius `to` (0..1).
function Sheets.ring(sheet: Sheet, from: number, to: number)
	local mesh, ids, k = sheet.mesh, sheet.grid.ids, 0
	for i = 0, COLS do
		local angle = i / COLS * math.pi * 2
		local x, y = math.cos(angle), math.sin(angle)
		for j = 0, ROWS do
			k += 1
			local r = from + (to - from) * j / ROWS
			mesh:SetPosition(ids[k], Vector3.new(x * r, y * r, 0))
		end
	end
end

-- A straight stroke along X, pointed at both ends, from `tail` to `head` (0..1); `even` = widest in its middle.
function Sheets.stab(sheet: Sheet, tail: number, head: number, width: number, even: boolean?)
	local mesh, ids, k = sheet.mesh, sheet.grid.ids, 0
	for i = 0, COLS do
		local u = i / COLS
		local x = (tail + (head - tail) * u) * 2 - 1
		local thick = if even then math.sin(math.pi * u) ^ 0.8 else taper(u)
		local half = math.min(thick * width, 1)
		for j = 0, ROWS do
			k += 1
			mesh:SetPosition(ids[k], Vector3.new(x, (j / ROWS * 2 - 1) * half, 0))
		end
	end
end

return Sheets
