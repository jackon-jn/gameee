--!strict
-- Runs the recipe-tree weapons' passives and the power that goes off every few hits (numbers: Shared.WeaponPowers).
-- Server.Systems.Combat calls `scale` before a blow's damage, `struck` after it, `count` once per blow that struck
-- anyone, and `ward` when the holder is hurt. Damage done here never sets off more passives. The hit count is the Tool
-- attribute `Charge`; the statuses on a target are its attribute `Statuses` ("Burn,Slow"). Combat.Cast tells clients
-- what to draw: "Burst" (at, direction x size) for the power, "Bolt" (at) for one strike of it, "Link" (from, to).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

export type Strike = (Model, Model, number, string, number, Vector3?, number?) -> ()

local Powers = {}

local WAVE_SPEED = 50 -- studs/s
local BOLT_GAP = 0.11 -- seconds between the strikes of a rain or a chain
local BOLT_RADIUS = 4
local PULL_TIME = 0.35 -- seconds of dragging before the crush
local PULL_SPEED = 45 -- the fastest drag, studs/s
local CUTS_BREAK = 0.9 -- seconds the cuts hang in the air until they all break
local TICK = 0.5 -- seconds between ticks of a burn, bleed or venom

type Effect = { ends: number, damage: number?, marks: number?, speed: number? }
local effects: { [Model]: { [string]: Effect } } = setmetatable({}, { __mode = "k" }) :: any

