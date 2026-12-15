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
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local RULES = Bosses.GOLEM
local DURATION = 0.9 -- seconds
local MAX_SHAKE = 1.1 -- studs of camera offset at full strength
local STEP_NAME = "RoamingBossShake"
local POSE_RANGE = 900 -- studs from the camera; farther golems keep their last pose
local RING_COLOR = Color3.fromRGB(255, 90, 40)

local shaking = false
local golem: Model? = nil
local motors: { [string]: Motor6D } = {}
local added: RBXScriptConnection? = nil
local lastPos: Vector3? = nil
local speed = 0
local alpha = 0 -- this frame's easing toward the pose

local function shake(strength: number)
	if shaking then
		return
	end
	shaking = true
	local started = os.clock()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local t = (os.clock() - started) / DURATION
		if t >= 1 then
			RunService:UnbindFromRenderStep(STEP_NAME)
			shaking = false
			return
		end
		local amount = MAX_SHAKE * strength * (1 - t)
		local camera = workspace.CurrentCamera
		if camera then
			local jitter = Vector3.new(math.noise(t * 40, 1) * amount, math.noise(t * 40, 2) * amount, 0)
			camera.CFrame = camera.CFrame * CFrame.new(jitter)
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

local function set(name: string, goal: CFrame)
	local motor = motors[name]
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
			shake(strength)
		end
	end)

	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("Enemy"):Connect(untrack)
	for _, model in CollectionService:GetTagged("Enemy") do
		track(model)
	end
	RunService.PreSimulation:Connect(pose)
end

return RoamingBoss
