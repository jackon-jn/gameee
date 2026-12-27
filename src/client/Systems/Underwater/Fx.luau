--!strict
-- What moves in the sea round the eye: bubbles rising from vents at the nearest reef, wreck or ruin, and soft slanted
-- shafts of daylight that come and go near the surface. Underwater steps it ten times a second. Counts, rates and the
-- depth where daylight ends: shared/EffectBudget.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local LightShaft = require(script.Parent.Parent.Parent.LightShaft)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)

local DISC = "rbxasset://textures/whiteCircle.png"
local SUNK = { Reef = true, Wreck = true, Columns = true, Scriptorium = true } -- the kinds of place that lie under water
local VENT_OUT = 12 -- studs from the place's middle
local RISE = 5 -- studs a bubble rises per second

local RAY_COLOR = Color3.fromRGB(170, 225, 230)
local RAY_STRENGTH = 0.15
local RAY_FALL = Vector3.new(9, -30, 5) -- from the top of a shaft to its foot: sunlight comes in at a slant
local RAY_NEAR, RAY_FAR, RAY_LOST = 14, 42, 75 -- studs from the eye: where one starts, and where it is given up
local RAY_LIFE = { 6, 10 } -- seconds

type Ray = { shaft: LightShaft.Shaft, at: Vector3, born: number, life: number }

local Fx = {}

local vents: { ParticleEmitter } = {}
local rays: { Ray } = {}
local place: string? = nil -- the POI the vents stand at
local running = false

local function build()
	local host = LightShaft.host("SeaFx", Workspace)
	for _ = 1, EffectBudget.VENTS do
		local at = Instance.new("Attachment")
		at.Parent = host
		local e = Instance.new("ParticleEmitter")
		e.Texture = DISC
		e.Rate, e.Enabled = 0, false
		e.Color = ColorSequence.new(Color3.fromRGB(205, 222, 230))
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.8, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Size = NumberSequence.new(0.15, 0.45)
		e.Speed = NumberRange.new(RISE * 0.7, RISE)
		e.SpreadAngle = Vector2.new(8, 8)
		e.LightInfluence = 1
		e.Parent = at
		table.insert(vents, e)
	end
	for _ = 1, EffectBudget.BEAMS.Water.pc do
		table.insert(rays, { shaft = LightShaft.shaft(host, RAY_COLOR, 1), at = Vector3.zero, born = 0, life = 0 })
	end
end

local function floorAt(x: number, z: number): number
	local guess = SeaLayout.groundAt(x, z)
	local params = RaycastParams.new()
	params.RespectCanCollide, params.IgnoreWater = true, true
	local character = Players.LocalPlayer.Character
	params.FilterDescendantsInstances = if character then { character } else {}
	local top = math.min(guess + 40, SeaLayout.SEA_Y - 1)
	local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, guess - 20 - top, 0), params)
	return if hit then hit.Position.Y else guess
end

local function stepVents(eye: Vector3, scale: number)
	local flat = Vector2.new(eye.X, eye.Z)
	local near, best = nil, EffectBudget.VENT_RANGE + VENT_OUT
	for _, poi in SeaLayout.POIS do
		local away = (poi.c - flat).Magnitude
		if SUNK[poi.kind] and away < best then
			near, best = poi, away
		end
	end
	if near and near.id ~= place then
		place = near.id
		for i, e in vents do
			local turn = i / #vents * 2 * math.pi
			local x, z = near.c.X + VENT_OUT * math.cos(turn), near.c.Y + VENT_OUT * math.sin(turn)
			local y = floorAt(x, z);
			(e.Parent :: Attachment).Position = Vector3.new(x, y, z)
			-- gone before they reach the surface
			local life = math.clamp((SeaLayout.SEA_Y - y) / RISE, 0.2, EffectBudget.LIFE.Vent)
			e.Lifetime = NumberRange.new(life * 0.7, life)
		end
	end
	for _, e in vents do
		local at = (e.Parent :: Attachment).Position
		e.Enabled = near ~= nil and (at - eye).Magnitude <= EffectBudget.VENT_RANGE
		e.Rate = EffectBudget.rate("Vent", scale)
	end
end

local function stepRays(eye: Vector3, look: Vector3, depth: number, light: number, scale: number)
	local now = os.clock()
	local count = if light > 0 then EffectBudget.beams("Water", scale) else 0
	for i, ray in rays do
		if i > count then
			LightShaft.show(ray.shaft, 0)
			continue
		end
		local age = (now - ray.born) / math.max(ray.life, 0.01)
		if age >= 1 or (ray.at - eye).Magnitude > RAY_LOST then
			local first = ray.life == 0
			ray.life = RAY_LIFE[1] + math.random() * (RAY_LIFE[2] - RAY_LIFE[1])
			ray.born = if first then now - math.random() * ray.life * 0.5 else now -- so they do not all breathe as one
			local turn = math.atan2(look.Z, look.X) + (math.random() - 0.5) * 2.2 -- mostly where the eye looks
			local out = RAY_NEAR + math.random() * (RAY_FAR - RAY_NEAR)
			-- the top stays under the surface
			local top = eye.Y + math.min(depth - 0.5, 14 + math.random() * 6)
			local foot = Vector3.new(eye.X + out * math.cos(turn), top, eye.Z + out * math.sin(turn)) + RAY_FALL / 2
			ray.at = foot
			local width = 3 + math.random() * 3
			LightShaft.place(ray.shaft, foot - RAY_FALL / 2, foot + RAY_FALL / 2, width, width * 2)
			age = (now - ray.born) / ray.life
		end
		LightShaft.show(ray.shaft, RAY_STRENGTH * light * math.sin(math.pi * math.clamp(age, 0, 1)))
	end
end

-- `share`: 0 dry to 1 in the water; `depth`: studs over the eye; `day`: 0 at night to 1; `scale`: particleScale.
function Fx.step(camera: Camera, share: number, depth: number, day: number, scale: number)
	if share <= 0.001 then
		if running then
			running, place = false, nil
			for _, e in vents do
				e.Enabled = false
			end
			for _, ray in rays do
				LightShaft.show(ray.shaft, 0)
				ray.life = 0
			end
		end
		return
	end
	if #vents == 0 then
		build()
	end
	running = true
	local eye = camera.CFrame.Position
	stepVents(eye, scale)
	stepRays(eye, camera.CFrame.LookVector, depth, share * day * EffectBudget.daylight(depth), scale)
end

return Fx
