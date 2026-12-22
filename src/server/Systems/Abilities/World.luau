--!strict
-- What stands on the field: who is an enemy and who is an ally, and every thing abilities have put down (zones, traps,
-- walls, mirrors, plants, summons), so one ability can find, feed or break what another one left.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Harm = require(script.Parent.Parent.Combat.Harm)

export type Thing = {
	id: number,
	owner: Model,
	kind: string, -- type of magic
	name: string, -- ability that made it
	tag: string, -- what it counts as: "fuel", "plant", "mirror", "ink", "star", "wall", "minion", "zone" ...
	at: Vector3, -- kept up to date when it moves
	radius: number,
	born: number,
	ends: number,
	alive: boolean,
	model: Model?, -- summons and walls: can be hit
	host: Model?, -- the body it sits on
	data: { [string]: any }, -- anything the ability wants to remember on it
	onShot: ((shot: any, thing: Thing) -> ())?, -- called once for each shot that passes through
	onStop: { (thing: Thing) -> () },
}

local World = {}

World.things = {} :: { [number]: Thing }
World.PER_CASTER = 40 -- oldest things go first above this

local folder = Instance.new("Folder")
folder.Name = "AbilityThings"
folder.Parent = workspace

World.folder = folder

local lastId = 0
function World.id(): number
	lastId += 1
	return lastId
end

-- Tells every client to draw something. `look` names a function in AbilityFx/Looks (or its default).
function World.tell(caster: Model, name: string, look: string, id: number, data: { [string]: any })
	Net.fireAll("Abilities.Fx", caster, name, look, id, data)
end

function World.root(model: Model?): BasePart?
	return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: any
end

function World.living(model: Model?): Humanoid?
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 and model and model.Parent then humanoid else nil
end

World.master = Harm.master
World.ally = Harm.ally -- yourself, your summons, your party, the same `Side`, villagers tagged `Friend`

function World.hostile(a: Model, b: Model): boolean
	return Harm.can(World.master(a), b)
end

-- Everyone who can be fought or helped, looked up once a frame.
local frame, listed, filtered = 0, -1, -1
local everyone: { Model } = {}
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true
rays.IgnoreWater = false
RunService.Heartbeat:Connect(function()
	frame += 1
end)

function World.bodies(): { Model }
	if listed == frame then
		return everyone
	end
	listed = frame
	local seen: { [Model]: boolean } = {}
	everyone = {}
	local function add(model: Instance?)
		if model and model:IsA("Model") and not seen[model] and model:IsDescendantOf(workspace) then
			seen[model] = true
			table.insert(everyone, model)
		end
	end
	for _, tag in { "Enemy", "Summon", "Friend" } do
		for _, model in CollectionService:GetTagged(tag) do
			add(model)
		end
	end
	for _, player in Players:GetPlayers() do
		add(player.Character)
	end
	return everyone
end

-- How far a point is from a body (0 inside it).
function World.gap(model: Model, at: Vector3): number
	local root = World.root(model)
	if not root then
		return math.huge
	end
	local half = root.Size / 2 + Vector3.new(0.6, 1.6, 0.6)
	local p = root.CFrame:PointToObjectSpace(at)
	local nearest = Vector3.new(
		math.clamp(p.X, -half.X, half.X),
		math.clamp(p.Y, -half.Y, half.Y),
		math.clamp(p.Z, -half.Z, half.Z)
	)
	return (p - nearest).Magnitude
end

