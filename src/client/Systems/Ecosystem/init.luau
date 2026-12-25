--!strict
-- The ecosystem as this player sees it (docs/MVP-SPEC.md, Ecosystem). The server writes each creature's leg
-- (EcoFrom, EcoTo, EcoT0, EcoSpeed), facing (EcoYaw) and state; here a local visual follows it on the server's clock:
-- it glides along the leg with a bob, grazes with its head down, rears back and lunges to strike, flaps a drake's wings and fades
-- a caught stag. Nothing is sent to the server. Only creatures near the camera are drawn.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ambient = require(script.Ambient)
local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local PartRules = require(ReplicatedStorage.Shared.PartBreaks)
local PartBreaks = require(script.Parent.PartBreaks)
local Visuals = require(script.Visuals)

local KNEEL = 3 -- studs a knight sinks with a broken leg

type Vis = {
	model: Model, -- the server's anchor Model
	look: Visuals.Look,
	species: string,
	pos: Vector3,
	yaw: number,
	state: string,
	faction: string,
	seed: number,
	shown: boolean,
}

local active: { [Model]: Vis } = {}
local folder: Folder

local function angleLerp(a: number, b: number, t: number): number
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * t
end

-- Where the creature is at server time `t`, and the way it faces.
local function target(m: Model, t: number, yaw: number): (Vector3, number)
	local center = m:GetAttribute("EcoCenter")
	if typeof(center) == "Vector3" then
		local radius, omega = m:GetAttribute("EcoRadius") :: number, m:GetAttribute("EcoOmega") :: number
		local a = (m:GetAttribute("EcoPhase") :: number) + omega * t
		local at = center + Vector3.new(math.cos(a) * radius, m:GetAttribute("EcoAlt") :: number, math.sin(a) * radius)
		local v = Vector3.new(-math.sin(a), 0, math.cos(a)) * omega
		return at, math.atan2(-v.X, -v.Z)
	end
	local from, to = m:GetAttribute("EcoFrom"), m:GetAttribute("EcoTo")
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return m:GetPivot().Position, yaw
	end
	local rawYaw = m:GetAttribute("EcoYaw")
	local facing = if type(rawYaw) == "number" then rawYaw else yaw
	local speed, t0 = m:GetAttribute("EcoSpeed"), m:GetAttribute("EcoT0")
	local dist = (to - from).Magnitude
	if type(speed) ~= "number" or type(t0) ~= "number" or speed <= 0 or dist < 0.01 then
		return from, facing
	end
	local a = math.clamp((t - t0) * speed / dist, 0, 1)
	return from:Lerp(to, a), facing
end

-- A blow at `since` seconds after the creature stopped: it leans back for the whole windup (the tell), then lunges.
local function blow(species: string, since: number): (number, number)
	local attack = (Eco.SPECIES :: any)[species].attack :: Eco.Attack?
	if attack == nil then
		return 0, 0
	end
	if since < attack.windup then
		local back = math.clamp(since / attack.windup, 0, 1)
		return 0.3 * back, -0.15 * attack.range * back
	end
	local out = math.max(0, 1 - (since - attack.windup) / Eco.FOLLOW)
	return -0.25 * out, 0.4 * attack.range * out
end

local function setFade(v: Vis, hidden: boolean)
	for _, part in v.look.parts do
		if hidden then
			TweenService:Create(part, TweenInfo.new(Eco.CAUGHT_FADE), { Transparency = 1 }):Play()
		else
			part.Transparency = 0
		end
	end
end

