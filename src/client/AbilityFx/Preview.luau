--!strict
-- Shows where an ability in hand will go before it is thrown: its path through the air, where it ends (also in mid-air),
-- how wide it bursts there, and the enemy it would hit. Uses the same flight as the server (Casting.FLIGHTS) and the same
-- rules for a hit. Only this player sees it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local Kit = require(script.Parent.Parent.FireballFx.Kit)

local STEP = 1 / 30 -- seconds between two looks along a curve
local BODY = Vector3.new(0.6, 1.6, 0.6) -- how much bigger than its root a body counts, as in the server's World.gap
local CALM, HIT = Color3.fromRGB(255, 140, 45), Color3.fromRGB(255, 60, 30)
local UP = Vector3.yAxis

type Line = { part: Part, from: Attachment, to: Attachment, beam: Beam, ball: Part }

local Preview = {}
local lines: { [string]: Line } = {}
local glow: Highlight? = nil

local function newLine(): Line
	local part, ball = Kit.part("AimLine"), Kit.part("AimEnd")
	part.CFrame = CFrame.new()
	local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	from.Parent, to.Parent = part, part
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera = true
	beam.Segments = 40
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 2
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.45),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	beam.Parent = part
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.ForceField -- glows at its edge, clear in the middle
	ball.Transparency = 0
	return { part = part, from = from, to = to, beam = beam, ball = ball }
end

local function gap(root: BasePart, at: Vector3): number
	local half = root.Size / 2 + BODY
	local p = root.CFrame:PointToObjectSpace(at)
	return (p - p:Max(-half):Min(half)).Magnitude
end

-- Follows the flight: where it stops, after how many seconds, and on whom.
local function follow(from: Vector3, flight: Casting.Flight, foes: { Model }): (Vector3, number, Model?)
	local whole = flight.range / flight.velocity.Magnitude
	local dt = if flight.gravity == 0 then whole else STEP
	local at, velocity, age = from, flight.velocity, 0
	while age < whole do
		local move = velocity * dt - UP * (flight.gravity * dt * dt / 2)
		local wall = Kit.ray(at, move + move.Unit * flight.radius * 0.5)
		local stop = if wall then wall.Position else at + move
		local way = stop - at
		local first, best: Model? = 2, nil
		for _, foe in foes do
			local root = foe:FindFirstChild("HumanoidRootPart") or foe.PrimaryPart
			if root and root:IsA("BasePart") then
				local k = math.clamp((root.Position - at):Dot(way) / math.max(way:Dot(way), 1e-4), 0, 1)
				if k < first and gap(root, at + way * k) <= flight.radius then
					first, best = k, foe
				end
			end
		end
		if best then
			return at + way * first, age + dt * first, best
		elseif wall then
			return stop, age + dt * math.min(1, way.Magnitude / math.max(move.Magnitude, 0.01)), nil
		end
		at, age = stop, age + dt
		velocity -= UP * (flight.gravity * dt)
	end
	return at, age, nil
end

-- One path (`name` tells two at the same time apart). Returns whom it would hit. `small`: only the ball itself at the end,
-- for a blast that has its circle on the ground already.
function Preview.path(name: string, from: Vector3, flight: Casting.Flight, foes: { Model }, small: boolean?): Model?
	local line = lines[name]
	if not line then
		line = newLine()
		lines[name] = line
	end
	local stop, time, foe = follow(from, flight, foes)
	local last = flight.velocity - UP * (flight.gravity * time)
	-- a beam is a cubic curve, and with these handles exactly the thrown one
	line.from.CFrame = CFrame.lookAlong(from, flight.velocity) * CFrame.Angles(0, math.pi / 2, 0)
	line.to.CFrame = CFrame.lookAlong(stop, last) * CFrame.Angles(0, math.pi / 2, 0)
	line.beam.CurveSize0, line.beam.CurveSize1 = flight.velocity.Magnitude * time / 3, last.Magnitude * time / 3
	local far = (workspace.CurrentCamera.CFrame.Position - stop).Magnitude
	line.beam.Width0, line.beam.Width1 = 0.12, math.max(0.2, far * 0.006) -- as wide on the screen from far
	line.beam.Color = ColorSequence.new(if foe then HIT else CALM)
	line.ball.Color = if foe then HIT else CALM
	line.ball.Size = Vector3.one
		* 2
		* math.max(if small then flight.radius else flight.burst or flight.radius, far * 0.012)
	line.ball.CFrame = CFrame.new(stop)
	return foe
end

-- Lights up the body that would be hit.
function Preview.mark(foe: Model?)
	if not foe then
		if glow then
			glow.Enabled = false
		end
		return
	end
	local made: Highlight = if glow and glow.Parent then glow else Instance.new("Highlight")
	if made ~= glow then
		made.FillColor, made.OutlineColor = HIT, CALM
		made.FillTransparency = 0.75
		made.Parent = Kit.folder()
		glow = made
	end
	made.Adornee = foe
	made.Enabled = true
end

function Preview.clear()
	for name, line in lines do
		line.part:Destroy()
		line.ball:Destroy()
		lines[name] = nil
	end
	Preview.mark(nil)
end

return Preview
