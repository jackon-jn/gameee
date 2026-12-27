--!strict
-- Rune rings: parts tagged RuneRing spin around their own up axis at the attribute SpinSpeed (degrees per second),
-- client-only and only near the camera. The resting pose is stored when a part is first seen; parts that stream in or
-- out are handled by the tag signals. Each part keeps its own angle, so leaving and returning never snaps. A part with
-- the attribute RingRadius (a hidden one) carries a ring of light of that radius, in RingColor, which turns with it.
local RunService = game:GetService("RunService")

local LightShaft = require(script.Parent.Parent.LightShaft)
local TaggedSet = require(script.Parent.Parent.TaggedSet)

local RANGE = 260 -- studs from the camera
local STEP = 1 / 30
local BUDGET = 300
local RING_LIGHT, RING_EMISSION = 0.85, 0.6

local RuneRing = {}

local rest: { [BasePart]: CFrame } = {}
local angle: { [BasePart]: number } = {} -- radians turned so far
local lights: { [BasePart]: LightShaft.Shaft } = {}

local function lightUp(part: BasePart)
	local radius, color = part:GetAttribute("RingRadius"), part:GetAttribute("RingColor")
	if type(radius) == "number" and typeof(color) == "Color3" then
		local ring = LightShaft.ring(part, color, RING_EMISSION)
		LightShaft.placeRing(ring, Vector3.zero, radius, Vector3.yAxis)
		LightShaft.show(ring, RING_LIGHT)
		lights[part] = ring
	end
end

-- A part that streams out lives on for whoever holds it, and with it its beam: so the ring goes by hand.
local function putOut(part: BasePart)
	local ring = lights[part]
	if ring then
		lights[part] = nil
		ring.beams[1]:Destroy()
		ring.from:Destroy()
		ring.to:Destroy()
	end
end

function RuneRing.start()
	local set = TaggedSet.watch("RuneRing", function(part)
		rest[part] = part.CFrame
		angle[part] = 0
		lightUp(part)
	end, function(part)
		putOut(part)
		rest[part] = nil
		angle[part] = nil
	end)
	local cursor = 1
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		local elapsed = acc
		acc = 0
		local camera = workspace.CurrentCamera
		local count = #set.parts
		if not camera or count == 0 then
			return
		end
		local origin = camera.CFrame.Position
		local parts: { BasePart } = {}
		local frames: { CFrame } = {}
		for _ = 1, math.min(count, BUDGET) do
			if cursor > count then
				cursor = 1
			end
			local part = set.parts[cursor]
			cursor += 1
			local base = rest[part]
			local speed = part:GetAttribute("SpinSpeed")
			if base and part.Anchored and type(speed) == "number" and (base.Position - origin).Magnitude <= RANGE then
				local turned = (angle[part] or 0) + math.rad(speed) * elapsed
				angle[part] = turned
				table.insert(parts, part)
				table.insert(frames, base * CFrame.Angles(0, turned, 0))
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return RuneRing