local function add(m: Model)
	if active[m] or m:GetAttribute("EcoSpecies") == nil then
		return
	end
	local species = m:GetAttribute("EcoSpecies") :: string
	local look = Visuals.build(species)
	local body = Instance.new("ObjectValue") -- effects find the visible body here (the server's model is one hidden part)
	body.Name, body.Value = "ClientBody", look.model
	body.Parent = m
	active[m] = {
		model = m,
		look = look,
		species = species,
		pos = m:GetPivot().Position,
		yaw = 0,
		state = "",
		faction = "",
		seed = math.random() * 100,
		shown = false,
	}
	if (Eco.SPECIES :: any)[species].enemy then
		PartBreaks.creature(m, look.model, look.parts)
	end
end

local function remove(m: Model)
	local v = active[m]
	if v then
		v.look.model:Destroy()
		local body = m:FindFirstChild("ClientBody")
		if body then
			body:Destroy()
		end
		active[m] = nil
	end
end

-- How broken limbs hold a creature: studs up, pitch and roll. It bows while staggered, leans to the broken side, and a
-- wolf dips at the end with the broken leg.
local function limp(m: Model, v: Vis): (number, number, number)
	local pitch = if v.state == "Hurt" then -PartRules.BOW else 0
	local function lame(limb: PartRules.Limb): number
		return if PartRules.broken(m, limb) then PartRules.LEAN else 0
	end
	local left, right = lame("LeftLeg"), lame("RightLeg")
	if v.species == "Wolf" then
		local frontLeft, frontRight = lame("LeftArm"), lame("RightArm")
		return 0, pitch + left + right - frontLeft - frontRight, left + frontLeft - right - frontRight
	end
	return if left + right > 0 then -KNEEL else 0, pitch, left - right
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if cam == nil then
		return
	end
	local camPos = cam.CFrame.Position
	local t = workspace:GetServerTimeNow()
	local ease = 1 - math.exp(-Eco.SMOOTH * dt)
	for m, v in active do
		local rawState = m:GetAttribute("EcoState")
		local state: string = if type(rawState) == "string" then rawState else ""
		local at, facing = target(m, t, v.yaw)
		local near = (at - camPos).Magnitude < Eco.RENDER_R and state ~= "Dead"
		if near ~= v.shown then
			v.shown = near
			v.look.model.Parent = if near then folder else nil
			v.pos = at
		end
		if state ~= v.state then
			if state == "Caught" then
				setFade(v, true)
			elseif v.state == "Caught" then
				setFade(v, false)
				v.pos = at
			end
			v.state = state
		end
		if near then
			local drake = m:GetAttribute("EcoCenter") ~= nil
			v.pos = if drake or v.state == "Caught" then at else v.pos:Lerp(at, ease)
			v.yaw = angleLerp(v.yaw, facing, math.min(1, dt * 6))
			local moving = (v.pos - at).Magnitude > 0.2 or (m:GetAttribute("EcoSpeed") or 0) :: number > 0
			local lift, pitch, roll, lunge = 0, 0, 0, 0
			if state == "Graze" then
				pitch = 0.1 + 0.05 * math.sin(t * 0.7 + v.seed)
			elseif state == "Fight" then
				local phase = (m:GetAttribute("EcoPhase") :: number?) or 0
				local swing = math.sin(t * 3 + phase)
				if not PartRules.broken(m, "RightArm") then -- no sword arm, no lunge
					lunge = math.max(swing, 0) * 2.5
				end
				roll = swing * 0.12
			elseif state == "Attack" then
				pitch, lunge = blow(v.species, t - ((m:GetAttribute("EcoT0") :: number?) or t))
			elseif drake then
				roll = -(m:GetAttribute("EcoOmega") :: number) * 4
			elseif moving then
				local running = state == "Flee" or state == "Chase" or state == "Charge"
				local rate = if running then 11 else 6
				lift = math.abs(math.sin(t * rate + v.seed)) * (if running then 0.5 else 0.25)
				pitch = if running then -0.08 else 0
			end
			if (Eco.SPECIES :: any)[v.species].enemy then
				local up, bow, lean = limp(m, v)
				lift, pitch, roll = lift + up, pitch + bow, roll + lean
			end
			local base = CFrame.new(v.pos + Vector3.new(0, lift, 0))
				* CFrame.Angles(0, v.yaw, 0)
				* CFrame.new(0, 0, -lunge)
				* CFrame.Angles(pitch, 0, roll)
			local lifted = m:GetAttribute("Lifted") -- set on this client while a storm carries it (WeaponFx/Sandstorm)
			if typeof(lifted) == "CFrame" then
				base = lifted
			end
			local faction = m:GetAttribute("EcoFaction")
			if type(faction) == "string" and faction ~= v.faction then
				v.faction = faction
				local color = Eco.FACTION_COLOR[faction]
				if color then
					for _, part in v.look.tint do
						part.Color = color
					end
				end
			end
			Visuals.pose(v.look, base, math.sin(t * 3 + v.seed) * 0.5)
		end
	end
end

local Ecosystem = {}

function Ecosystem.start()
	folder = Instance.new("Folder")
	folder.Name = "EcosystemVisuals"
	folder.Parent = workspace
	CollectionService:GetInstanceAddedSignal(Eco.TAGS.creature):Connect(function(inst)
		if inst:IsA("Model") then
			add(inst)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(Eco.TAGS.creature):Connect(function(inst)
		if inst:IsA("Model") then
			remove(inst)
		end
	end)
	for _, inst in CollectionService:GetTagged(Eco.TAGS.creature) do
		if inst:IsA("Model") then
			add(inst)
		end
	end
	RunService.RenderStepped:Connect(step)
	Ambient.start()
end

return Ecosystem
