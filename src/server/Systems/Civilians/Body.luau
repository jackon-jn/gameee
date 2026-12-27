--!strict
-- One person of the hub on the server: the hidden body that is struck and talked to, and the straight leg it walks.
-- Attributes are written only when a leg or a state changes; every client draws the walk between from the same
-- numbers. All positions here are the feet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.CivilianConfig)

local SIZE = Vector3.new(4, 5, 2)
local ABOVE = 6 -- studs over the higher end of a leg from which its ground is looked for (under most roofs)
local BELOW = 60

export type Person = {
	id: string,
	model: Model,
	root: BasePart,
	prompt: ProximityPrompt,
	from: Vector3,
	to: Vector3,
	t0: number,
	speed: number,
	yaw: number,
	state: string,
}

-- A living player as one tick sees them.
export type Walker = {
	player: Player,
	character: Model,
	root: BasePart,
	feet: Vector3,
	busy: boolean, -- seated, surfing, on a vine, held by a cutscene or shielded: not to be arrested, and nobody in their arms
}

local Body = {}

local mapOnly: RaycastParams? = nil

-- Rays that see only the ground and what players can stand on or walk into, never a character.
function Body.mapRays(): RaycastParams
	if mapOnly then
		return mapOnly
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("Map") } :: { Instance }
	params.RespectCanCollide = true
	mapOnly = params
	return params
end

function Body.yawTo(from: Vector3, to: Vector3): number
	return math.atan2(-(to.X - from.X), -(to.Z - from.Z))
end

function Body.at(p: Person, now: number): (Vector3, boolean)
	return Config.positionAt(p.from, p.to, p.t0, p.speed, now)
end

local function write(p: Person, from: Vector3, to: Vector3, speed: number, yaw: number, state: string, now: number)
	p.from, p.to, p.t0, p.speed, p.yaw, p.state = from, to, now, speed, yaw, state
	local model = p.model
	model:SetAttribute("From", from)
	model:SetAttribute("To", to)
	model:SetAttribute("T0", now)
	model:SetAttribute("Speed", speed)
	model:SetAttribute("Yaw", yaw)
	model:SetAttribute("State", state)
end

-- Starts a straight leg from where the person is now.
function Body.go(p: Person, to: Vector3, speed: number, state: string, now: number)
	local from = Body.at(p, now)
	write(p, from, to, speed, Body.yawTo(from, to), state, now)
end

-- Stands still where the person is now.
function Body.stand(p: Person, state: string, now: number, yaw: number?)
	local here = Body.at(p, now)
	write(p, here, here, 0, yaw or p.yaw, state, now)
end

-- Puts the person at `at`, standing.
function Body.place(p: Person, at: Vector3, state: string, now: number, yaw: number?)
	write(p, at, at, 0, yaw or p.yaw, state, now)
end

-- Carried: the hidden body goes with the player. Nothing is written, since the clients draw them in the player's arms.
function Body.carry(p: Person, at: Vector3)
	p.from, p.to, p.speed = at, at, 0
end

-- Moves the hidden body to where the clients draw the figure, so blows and prompts land there.
function Body.step(p: Person, now: number)
	local cf = CFrame.new(Body.at(p, now) + Vector3.new(0, SIZE.Y / 2, 0)) * CFrame.Angles(0, p.yaw, 0)
	if p.root.CFrame ~= cf then
		p.root.CFrame = cf
	end
end

-- The ground at (x, z), looked for from a little above `y` down; nil over water or nothing.
function Body.ground(x: number, y: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, y + ABOVE, z), Vector3.new(0, -ABOVE - BELOW, 0), Body.mapRays())
	return if hit and hit.Material ~= Enum.Material.Water then hit.Position else nil
end

local SKY = 500 -- studs from which the ground under a spot is looked for

-- Where one stands at a village spot: found from just over the terrain, so a floor or a bridge counts and a roof does not.
function Body.land(spot: Vector2): Vector3?
	local land = RaycastParams.new()
	land.FilterType = Enum.RaycastFilterType.Include
	land.FilterDescendantsInstances = { workspace.Terrain }
	local down = Vector3.new(0, -2 * SKY, 0)
	local terrain = workspace:Raycast(Vector3.new(spot.X, SKY, spot.Y), down, land)
	local from = if terrain then terrain.Position.Y + 10 else SKY
	local hit = workspace:Raycast(Vector3.new(spot.X, from, spot.Y), down, Body.mapRays())
	return if hit then hit.Position else nil
end

-- Near enough to see a blow struck at `at` from `here`, with nothing in between.
function Body.sees(here: Vector3, at: Vector3): boolean
	local way = at - here
	local chest = Vector3.new(0, 3, 0)
	return way.Magnitude <= Config.WITNESS and workspace:Raycast(here + chest, way, Body.mapRays()) == nil
end

-- A leg of at most one second toward `goal`, its end on the ground. False when there is no ground to walk on.
function Body.toward(p: Person, goal: Vector3, speed: number, state: string, now: number): boolean
	local here = Body.at(p, now)
	local way = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z)
	if way.Magnitude < 0.1 then
		return true
	end
	local reach = here + way.Unit * math.min(way.Magnitude, speed)
	local ground = Body.ground(reach.X, math.max(here.Y, goal.Y), reach.Z)
	if ground == nil then
		return false
	end
	Body.go(p, ground, speed, state, now)
	return true
end

function Body.new(id: string, role: string, name: string, look: number, at: Vector3, yaw: number, now: number): Person
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = SIZE
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = role ~= "Lost" -- led or carried, they would soak up the player's own blows
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	local shield = Instance.new("ForceField") -- every blow lands, none of them hurts
	shield.Visible = false
	shield.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Talk"
	prompt.ObjectText = name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.TALK_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	local person: Person = {
		id = id,
		model = model,
		root = root,
		prompt = prompt,
		from = at,
		to = at,
		t0 = now,
		speed = 0,
		yaw = yaw,
		state = "Idle",
	}
	model:SetAttribute("Id", id)
	model:SetAttribute("Role", role)
	model:SetAttribute("Look", look)
	model:SetAttribute("Race", "humans") -- the villages' people overwrite it
	Body.place(person, at, "Idle", now)
	Body.step(person, now)
	model:AddTag(Config.TAG)
	return person
end

-- They remember who struck; the mark is taken away once it has run out, so none pile up.
function Body.wary(person: Person, player: Player)
	local name = `Wary{player.UserId}`
	person.model:SetAttribute(name, workspace:GetServerTimeNow() + Config.WARY)
	task.delay(Config.WARY + 1, function()
		if (tonumber(person.model:GetAttribute(name)) or 0) <= workspace:GetServerTimeNow() then
			person.model:SetAttribute(name, nil)
		end
	end)
end

return Body