local function humanoidOf(model: Model): Humanoid?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function show(target: Model, on: { [string]: Effect })
	local names = {}
	for name in on do
		table.insert(names, name)
	end
	table.sort(names)
	target:SetAttribute("Statuses", if #names > 0 then table.concat(names, ",") else nil)
end

-- One loop per target while it has any effect: ticks the damage, ends what is over, gives the walk speed back.
local function run(target: Model, on: { [string]: Effect })
	while next(on) and target.Parent do
		task.wait(TICK)
		local humanoid = humanoidOf(target)
		local now, changed = os.clock(), false
		for name, effect in table.clone(on) do
			if humanoid and effect.damage then
				humanoid:TakeDamage(effect.damage)
			end
			if not humanoid or now >= effect.ends then
				on[name], changed = nil, true
				local body = target:FindFirstChildOfClass("Humanoid")
				if effect.speed and body then
					body.WalkSpeed = effect.speed
				end
			end
		end
		if changed then
			show(target, on)
		end
	end
	effects[target] = nil
end

local function put(target: Model, name: string, time: number): Effect
	local on = effects[target]
	local fresh = on == nil
	if not on then
		on = {}
		effects[target] = on
	end
	local effect: Effect = on[name] or { ends = 0 }
	effect.ends = os.clock() + time
	if not on[name] then
		on[name] = effect
		show(target, on)
	end
	if fresh then
		task.spawn(run, target, on)
	end
	return effect
end

local function heal(character: Model, amount: number)
	local humanoid = humanoidOf(character)
	if humanoid then
		humanoid.Health = math.min(humanoid.Health + amount, humanoid.MaxHealth)
	end
end

-- What this blow's damage is multiplied by on this target.
function Powers.scale(weapon: string, target: Model): number
	local humanoid = humanoidOf(target)
	if not humanoid then
		return 1
	end
	local on = effects[target]
	local marks = if on and on.Marked then on.Marked.marks or 0 else 0
	return (WeaponPowers.scale(weapon, math.random(), marks, humanoid.Health / math.max(humanoid.MaxHealth, 1)))
end

local EXTRA = -1 -- the step clients get for a passive's own hit; a burst sends 0, like a skill

-- The passives that follow a blow which did `damage` to `target`.
function Powers.struck(character: Model, target: Model, weapon: string, damage: number, strike: Strike)
	for _, p in WeaponPowers.DATA[weapon].passives do
		local share, time = p.share or 0, p.time or 0
		if p.kind == "dot" then
			-- a new hit replaces the damage left if it is stronger; burns do not add up
			local effect = put(target, p.status :: string, time)
			effect.damage = math.max(effect.damage or 0, damage * share * TICK / time)
		elseif p.kind == "slow" then
			local humanoid = humanoidOf(target)
			if humanoid and not game:GetService("Players"):GetPlayerFromCharacter(target) then
				local effect = put(target, p.status :: string, time)
				if not effect.speed then
					effect.speed = humanoid.WalkSpeed
					humanoid.WalkSpeed *= 1 - share
				end
			end
		elseif p.kind == "mark" then
			local effect = put(target, p.status :: string, time)
			effect.marks = math.min((effect.marks or 0) + 1, p.max or 1)
		elseif p.kind == "leech" then
			heal(character, damage * share)
		elseif p.kind == "echo" then
			task.delay(time, function()
				if target.Parent then
					strike(character, target, damage * share, weapon, EXTRA)
				end
			end)
		elseif p.kind == "chain" then
			local from, left = target:GetPivot().Position, p.count or 1
			for _, other in Weapons.inRadius(character, from, p.radius or 12, false) do
				if other ~= target and left > 0 then
					left -= 1
					Net.fireAll("Combat.Cast", character, "Link", from, other:GetPivot().Position)
					strike(character, other, damage * share, weapon, EXTRA)
				end
			end
		end
	end
end

-- The share of an enemy's damage that gets through to someone holding this weapon.
function Powers.ward(weapon: string): number
	local p = WeaponPowers.passive(weapon, "ward")
	return if p then 1 - (p.share or 0) else 1
end

-- Bursts ----------------------------------------------------------------------------------------------------------------
-- Each gets the wielder, its root, the weapon, its burst, the damage of one strike and `hit(target, away, push,
-- share of the damage)`.

type Hit = (Model, Vector3?, number?, number?) -> ()
type Run = (Model, BasePart, WeaponPowers.Burst, Hit) -> ()
local BURSTS: { [string]: Run } = {}

local function ringAt(character: Model, center: Vector3, radius: number, hit: Hit, push: number)
	for _, target in Weapons.inRadius(character, center, radius, false) do
		hit(target, target:GetPivot().Position - center, push)
	end
end

function BURSTS.ring(character, root, burst, hit)
	ringAt(character, root.Position, burst.radius, hit, 40)
end

function BURSTS.wave(character, root, burst, hit)
	local start = root.CFrame
	local size = Vector3.new(burst.width or 8, 8, burst.radius)
	for _, target in Weapons.inBox(character, start * CFrame.new(0, 0, -burst.radius / 2), size, false) do
		local ahead = -start:PointToObjectSpace(target:GetPivot().Position).Z
		task.delay(math.max(ahead, 0) / WAVE_SPEED, hit, target, start.LookVector, 30)
	end
end

local function bolts(character: Model, root: BasePart, count: number, radius: number, hit: Hit)
	for i = 1, count do
		task.delay(BOLT_GAP * (i - 1), function()
			if not root.Parent then
				return
			end
			local near = Weapons.inRadius(character, root.Position, radius, false)
			local target = near[(i - 1) % math.max(#near, 1) + 1]
			local turn = math.rad(137.5 * i)
			local at = if target
				then target:GetPivot().Position
				else root.Position + Vector3.new(math.cos(turn), 0, math.sin(turn)) * radius * 0.6
			Net.fireAll("Combat.Cast", character, "Bolt", at, Vector3.new(0, i, 0))
			ringAt(character, at, BOLT_RADIUS, hit, 0)
		end)
	end
end

function BURSTS.rain(character, root, burst, hit)
	bolts(character, root, burst.count or 1, burst.radius, hit)
end

-- From foe to foe, each at most once, always the nearest one left.
function BURSTS.chain(character, root, burst, hit)
	task.spawn(function()
		local from, seen = root.Position, {}
		for _ = 1, burst.count or 1 do
			local best: Model?, nearest = nil, math.huge
			for _, target in Weapons.inRadius(character, from, burst.radius, false) do
				local distance = (target:GetPivot().Position - from).Magnitude
				if not seen[target] and distance < nearest then
					best, nearest = target, distance
				end
			end
			if not best then
				return
			end
			seen[best] = true
			local to = best:GetPivot().Position
			Net.fireAll("Combat.Cast", character, "Link", from, to)
			hit(best)
			from = to
			task.wait(BOLT_GAP)
		end
	end)
end

function BURSTS.pull(character, root, burst, hit)
	local center = root.Position + root.CFrame.LookVector * 4
	for _, target in Weapons.inRadius(character, root.Position, burst.radius, false) do
		local body = target:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") and not body.Anchored then
			local way = center - body.Position
			body.AssemblyLinearVelocity = way.Unit * math.min(way.Magnitude / PULL_TIME, PULL_SPEED)
		end
	end
	task.delay(PULL_TIME, ringAt, character, center, burst.radius, hit, 0)
end

function BURSTS.cuts(character, root, burst, hit)
	bolts(character, root, 3, burst.radius, function(target)
		hit(target, nil, nil, 0.25)
	end)
	task.delay(burst.land or CUTS_BREAK, function()
		if root.Parent then
			ringAt(character, root.Position, burst.radius, hit, 60)
		end
	end)
end

-- Everyone on a line ahead at once, a moment after the draw.
function BURSTS.line(character, root, burst, hit)
	local box = root.CFrame * CFrame.new(0, 0, -burst.radius / 2)
	task.delay(burst.land or 0, function()
		if root.Parent then
			for _, target in Weapons.inBox(character, box, Vector3.new(burst.width or 6, 8, burst.radius), false) do
				hit(target)
			end
		end
	end)
end

-- A flame that goes for the nearest foe but the one it just burned; a foe that is alone is burned again and again.
function BURSTS.hunt(character, root, burst, hit)
	task.spawn(function()
		local from, last = root.Position, nil :: Model?
		for _ = 1, burst.count or 1 do
			local best: Model?, nearest = nil, math.huge
			for _, target in Weapons.inRadius(character, from, burst.radius, false) do
				local distance = (target:GetPivot().Position - from).Magnitude + (if target == last then 1e3 else 0)
				if distance < nearest then
					best, nearest = target, distance
				end
			end
			if not best then
				return
			end
			local to = best:GetPivot().Position
			Net.fireAll("Combat.Cast", character, "Link", from, to)
			task.wait(WeaponPowers.HUNT_TIME)
			if not (character.Parent and best.Parent) then
				return
			end
			hit(best)
			from, last = to, best
		end
	end)
end

local FALL_SEEK = 24 -- studs a falling power looks for a foe; with none it falls just ahead

function BURSTS.fall(character, root, burst, hit)
	local at, nearest = root.Position + root.CFrame.LookVector * 9, math.huge
	for _, target in Weapons.inRadius(character, root.Position, FALL_SEEK, false) do
		local place = target:GetPivot().Position
		local distance = (place - root.Position).Magnitude
		if distance < nearest then
			at, nearest = place, distance
		end
	end
	Net.fireAll("Combat.Cast", character, "Bolt", at, Vector3.yAxis)
	task.delay(burst.land or 0, function()
		if root.Parent then
			ringAt(character, at, burst.radius, hit, 20)
		end
	end)
end

function BURSTS.back(character, root, burst, hit)
	local start = root.CFrame
	local size = Vector3.new(burst.width or 8, 8, burst.radius)
	local time = WeaponPowers.BACK_TIME
	for _, target in Weapons.inBox(character, start * CFrame.new(0, 0, -burst.radius / 2), size, false) do
		local ahead = -start:PointToObjectSpace(target:GetPivot().Position).Z
		local out = time * math.clamp(ahead / burst.radius, 0, 1)
		task.delay(out, hit, target, start.LookVector, 10)
		task.delay(2 * time - out, hit, target, -start.LookVector, 10)
	end
end

-- One blow struck something: counts it on the weapon and, on the last of the count, sets the power off.
function Powers.count(key: Instance, character: Model, weapon: string, strike: Strike)
	local before = key:GetAttribute("Charge")
	local count, goes = WeaponPowers.charge(weapon, if type(before) == "number" then before else 0)
	key:SetAttribute("Charge", count)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not goes or not (root and root:IsA("BasePart")) then
		return
	end
	local burst = WeaponPowers.DATA[weapon].burst
	local damage = WeaponPowers.burstDamage(weapon)
	Net.fireAll("Combat.Cast", character, "Burst", root.Position, root.CFrame.LookVector)
	if burst.heal then
		local humanoid = humanoidOf(character)
		heal(character, if humanoid then humanoid.MaxHealth * burst.heal else 0)
	end
	BURSTS[burst.kind](character, root, burst, function(target, away, push, share)
		if target.Parent then
			strike(character, target, damage * (share or 1), weapon, 0, away, push)
		end
	end)
end

return Powers
