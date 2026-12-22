--!strict
-- The strokes of painted light the weapon effects are drawn with: slashes, stabs and bursts, each played on a
-- Sheet from a small pool made when a weapon is first held. Without the pool (see Sheets) every call does nothing.
local RunService = game:GetService("RunService")

local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)
local WeaponStyles = require(game:GetService("ReplicatedStorage").Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Beasts = require(script.Parent.Beasts)
local Sheets = require(script.Parent.Sheets)
local Skins = require(script.Parent.Skins)
local ViewAngle = require(script.Parent.Parent.ViewAngle)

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
	{ body = 5, stab = 3, rays = 2, strands = 1, skin = 3 },
	{ body = 6, stab = 4, rays = 3, strands = 2, skin = 4 },
	{ body = 7, stab = 5, rays = 3, strands = 3, skin = 5 },
	{ body = 8, stab = 6, rays = 4, strands = 4, skin = 6 },
}

-- the legendaries draw more at once: a web of cuts, a shell of threads
local EXTRA: { [string]: { [string]: number } } = {
	samjogo = { body = 10, stab = 20 },
	pangu = { body = 12, strands = 9 },
	doji = { body = 10, stab = 9 },
	quetz = { body = 9, stab = 9, skin = 10 },
	wukong = { body = 9, stab = 9, skin = 10 },
	moye = { body = 9, stab = 9, skin = 10 },
}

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
		if not oldest or pool.used < pools[oldest].used then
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
		local wanted: { [string]: number? } = table.clone(POOL[WeaponStyles.band(style.tier)]) :: any
		local extra = EXTRA[id]
		if extra then
			for kind, count in extra do
				wanted[kind] = count
			end
		end
		if not Skins.OF[id] then
			wanted.skin = nil
		end
		if Beasts.OF[id] then
			wanted.beast = Beasts.OF[id].count
		end
		for kind: any, count: any in wanted :: any do
			pool.sheets[kind] = {}
			for _ = 1, count do
				local sheet = Sheets.new(id, kind, folder)
				if pools[id] ~= pool then -- put away for good while it was being made
					if sheet and pools[id] then
						sheet.mesh:Destroy()
					elseif sheet then
						Sheets.free(id, { sheet })
					end
					return
				elseif not sheet then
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

local EYES_REACH = 20 -- in first person, strokes this near the eyes are drawn thin, the nearest almost clear
local EYES_LEAST = 0.08

