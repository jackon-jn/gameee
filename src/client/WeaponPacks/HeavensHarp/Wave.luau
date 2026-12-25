--!strict
-- A shot of Heaven's Harp: the way of the shot hangs in the air as a string that swings in one, two, three and more bellies
-- (every blow the next harmonic), rings out, thins to a line and breaks into dashes.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Rings = require(script.Parent.Rings)
local Stage = require(script.Parent.Stage)

local Wave = {}

local LONG = { 6, 4, 3.2, 4.6, 3.6, 4 } -- length of one belly, by blow
local WIDE = { 1.7, 1.9, 1.6, 2.3, 2.7, 3.1 } -- how wide it swings
local HEAD = { 1.5, 1.6, 1.4, 1.9, 2.3, 2.8 } -- length of the fork
local JOIN = 0.16 -- seconds in which the drawn shot joins the true one
local HOLD = 0.48 -- seconds a belly rings
local MOST = 11 -- bellies of one shot
local UP = CFrame.Angles(-math.pi / 2, 0, 0) -- turns the axis of a ring along the way

type Belly = { bright: Stage.Piece, dark: Stage.Piece, age: number, from: Vector3, to: Vector3, gone: boolean }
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

local function draw(belly: Belly, wide: number, phase: number)
	local long = (belly.to - belly.from).Magnitude
	if long < 0.05 then
		belly.bright.part.Transparency, belly.dark.part.Transparency = 1, 1
		return
	end
	local frame = CFrame.lookAt((belly.from + belly.to) / 2, belly.to) * CFrame.Angles(0, 0, phase)
	local x = math.clamp(belly.age / HOLD, 0, 1)
	-- a string swings through its middle: flat, wide, flat, and less every time
	local swing = math.max(math.abs(math.cos(belly.age * 34 + phase)), 0.32) * (1 - x) ^ 1.3 + 0.015
	local by = Vector3.new(wide * swing, wide * swing * 0.8, long)
	belly.bright.part.CFrame = Stage.stretch(belly.bright, frame, by)
	belly.dark.part.CFrame = Stage.stretch(belly.dark, frame, by * Vector3.new(1.22, 1.22, 0.98))
	-- never across the eye
	local eye = workspace.CurrentCamera.CFrame.Position
	local near = math.clamp((frame.Position - eye).Magnitude - long / 2, 0, 6) / 6
	belly.bright.part.Transparency = 1 - (1 - 0.7 * x) * near
	belly.dark.part.Transparency = 1 - 0.6 * (1 - x) * near
end

-- Shot of blow `step` from the bow at `head` along `way`; `own` is true for the player's own eyes.
function Wave.throw(head: CFrame, way: Vector3, step: number, scale: number): Bolt
	local long, wide = LONG[step] or 8, WIDE[step] or 2
	local size = HEAD[step] or 2
	local from = head.Position
	local first = ViewAngle.first() and Kit.nearMe(from, 6)
	if first then
		wide *= 0.75
	end
	local fork = Stage.take("Fork")
	local goal, shown = from, from
	local start: Vector3? = nil
	local age, ended = 0, false
	local bellies: { Belly } = {}
	local core = Kit.trail(from, Stage.PALE, 0.5 * size, 0.16)
	local dark = Kit.trail(from, Stage.DEEP, 1.1 * size, 0.24)
	local ink = dark:FindFirstChildOfClass("Trail")
	if ink then
		ink.LightEmission, ink.Brightness = 0, 1
	end
	local motes = Kit.stream(MOTES, CFrame.new(from), Stage.GLOW, 1, 50 * scale)

	-- the ring the bow gives off as the string is let go
	if not first then
		Rings.open(Kit.facing(from + way * 0.8, way), step, 0.4, 1.2 + size * 0.3, 0.3, 2.5)
	end
	Rings.dashes(from + way, way, math.ceil((6 + step * 2) * scale), 0.8)

	local function place()
		-- the shot is true to the server; only its first steps come from the bow and not from the chest
		local off = if start then from - start else Vector3.zero
		shown = goal + off * (1 - math.min(age / JOIN, 1)) ^ 2
		local grown = math.min(age / 0.06, 1)
		if fork then
			local spin = CFrame.lookAt(shown, shown + way) * CFrame.Angles(0, 0, age * 14)
			fork.part.CFrame = Stage.at(fork, spin, size * grown)
		end
		core.CFrame, dark.CFrame = CFrame.new(shown), CFrame.new(shown)
		motes.attachment.WorldCFrame = CFrame.new(shown)
		local last = bellies[#bellies]
		local done = (shown - from):Dot(way)
		-- each belly is longer than the one before, so that a long shot keeps its shape far out
		local span = long * (1 + 0.32 * math.max(#bellies - 1, 0))
		if not last or ((last.to - last.from).Magnitude >= span and #bellies < MOST) then
			local bright, under = Stage.take("Belly"), Stage.take("Belly", Stage.DEEP)
			if bright and under then
				local begin = if last then last.to else from
				last = { bright = bright, dark = under, age = 0, from = begin, to = begin, gone = false }
				table.insert(bellies, last :: Belly)
				-- where the string stands still a ring opens; further out it is larger, so the shooter sees it past their body
				if #bellies > 1 and #bellies % (if long < 4 then 2 else 1) == 0 and scale > 0.5 then
					local far = math.min(#bellies, 7)
					Rings.open(CFrame.lookAt(begin, begin + way) * UP, step, 0.5, 1.3 + 0.28 * far, 0.32, 0.8)
				end
			end
		end
		if last then
			local reach = math.min(done - (last.from - from):Dot(way), long * (1 + 0.32 * (#bellies - 1)))
			last.to = last.from + (shown - last.from).Unit * math.max(reach, 0.01)
		end
	end

	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		age += dt
		if not ended then
			place()
		end
		local ringing = false
		for i, belly in bellies do
			if ended or i < #bellies then
				belly.age += dt
			end
			if belly.age < HOLD then
				ringing = true
				draw(belly, wide * (0.85 + 0.15 * (i % 2)), i * math.pi / 2 + age * 5)
			elseif not belly.gone then
				belly.gone = true -- the thread snaps into dashes
				for piece = 1, 3 do
					local at = belly.from:Lerp(belly.to, (piece - 0.5) / 3)
					Rings.dashes(at, way, math.ceil(2 * scale), 0.55)
				end
				Stage.give(belly.bright)
				Stage.give(belly.dark)
			end
		end
		if ended and not ringing then
			link:Disconnect()
		end
	end)

	return {
		move = function(at: Vector3)
			start = start or at
			goal = at
		end,
		stop = function(at: Vector3, met: boolean)
			if ended then
				return
			end
			goal, age = at, math.max(age, JOIN)
			start = start or at
			place()
			ended = true
			if fork then
				Stage.give(fork)
			end
			Kit.dropTrail(core)
			Kit.dropTrail(dark)
			Kit.finish(motes)
			if not met and step ~= 6 then -- the note dies in the air or on a wall
				Rings.open(Kit.facing(at, -way), step, 0.5, 2.2, 0.3, 1)
				Rings.dashes(at, -way, math.ceil(8 * scale), 0.8)
			elseif met and step == 5 then -- from above: the ground answers
				local floor = Kit.floor(at)
				if floor then
					Rings.open(CFrame.new(floor.position + Vector3.yAxis * 0.2), 4, 1, 5, 0.4)
					Kit.fling(floor, math.ceil(6 * scale), 30, 0.7)
					Kit.burst(SoulKit.PUFF, CFrame.new(floor.position), Stage.DEEP, 1, math.ceil(4 * scale))
				end
			end
		end,
	}
end

return Wave
