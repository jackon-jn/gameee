--!strict
-- Rune rings: parts tagged RuneRing spin around their own up axis at the attribute SpinSpeed (degrees per second),
-- client-only and only near the camera. The resting pose is stored when a part is first seen; parts that stream in or
-- out are handled by the tag signals. Each part keeps its own angle, so leaving and returning never snaps. A part with
-- the attribute RingRadius (a hidden one) carries a ring of light of that radius, in RingColor, which turns with it; the
-- widest shine first when beams run short (LightShaft.room). With reduced motion nothing spins.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local LightShaft = require(script.Parent.Parent.LightShaft)
local TaggedSet = require(script.Parent.Parent.TaggedSet)

local RANGE = 260 -- studs from the camera
local STEP = 1 / 30
local BUDGET = 300
local RING_LIGHT, RING_EMISSION = 0.85, 0.6
local SHARE_EVERY, FADE = 0.25, 1 -- seconds

local RuneRing = {}

local rest: { [BasePart]: CFrame } = {}
local angle: { [BasePart]: number } = {} -- radians turned so far
local lights: { [BasePart]: { ring: LightShaft.Shaft, want: number } } = {}

local function lightUp(part: BasePart)
	local radius, color = part:GetAttribute("RingRadius"), part:GetAttribute("RingColor")
	if type(radius) == "number" and typeof(color) == "Color3" then
		local ring = LightShaft.ring(part, color, RING_EMISSION)
		LightShaft.placeRing(ring, Vector3.zero, radius, Vector3.yAxis)
		lights[part] = { ring = ring, want = 0 }
	end
end

local function shareLight()
	local all, rings = {}, {}
	for _, light in lights do
		table.insert(all, light)
	end
	if #all == 0 then
		return
	end
	table.sort(all, function(a, b)
		return a.ring.width > b.ring.width
	end)
	for i, light in all do
		rings[i] = light.ring
	end
	local room = LightShaft.room("SealRings", rings)
	for i, light in all do
		local want = if i <= room then RING_LIGHT else 0
		if want ~= light.want then
			light.want = want
			LightShaft.fade(light.ring, want, FADE)
		end
	end
end

-- A part that streams out lives on for whoever holds it, and with it its beam: so the ring goes by hand.
local function putOut(part: BasePart)
	local light = lights[part]
	if light then
		local ring = light.ring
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
	local acc, shared = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		local elapsed = acc
		acc = 0
		if os.clock() - shared >= SHARE_EVERY then
			shared = os.clock()
			shareLight()
		end
		local camera = workspace.CurrentCamera
		local count = #set.parts
		if not camera or count == 0 or GuiService.ReducedMotionEnabled then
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
