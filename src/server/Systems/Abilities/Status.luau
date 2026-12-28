--!strict
-- What magic leaves on a body: layers of each type's status (up to 5), slows, roots, stuns, silence and hiding.
-- Attribute `Layers` ("Fire=3,Ice=1") tells every client; `Stunned`, `Silenced`,
-- `Hidden` say what the body can not do or can not be seen doing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Harm = require(script.Parent.Parent.Combat.Harm)
local Pace = require(script.Parent.Parent.Combat.Pace)
local World = require(script.Parent.World)

type Layer = { n: number, ends: number, by: Model, since: number }
type Body = {
	layers: { [string]: Layer },
	timed: { [string]: number }, -- effect name to its end
	immune: number, -- no stun or root before this time
	quiet: number, -- no silence before this time
	bad: { [string]: boolean }, -- slows put here by somebody else; cleansing ends them
	poisoner: Model?,
}

local Status = {}

Status.TICK = 0.5
Status.onLayer = {} :: { [string]: (target: Model, by: Model, n: number) -> () } -- a type's own rule for a new layer

local bodies: { [Model]: Body } = {}

local function bodyOf(target: Model): Body
	local body = bodies[target]
	if not body then
		body = { layers = {}, timed = {}, immune = 0, quiet = 0, bad = {} }
		bodies[target] = body
	end
	return body
end

