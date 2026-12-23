--!strict
-- The Stone Golem as each player sees it (docs/MVP-SPEC.md "RoamingBoss"). The server only moves the root and writes
-- the state on the model; here the joints are posed from it (walk swing on the server's step clock, raised arms or
-- hammer in Telegraph, the blow in Strike, a slump in Stagger), the ground ring fills until the impact, and the
-- camera jolts on RoamingBoss.Stomp, scaled by distance (Bosses.shakeScale). All of this is feel: nothing is sent.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local FeelConfig = require(ReplicatedStorage.Shared.FeelConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local PartBreaks = require(ReplicatedStorage.Shared.PartBreaks)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Feel = require(script.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Sounds)

local RULES = Bosses.GOLEM
local POSE_RANGE = 900 -- studs from the camera; farther golems keep their last pose
local RING_COLOR = Color3.fromRGB(255, 90, 40)

local golem: Model? = nil
local motors: { [string]: Motor6D } = {}
local added: RBXScriptConnection? = nil
local lastPos: Vector3? = nil
local speed = 0
local alpha = 0 -- this frame's easing toward the pose

local watched: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- destroyed bosses drop out

-- Medium shake and hit-stop when the local player lands a hit on a boss near them, large when it dies nearby.
local function watchBoss(model: Model)
	if watched[model] then
		return
	end
	watched[model] = true
	local humanoid = model:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health: number)
		local drop = lastHealth - health
		lastHealth = health
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if drop <= 0.5 or not (character and root and root:IsA("BasePart")) then
			return
		end
		local pivot = model:GetPivot().Position
		local reach = model:GetExtentsSize().Magnitude / 2 -- a boss is big: measure from its body, not its centre
		local distance = (root.Position - pivot).Magnitude
		if health <= 0 then
			if distance <= FeelConfig.BOSS_DEATH_RADIUS + reach then
				Feel.hit(FeelConfig.BOSS_DEATH_TIER, pivot, { character })
			end
		elseif distance <= FeelConfig.HIT_RADIUS + reach then
			Feel.hit(FeelConfig.BOSS_HIT_TIER, pivot, { model, character })
		end
	end)
end

local function ringPart(transparency: number): Part
	local p = Instance.new("Part")
	p.Name = "GolemRing"
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = RING_COLOR
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local outer = ringPart(0.8)
local fill = ringPart(0.5)