-- Living bodies within `radius`, nearest first. `side`: "enemy" (default), "ally" or "all".
-- ponytail: looks at every body each time; use a grid if hundreds of monsters are ever out at once.
function World.around(caster: Model, at: Vector3, radius: number, side: string?): { Model }
	local found: { { model: Model, gap: number } } = {}
	for _, model in World.bodies() do
		local gap = World.gap(model, at)
		if gap <= radius and World.living(model) then
			local ok = if side == "all"
				then true
				elseif side == "ally" then World.ally(caster, model) and not CollectionService:HasTag(
					model,
					"Summon"
				)
				else World.hostile(caster, model)
			if ok then
				table.insert(found, { model = model, gap = gap })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.gap < b.gap
	end)
	local list = table.create(#found)
	for i, entry in found do
		list[i] = entry.model
	end
	return list
end

local function params(): RaycastParams
	if filtered ~= frame then
		filtered = frame
		local skip: { Instance } = {}
		for _, model in World.bodies() do
			if not model:GetAttribute("Solid") then
				table.insert(skip, model)
			end
		end
		rays.FilterDescendantsInstances = skip
	end
	return rays
end

-- A ray against the world and standing walls, never against bodies.
function World.ray(from: Vector3, move: Vector3): RaycastResult?
	return workspace:Raycast(from, move, params())
end

-- Where a step from a point ends: at its full length, or a body's width before a wall.
function World.short(from: Vector3, move: Vector3): Vector3
	local hit = World.ray(from, move)
	return if hit then from + move.Unit * math.max(0, hit.Distance - 1.5) else from + move
end

-- No wall between a point (looked at from `up` studs above it, default 2.5) and a body.
function World.sees(from: Vector3, target: Model, up: number?): boolean
	local root = World.root(target)
	if not root then
		return false
	end
	local start = from + Vector3.new(0, up or 2.5, 0)
	local hit = World.ray(start, root.Position - start)
	return hit == nil or hit.Instance:IsDescendantOf(target)
end

-- The ground under a point (or the point itself when there is none within 60 studs).
function World.floor(at: Vector3, up: number?): Vector3
	local hit = World.ray(at + Vector3.new(0, up or 4, 0), Vector3.new(0, -60, 0))
	return if hit then hit.Position else at
end

function World.add(
	owner: Model,
	kind: string,
	name: string,
	tag: string,
	at: Vector3,
	radius: number,
	time: number
): Thing
	local thing: Thing = {
		id = World.id(),
		owner = owner,
		kind = kind,
		name = name,
		tag = tag,
		at = at,
		radius = radius,
		born = os.clock(),
		ends = os.clock() + time,
		alive = true,
		data = {},
		onStop = {},
	}
	local mine, oldest = 0, nil :: Thing?
	for _, other in World.things do
		if other.owner == owner then
			mine += 1
			if not oldest or other.born < oldest.born then
				oldest = other
			end
		end
	end
	World.things[thing.id] = thing
	if oldest and mine >= World.PER_CASTER then
		World.stop(oldest)
	end
	return thing
end

-- Ends a thing. `look` "end" fades it (default); another name plays that look where it stood.
function World.stop(thing: Thing, look: string?)
	if not thing.alive then
		return
	end
	thing.alive = false
	World.things[thing.id] = nil
	World.tell(thing.owner, thing.name, "end", thing.id, { at = thing.at, how = look })
	for _, fn in thing.onStop do
		task.spawn(fn, thing)
	end
	if thing.model then
		thing.model:Destroy()
	end
end

-- Things with this tag (nil: any), nearest first. `owner` nil: anyone's.
function World.find(tag: string?, at: Vector3?, radius: number?, owner: Model?): { Thing }
	local list = {}
	for _, thing in World.things do
		if
			(not tag or thing.tag == tag)
			and (not owner or thing.owner == owner)
			and (not at or (thing.at - at).Magnitude <= (radius or 40) + thing.radius)
		then
			table.insert(list, thing)
		end
	end
	if at then
		table.sort(list, function(a, b)
			return (a.at - at).Magnitude < (b.at - at).Magnitude
		end)
	else
		table.sort(list, function(a, b)
			return a.born < b.born
		end)
	end
	return list
end

-- Clears what a caster left behind (respawn, leaving, new loadout).
-- What ends that way does no damage: a trap must not go off because its owner swapped abilities.
World.clearing = nil :: Model?
function World.clear(owner: Model)
	local outer = World.clearing
	World.clearing = owner
	for _, thing in World.find(nil, nil, nil, owner) do
		World.stop(thing)
	end
	World.clearing = outer
end

return World
