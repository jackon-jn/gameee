--!strict
-- Painted light for weapon effects: thin meshes whose vertices are moved every frame (a crescent that opens and closes
-- to a point, a stab, a burst ring) with brush-stroke textures painted in code from a weapon's colours. No uploads.
-- Published servers need Experience Settings > Security > "Allow Mesh / Image APIs"; without it Sheets.new returns nil
-- and WeaponFx leaves the plain trails on.
local AssetService = game:GetService("AssetService")

local WeaponStyles = require(game:GetService("ReplicatedStorage").Shared.WeaponStyles)

local Sheets = {}

export type Kind = "body" | "strands" | "rays" | "stab" | "crow" | "sun"
export type Sheet = { mesh: EditableMesh, part: MeshPart, ids: { number }, busy: boolean }
type Images = { color: EditableImage, mask: EditableImage }

local WIDTH, HEIGHT = 256, 128 -- texture pixels: along the stroke, from its rim inward
local COLS, ROWS = 40, 6 -- mesh cells
local DEPTH = 0.3 -- vertices stay within -1..1 in X and Y and within this in Z, so the part's bounds never change
local GLOW = 3 -- EmissiveStrength: less looks flat, more burns out to white
local WHITE = Color3.new(1, 1, 1)

local noise, clamp = math.noise, math.clamp

-- How each pattern breaks the stroke up: `lines` streaks across the width, `warp` how much they wander, `gap` how
-- ragged the inside is.
local BRUSH: { [string]: { lines: number, warp: number, gap: number } } = {
	flame = { lines = 11, warp = 9, gap = 0.95 },
	bolt = { lines = 9, warp = 3, gap = 1.05 },
	wave = { lines = 14, warp = 4, gap = 0.8 },
	wind = { lines = 30, warp = 2, gap = 1.1 },
	moon = { lines = 16, warp = 2, gap = 0.7 },
	shard = { lines = 22, warp = 6, gap = 0.95 },
	thread = { lines = 40, warp = 3, gap = 1 },
	rainbow = { lines = 18, warp = 4, gap = 0.75 },
}

-- Paint --------------------------------------------------------------------------------------------------------------

-- Opacity and heat (0 = white-hot, 1 = dark end) of a pixel; u along the stroke, v from the rim inward.
local function stroke(u: number, v: number, pattern: string): (number, number)
	local brush = BRUSH[pattern]
	local w = noise(u * 3, v * 3, 7.3) * 0.35
	local y = v
	if pattern == "wave" then
		y += math.sin(u * 19 + v * 5) * 0.035
	end
	local n = noise(u * 2.2 + w, y * brush.lines + w * brush.warp, 1.7)
		+ 0.5 * noise(u * 5, y * brush.lines * 2.1 + w * brush.warp * 1.6, 2.9)
	n = clamp(n * 0.9 + 0.5, 0, 1)
	if pattern == "bolt" then -- bright forked veins where the noise crosses zero
		local vein = 1 - math.abs(noise(u * 7, v * 5 + noise(u * 16, v * 4, 4.4) * 0.9, 9.1)) * 7
		n = math.max(n * 0.85, vein)
	end
	-- a solid bright rim with a soft outer edge, then streaks that thin out inward
	local streaks = clamp((n - v ^ 0.8 * 0.72 * brush.gap) * 2.8 + 0.3, 0, 1)
	local rim = clamp((0.26 - v) * 7, 0, 1)
	return math.max(streaks, rim) * clamp(v * 22, 0, 1), v * 0.95 - (n - 0.5) * 0.3 * clamp(v * 5, 0, 1)
end

-- Several thin concentric strands, each swelling and fading by itself.
local function strands(u: number, v: number): (number, number)
	local k = v * 9 + noise(u * 1.6, 1.1, 3.7) * 0.7
	local line = math.floor(k)
	local present = noise(u * 2.6 + line * 7.3, line * 3.17, 5.5) + 0.32 - v * 0.15
	local off = math.abs(k - line - 0.5) * 2
	return clamp((present * 1.5 - off) * 4, 0, 1), 0.08 + off * 0.5 + v * 0.35
