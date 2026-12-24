--!strict
-- The strokes of painted light the weapon effects are drawn with: slashes, stabs and bursts, each played on a
-- Sheet from a small pool made when a weapon is first held. Without the pool (see Sheets) every call does nothing.
local RunService = game:GetService("RunService")

local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)
local WeaponStyles = require(game:GetService("ReplicatedStorage").Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Sheets = require(script.Parent.Sheets)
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
-- Enough for two fast fighters with the same weapon: a stroke without a free sheet is not drawn.
local POOL: { [Sheets.Kind]: number } = { slash = 9, line = 9, star = 5, wires = 5, rift = 2 }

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
	if not WeaponStyles.DATA[id] then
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
		for kind, count in POOL do
			pool.sheets[kind] = {}
			for _ = 1, count do
				local sheet = Sheets.new(id, kind :: any, folder)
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

-- Shapes ----------------------------------------------------------------------------------------------------------------

-- The picture stays whole until `hold` seconds, then tears until it is gone at `life`.
local function tearing(t: number, hold: number, life: number): number
	return math.clamp((t - hold) / (life - hold), 0, 1)
end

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
		Sheets.arc(sheet, tail * 0.7, head, a.sweep, a.width * (1 - k ^ 2 * 0.4))
		Sheets.tear(sheet, tearing(t, a.head * 1.1, a.life))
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
	play(id, "line", delay, life, function(sheet, k, t)
		local h, tail = SlashPath.ends(t, head, life)
		Sheets.stab(sheet, tail * 0.6, h, 0.95 * (1 - k ^ 2 * 0.7))
		Sheets.tear(sheet, tearing(t, head * 1.2, life))
		local middle = from + dir * length / 2
		local eye = workspace.CurrentCamera.CFrame.Position - middle
		local side = dir:Cross(eye)
		side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.yAxis).Unit
		sheet.part.Size = Vector3.new(length, width, 0.1)
		sheet.part.CFrame = CFrame.fromMatrix(middle, dir, side)
		return nil
	end)
end

-- A wound in the air that opens at `frame` (its length along Y, seen along Z), stays open and tears shut.
function Strokes.rift(id: string, frame: CFrame, length: number, width: number, life: number)
	play(id, "rift", 0, life, function(sheet, _, t)
		local open = 1 - (1 - math.min(t / 0.12, 1)) ^ 3
		local torn = tearing(t, life - 0.25, life)
		Sheets.stab(sheet, 0.5 - open / 2, 0.5 + open / 2, 0.97 * open * (1 - torn * 0.75), true)
		Sheets.tear(sheet, torn)
		sheet.part.Size = Vector3.new(length, width * (1 + 0.05 * math.sin(t * 34)), 0.1)
		sheet.part.CFrame = frame * CFrame.Angles(0, 0, math.pi / 2)
		return nil
	end)
end

-- The star of the moment of contact, in the plane of `frame` (its Z) or facing the camera without `turn`: there at once,
-- a little bigger, gone from the middle out. `dir`: where its long points lie.
function Strokes.burst(
	id: string,
	at: Vector3,
	turn: CFrame?,
	radius: number,
	life: number,
	delay: number,
	dir: Vector3?
)
	local spin = math.random() * math.pi * 2
	play(id, "star", delay, life, function(sheet, k, t)
		Sheets.ring(sheet, 0, 0.55 + 0.45 * (1 - (1 - k) ^ 4))
		Sheets.tear(sheet, tearing(t, math.min(0.06, life / 3), life))
		local camera = workspace.CurrentCamera.CFrame
		local frame = turn or (camera.Rotation + (at + (camera.Position - at).Unit * 1.2))
		if dir then
			local flat = frame:VectorToObjectSpace(dir)
			spin = math.atan2(flat.Y, flat.X)
		end
		sheet.part.Size = Vector3.new(radius * 2, radius * 2, 0.1)
		sheet.part.CFrame = frame * CFrame.Angles(0, 0, spin)
		return nil
	end)
end

-- A ring that runs out in the plane of `frame` (its Z): a thin slash bent round, torn as it goes.
function Strokes.ring(id: string, frame: CFrame, radius: number, life: number, delay: number)
	local spin = CFrame.Angles(0, 0, math.random() * math.pi * 2)
	play(id, "slash", delay, life, function(sheet, k)
		local out = 0.25 + 0.75 * (1 - (1 - k) ^ 3)
		Sheets.ring(sheet, out, out * (0.62 + 0.3 * k))
		Sheets.tear(sheet, math.clamp(k * 1.15 - 0.15, 0, 1))
		sheet.part.Size = Vector3.new(radius * 2, radius * 2, 0.1)
		sheet.part.CFrame = frame * spin
		return nil
	end)
end

function Strokes.amount(count: number, scale: number): number
	return math.max(1, math.round(count * scale))
end

return Strokes