RunService.PreRender:Connect(function()
	local now = os.clock()
	local eyes = if ViewAngle.first() then workspace.CurrentCamera.CFrame.Position else nil
	for i = #playing, 1, -1 do
		local p = playing[i]
		local t = now - p.born
		if t >= p.life then
			p.sheet.part.Transparency = 1
			p.sheet.busy = false
			table.remove(playing, i)
		elseif t >= 0 then
			-- 0 would drop the texture's soft edge
			local faded = math.max(p.step(p.sheet, t / p.life, t) or 0, 0.02)
			local part = p.sheet.part
			local reach = math.max(EYES_REACH, part.Size.Magnitude * 1.4) -- a huge stroke blocks the view from further away
			local near = if eyes then (part.Position - eyes).Magnitude / reach else 1
			if near < 1 then
				faded = 1 - (1 - faded) * math.max(near ^ 2 * 0.3, EYES_LEAST)
			end
			p.sheet.part.Transparency = faded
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

-- Light that runs up a held blade from hilt to tip and stays on it: `blade()` is the handle, its tip `reach` along +Y.
function Strokes.blade(
	id: string,
	blade: () -> CFrame,
	reach: number,
	width: number,
	head: number,
	life: number,
	delay: number
)
	play(id, "stab", delay, life, function(sheet, k, t)
		local h, tail = SlashPath.ends(t, head, life)
		Sheets.stab(sheet, tail, h, 0.9 * (1 - k ^ 3 * 0.6))
		local at = blade()
		local dir, middle = at.UpVector, at.Position + at.UpVector * reach * 0.55
		local side = dir:Cross(workspace.CurrentCamera.CFrame.Position - middle)
		side = if side.Magnitude > 1e-3 then side.Unit else at.RightVector
		sheet.part.Size = Vector3.new(reach * 1.4, width, 0.1)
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

-- Creatures -------------------------------------------------------------------------------------------------------------

-- How far a creature has faded: it flares up at once and burns out over the last part of its life.
local function burn(k: number): number
	return math.max(1 - k / 0.08, (k - 0.72) / 0.28, 0)
end

export type Flight = {
	span: number, -- studs from wing tip to wing tip
	life: number,
	delay: number?,
	beats: number, -- wing beats a second
	unfold: number?, -- share of its life until the wings are open
	fold: number?, -- share of its life, at the end, in which they close again
	grow: number?, -- extra size by the end
}

-- A winged creature: `path` gives where it is and where its beak points over its life. It turns about its own line to
-- show its wings to the camera.
function Strokes.fly(id: string, path: (k: number) -> (Vector3, Vector3), f: Flight)
	play(id, "beast", f.delay or 0, f.life, function(sheet, k, t)
		local at, way = path(k)
		local beak = way.Unit
		local side = beak:Cross(workspace.CurrentCamera.CFrame.Position - at)
		side = if side.Magnitude > 1e-3 then side.Unit else beak:Cross(Vector3.yAxis).Unit
		local open = math.clamp(k / (f.unfold or 0.12), 0, 1)
		open = 0.12 + 0.88 * (1 - (1 - open) ^ 3)
		if f.fold then
			open *= 1 - 0.8 * math.clamp((k - 1 + f.fold) / f.fold, 0, 1) ^ 2
		end
		Sheets.wings(sheet, t * f.beats * math.pi * 2 + 1.2, 0.95, open)
		local span = f.span * (1 + (f.grow or 0) * k)
		sheet.part.Size = Vector3.new(span, span, span * 0.7)
		sheet.part.CFrame = CFrame.fromMatrix(at, side, beak)
		return burn(k)
	end)
end

-- Skins: the myth a slash is made of (Skins.OF) ------------------------------------------------------------------------

export type Worn = {
	radius: number,
	sweep: number,
	head: number, -- seconds the blade travels
	life: number,
	delay: number?,
	wide: number?, -- times the skin's own width
	strength: number?, -- 0..1: how solid it is
	fly: Vector3?, -- studs per second, once the blade stopped
	grow: number?, -- extra size by the end
	run: number?, -- turns it goes on round the circle over its life
	lean: number?, -- how far it stands up out of the slash's plane (0..1)
}

local FOLLOW = 0.72 -- part of the slash a body of fixed length covers
local NEARER = 0.35 -- studs toward the eye, so it lies on the slash and not in it

-- Lays the skin of weapon `id` along a slash (see Strokes.arc for `frame`). A wing opens with the cut and burns out of
-- the air; a serpent comes out of its start, chases the blade and runs on when it stops.
function Strokes.skin(id: string, frame: () -> CFrame, a: Worn)
	local skin = Skins.OF[id]
	if not skin then
		return
	end
	local last = CFrame.new()
	local strength, lean = a.strength or 1, a.lean or 0.72
	local width = skin.wide * (a.wide or 1)
	play(id, "skin", a.delay or 0, a.life, function(sheet, k, t)
		if t <= a.head or last == CFrame.new() then
			last = frame()
		end
		local head = SlashPath.ends(t, a.head, a.life)
		local tail
		local late = math.max(t - a.head, 0) / a.life
		if skin.follow then
			head += late * 0.3
			tail = head - FOLLOW * math.min(head / 0.5, 1)
		else
			tail = late ^ 1.5 * 0.35
		end
		local up = if last.ZVector.Y >= 0 then lean else -lean
		Sheets.skin(sheet, tail, head, a.sweep, math.min(width, 0.8), up)
		local r = a.radius * (1 + (a.grow or 0.06) * k)
		local at = last + (a.fly or Vector3.zero) * math.max(t - a.head, 0)
		at *= CFrame.Angles(0, 0, (a.run or 0) * k * math.pi * 2)
		local eye = workspace.CurrentCamera.CFrame.Position - at.Position
		sheet.part.Size = Vector3.new(r * 2, r * 2, r * 0.6)
		sheet.part.CFrame = at + eye.Unit * NEARER
		return 1 - (1 - math.max(1 - t / 0.05, (k - 0.5) / 0.5, 0)) * strength
	end)
end

-- The same skin along a thrust: from `from`, `length` studs along `dir`, turned to the camera and swaying as it goes.
function Strokes.lance(
	id: string,
	from: Vector3,
	dir: Vector3,
	length: number,
	thick: number,
	head: number,
	life: number,
	strength: number
)
	local skin = Skins.OF[id]
	if not skin then
		return
	end
	play(id, "skin", 0, life, function(sheet, k, t)
		local h = SlashPath.ends(t, head, life)
		local tail = if skin.follow then h - 0.8 * math.min(h / 0.5, 1) else k ^ 1.5 * 0.4
		Sheets.body(sheet, function(u)
			local sway = math.sin(u * 8 - t * 20) * 0.16 * (1 - u)
			return Vector3.new((tail + (h - tail) * u) * 2 - 1, sway, 0), Vector3.yAxis * 0.8
		end)
		local middle = from + dir * (length / 2 + k * 2)
		local eye = workspace.CurrentCamera.CFrame.Position - middle
		local side = dir:Cross(eye)
		side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.xAxis).Unit
		side = if side.Y < 0 then -side else side
		sheet.part.Size = Vector3.new(length, thick, 0.1)
		sheet.part.CFrame = CFrame.fromMatrix(middle + eye.Unit * NEARER, dir, side)
		return 1 - (1 - math.max(1 - t / 0.05, (k - 0.5) / 0.5, 0)) * strength
	end)
end

-- A serpent of `thick` studs that runs round `frame` (its Z is the axis) from `wide` studs out to `close`, `turns` times,
-- its back outward and up so it shows from behind as well as from above.
function Strokes.coil(
	id: string,
	frame: CFrame,
	wide: number,
	close: number,
	turns: number,
	thick: number,
	life: number,
	delay: number
)
	local LONG = math.pi * 1.35 -- radians of the circle the body covers
	play(id, "skin", delay, life, function(sheet, k)
		local run = 1 - (1 - k) ^ 1.6
		local r = wide + (close - wide) * run
		local half, tall = r + thick, thick * 2
		Sheets.body(sheet, function(u)
			local angle = run * turns * math.pi * 2 - (1 - u) * LONG
			local out = Vector3.new(math.cos(angle), math.sin(angle), 0)
			local far = r * (1 + (1 - u) * 0.15) + math.sin(u * 13 - k * 16) * thick * 0.14
			local up = math.sin(u * 9 - k * 14) * thick * 0.25 + (u - 0.5) * thick * 0.5
			local back = (out * 0.62 + Vector3.new(0, 0, 0.78)) * thick * 0.5
			local fit = Vector3.new(1 / half, 1 / half, 0.3 / tall)
			return (out * far + Vector3.new(0, 0, up)) * fit, back * fit
		end)
		sheet.part.Size = Vector3.new(half * 2, half * 2, tall * 2)
		sheet.part.CFrame = frame
		return burn(k)
	end)
end

-- Two jaws `size` studs wide close on `at()` after `delay` + BITE seconds; they face the camera.
local BITE = 0.13
function Strokes.bite(id: string, at: () -> Vector3, size: number, delay: number)
	for side = -1, 1, 2 do
		play(id, "beast", delay, 0.5, function(sheet, _, t)
			Sheets.body(sheet, function(u)
				return Vector3.new(u * 2 - 1, 0, 0), Vector3.yAxis
			end)
			-- wide open, shut in a blink, then a small bounce of the bone
			local open = if t < BITE then (1 - (t / BITE) ^ 2.5) * 0.75 else math.sin((t - BITE) * 40) * 0.03
			local camera = workspace.CurrentCamera.CFrame
			local middle = at()
			local place = camera.Rotation + (middle + (camera.Position - middle).Unit * 1.5)
			sheet.part.Size = Vector3.new(size, size, 0.1)
			sheet.part.CFrame = place
				* CFrame.Angles(0, 0, if side < 0 then math.pi else 0)
				* CFrame.new(0, size * (open - 0.05), 0)
			return math.max(1 - t / 0.04, (t - 0.26) / 0.24, 0)
		end)
	end
end

function Strokes.amount(count: number, scale: number): number
	return math.max(1, math.round(count * scale))
end

return Strokes
