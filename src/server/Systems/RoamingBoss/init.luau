--!strict
-- The Colossal Stone Golem (docs/spec/WORLD.md): one giant walks the WorldLayout.GOLEM circuit on the ground, shaking
-- the screens near it. A player inside stompTriggerRange starts a telegraphed stomp: a glowing ring grows for
-- stompWindup seconds, then everyone still inside it takes damage. On death it pays gold and a GolemCore to every
-- player within lootRadius and returns after `respawn` seconds. All numbers live in Bosses.GOLEM.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local GolemModel = require(script.GolemModel)
local Inventory = require(script.Parent.Inventory)

local RULES = Bosses.GOLEM
local ATTR_PERIOD = 0.5 -- seconds between GolemPos updates
local RAY_UP, RAY_DOWN = 400, 1200
local TURN_RATE = 1.2 -- radians per second the giant turns toward its next waypoint
local STEP_DIP = 0.45 -- the walk speed dips by this share at the bottom of each heavy step
local WAYPOINT_RADIUS = 30
local RING_LIFT = 1

local function circuit(): { Vector3 }
	local points = {}
	for _, p in WorldLayout.GOLEM.circuit do
		table.insert(points, Vector3.new(p.X, 0, p.Y))
	end
	return points
end

local function groundY(x: number, z: number, fallback: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, RAY_UP, z), Vector3.new(0, -RAY_DOWN, 0), params)
	return if hit then hit.Position.Y else fallback
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function ringFlash(position: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "StompRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 140, 40)
	ring.Transparency = 0.6
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(position + Vector3.new(0, RING_LIFT, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	local diameter = RULES.stompRadius * 2
	local steps = 20
	task.spawn(function()
		for i = 1, steps do
			ring.Size = Vector3.new(0.4, diameter * i / steps, diameter * i / steps)
			task.wait(RULES.stompWindup / steps)
		end
		ring:Destroy()
	end)
end

local function stomp(model: Model, humanoid: Humanoid)
	local center = (model.PrimaryPart :: BasePart).Position
	Net.fireAll("RoamingBoss.Stomp", center, RULES.stompRadius)
	ringFlash(center)
	task.wait(RULES.stompWindup)
	if humanoid.Health <= 0 then
		return
	end
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local victim = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and victim and Bosses.inRing(center, root.Position, RULES.stompRadius, RULES.stompMaxDy) then
			victim:TakeDamage(RULES.stompDamage)
		end
	end
end

local function pay(position: Vector3)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - position).Magnitude <= RULES.lootRadius then
			Inventory.addGold(player, RULES.gold)
			Inventory.add(player, RULES.item, RULES.itemCount)
		end
	end
end

-- Walks one life of the giant; returns when it dies.
local function live(points: { Vector3 })
	local model = GolemModel.build(RULES.height, RULES.health)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local target = 1
	local start = points[1]
	local heading = 0
	local y = groundY(start.X, start.Z, 0)
	-- PivotTo moves every part: a WeldConstraint only drags its parts once the model is in the workspace.
	model:PivotTo(CFrame.new(start.X, y + 0.5, start.Z))
	model:SetAttribute("BossId", "StoneGolem")
	model:AddTag("Enemy")
	model.Parent = workspace
	workspace:SetAttribute("GolemAlive", true)
	workspace:SetAttribute("GolemPos", root.Position)

	local died = false
	humanoid.Died:Connect(function()
		died = true
	end)

	local lastStomp = -math.huge
	local lastAttr, lastGround = 0, 0
	local clock = 0
	while not died and model.Parent do
		local dt = RunService.Heartbeat:Wait()
		clock += dt
		local pos = root.Position
		local goal = points[target]
		local to = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
		if to.Magnitude < WAYPOINT_RADIUS then
			target = target % #points + 1
		else
			local want = math.atan2(-to.X, -to.Z)
			local diff = (want - heading + math.pi) % (2 * math.pi) - math.pi
			heading += math.clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
			-- heavy step rhythm: speed swings between full and (1 - STEP_DIP) once per stepPeriod
			local stride = 1 - STEP_DIP * (0.5 + 0.5 * math.sin(clock * 2 * math.pi / RULES.stepPeriod))
			local speed = WorldLayout.GOLEM.speed * stride
			local dir = Vector3.new(-math.sin(heading), 0, -math.cos(heading))
			local nx, nz = pos.X + dir.X * speed * dt, pos.Z + dir.Z * speed * dt
			local ny = pos.Y
			if clock - lastGround >= RULES.groundCheck then
				lastGround = clock
				ny = groundY(nx, nz, pos.Y - 0.5) + 0.5
			end
			root.CFrame = CFrame.new(nx, ny, nz) * CFrame.Angles(0, heading, 0)
		end
		if clock - lastAttr >= ATTR_PERIOD then
			lastAttr = clock
			workspace:SetAttribute("GolemPos", root.Position)
		end
		if clock - lastStomp >= RULES.stompCooldown then
			for _, player in Players:GetPlayers() do
				local theirs = rootOf(player)
				if theirs and (theirs.Position - root.Position).Magnitude <= RULES.stompTriggerRange then
					lastStomp = clock
					task.spawn(stomp, model, humanoid)
					break
				end
			end
		end
	end

	workspace:SetAttribute("GolemAlive", false)
	if died then
		pay(root.Position)
	end
	model:Destroy()
end

local RoamingBoss = {}

function RoamingBoss.start()
	Net.declare("RoamingBoss.Stomp")
	workspace:SetAttribute("GolemAlive", false)
	local points = circuit()
	while true do
		live(points)
		task.wait(RULES.respawn)
	end
end

return RoamingBoss