local function show(target: Model, body: Body)
	local names = {}
	for kind, layer in body.layers do
		table.insert(names, `{kind}={layer.n}`)
	end
	table.sort(names)
	target:SetAttribute("Layers", if #names > 0 then table.concat(names, ",") else nil)
end

-- How much each layer slows: Ice most, then plants, water, threads.
local SLOW = { Ice = 0.07, Nature = 0.05, Water = 0.03, Threads = 0.03, Earth = 0.02, Space = 0.02 }

local function pace(target: Model, body: Body)
	local share = 1
	for kind, layer in body.layers do
		share *= 1 - (SLOW[kind] or 0) * layer.n
	end
	Pace.set(target, "layers", if share < 1 then share else nil)
end

function Status.layers(target: Model, kind: string): number
	local body = bodies[target]
	local layer = body and body.layers[kind]
	return if layer and layer.ends > os.clock() then layer.n else 0
end

-- Every type on the target, with its layers.
function Status.all(target: Model): { [string]: number }
	local list = {}
	local body = bodies[target]
	if body then
		for kind, layer in body.layers do
			list[kind] = layer.n
		end
	end
	return list
end

-- Takes layers off (all of them by default) and returns how many went.
function Status.take(target: Model, kind: string, n: number?): number
	local body = bodies[target]
	local layer = body and body.layers[kind]
	if not (body and layer) then
		return 0
	end
	local gone = math.min(layer.n, n or layer.n)
	layer.n -= gone
	if layer.n <= 0 then
		body.layers[kind] = nil
	end
	show(target, body)
	pace(target, body)
	return gone
end

-- Adds layers of a type. Returns the layers now on the target.
function Status.add(target: Model, kind: string, by: Model, n: number?): number
	if not World.living(target) or target:GetAttribute("Proof") == kind then
		return 0
	end
	local body = bodyOf(target)
	local layer = body.layers[kind]
	if not layer then
		layer = { n = 0, ends = 0, by = by, since = os.clock() }
		body.layers[kind] = layer
	end
	layer.n = math.min(if kind == "Fire" then 1 else Abilities.LAYERS, layer.n + (n or 1)) -- fire has one size
	layer.ends = os.clock() + Abilities.LAYER_TIME
	layer.by = by
	show(target, body)
	pace(target, body)
	local count = layer.n
	local rule = Status.onLayer[kind]
	if rule then
		task.spawn(rule, target, by, count)
	end
	return count
end

local function timed(target: Model, name: string, time: number, attribute: string?, exact: boolean?)
	local body = bodyOf(target)
	body.timed[name] = if exact then os.clock() + time else math.max(body.timed[name] or 0, os.clock() + time)
	if attribute then
		target:SetAttribute(attribute, true)
	end
	task.delay(time + 0.02, function()
		if (body.timed[name] or 0) <= os.clock() then
			body.timed[name] = nil
			if attribute then
				target:SetAttribute(attribute, nil)
			end
			if attribute == "Stunned" or string.sub(name, 1, 5) == "pace:" then
				Pace.set(target, name)
			end
		end
	end)
end

-- How long the target has carried layers of this type without a break, in seconds.
function Status.age(target: Model, kind: string): number
	local body = bodies[target]
	local layer = body and body.layers[kind]
	return if layer and layer.ends > os.clock() then os.clock() - layer.since else 0
end

-- Who put the layer there.
function Status.by(target: Model, kind: string): Model?
	local body = bodies[target]
	local layer = body and body.layers[kind]
	return if layer then layer.by else nil
end

-- Cannot see: clients darken the screen, monsters lose their prey (attribute `Blinded`).
function Status.blind(target: Model, time: number)
	timed(target, "blind", time, "Blinded")
end

function Status.has(target: Model, name: string): boolean
	local body = bodies[target]
	return body ~= nil and (body.timed[name] or 0) > os.clock()
end

-- Remembers something about a body for a while; ask with Status.has. The cast engine itself reads "dry" (no mana comes
-- back) and "dear" (abilities cost twice the mana).
function Status.mark(target: Model, name: string, time: number)
	timed(target, name, time)
end

-- Slows or speeds up: share 0.6 = 40 % slower, 1.3 = 30 % faster. One share for each key; a new one replaces it.
-- `by`: who does it. A player slowed by somebody else keeps at least half the speed (roots, near 0, are not slows).
function Status.speed(target: Model, key: string, share: number, time: number, by: Model?)
	local name = `pace:{key}`
	local bad = by ~= nil and by ~= target and share < 1
	if bad and share > 0.05 and Players:GetPlayerFromCharacter(target) then
		share = math.max(share, 0.5)
	end
	bodyOf(target).bad[name] = if bad then true else nil :: any
	Pace.set(target, name, share)
	timed(target, name, time, nil, true)
end

-- Jump height, the same way: every key holds a share of the body's own height for a while (time 0 ends it).
type Leap = { own: number, shares: { [string]: { share: number, ends: number } } }
local leaps: { [Humanoid]: Leap } = setmetatable({}, { __mode = "k" }) :: any

local function settleJump(humanoid: Humanoid)
	local leap = leaps[humanoid]
	if not leap then
		return
	end
	local height, now = leap.own, os.clock()
	for key, entry in leap.shares do
		if entry.ends <= now then
			leap.shares[key] = nil
		else
			height *= entry.share
		end
	end
	humanoid.JumpHeight = height
	if not next(leap.shares) then
		leaps[humanoid] = nil
	end
end

function Status.jump(target: Model, key: string, share: number, time: number)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local leap: Leap = leaps[humanoid] or { own = humanoid.JumpHeight, shares = {} }
	leaps[humanoid] = leap
	leap.shares[key] = { share = share, ends = os.clock() + time }
	settleJump(humanoid)
	if time > 0 then
		task.delay(time + 0.02, settleJump, humanoid)
	end
end

-- Ends a slow or a boost early.
function Status.unspeed(target: Model, key: string)
	local body = bodies[target]
	if body then
		body.timed[`pace:{key}`] = nil :: any
	end
	Pace.set(target, `pace:{key}`)
end

local function firm(target: Model, body: Body, time: number, whole: boolean?): number
	-- Players: at most 1.2 s, and 3 s without another one after it.
	if body.immune > os.clock() and not whole then
		return 0
	end
	local person = Players:GetPlayerFromCharacter(target) ~= nil
	local length = if person then math.min(time, if whole then time else 1.2) else time
	body.immune = os.clock() + length + (if person then 3 else 0.5)
	return length
end

-- Feet stuck; can still turn, hit and cast.
function Status.root(target: Model, time: number): boolean
	local length = firm(target, bodyOf(target), time)
	if length > 0 then
		Status.speed(target, "root", 0, length)
		bodyOf(target).bad["pace:root"] = true
	end
	return length > 0
end

-- Can do nothing at all. `whole`: for something that carries the body (the Sandstorm): a player is held for all of `time`
-- too, whatever stunned it before.
function Status.stun(target: Model, time: number, whole: boolean?): boolean
	local length = firm(target, bodyOf(target), time, whole)
	if length > 0 then
		Pace.set(target, "stun", 0)
		timed(target, "stun", length, "Stunned")
	end
	return length > 0
end

-- Can not cast. Players: at most 2 s, and 3 s without another one after it.
function Status.silence(target: Model, time: number)
	local body = bodyOf(target)
	if Players:GetPlayerFromCharacter(target) then
		if body.quiet > os.clock() then
			return
		end
		time = math.min(time, 2)
		body.quiet = os.clock() + time + 3
	end
	timed(target, "silence", time, "Silenced")
end

function Status.unsilence(target: Model)
	local body = bodies[target]
	if body then
		body.timed["silence"] = nil :: any
	end
	target:SetAttribute("Silenced", nil)
end

-- Takes off everything bad: layers, poison, silence, stun, roots and the slows of others. Own boosts stay.
function Status.cleanse(target: Model)
	local body = bodies[target]
	if not body then
		return
	end
	table.clear(body.layers)
	show(target, body)
	pace(target, body)
	for _, name in { "poisoned", "silence", "stun" } do
		body.timed[name] = nil :: any
	end
	target:SetAttribute("Silenced", nil)
	target:SetAttribute("Stunned", nil)
	Pace.set(target, "stun")
	for name in body.bad do
		body.timed[name] = nil :: any
		Pace.set(target, name)
	end
	table.clear(body.bad)
end

-- Hard to see: clients fade the body, monsters and aiming help lose it. Striking ends it.
function Status.hide(target: Model, time: number)
	timed(target, "hide", time, "Hidden")
end

function Status.reveal(target: Model)
	local body = bodies[target]
	if body then
		body.timed["hide"] = nil :: any
	end
	target:SetAttribute("Hidden", nil)
end

-- What one "blow" of an ability takes from this body.
function Status.blow(target: Model): number
	return Abilities.BLOW * (if Harm.isPlayer(target) then 1 else Abilities.MONSTER)
end

local function tick(target: Model, body: Body)
	local now = os.clock()
	local changed = false
	for kind, layer in body.layers do
		if layer.ends <= now then
			body.layers[kind] = nil
			changed = true
			if kind == "Time" then -- the debt is paid at once
				World.tell(layer.by, "Time", "debt", 0, { target = target, amount = layer.n })
				Harm.deal(layer.by, target, 6 * layer.n, "ability")
			end
		elseif kind == "Fire" then
			Harm.deal(layer.by, target, Status.blow(target) / 2 * Status.TICK, "tick") -- half a blow each second
		end
	end
	if Status.has(target, "poisoned") then
		Harm.deal(body.poisoner, target, 2, "tick")
	end
	if changed then
		show(target, body)
		pace(target, body)
	end
end

-- Every layer of these makes the target take a little more from everybody.
local SOFT: { [string]: number } = { Metal = 0.03, Light = 0.02 }

function Status.start()
	-- Time is paid 3 s after the last hit, the others fade after LAYER_TIME.
	Status.onLayer.Time = function(target)
		bodyOf(target).layers.Time.ends = os.clock() + 3
	end
	Status.onLayer.Ice = function(target, by, n)
		if n >= Abilities.LAYERS then
			Status.take(target, "Ice")
			if Status.stun(target, 1) then
				World.tell(by, "Ice", "frozen", 0, { target = target, time = 1 })
			end
		end
	end
	Status.onLayer.Poison = function(target, by, n)
		if n >= Abilities.LAYERS then
			World.tell(by, "Poison", "poisoned", 0, { target = target, time = 8 })
			bodyOf(target).poisoner = by
			timed(target, "poisoned", 8)
			Status.take(target, "Poison", 4)
		end
	end
	Status.onLayer.Lightning = function(target, by, n)
		if n >= Abilities.LAYERS then
			Status.take(target, "Lightning")
			local root = World.root(target)
			local near: { Model } = if root then World.around(by, root.Position, 22) else {}
			for _, other in near do
				if other ~= target then
					World.tell(by, "Lightning", "jump", 0, { from = target, target = other })
					Harm.deal(by, other, 14, "ability")
					break
				end
			end
			Harm.deal(by, target, 8, "ability")
		end
	end
	Harm.filter(function(_, target, damage)
		local body = bodies[target]
		if body then
			for kind, share in SOFT do
				local layer = body.layers[kind]
				damage *= 1 + (if layer then share * layer.n else 0)
			end
		end
		return damage
	end)
	Harm.onDealt(function(attacker, target, _, kind)
		if attacker and kind ~= "tick" and attacker:GetAttribute("Hidden") then
			Status.reveal(attacker)
		end
		if kind ~= "tick" and target:GetAttribute("Hidden") then
			Status.reveal(target)
		end
		local layer = if kind ~= "tick" and bodies[target] then bodies[target].layers.Fire else nil
		if layer then -- every blow by anyone keeps a fire alive
			layer.ends = os.clock() + Abilities.LAYER_TIME
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Status.TICK)
			for target, body in bodies do
				if not target.Parent or not World.living(target) then
					bodies[target] = nil
					target:SetAttribute("Layers", nil)
					Pace.set(target, "layers")
				else
					local ok, err = pcall(tick :: any, target, body)
					if not ok then
						warn(`[Abilities] status: {err}`)
					end
				end
			end
		end
	end)
end

return Status
