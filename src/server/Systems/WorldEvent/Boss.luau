--!strict
-- The world-event boss (WorldEvent): a mini-boss body (RoamingMiniBoss's BossModel) called awake to a beacon arena. It
-- chases the nearest living player inside the arena, swipes after the same telegraphed windup as the roaming ones,
-- walks back to the beacon when the arena is empty, and leaves when its time is up. It walks on the terrain and on the
-- site's floors and low steps, through its walls, and never targets or hits a player who is anchored, travelling or
-- shielded (a waystone arrival or a respawn). Tagged MiniBoss and Enemy with BossId = its mini-boss id (MemoryBook and the Journal count the kill) and
-- WorldEvent = true (Combat's credit hook, docs/MVP-SPEC.md "World event").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local BossModel = require(script.Parent.Parent.RoamingMiniBoss.BossModel)

local TURN_RATE = 6 -- radians per second
local HOME_RADIUS = 6
local STEP_UP = 8 -- studs the boss climbs in one stride: a site's floors and slabs, never its walls
local RAY_DOWN = 400

local Boss = {}

-- Terrain and the solid parts of the wild sites: what the boss and the drops stand on.
local function standable(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = workspace:FindFirstChild("Map")
	local open = map and map:FindFirstChild("OpenWorld")
	local sites = open and open:FindFirstChild("WildSites")
	params.FilterDescendantsInstances = if sites then { workspace.Terrain, sites } else { workspace.Terrain }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	return params
end

-- The first standable surface below (x, fromY, z) within `depth`; `fallback` when nothing is hit.
local function surface(params: RaycastParams, x: number, z: number, fromY: number, depth: number, fallback: number)
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -depth, 0), params)
	return if hit then hit.Position.Y else fallback
end

-- The highest standable point at a site's centre.
function Boss.ground(at: Vector2): Vector3
	return Vector3.new(at.X, surface(standable(), at.X, at.Y, 1400, 1600, 0), at.Y)
end

-- The standable point under `p`, so a drop lies where its owner can walk to it.
function Boss.floor(p: Vector3): Vector3
	return Vector3.new(p.X, surface(standable(), p.X, p.Z, p.Y + 30, RAY_DOWN, p.Y - 0.5) + 0.5, p.Z)
end

-- A living player's root the boss may chase and hit: not anchored (arriving by waystone, streaming in after a
-- respawn), not travelling, not inside a spawn shield.
function Boss.target(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return nil
	end
	if root.Anchored or player:GetAttribute("Travelling") or character:FindFirstChildOfClass("ForceField") then
		return nil
	end
	return root
end

local function swipe(spec: Bosses.Mini, model: Model, humanoid: Humanoid)
	local origin = (model.PrimaryPart :: BasePart).Position
	BossModel.setTransparency(model, 0.35)
	task.wait(spec.swipeWindup)
	BossModel.setTransparency(model, 0)
	if humanoid.Health <= 0 or not model.Parent then
		return
	end
	for _, player in Players:GetPlayers() do
		local theirs = Boss.target(player)
		local victim = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if theirs and victim and Bosses.inRing(origin, theirs.Position, spec.swipeRadius, spec.height) then
			victim:TakeDamage(spec.swipeDamage)
		end
	end
end

-- Stands the boss up at `home` (a ground point) and yields until it falls or the time `ends` (os.clock) passes.
-- `started` gets its model and humanoid as soon as it stands. Returns whether it fell, and where it last stood.
function Boss.fight(
	id: string,
	home: Vector3,
	radius: number,
	ends: number,
	started: (Model, Humanoid) -> ()
): (boolean, Vector3)
	local spec = Bosses.MINI[id]
	assert(spec, `WorldEvent: no Bosses.MINI data for {id}`)
	local model = BossModel.build(id)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	model:PivotTo(CFrame.new(home + Vector3.new(0, 0.5, 0)))
	model:SetAttribute("BossId", id)
	model:SetAttribute("WorldEvent", true)
	model:SetAttribute("Alive", true)
	model:SetAttribute("Awake", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:AddTag("MiniBoss")
	model:AddTag("Enemy")
	model.Parent = workspace
	started(model, humanoid)

	local params = standable()
	local heading = 0
	local lastSwipe = -math.huge
	while humanoid.Health > 0 and os.clock() < ends do -- anchored bodies never fire Died, so poll Health
		local dt = RunService.Heartbeat:Wait()
		local pos = root.Position
		local target: BasePart? = nil
		local best = math.huge
		for _, player in Players:GetPlayers() do
			local theirs = Boss.target(player)
			if theirs then
				local inArena = Vector2.new(theirs.Position.X - home.X, theirs.Position.Z - home.Z).Magnitude <= radius
				local d = (theirs.Position - pos).Magnitude
				if inArena and d < best then
					target, best = theirs, d
				end
			end
		end
		local goal = if target then target.Position else home
		local to = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
		if to.Magnitude > (if target then spec.swipeRange * 0.7 else HOME_RADIUS) then
			local want = math.atan2(-to.X, -to.Z)
			local diff = (want - heading + math.pi) % (2 * math.pi) - math.pi
			heading += math.clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
			local nx = pos.X - math.sin(heading) * spec.speed * dt
			local nz = pos.Z - math.cos(heading) * spec.speed * dt
			local feet = pos.Y - 0.5
			local ny = surface(params, nx, nz, feet + STEP_UP, RAY_DOWN, feet)
			root.CFrame = CFrame.new(nx, ny + 0.5, nz) * CFrame.Angles(0, heading, 0)
		end
		if target and best <= spec.swipeRange and os.clock() - lastSwipe >= spec.swipeCooldown then
			lastSwipe = os.clock()
			task.spawn(swipe, spec, model, humanoid)
		end
	end

	local fell = humanoid.Health <= 0
	local at = root.Position
	model:SetAttribute("Alive", false)
	model:Destroy()
	return fell, at
end

return Boss