local function track(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("BossId") ~= "StoneGolem" then
		return
	end
	golem, motors, lastPos, speed = model, {}, nil, 0
	task.spawn(watchBoss, model)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	if added then
		added:Disconnect()
	end
	added = model.DescendantAdded:Connect(function(d)
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end)
end

local function untrack(model: Instance)
	if model == golem then
		golem, motors = nil, {}
		outer.Parent, fill.Parent = nil, nil
		if added then
			added:Disconnect()
			added = nil
		end
	end
end

local function drawRing(model: Model, now: number)
	local center = model:GetAttribute("StrikeCenter")
	local radius = model:GetAttribute("StrikeRadius")
	local startAt = model:GetAttribute("StateAt")
	local strikeAt = model:GetAttribute("StrikeAt")
	if
		typeof(center) ~= "Vector3"
		or type(radius) ~= "number"
		or type(startAt) ~= "number"
		or type(strikeAt) ~= "number"
	then
		outer.Parent, fill.Parent = nil, nil
		return
	end
	local progress = math.clamp((now - startAt) / math.max(strikeAt - startAt, 0.05), 0.05, 1)
	local flat = CFrame.new(center + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	outer.Size = Vector3.new(0.2, radius * 2, radius * 2)
	outer.CFrame = flat
	fill.Size = Vector3.new(0.3, radius * 2 * progress, radius * 2 * progress)
	fill.CFrame = flat
	outer.Parent, fill.Parent = workspace, workspace
end

-- Poses that broken limbs force this frame, and whether the left arm strikes in place of the lost right one.
local forced: { [string]: CFrame } = {}
local leftHanded = false
local OTHER_ARM = { UpperArmL = "UpperArmR", UpperArmR = "UpperArmL", LowerArmL = "LowerArmR", LowerArmR = "LowerArmL" }
local KNEEL = 1.05 -- radians a leg swings while the body is down PartBreaks.KNEEL_DROP studs

local function readBreaks(model: Model)
	table.clear(forced)
	local left, right = PartBreaks.broken(model, "LeftLeg"), PartBreaks.broken(model, "RightLeg")
	if model:GetAttribute("Kneeling") then
		forced.LegL = CFrame.Angles(if left then -KNEEL else KNEEL, 0, 0)
		forced.LegR = CFrame.Angles(if right then -KNEEL else KNEEL, 0, 0)
	elseif left then
		forced.LegL = CFrame.Angles(-0.25, 0, 0) -- dragged behind
	elseif right then
		forced.LegR = CFrame.Angles(-0.25, 0, 0)
	end
	leftHanded = PartBreaks.broken(model, "RightArm") and not PartBreaks.broken(model, "LeftArm")
end

local function set(name: string, goal: CFrame)
	goal = forced[name] or goal
	local motor = motors[if leftHanded then OTHER_ARM[name] or name else name]
	if motor then
		motor.Transform = motor.Transform:Lerp(goal, alpha)
	end
end

local function pose(dt: number)
	local model = golem
	local root = model and model.PrimaryPart
	if not (model and root) then
		return
	end
	local pos = root.Position
	if lastPos then
		local moved = Vector2.new(pos.X - lastPos.X, pos.Z - lastPos.Z).Magnitude
		speed += (moved / math.max(dt, 1 / 240) - speed) * math.min(1, dt * 4)
	end
	lastPos = pos

	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - pos).Magnitude > POSE_RANGE then
		outer.Parent, fill.Parent = nil, nil
		return
	end

	local now = workspace:GetServerTimeNow()
	local state = model:GetAttribute("GolemState")
	local stomp = model:GetAttribute("Attack") == "Stomp"
	alpha = 1 - math.exp(-dt * (if state == "Strike" then 20 else 6))

	if state == "Telegraph" then
		drawRing(model, now)
	else
		outer.Parent, fill.Parent = nil, nil
	end

	readBreaks(model)
	if state == "Telegraph" and stomp then
		set("Torso", CFrame.Angles(0.15, 0, 0))
		set("Head", CFrame.Angles(0.2, 0, 0))
		set("UpperArmL", CFrame.Angles(2.6, 0, -0.2))
		set("UpperArmR", CFrame.Angles(2.6, 0, 0.2))
		set("LowerArmL", CFrame.Angles(0.4, 0, 0))
		set("LowerArmR", CFrame.Angles(0.4, 0, 0))
		set("LegL", CFrame.identity)
		set("LegR", CFrame.Angles(0.6, 0, 0))
	elseif state == "Telegraph" then
		set("Torso", CFrame.Angles(0.1, -0.3, 0))
		set("Head", CFrame.Angles(-0.1, 0.2, 0))
		set("UpperArmL", CFrame.Angles(0.5, 0, 0))
		set("UpperArmR", CFrame.Angles(2.6, 0, 0.15))
		set("LowerArmL", CFrame.Angles(0.3, 0, 0))
		set("LowerArmR", CFrame.Angles(0.5, 0, 0))
		set("LegL", CFrame.Angles(0.15, 0, 0))
		set("LegR", CFrame.Angles(-0.1, 0, 0))
	elseif state == "Strike" then
		set("Torso", CFrame.Angles(-0.35, if stomp then 0 else 0.2, 0))
		set("Head", CFrame.Angles(-0.2, 0, 0))
		set("UpperArmL", CFrame.Angles(if stomp then 0.7 else 0.2, 0, 0))
		set("UpperArmR", CFrame.Angles(if stomp then 0.7 else 1.0, 0, 0))
		set("LowerArmL", CFrame.Angles(0.2, 0, 0))
		set("LowerArmR", CFrame.Angles(0.2, 0, 0))
		set("LegL", CFrame.Angles(0.1, 0, 0))
		set("LegR", CFrame.Angles(if stomp then -0.1 else 0.1, 0, 0))
	elseif state == "Stagger" then
		set("Torso", CFrame.Angles(-0.45, 0, 0.08))
		set("Head", CFrame.Angles(-0.4, 0, 0))
		set("UpperArmL", CFrame.Angles(0.2, 0, -0.1))
		set("UpperArmR", CFrame.Angles(0.2, 0, 0.1))
		set("LowerArmL", CFrame.Angles(0.3, 0, 0))
		set("LowerArmR", CFrame.Angles(0.3, 0, 0))
		set("LegL", CFrame.Angles(0.2, 0, 0))
		set("LegR", CFrame.Angles(-0.1, 0, 0))
	else
		-- walking: legs swing on the server's step clock, so each foot lands with the speed dip
		local walk = math.clamp(speed / WorldLayout.GOLEM.speed, 0, 1.3)
		local swing = math.sin(now * math.pi / RULES.stepPeriod) * walk
		set("Torso", CFrame.Angles(0, 0, 0.04 * swing))
		set("Head", CFrame.identity)
		set("UpperArmL", CFrame.Angles(-0.2 * swing, 0, 0))
		set("UpperArmR", CFrame.Angles(0.2 * swing, 0, 0))
		set("LowerArmL", CFrame.Angles(0.15, 0, 0))
		set("LowerArmR", CFrame.Angles(0.15, 0, 0))
		set("LegL", CFrame.Angles(0.35 * swing, 0, 0))
		set("LegR", CFrame.Angles(-0.35 * swing, 0, 0))
	end
	set("Hammer", CFrame.identity)
end

local RoamingBoss = {}

function RoamingBoss.start()
	Net.onClient("RoamingBoss.Stomp", function(center, radius)
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if typeof(center) ~= "Vector3" or type(radius) ~= "number" or not (root and root:IsA("BasePart")) then
			return
		end
		local strength = Bosses.shakeScale((root.Position - center).Magnitude, RULES.shakeRange)
		strength *= math.min(1, radius / RULES.stompRadius) -- a combo hit shakes less than a stomp
		if strength > 0 then
			Feel.shake(math.sqrt(strength)) -- trauma^2 * maxOffset ~ the old MAX_SHAKE * strength
			Sounds.play("Rumble", center)
		end
	end)

	local function watchMini(model: Instance)
		if model:IsA("Model") then
			task.spawn(watchBoss, model)
		end
	end
	CollectionService:GetInstanceAddedSignal("MiniBoss"):Connect(watchMini)
	for _, model in CollectionService:GetTagged("MiniBoss") do
		watchMini(model)
	end

	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("Enemy"):Connect(untrack)
	for _, model in CollectionService:GetTagged("Enemy") do
		track(model)
	end
	RunService.PreSimulation:Connect(pose)
end

return RoamingBoss