end

-- Separate streaks of light flying out from the middle, each its own length and pointed at both ends: u runs round the
-- circle (seamless), v outward.
local STREAKS = 19
local function rays(u: number, v: number): (number, number)
	local best, heat = 0, 1
	local k = u * STREAKS
	for cell = math.floor(k) - 1, math.floor(k) + 1 do
		local id = cell % STREAKS
		local function pick(salt: number): number
			return clamp(noise(id * 3.71 + 0.37, salt, 2.2) + 0.5, 0, 1)
		end
		local from, long = pick(1.3) ^ 2 * 0.6, 0.25 + pick(4.7) ^ 2 * 1.2
		local along = (v - from) / math.min(long, 1 - from)
		if along > 0 and along < 1 then
			local half = (0.18 + pick(8.9) * 0.5) * along ^ 0.6 * (1 - along) ^ 0.8 * 1.7
			local off = math.abs(k - cell - 0.5 - (pick(6.1) - 0.5) * 0.8) / math.max(half, 1e-3)
			local alpha = clamp((1 - off) * 2, 0, 1)
			if alpha > best then
				best, heat = alpha, off * 0.3 + along * 0.3
			end
		end
	end
	return best, heat
end

-- Opacity rises from 0 at the edge of a shape to 1 `soft` inside it.
local function inside(depth: number, soft: number): number
	return clamp(depth / soft, 0, 1)
end

-- The three-legged sun crow from above, beak up: a dark body rimmed with white fire, long finger feathers, flames
-- blowing off its trailing edge.
local function crow(x: number, y: number): (number, number)
	local a = math.abs(x)
	-- how far inside the nearest part of the bird this pixel is (below 0 = outside)
	local body = 0.1 * (1 - ((y - 0.04) / 0.42) ^ 2) - a
	local head = 0.09 - math.sqrt(x * x + (y - 0.46) ^ 2)
	local beak = if y > 0.5 and y < 0.72 then 0.055 * ((0.72 - y) / 0.22) ^ 0.8 - a else -1
	local tail = -1
	if y < -0.25 and y > -0.78 then
		local k = (-0.25 - y) / 0.53
		tail = (0.05 + 0.15 * k) * (1 - k ^ 6) - a - math.abs(math.sin(a * 48)) * 0.02 * k
	end
	local lead = 0.2 + 0.32 * math.sin(a * 2.7) - 0.34 * a ^ 3
	local finger = math.abs(math.sin((a + (lead - y) * 0.35) * 25))
	local chord = 0.46 * (1 - a) ^ 0.55 * (1 - finger * (0.12 + 0.5 * a * a))
	local wing = if a < 0.98 then math.min(lead - y, y - (lead - chord)) else -1
	local legs = -1
	if y < -0.6 and y > -0.98 then
		local k = (-0.6 - y) / 0.38
		legs = 0.02 - math.min(a, math.abs(a - 0.16 * k - 0.04)) -- one in the middle, one each side
	end
	local depth = math.max(body, head, beak, tail, wing, legs)
	if depth > 0 then
		local shaft = if wing == depth then (1 - finger) * 0.2 else 0
		return inside(depth, 0.02), clamp(0.05 + depth * 11 - shaft, 0, 0.9)
	end
	-- flames behind the wings
	local below = lead - chord - y
	if a < 0.95 and below > 0 and below < 0.4 then
		local n = noise(x * 7, y * 2.4, 5.1) + 0.5 * noise(x * 15, y * 5, 8.8) + 0.42
		return clamp((n - below * 2.4) * 2, 0, 1) * 0.9, 0.12 + below * 1.3
	end
	return 0, 1
end

