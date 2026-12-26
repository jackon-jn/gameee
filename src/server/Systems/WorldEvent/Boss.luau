--!strict
-- The world-event boss (WorldEvent): a mini-boss body (RoamingMiniBoss's BossModel) called awake to a beacon arena. It
-- chases the nearest living player in its reach of the arena (no higher above it than its swipe reaches, so a perch
-- never leaves it helpless: it heals instead), and before each swipe it stops and marks the ground it will hit with a
-- ring for the whole windup; a hit can hurt an arm (Limbs). It walks back to the beacon and slowly heals when no one is
-- in reach, and leaves when its time is up. It walks on the terrain and on the site's floors and low steps, slides
-- along taller site parts (walls) instead of passing through them, and never targets or hits a player who is anchored,
-- travelling or shielded (a waystone arrival or a respawn). Tagged MiniBoss and Enemy with BossId = its mini-boss id
-- (MemoryBook and the Journal count the kill) and WorldEvent = true (docs/MVP-SPEC.md "World event").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local BreakRules = require(ReplicatedStorage.Shared.PartBreaks)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Harm = require(script.Parent.Parent.Combat.Harm)
local JustDodge = require(script.Parent.Parent.JustDodge)
local Limbs = require(script.Parent.Parent.Limbs)
local PartBreaks = require(script.Parent.Parent.PartBreaks)
local BossModel = require(script.Parent.Parent.RoamingMiniBoss.BossModel)

local TURN_RATE = 6 -- radians per second
local HOME_RADIUS = 6
local STEP_UP: number = require(ReplicatedStorage.Shared.WorldEventConfig).STEP_UP -- anything taller is a wall
local RAY_DOWN = 400
local BODY = 4 -- studs from the root to the front of the body, for the wall check
local SHOULDER = 3 -- studs from the root to each side of the body, so it never threads a gap narrower than itself
local HEAL_SHARE = 0.02 -- of its health a second, while no one is in reach
local RING_COLOR = Color3.fromRGB(255, 56, 56) -- red, apart from the orange of lava and torches
local DETOURS = { 0.7, 1.4, 2.1 } -- radians tried in turn, to one side then the other, when the way ahead is walled

local Boss = {}

-- The map folder that holds every wild site.
function Boss.sites(): Instance?
	local map = workspace:FindFirstChild("Map")
	local open = map and map:FindFirstChild("OpenWorld")
	return open and open:FindFirstChild("WildSites")
end

-- Terrain and the solid parts of the wild sites: what the boss and the drops stand on.
local function standable(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local sites = Boss.sites()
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

-- Staggers the boss as a broken limb does: it bows, stands still for STUN_TIME and loses the swipe it was winding up.
function Boss.stagger(model: Model)
	model:SetAttribute(BreakRules.BROKE_AT, os.clock())
end

-- The flat move `step` from `feet`, turned to slide along a site wall its body would walk into, or further round (up
-- to 120 degrees either way, trying `side` first) to get past pillars and corners; nothing when every way is shut.
-- Also returns the side that worked, so the boss keeps going round the same way instead of turning back and forth.
local function unblocked(params: RaycastParams, feet: Vector3, step: Vector3, side: number): (Vector3, number)
	local knee = feet + Vector3.new(0, STEP_UP, 0)
	local function hits(v: Vector3): RaycastResult?
		if v.Magnitude < 1e-3 then
			return nil
		end
		local reach = v + v.Unit * BODY
		local across = Vector3.new(-v.Unit.Z, 0, v.Unit.X) * SHOULDER
		for _, from in { knee, knee + across, knee - across } do
			local hit = workspace:Raycast(from, reach, params)
			if hit and hit.Instance ~= workspace.Terrain then
				return hit
			end
		end
		return nil
	end
	local wall = hits(step)
	if not wall then
		return step, side
	end
	local n = Vector3.new(wall.Normal.X, 0, wall.Normal.Z)
	local slide = if n.Magnitude > 1e-3 then step - n.Unit * step:Dot(n.Unit) else Vector3.zero
	if slide.Magnitude > step.Magnitude * 0.3 and not hits(slide) then
		return slide, side
	end
	for _, turn in DETOURS do
		for _, way in { side, -side } do
			local around = CFrame.Angles(0, turn * way, 0):VectorToWorldSpace(step)
			if not hits(around) then
				return around, way
			end
		end
	end
	return Vector3.zero, side
end

-- The windup: a ring on the ground the size of the hit, the body fading, then the hit on whoever still stands in it.
local function swipe(spec: Bosses.Mini, model: Model, humanoid: Humanoid, origin: Vector3, done: () -> ())
	local ring = Instance.new("Part")
	ring.Name = "SwipeRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.3, spec.swipeRadius * 2, spec.swipeRadius * 2)
	ring.CFrame = CFrame.new(origin - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = RING_COLOR
	ring.Transparency = 0.55
	ring.Parent = model
	BossModel.setTransparency(model, 0.35)
	local function inside(p: Vector3): boolean
		return Bosses.inRing(origin, p, spec.swipeRadius, spec.height)
	end
	local judgeDodges = JustDodge.watch(spec.swipeWindup, inside)
	task.wait(spec.swipeWindup)
	ring:Destroy()
	if model.Parent then
		BossModel.setTransparency(model, 0)
	end
	-- staggered during the windup: the swipe is lost
	if humanoid.Health > 0 and model.Parent and PartBreaks.sinceBreak(model) > spec.swipeWindup then
		local damage = spec.swipeDamage * BreakRules.swipeScale(BreakRules.count(model, "Arm"))
		for _, player in Players:GetPlayers() do
			local theirs = Boss.target(player)
			local victim = player.Character
			if theirs and victim and inside(theirs.Position) then
				local dealt = Harm.deal(model, victim, damage, "weapon")
				if dealt > 0 then
					Limbs.hit(player, dealt, "Swipe", origin)
				end
			end
		end
		judgeDodges()
	end
	done()
end

-- Stands the boss up at `home` (a ground point) and yields until it falls or `over` says so. It chases players within
-- `reach` (flat) of home. `started` gets its model as soon as it stands. Returns whether it fell, and where
-- it last stood. The body is removed however the fight ends, an error included (which is raised again after).
function Boss.fight(
	id: string,
	home: Vector3,
	reach: number,
	over: () -> boolean,
	started: (Model) -> ()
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

	local ok, err = pcall(function()
		started(model)
		local params = standable()
		local heading = 0
		local lastSwipe = -math.huge
		local winding = false
		local side = 1
		while humanoid.Health > 0 and not over() do -- anchored bodies never fire Died, so poll Health
			local dt = RunService.Heartbeat:Wait()
			if humanoid.Health <= 0 then
				break -- felled during the wait: never heal it back up below
			end
			local pos = root.Position
			local target: BasePart? = nil
			local best = math.huge
			for _, player in Players:GetPlayers() do
				local theirs = Boss.target(player)
				if theirs then
					local flat = Vector2.new(theirs.Position.X - home.X, theirs.Position.Z - home.Z).Magnitude
					local d = (theirs.Position - pos).Magnitude
					if flat <= reach and theirs.Position.Y - pos.Y <= spec.height and d < best then
						target, best = theirs, d
					end
				end
			end
			if not target then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * HEAL_SHARE * dt)
				if humanoid.Health >= humanoid.MaxHealth then
					PartBreaks.reset(model)
				end
			end
			root.CFrame = CFrame.new(pos) * CFrame.Angles(0, heading, 0) * PartBreaks.posture(model)
			if PartBreaks.sinceBreak(model) < BreakRules.STUN_TIME then
				continue
			end
			if winding then
				continue -- stands still for the whole windup, so the ring is where the hit lands
			end
			local goal = if target then target.Position else home
			local to = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
			if to.Magnitude > (if target then spec.swipeRange * 0.7 else HOME_RADIUS) then
				local want = math.atan2(-to.X, -to.Z)
				local diff = (want - heading + math.pi) % (2 * math.pi) - math.pi
				heading += math.clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
				local feet = pos - Vector3.new(0, 0.5, 0)
				local share = MovementConfig.speedShare(humanoid:GetAttribute("SpeedShare"))
				local speed = spec.speed * share * BreakRules.speedScale(BreakRules.count(model, "Leg"))
				local step = Vector3.new(-math.sin(heading), 0, -math.cos(heading)) * speed * dt
				step, side = unblocked(params, feet, step, side)
				local nx, nz = pos.X + step.X, pos.Z + step.Z
				local ny = surface(params, nx, nz, feet.Y + STEP_UP, RAY_DOWN, feet.Y)
				root.CFrame = CFrame.new(nx, ny + 0.5, nz) * CFrame.Angles(0, heading, 0) * PartBreaks.posture(model)
			end
			local near = if target
				then Vector2.new(target.Position.X - pos.X, target.Position.Z - pos.Z).Magnitude
				else math.huge
			if near <= spec.swipeRange and os.clock() - lastSwipe >= spec.swipeCooldown then
				lastSwipe = os.clock()
				winding = true
				task.spawn(swipe, spec, model, humanoid, root.Position, function()
					winding = false
				end)
			end
		end
	end)

	local fell = humanoid.Health <= 0
	local at = root.Position
	model:SetAttribute("Alive", false)
	model:Destroy()
	if not ok then
		error(err, 0)
	end
	return fell, at
end

return Boss
