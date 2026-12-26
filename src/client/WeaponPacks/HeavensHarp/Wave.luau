--!strict
-- A shot of Heaven's Harp is the string itself: struck strings span from the bow to the fork that flies ahead, bowed out to
-- the sides so that the shooter sees them past their own body. Every blow hangs them another way and in another harmonic.
-- After the hit they ring out, thin to a line and break into dashes.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Rings = require(script.Parent.Rings)
local Stage = require(script.Parent.Stage)

local Wave = {}

-- One string: the way it is bowed (degrees from straight up, to the right), its bellies, and how far it swings and bows (studs).
type Hang = { tilt: number, bellies: number, wide: number, bend: number }
local HANGS: { { Hang } } = {
	{ { tilt = 58, bellies = 1, wide = 3.6, bend = 5.7 } },
	{ { tilt = -62, bellies = 2, wide = 5.2, bend = 5.1 } },
	{ { tilt = 34, bellies = 3, wide = 3.9, bend = 5.3 } }, -- its second shot is hung the other way round
	{
		{ tilt = 0, bellies = 4, wide = 2.4, bend = 4.4 },
		{ tilt = 74, bellies = 2, wide = 2, bend = 2.8 },
		{ tilt = -74, bellies = 2, wide = 2, bend = 2.8 },
	},
	{
		{ tilt = 0, bellies = 1, wide = 1.5, bend = 5.4 },
		{ tilt = 48, bellies = 1, wide = 1, bend = 4.8 },
		{ tilt = -48, bellies = 1, wide = 1, bend = 4.8 },
		{ tilt = 96, bellies = 1, wide = 0.8, bend = 4 },
		{ tilt = -96, bellies = 1, wide = 0.8, bend = 4 },
	},
	{ { tilt = 24, bellies = 3, wide = 3.4, bend = 4.8 }, { tilt = -84, bellies = 1, wide = 2.4, bend = 4.2 } },
}
local HEAD = { 1.5, 1.6, 1.4, 1.9, 2.6, 2.8 } -- length of the fork
local HOLD = { 0.42, 0.42, 0.34, 0.46, 0.62, 0.5 } -- seconds the strings ring after the shot has ended
local FULL = 11 -- studs of way at which a string is bowed as far as the table says
local JOIN = 0.16 -- seconds in which the drawn shot joins the true one

export type Bolt = { move: (at: Vector3) -> (), stop: (at: Vector3, met: boolean) -> () }

local MOTES: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.34, 0.2, 0 },
	life = { 0.25, 0.5 },
	speed = { 0.5, 3 },
	emission = 1,
	brightness = 2.6,
	shades = { 0.5, 0 },
	alpha = { 0, 0, 1 },
}

local other = false -- the two shots of blow 3 take turns

-- The ground opens in a line from the shooter to `at` and throws stones to both sides.
local function split(from: Vector3, at: Vector3, scale: number)
	local flat = (at - from) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1 then
		return
	end
	local way, side = flat.Unit, flat.Unit:Cross(Vector3.yAxis)
	local steps = math.clamp(math.floor(flat.Magnitude / 3.2), 2, 5)
	for i = 0, steps do
		task.delay(0.03 * i, function()
			local floor = Kit.floor(at - way * 3.2 * (steps - i))
			if floor then
				local grown = 0.55 + 0.45 * i / steps
				Kit.mark(floor, Kit.T.crack, 6.5 * grown, 0.9, Stage.DEEP, 0.1)
				Kit.fling(floor, math.ceil(4 * scale * grown), 26 * grown, 0.75 * grown)
				local up = floor.position + Vector3.yAxis * 0.4
				for _, hand in { side, -side } do
					Rings.dashes(up, (hand + Vector3.yAxis * 0.7).Unit, math.ceil(3 * scale), 0.9 * grown)
				end
				if i == steps then
					Kit.crater(floor, 3.4, math.ceil(7 * scale), 2.6, false)
					Kit.burst(SoulKit.PUFF, CFrame.new(floor.position), Stage.IVORY, 1, math.ceil(5 * scale))
				end
			end
		end)
	end
end