-- The first sun: white-gold with a turning surface and tongues of fire round it. u runs round (seamless), v outward.
local function sun(u: number, v: number): (number, number)
	local x, y = math.cos(u * math.pi * 2), math.sin(u * math.pi * 2)
	if v < 0.56 then
		local n = noise(x * v * 7, y * v * 7, 3.3) + 0.5 * noise(x * v * 15, y * v * 15, 6.1)
		return 1, clamp(0.34 + n * 0.3 - (v / 0.56) ^ 5 * 0.34, 0, 1)
	end
	local out = (v - 0.56) / 0.44
	local n = noise(x * 5, y * 5, out * 1.6) + 0.6 * noise(x * 11, y * 11, out * 2.4) + 0.62
	return clamp((n - out * 1.15) * 2.4, 0, 1) * clamp((1 - out) * 6, 0, 1), out * 0.75
end

local function paint(style: WeaponStyles.Style, kind: string): Images
	local size = Vector2.new(WIDTH, HEIGHT)
	local pixels, glow = buffer.create(WIDTH * HEIGHT * 4), buffer.create(WIDTH * HEIGHT * 4)
	local hot = WHITE:Lerp(style.glow, 0.12)
	for py = 0, HEIGHT - 1 do
		local v = py / (HEIGHT - 1)
		for px = 0, WIDTH - 1 do
			local u = px / WIDTH
			local alpha, heat
			if kind == "strands" then
				alpha, heat = strands(u, v)
			elseif kind == "rays" then
				alpha, heat = rays(u, v)
			elseif kind == "crow" then
				alpha, heat = crow(u * 2 - 1, 1 - v * 2)
			elseif kind == "sun" then
				alpha, heat = sun(u, v)
			else
				alpha, heat = stroke(u, v, style.pattern)
			end
			local body = style.glow
			if style.pattern == "rainbow" then
				body = Color3.fromHSV((0.95 + v * 0.85 + u * 0.15) % 1, 0.72, 1)
			end
			local color = hot:Lerp(body, clamp((heat - 0.05) * 6, 0, 1))
				:Lerp(style.deep, clamp((heat - 0.34) * 1.9, 0, 1))
			local at = (py * WIDTH + px) * 4
			buffer.writeu8(pixels, at, color.R * 255)
			buffer.writeu8(pixels, at + 1, color.G * 255)
			buffer.writeu8(pixels, at + 2, color.B * 255)
			buffer.writeu8(pixels, at + 3, alpha * 255)
			local light = clamp(1.1 - heat * 0.95, 0.15, 1) * 255
			buffer.writeu8(glow, at, light)
			buffer.writeu8(glow, at + 1, light)
			buffer.writeu8(glow, at + 2, light)
			buffer.writeu8(glow, at + 3, 255)
		end
		if py % 16 == 15 then
			task.wait() -- spread over frames: equipping never hitches
		end
	end
	local color = AssetService:CreateEditableImage({ Size = size })
	color:WritePixelsBuffer(Vector2.zero, size, pixels)
	local mask = AssetService:CreateEditableImage({ Size = size })
	mask:WritePixelsBuffer(Vector2.zero, size, glow)
	return { color = color, mask = mask }
end

local painted: { [string]: Images } = {}
local painting: { [string]: boolean } = {}

local function imagesOf(id: string, kind: Kind): Images
	local key = `{id}|{if kind == "stab" then "body" else kind}`
	while painting[key] do
		task.wait()
	end
	if not painted[key] then
		painting[key] = true
		local ok, result = pcall(paint, WeaponStyles.DATA[id], kind)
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
-- copies. So the grid is built once per texture layout and every sheet is a fixed-size copy (same vertex ids).
type Grid = { mesh: EditableMesh, ids: { number } }
local grids: { [boolean]: Grid } = {}

