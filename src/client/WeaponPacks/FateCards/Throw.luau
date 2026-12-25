--!strict
-- One thrown card: it spins in the plane of its throw, two gold ribbons wind off its corners, and it sticks in what it
-- meets for a blink before it cracks into leaf.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local ViewAngle = require(Client.ViewAngle)
local Stage = require(script.Parent.Stage)

local Throw = {}

export type Bolt = { move: (at: Vector3) -> (), stop: (at: Vector3, met: boolean) -> () }

local JOIN = 0.12 -- seconds until a card from the hand is on the real line of the shot
local STICK = 0.2
local FAR = 1.65 -- how much bigger a card is for the eye behind the wielder, which sees it from 11 studs further back
local SWING, SWUNG = 4, 0.2 -- studs a card swings out past the wielder's shoulder, and the seconds until it is back

-- For every blow the edge of the card's disc in the space of the flight (its normal) and its spin (radians a second).
local PLANES: { { normal: Vector3, spin: number, size: number } } = {
	{ normal = Vector3.new(0.12, 1, 0), spin = 26, size = 1.85 },
	{ normal = Vector3.new(-0.3, 1, 0), spin = -26, size = 1.85 },
	{ normal = Vector3.new(1, 0.15, 0), spin = -34, size = 2.5 }, -- an upright saw
	{ normal = Vector3.new(-1, 0.9, 0), spin = 28, size = 1.95 },
	{ normal = Vector3.new(1, -0.35, 0), spin = -36, size = 2.8 },
	{ normal = Vector3.new(0, 1, 0), spin = 40, size = 1.6 },
}
local TILT = 0.8 -- how far the disc leans to the eye behind it: edge-on a card is a line

function Throw.card(name: string, start: Vector3, from: Vector3, way: Vector3, step: number, rich: number): Bolt
	local plane = PLANES[step] or PLANES[1]
	local flight = CFrame.lookAlong(Vector3.zero, way)
	local normal = (flight:VectorToWorldSpace(plane.normal.Unit) - way * TILT).Unit
	local disc = CFrame.lookAlong(Vector3.zero, normal, way)
	local first = ViewAngle.first()
	local size = plane.size * (if name == "Great" then 1.1 else 1) * (if first then 1 else FAR)
	local piece = Stage.take(name)

	local ribbons = {
		Kit.trail(start, Stage.EMBER, 0.62 * size, if first then 0.3 else 0.46),
		Kit.trail(start, Stage.GOLD, 0.5 * size, if first then 0.24 else 0.36),
	}
	for _, ribbon in ribbons do -- full and deep at the card, a point at the end
		local band = ribbon:FindFirstChildOfClass("Trail")
		if band then
			band.LightEmission, band.Brightness = 0.35, 2.2
			band.Transparency, band.WidthScale = NumberSequence.new(0, 0.5), NumberSequence.new(1, 0)
		end
	end
	local tail = Kit.trail(start, Stage.DEEP, 1.25 * size, if first then 0.2 else 0.34)
	local dark = tail:FindFirstChildOfClass("Trail")
	if dark then
		dark.LightEmission, dark.Brightness = 0, 1
	end
	Stage.star(start, 0.24, way, math.ceil(4 * rich))

	local born, off, goal = os.clock(), start - from, from
	local shown, frame = start, disc
	-- straight ahead it would fly hidden behind its own wielder: left and right in turn it goes round
	local swing = flight:VectorToWorldSpace(Vector3.new(if step % 2 == 0 then -1 else 1, 0.45, 0))
		* (if first then 0.5 else SWING)
	local shed = 0
	local function draw()
		local age = os.clock() - born
		shown = goal + off * (1 - math.min(age / JOIN, 1)) ^ 2 + swing * math.sin(math.pi * math.min(age / SWUNG, 1))
		frame = CFrame.new(shown) * disc * CFrame.Angles(0, 0, plane.spin * age)
		local grown = size * math.clamp(0.55 + age / 0.1, 0.55, 1)
		if piece then
			piece.part.CFrame = Stage.at(piece, frame, grown)
		end
		for i, ribbon in ribbons do
			ribbon.Position = frame * Vector3.new(0, (if i == 1 then 0.8 else -0.8) * grown, 0)
		end
		tail.Position = shown - way * 0.3 * size
		if age > 0.1 + shed * 0.09 then
			shed += 1
			Stage.leaf(shown, way * 14, math.ceil(rich), 0.7, 0.7)
		end
	end
	draw()
	local drawing = RunService.PreRender:Connect(draw)
	return {
		move = function(at)
			goal = at
		end,
		stop = function(at, met)
			drawing:Disconnect()
			goal, off, swing = at, Vector3.zero, Vector3.zero
			draw()
			for _, ribbon in ribbons do
				Kit.dropTrail(ribbon)
			end
			Kit.dropTrail(tail)
			local function crack()
				Stage.leaf(
					at - way * 0.6,
					way * -17,
					math.ceil((if met then 8 else 4) * rich * size),
					0.85,
					size * 0.85
				)
				Stage.glitter(at - way * 0.4, math.ceil(10 * rich), size * 0.8)
			end
			if not (met and piece) then
				if piece then
					Stage.give(piece)
				end
				crack()
				return
			end
			-- it sticks out of the body, edge first, trembles and cracks
			local stuck = CFrame.lookAlong(at - way * 0.75 * size, normal, way)
			local lean = math.random() * 0.6 - 0.3
			Stage.run(STICK, function(t)
				local shake = 0.12 * math.sin(t * 150) * (1 - t / STICK)
				piece.part.CFrame = Stage.at(piece, stuck * CFrame.Angles(shake, 0, lean), size)
			end, function()
				Stage.give(piece)
				crack()
			end)
		end,
	}
end

return Throw