-- Shot of blow `step` from the bow at `head` along `way`.
function Wave.throw(head: CFrame, way: Vector3, step: number, scale: number): Bolt
	local size, hold = HEAD[step] or 2, HOLD[step] or 0.45
	local from = head.Position
	local first = ViewAngle.first() and Kit.nearMe(from, 6)
	if first then -- from the bow in view; a string that starts at the eye is a bar across the screen
		from = workspace.CurrentCamera.CFrame * Vector3.new(-1.1, -0.7, -4.5)
	end
	other = step == 3 and not other
	local mirror = if other then -1 else 1
	local small = if first then 0.5 else 1
	local fork = Stage.take("Fork")
	local goal, shown = from, from
	local start: Vector3? = nil
	local age, ended = 0, -1
	local core = Kit.trail(from, Stage.PALE, 0.5 * size, 0.16)
	local dark = Kit.trail(from, Stage.DEEP, 1.1 * size, 0.24)
	local ink = dark:FindFirstChildOfClass("Trail")
	if ink then
		ink.LightEmission, ink.Brightness = 0, 1
	end
	local motes = Kit.stream(MOTES, CFrame.new(from), Stage.GLOW, 1, 50 * scale)

	local facing = CFrame.lookAt(Vector3.zero, way)
	local strings: { { hang: Hang, up: Vector3, strand: Stage.Strand } } = {}
	for _, hang in HANGS[step] or HANGS[1] do
		local strand = Stage.strand(hang.bellies)
		if strand then
			local tilt = math.rad(hang.tilt * mirror)
			local up = facing.UpVector * math.cos(tilt) + facing.RightVector * math.sin(tilt)
			table.insert(strings, { hang = hang, up = up, strand = strand })
		end
	end
	Rings.dashes(from + way, way, math.ceil((6 + step * 2) * scale), 0.8)

	local function place()
		-- the shot is true to the server; only its first steps come from the bow and not from the chest
		local off = if start then from - start else Vector3.zero
		shown = goal + off * (1 - math.min(age / JOIN, 1)) ^ 2
		if fork then
			local spin = CFrame.lookAt(shown, shown + way) * CFrame.Angles(0, 0, age * 14)
			fork.part.CFrame = Stage.at(fork, spin, size * math.min(age / 0.06, 1))
		end
		core.CFrame, dark.CFrame = CFrame.new(shown), CFrame.new(shown)
		motes.attachment.WorldCFrame = CFrame.new(shown)
	end

	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		age += dt
		if ended < 0 then
			place()
		else
			ended += dt
		end
		local far = (shown - from).Magnitude
		local over = math.max(ended, 0)
		if over >= hold then
			link:Disconnect()
			for _, string in strings do
				Stage.cut(string.strand)
			end
			local pieces = math.clamp(math.floor(far / 5), 2, 8)
			for i = 1, pieces do -- the thread snaps
				Rings.dashes(from:Lerp(shown, (i - 0.5) / pieces), way, math.ceil(3 * scale), 0.55)
			end
			return
		end
		-- in flight it is wide open; the hit strikes it once more, then it dies away
		local swing = if ended < 0 then 0.75 + 0.25 * math.cos(age * 40) else Stage.ring(over, hold)
		local open = math.clamp(far / FULL, 0.25, 1.7) * small
		-- its near end lets go of the bow and runs after the shot
		local near = from:Lerp(shown, 0.55 * Stage.ease(over, 0.05, hold))
		for _, string in strings do
			local hang = string.hang
			local bend = hang.bend * open * (1 - 0.85 * Stage.ease(over, 0, hold))
			Stage.lay(string.strand, near, shown, string.up, hang.wide * open * swing, bend, 1)
		end
	end)

	return {
		move = function(at: Vector3)
			start = start or at
			goal = at
		end,
		stop = function(at: Vector3, met: boolean)
			if ended >= 0 then
				return
			end
			goal, age = at, math.max(age, JOIN)
			start = start or at
			place()
			ended = 0
			if fork then
				Stage.give(fork)
			end
			Kit.dropTrail(core)
			Kit.dropTrail(dark)
			Kit.finish(motes)
			if not met and step ~= 6 then -- the note dies in the air or on a wall
				Rings.open(Kit.facing(at, -way), step, 0.5, 2.2, 0.3, 1)
				Rings.dashes(at, -way, math.ceil(8 * scale), 0.8)
			elseif met and step == 5 then
				split(from, at, scale)
			end
		end,
	}
end

return Wave