local function gridOf(mirrored: boolean): Grid
	if grids[mirrored] then
		return grids[mirrored]
	end
	local mesh = AssetService:CreateEditableMesh()
	local ids, uvs = {}, {}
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
			local across = if mirrored then math.abs(v * 2 - 1) else v -- a stab is hot in the middle
			table.insert(uvs, mesh:AddUV(Vector2.new(0.01 + u * 0.98, 0.01 + across * 0.97)))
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
	grids[mirrored] = { mesh = mesh, ids = ids }
	return grids[mirrored]
end

local function build(id: string, kind: Kind, parent: Instance): Sheet
	local images = imagesOf(id, kind)
	local grid = gridOf(kind == "stab")
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(grid.mesh), { FixedSize = true })
	local ids = grid.ids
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
	return { mesh = mesh, part = part, ids = ids, busy = false }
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
	for _, kind in { "body", "strands", "rays", "crow", "sun" } do
		local images = painted[`{id}|{kind}`]
		if images then
			painted[`{id}|{kind}`] = nil
			images.color:Destroy()
			images.mask:Destroy()
		end
	end
end

-- Shapes (unit size: the part's Size and CFrame place them) -------------------------------------------------------------

-- 0 at both ends, 1 near the front third: the stroke's thickness along its length.
local function taper(u: number): number
	return u ^ 0.85 * (1 - u) ^ 0.72 * 2.25
end

-- A crescent from `tail` to `head` (0..1 of `sweep` radians, centred on +X), `width` thick at its widest.
function Sheets.arc(sheet: Sheet, tail: number, head: number, sweep: number, width: number)
	local mesh, ids, k = sheet.mesh, sheet.ids, 0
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

-- A flat ring between two radii (0..1), uneven round the circle so a burst never reads as a drawn circle.
function Sheets.ring(sheet: Sheet, inner: number, outer: number)
	local mesh, ids, k = sheet.mesh, sheet.ids, 0
	for i = 0, COLS do
		local angle = i / COLS * math.pi * 2
		local x, y = math.cos(angle), math.sin(angle)
		local uneven = 0.76 + 0.14 * math.sin(angle * 3) + 0.1 * math.sin(angle * 7 + 1)
		for j = 0, ROWS do
			k += 1
			local r = (inner + (outer - inner) * j / ROWS) * uneven
			mesh:SetPosition(ids[k], Vector3.new(x * r, y * r, 0))
		end
	end
end

-- A straight stroke along X, pointed at both ends, from `tail` to `head` (0..1).
function Sheets.stab(sheet: Sheet, tail: number, head: number, width: number)
	local mesh, ids, k = sheet.mesh, sheet.ids, 0
	for i = 0, COLS do
		local u = i / COLS
		local x = (tail + (head - tail) * u) * 2 - 1
		local half = math.min(taper(u) * width, 1)
		for j = 0, ROWS do
			k += 1
			mesh:SetPosition(ids[k], Vector3.new(x, (j / ROWS * 2 - 1) * half, 0))
		end
	end
end

-- The whole sheet as a pair of wings: `beat` (-1..1) lifts the tips over the body or drops them under it.
function Sheets.wings(sheet: Sheet, beat: number)
	local mesh, ids, k = sheet.mesh, sheet.ids, 0
	for i = 0, COLS do
		local x = i / COLS * 2 - 1
		local a = math.abs(x)
		for j = 0, ROWS do
			k += 1
			local z = clamp(beat, -1, 1) * DEPTH * a ^ 1.5
			mesh:SetPosition(ids[k], Vector3.new(x * (1 - 0.12 * math.abs(beat) * a), 1 - j / ROWS * 2, z))
		end
	end
end

-- An even disc of `radius` (0..1).
function Sheets.disc(sheet: Sheet, radius: number)
	local mesh, ids, k = sheet.mesh, sheet.ids, 0
	for i = 0, COLS do
		local angle = i / COLS * math.pi * 2
		local x, y = math.cos(angle) * radius, math.sin(angle) * radius
		for j = 0, ROWS do
			k += 1
			mesh:SetPosition(ids[k], Vector3.new(x * j / ROWS, y * j / ROWS, 0))
		end
	end
end

return Sheets
