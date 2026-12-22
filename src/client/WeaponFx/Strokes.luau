--!strict
-- The strokes of painted light the weapon effects are drawn with: slashes, stabs, bursts, crows and suns, each played on
-- a Sheet from a small pool made when a weapon is first held. Without the pool (see Sheets) every call does nothing.
local RunService = game:GetService("RunService")

local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)
local WeaponStyles = require(game:GetService("ReplicatedStorage").Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Sheets = require(script.Parent.Sheets)

local Strokes = {}

-- Only soft round lights and mist: hard-edged sparks and stars read as triangles.
Strokes.EMBER = {
	texture = Kit.T.dot,
	size = { 0.2, 0.15, 0 },
	life = { 0.3, 0.75 },
	speed = { 8, 26 },
	spread = 26,
	drag = 4,
	accel = Vector3.new(0, 3, 0),
	emission = 1,
	brightness = 5,
	shades = { 0.75, 0.2, 0 },
	alpha = { 0, 0, 0.4 },
} :: Kit.Spec
Strokes.WISP = {
	texture = Kit.T.smoke,
	size = { 0.9, 2.4 },
	life = { 0.35, 0.65 },
	speed = { 2, 6 },
	spread = 40,
	drag = 3,
	rot = { 0, 360 },
	rotSpeed = { -90, 90 },
	emission = 0.6,
	brightness = 1.2,
	shades = { 0.1, -0.3 },
	alpha = { 0.6, 0.8, 1 },
} :: Kit.Spec
Strokes.CORE = {
	texture = Kit.T.dot,
	size = { 0.8, 2.2, 0.3 },
	life = { 0.12, 0.16 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 4,
	shades = { 0.9, 0.4 },
	alpha = { 0.35, 0.55, 1 },
	zOffset = 1.5,
} :: Kit.Spec

-- Enough for a power on top of the swing that set it off: a stroke without a free sheet is not drawn.
local POOL: { { [Sheets.Kind]: number } } = {
	{ body = 5, stab = 3, rays = 2, strands = 1 },
	{ body = 6, stab = 4, rays = 3, strands = 2 },
	{ body = 7, stab = 5, rays = 3, strands = 3 },
	{ body = 8, stab = 6, rays = 4, strands = 4 },
}

local EXTRA: { [string]: { [string]: number } } = { samjogo = { crow = 3, sun = 1 } } -- shapes only one weapon has

-- Sheets: a pool per weapon, made when it is first held -----------------------------------------------------------------

-- A step may return how far the sheet has faded (0..1).
type Step = (sheet: Sheets.Sheet, k: number, t: number) -> number?
type Playing = { sheet: Sheets.Sheet, born: number, life: number, step: Step }
type Pool = { folder: Folder, sheets: { [string]: { Sheets.Sheet } }, used: number, state: string } -- making, ready, failed

local KEPT = 3 -- weapons whose sheets stay in memory

local pools: { [string]: Pool } = {}
local playing: { Playing } = {}

local function dropOldest()
	local count, oldest = 0, nil :: string?
	for id, pool in pools do
		count += 1
		if pool.state ~= "making" and (not oldest or pool.used < pools[oldest].used) then
			oldest = id
		end
	end
	if count < KEPT or not oldest then
		return
	end
	local pool = pools[oldest]
	pools[oldest] = nil
	for i = #playing, 1, -1 do
		if playing[i].sheet.part.Parent == pool.folder then
			table.remove(playing, i)
		end
	end
	local all = {}
	for _, list in pool.sheets do
		table.move(list, 1, #list, #all + 1, all)
	end
	pool.folder:Destroy()
	Sheets.free(oldest, all)
end

-- Makes the sheets of weapon `id`; call it when the weapon comes into someone's hands.
function Strokes.prepare(id: string)
	local style = WeaponStyles.DATA[id]
	if not style then
		return
	elseif pools[id] then
		pools[id].used = os.clock()
		return
	end
	dropOldest()
	local folder = Instance.new("Folder")
	folder.Name = `WeaponFx_{id}`
	folder.Parent = workspace
	local pool: Pool = { folder = folder, sheets = {}, used = os.clock(), state = "making" }
	pools[id] = pool
	task.spawn(function()
		local wanted: { [string]: number } = table.clone(POOL[WeaponStyles.band(style.tier)]) :: any
		local extra = EXTRA[id]
		if extra then
			for kind, count in extra do
				wanted[kind] = count
			end
		end
		for kind: any, count in wanted do
			pool.sheets[kind] = {}
			for _ = 1, count do
				local sheet = Sheets.new(id, kind, folder)
				if not sheet then
					pool.state = "failed" -- not allowed here: the plain trails stay on
					return
				end
				table.insert(pool.sheets[kind], sheet)
			end
		end
		pool.state = "ready"
	end)
end

-- The painted effects of weapon `id` can be drawn (else the caller keeps its plain trails).
function Strokes.ready(id: string): boolean
	return pools[id] ~= nil and pools[id].state == "ready"
end

local function play(id: string, kind: Sheets.Kind, delay: number, life: number, step: Step)
	local list = pools[id] and pools[id].sheets[kind]
	if not list then
		return
	end
	for _, sheet in list do
		if not sheet.busy then
			sheet.busy = true
			table.insert(playing, { sheet = sheet, born = os.clock() + delay, life = life, step = step })
			return
		end
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for i = #playing, 1, -1 do
		local p = playing[i]
		local t = now - p.born
		if t >= p.life then
			p.sheet.part.Transparency = 1
			p.sheet.busy = false
			table.remove(playing, i)
		elseif t >= 0 then
			-- 0 would drop the texture's soft edge
			p.sheet.part.Transparency = math.max(p.step(p.sheet, t / p.life, t) or 0, 0.02)
		end
	end
end)

-- Slashes ---------------------------------------------------------------------------------------------------------------

export type Arc = {
	radius: number,
	sweep: number,
	width: number,
	head: number, -- seconds the head travels
	life: number,
	delay: number?,
	tilt: CFrame?, -- turned about the slash's own centre
	grow: number?, -- extra size by the end (0.1 = 10 %)
	fly: Vector3?, -- studs per second, once the head stopped
}

-- `frame` gives the arc's place each frame; it stops being asked once the head has stopped, so the slash hangs in the
-- air where it was cut.
function Strokes.arc(id: string, kind: Sheets.Kind, frame: () -> CFrame, a: Arc)
	local last = CFrame.new()
	local tilt = a.tilt or CFrame.new()
	play(id, kind, a.delay or 0, a.life, function(sheet, k, t)
		if t <= a.head or last == CFrame.new() then
			last = frame() * tilt
		end
		local head, tail = SlashPath.ends(t, a.head, a.life)
		Sheets.arc(sheet, tail, head, a.sweep, a.width * (1 - k ^ 3 * 0.6))
		local r = a.radius * (1 + (a.grow or 0.06) * k)
		sheet.part.Size = Vector3.new(r * 2, r * 2, r * 0.6)
		sheet.part.CFrame = if a.fly then last + a.fly * math.max(t - a.head, 0) else last
		return nil
	end)
end

-- A stroke through space from `from` along `dir`, turned about its own line to face the camera.
function Strokes.stab(
	id: string,
	from: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	head: number,
	life: number,
	delay: number
)
	play(id, "stab", delay, life, function(sheet, k, t)
		local h, tail = SlashPath.ends(t, head, life)
		Sheets.stab(sheet, tail, h, 0.9 * (1 - k ^ 3 * 0.6))
		local middle = from + dir * length / 2
		local eye = workspace.CurrentCamera.CFrame.Position - middle
		local side = dir:Cross(eye)
		side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.yAxis).Unit
		sheet.part.Size = Vector3.new(length, width, 0.1)
		sheet.part.CFrame = CFrame.fromMatrix(middle, dir, side)
		return nil
	end)
end

-- A burst of light spikes opening in the plane of `frame` (its Z), or facing the camera without `turn`.
function Strokes.burst(id: string, at: Vector3, turn: CFrame?, radius: number, life: number, delay: number)
	local spin = math.random() * math.pi * 2
	play(id, "rays", delay, life, function(sheet, k)
		local out = 1 - (1 - k) ^ 3
		Sheets.ring(sheet, 0.02 + 0.75 * out * k, 0.2 + 0.8 * out) -- the streaks fly out and thin away
		local camera = workspace.CurrentCamera.CFrame
		local frame = turn or (camera.Rotation + (at + (camera.Position - at).Unit * 1.2))
		sheet.part.Size = Vector3.new(radius * 2, radius * 2, 0.1)
		sheet.part.CFrame = frame * CFrame.Angles(0, 0, spin)
		return math.clamp((k - 0.5) / 0.22, 0, 1) -- quick: half-faded streaks look grey
	end)
end

-- A crow of fire flying from `from` to `to`, `span` studs wide, beating its wings; it dives with its back to the camera.
function Strokes.crow(id: string, from: Vector3, to: Vector3, span: number, life: number, delay: number)
	local way = to - from
	play(id, "crow", delay, life, function(sheet, k, t)
		local at = from + way * (k ^ 1.4)
		local eye = workspace.CurrentCamera.CFrame.Position - at
		local dir = way.Unit
		local side = dir:Cross(eye)
		side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.yAxis).Unit
		Sheets.wings(sheet, math.sin(t * 17) * (1 - k * 0.6))
		local open = math.min(k / 0.12, 1)
		sheet.part.Size = Vector3.new(span * (0.4 + 0.6 * open), span * 0.95, span * 0.7)
		-- +Y is the beak, +Z the back, turned up to the camera
		sheet.part.CFrame = CFrame.fromMatrix(at, side, dir)
		return math.clamp((k - 0.72) / 0.28, 0, 1)
	end)
end

-- A sun rising at `at` by `rise` studs, facing the camera.
function Strokes.sun(id: string, at: Vector3, radius: number, rise: number, life: number, delay: number)
	play(id, "sun", delay, life, function(sheet, k)
		local out = 1 - (1 - math.min(k / 0.35, 1)) ^ 3
		Sheets.disc(sheet, 0.25 + 0.75 * out)
		local place = at + Vector3.new(0, rise * out, 0)
		local camera = workspace.CurrentCamera.CFrame
		sheet.part.Size = Vector3.new(radius * 2, radius * 2, 0.1)
		sheet.part.CFrame = (camera.Rotation + place) * CFrame.Angles(0, 0, k * 0.5)
		return math.clamp((k - 0.6) / 0.4, 0, 1)
	end)
end

function Strokes.amount(count: number, scale: number): number
	return math.max(1, math.round(count * scale))
end

return Strokes
