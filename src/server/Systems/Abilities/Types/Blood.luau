--!strict
-- What each Blood ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Health that was paid or knocked loose floats as a ribbon (a thing with the tag "ribbon"); whoever touches it first
-- drinks it, friend or foe. Nothing here makes health: every healed point was paid or lost before.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Harm = require(script.Parent.Parent.Parent.Combat.Harm)

local Cast = require(script.Parent.Parent.Cast)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Blood: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local REACH = 3.4 -- how near a body must come to drink a ribbon
local MEMORY = 10 -- seconds that lost health can still be given back
local PATIENCE = 1.4 -- the body it came from cannot take it back at once

-- Health that was lost -------------------------------------------------------------------------------------------------------

type Wound = { at: number, n: number }

local wounds: { [Model]: { Wound } } = setmetatable({}, { __mode = "k" }) :: any

local function lose(model: Model, amount: number)
	local list: { Wound } = wounds[model] or {}
	wounds[model] = list
	while list[1] and list[1].at < os.clock() - MEMORY do
		table.remove(list, 1)
	end
	table.insert(list, { at = os.clock(), n = amount })
end

local function watch(model: Model)
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		local last = humanoid.Health
		humanoid.HealthChanged:Connect(function(now)
			if now < last - 0.01 then
				lose(model, last - now)
			end
			last = now
		end)
	end
end

local function join(player: Player)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
CollectionService:GetInstanceAddedSignal("Friend"):Connect(watch :: any)
for _, friend in CollectionService:GetTagged("Friend") do
	task.spawn(watch, friend :: any)
end

-- Gives back lost health, never more than what went in the last ten seconds. Returns what was healed.
local function restore(c: Cast, target: Model, amount: number, look: string?): number
	local list: { Wound } = wounds[target] or {}
	local room = 0
	for _, wound in list do
		if wound.at > os.clock() - MEMORY then
			room += wound.n
		end
	end
	local done = c:heal(target, math.min(amount, room), look or "")
	local left = done
	for _, wound in list do
		local used = math.min(wound.n, left)
		wound.n -= used
		left -= used
	end
	return done
end

local function pay(c: Cast, amount: number): number
	local paid = c:pay(amount)
	if paid > 0 then
		c:tell("paid", { target = c.caster, amount = paid })
	end
	return paid
end

local function wounded(model: Model): boolean
	local humanoid = World.living(model)
	return humanoid ~= nil and humanoid.Health < humanoid.MaxHealth - 0.5
end

-- Ribbons ---------------------------------------------------------------------------------------------------------------------

local shared: { [Model]: { guard: Model, ends: number } } = {} -- a friend, and who stands in for them

-- Hearts that beat as one split what either drinks.
local function partner(model: Model): Model?
	for friend, bond in shared do
		if bond.ends > os.clock() and (friend == model or bond.guard == model) then
			return if friend == model then bond.guard else friend
		end
	end
	return nil
end

local function drink(c: Cast, who: Model, from: Vector3, amount: number)
	local other = partner(who)
	local bodies = { who }
	if other then
		table.insert(bodies, other)
	end
	for _, body in bodies do
		c:tell("drink", { target = body, from = from, amount = amount })
		c:heal(body, if other then amount / 2 else amount, "")
	end
end

-- Monsters do not know how to drink; other fighters do.
local function drinkers(c: Cast, at: Vector3): { Model }
	local list = {}
	for _, body in World.around(c.caster, at, REACH, "all") do
		if
			not body:HasTag("Summon")
			and wounded(body)
			and (World.ally(c.caster, body) or Players:GetPlayerFromCharacter(body))
		then
			table.insert(list, body)
		end
	end
	return list
end

-- Loose health: floats where it lies until somebody touches it.
local function spill(c: Cast, at: Vector3, amount: number, source: Model?, time: number?): Cast.Thing?
	if amount < 1 then
		return nil
	end
	local spot = World.floor(at) + UP * 2.4
	local ribbon = World.add(c.caster, c.kind, c.name, "ribbon", spot, 1.5, time or 5)
	ribbon.data.amount = amount
	c:tell("ribbon", {
		base = "zone",
		thing = ribbon.id,
		at = spot,
		from = if source then c:at(source) else at,
		amount = amount,
		radius = 1.5,
		time = time or 5,
	})
	task.spawn(function()
		task.wait(0.45)
		while ribbon.alive and ribbon.ends > os.clock() and c.root.Parent do
			for _, body in drinkers(c, spot) do
				if body ~= source or os.clock() - ribbon.born > PATIENCE then
					World.stop(ribbon, "go")
					drink(c, body, spot, amount)
					return
				end
			end
			task.wait(0.12)
		end
		World.stop(ribbon)
	end)
	return ribbon
end

-- Takes a ribbon out of the world and returns what it held.
local function swallow(ribbon: Cast.Thing): number
	World.stop(ribbon, "go")
	return ribbon.data.amount :: number
end

-- Next to a body, on the side of whoever struck it, so it does not float inside the body.
local function beside(c: Cast, target: Model): Vector3
	local way = (c.root.Position - c:at(target)) * FLAT
	local toward = if way.Magnitude > 0.1 then way.Unit else -c:flat()
	return c:at(target) + toward * 4.5 + toward:Cross(UP) * (math.random() * 6 - 3)
end

-- The rule of the type: every layer of Ebb on a body makes the next hit shake loose a bigger ribbon.
local owed: { [Model]: { c: Cast, most: number } } = {}
local shaken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

Cast.rules.Blood = function(c, target, damage)
	local layers = c:layers(target)
	owed[target] = nil
	if layers > 0 and (shaken[target] or 0) < os.clock() then
		owed[target] = { c = c, most = 2 + 2 * layers }
	end
	return damage
end

Harm.onDealt(function(_, target, damage, kind)
	local debt = owed[target]
	if debt and kind == "ability" then
		owed[target] = nil
		shaken[target] = os.clock() + 1.2
		spill(debt.c, beside(debt.c, target), math.min(damage * 0.5, debt.most), target)
	end
end)

-- Marks that change damage --------------------------------------------------------------------------------------------------

local roses: { [Model]: number } = {} -- Rose Armour: until when
local bronze: { [Model]: () -> () } = {} -- Bronze Vein: what ends it
local promises: { [Model]: { foe: Model, ends: number } } = {}
local PROMISE = 1.2

local function behind(target: Model, attacker: Model?): boolean
	local root, other = World.root(target), World.root(attacker)
	if not (root and other) then
		return false
	end
	local way = (other.Position - root.Position) * FLAT
	return way.Magnitude > 0.1 and root.CFrame.LookVector:Dot(way.Unit) < -0.45
end

Harm.filter(function(attacker, target, damage)
	if (roses[target] or 0) > os.clock() then
		damage *= if behind(target, attacker) then 1.3 else 0.5
	end
	local heel = bronze[target]
	if heel then
		if behind(target, attacker) then
			damage *= 2
			task.spawn(heel)
		else
			damage *= 0.45
		end
	end
	local promise = attacker and promises[attacker]
	if promise and promise.foe == target and promise.ends > os.clock() then
		damage *= PROMISE
	end
	local bond = shared[target]
	local guard = if bond and bond.ends > os.clock() then World.living(bond.guard) else nil
	if bond and guard and guard.Health > damage / 2 + 1 then
		damage /= 2
		guard:TakeDamage(damage)
	end
	return damage
end)

-- 1-7 -----------------------------------------------------------------------------------------------------------------------------

-- The price rides in the spear: a hit knocks it loose together with the foe's own health, a miss leaves it lying.
Blood["Pulse Lance"] = function(c)
	local paid = pay(c, 5)
	c:shot({
		speed = 135,
		radius = 1.5,
		damage = 28,
		push = 24,
		look = "lance",
		onHit = function(target: Model)
			spill(c, beside(c, target), paid + 5, target, 4)
		end,
		onEnd = function(at: Vector3, _: Cast.Shot, target: Model?)
			if not target then
				spill(c, at, paid, nil, 4)
			end
		end,
	})
end

-- A slow ribbon for a friend. Any fighter who steps into it drinks it instead. Without a friend it lies where you aim.
Blood["Gift Ribbon"] = function(c)
	local paid = pay(c, 15)
	local friend = c:friend(50)
	if friend == c.caster then
		spill(c, c:spot(20), paid, c.caster, 6)
		return
	end
	local shot = c:shot({
		dir = (c:at(friend) - c.root.Position).Unit + UP * 0.25,
		speed = 26,
		range = 110,
		radius = 1.8,
		home = friend,
		turn = 3,
		through = 20,
		layers = 0,
		look = "gift",
		onHit = function(target: Model, gift: Cast.Shot)
			if Players:GetPlayerFromCharacter(target) and wounded(target) then
				gift.alive = false
				drink(c, target, gift.at, paid)
				c:tell("shotEnd", { at = gift.at, shot = gift.id, of = "gift" })
			end
		end,
	})
	c:every(0.05, 110, function()
		if not shot.alive then
			return false
		elseif (c:at(friend) - shot.at).Magnitude < 3.5 then
			shot.alive = false
			c:tell("shotEnd", { at = shot.at, shot = shot.id, of = "gift", target = friend })
			local given = 0
			c:every(0.5, 4, function(i)
				given += restore(c, friend, 5, if i == 1 then "heal" else "")
				-- What the friend had no wound for lies at their feet.
				if i == 4 then
					spill(c, c:at(friend) + c:flat() * 3, paid - given, nil, 5)
				end
				return nil
			end)
			return false
		end
		return nil
	end)
end

-- The loose ribbon nearest to where you look, or nil.
local function nearestRibbon(c: Cast, at: Vector3, range: number): Cast.Thing?
	local best, score = nil :: Cast.Thing?, math.huge
	for _, ribbon in c:find("ribbon", c.root.Position, range) do
		local gap = (ribbon.at - at).Magnitude
		if gap < score then
			best, score = ribbon, gap
		end
	end
	return best
end

Blood["Homeward Rush"] = function(c)
	local ribbon = nearestRibbon(c, c.aim, 25)
	if not ribbon then
		c:tell("nothing", { target = c.caster })
		c:cooldown(1)
		return
	end
	c:tell("line", { from = c.caster, to = ribbon.at, time = 0.3 })
	c:face(ribbon.at)
	c:wait(0.3)
	local move = (ribbon.at - c.root.Position) * FLAT
	local far = math.clamp(move.Magnitude, 4, 28)
	c:dash({
		dir = if move.Magnitude > 0.1 then move.Unit else c:flat(),
		distance = far,
		time = far / 95,
		ghost = true,
		radius = 4,
		damage = 14,
		look = "rush",
	})
	if ribbon.alive then
		drink(c, c.caster, ribbon.at, swallow(ribbon))
	end
end

-- Hearts within forty studs answer; the caster only creeps while listening.
Blood["Listening Palm"] = function(c)
	local known: { [Model]: boolean } = {}
	Status.speed(c.caster, c.name, 0.5, 4)
	c:tell("listen", { thing = World.id(), target = c.caster, at = c:floor(c.root.Position), radius = 40, time = 4 })
	c:every(0.8, 5, function()
		for i, target in c:enemies(c.root.Position, 40) do
			if i > 8 then
				break
			end
			local humanoid = World.living(target)
			local hurt = if humanoid then 1 - humanoid.Health / humanoid.MaxHealth else 0
			c:tell("heard", { target = target, power = hurt, time = 0.8, first = not known[target] })
			if not known[target] then
				known[target] = true
				c:reveal(target)
				c:add(target, 1)
			end
		end
		return nil
	end)
end

Blood["Red Leash"] = function(c)
	local target = c:target(34)
	if not target then
		c:tell("reach", { to = c.root.Position + c:dir() * 28 })
		return
	end
	if c:hit(target, 8, { look = "snare" }) <= 0 then
		return
	end
	c:pull(target, c.root.Position + c:flat() * 6, 28, 0.2)
	local last = (c:at(target) - c.root.Position).Magnitude
	local link: Cast.Thing
	link = c:link({
		a = c.caster,
		b = target,
		time = 4,
		length = 48,
		every = 0.25,
		look = "leash",
		onTick = function()
			local move = c:at(target) - c.root.Position
			if c:unseen(target) then
				c:stop(link, "break")
			elseif move.Magnitude > last + 0.4 then
				Status.speed(target, c.name, 0.6, 0.5, c.caster)
				local done = c:hit(target, 2.5, { layers = 0, look = "" })
				if done > 0 then
					c:heal(c.caster, done, "")
					c:tell("drip", { from = target, target = c.caster })
				end
			end
			last = move.Magnitude
		end,
	})
end

-- Petals of your own health. When they fall, what they were made of lies at your feet.
Blood["Rose Armour"] = function(c)
	local paid = pay(c, 10)
	roses[c.caster] = os.clock() + 6
	c:buff({
		time = 6,
		look = "rose",
		onEnd = function()
			roses[c.caster] = nil
			if c:alive() then
				spill(c, c:front(-3), paid, c.caster, 4)
			end
		end,
	})
end

Blood["Seed Vial"] = function(c)
	local held = pay(c, 15)
	local at = c:floor(c:front(3.5))
	local spent = false
	local seed: Cast.Thing
	seed = c:trap({
		at = at,
		radius = 4,
		time = 20,
		arm = 0.5,
		look = "seed",
		onTrigger = function()
			spent = true
			c:burst({ at = at + UP * 2, radius = 6, damage = 10, layers = 2, slow = 0.7, look = "bloom" })
			spill(c, at, held, nil, 5)
		end,
	})
	seed.onShot = function(shot: any, thing: any)
		if World.hostile(shot.caster, c.caster) then
			World.stop(thing, "break")
		end
	end
	-- Broken from range, or withered: the health is still somebody's.
	table.insert(seed.onStop, function()
		c:after(0.05, function()
			if not spent then
				spill(c, at, held, nil, 5)
			end
		end)
	end)
	c:every(0.2, 100, function()
		if not seed.alive then
			return false
		end
		for _, friend in c:allies(at, 3.6) do
			if friend ~= c.caster and wounded(friend) then
				spent = true
				World.stop(seed, "bloom")
				drink(c, friend, at + UP, held)
				return false
			end
		end
		return nil
	end)
end

-- 8-14 ---------------------------------------------------------------------------------------------------------------------------

-- Pour while the key is held; for six seconds everyone inside drinks it back, a quarter better, but only what they lost.
Blood["Donor Spring"] = function(c)
	local at = c:floor(c:front(7))
	local poured = pay(c, 10)
	c:tell("pour", { target = c.caster, to = at, time = 0.6 })
	while c.held and poured < 40 do
		c:wait(0.25)
		poured += pay(c, 2.5)
	end
	local left = poured * 1.25
	local spring: Cast.Thing
	local function sip(target: Model)
		local friend = World.ally(c.caster, target) or Players:GetPlayerFromCharacter(target) ~= nil
		if left > 0 and friend and not target:HasTag("Summon") then
			local done = restore(c, target, math.min(4, left), "")
			if done > 0 then
				left -= done
				c:tell("drip", { from = at + UP * 5, target = target })
				if left <= 0.5 then
					c:stop(spring)
				end
			end
		end
	end
	spring = c:zone({ at = at, radius = 8, time = 6, every = 0.5, look = "spring", onAlly = sip, onTick = sip })
end

-- The next slash drinks deep. If it touches nobody, the blade drinks from its owner.
Blood["Thirsting Blade"] = function(c)
	local fed = false
	local buff: Cast.Buff
	buff = c:buff({
		time = 5,
		look = "thirst",
		onHit = function(target: Model, _: number, kind: string)
			if not fed and kind == "weapon" then
				fed = true
				c:hit(target, 30, { layers = 2, push = 16, look = "bite" })
				buff.stop()
			end
		end,
		onEnd = function()
			if not fed and c:alive() then
				spill(c, c:front(4), pay(c, 15), c.caster, 4)
			end
		end,
	})
end

-- Half of the blow is caught on the first beat, the rest comes back on the ones after.
Blood["Second Beat"] = function(c)
	c:guard({
		time = 0.6,
		keep = 0.5,
		once = true,
		look = "ring",
		onBlock = function(_: Model?, damage: number)
			c:tell("beat", { target = c.caster, at = c.root.Position })
			for _, foe in c:enemies(c.root.Position, 7) do
				c:push(foe, (c:at(foe) - c.root.Position).Unit * 26 + UP * 6)
			end
			c:every(0.5, 6, function()
				restore(c, c.caster, damage / 12)
				return nil
			end)
		end,
	})
end

Blood["Shared Heart"] = function(c)
	local friend = c:friend(40)
	if friend == c.caster then
		c:tell("nothing", { target = c.caster })
		c:cooldown(1)
		return
	end
	local bond = { guard = c.caster, ends = os.clock() + 8 }
	shared[friend] = bond
	c:link({
		a = c.caster,
		b = friend,
		time = 8,
		length = 60,
		look = "braid",
		onEnd = function()
			if shared[friend] == bond then
				shared[friend] = nil
			end
		end,
	})
end

-- A round helper with your health in its belly: gathers ribbons, carries them to whoever is hurt most.
Blood["Little Drop"] = function(c)
	local belly = pay(c, 10)
	c:minion({
		at = c:front(4),
		time = 20,
		health = 25,
		speed = 17,
		size = 2.6,
		every = 0.15,
		look = "drop",
		act = function(minion: Cast.Thing)
			local ribbon = c:find("ribbon", minion.at, 20)[1]
			if ribbon and belly < 45 then
				minion.data.goal = ribbon.at
				if ((ribbon.at - minion.at) * FLAT).Magnitude < 3 then
					belly += swallow(ribbon)
					c:tell("gulp", { at = minion.at, amount = belly })
				end
				return
			end
			local neediest, worst = nil :: Model?, 0.97
			for _, friend in c:allies(minion.at, 40) do
				local humanoid = World.living(friend)
				local share = if humanoid then humanoid.Health / humanoid.MaxHealth else 1
				if share < worst and not friend:HasTag("Summon") then
					neediest, worst = friend, share
				end
			end
			if neediest and belly >= 5 then
				minion.data.goal = c:at(neediest)
				if ((c:at(neediest) - minion.at) * FLAT).Magnitude < 4.5 then
					drink(c, neediest, minion.at, belly)
					belly = 0
				end
			else
				minion.data.goal = nil
			end
		end,
		onEnd = function(minion: Cast.Thing)
			spill(c, minion.at, belly, nil, 5)
		end,
	})
end

Blood["Red Promise"] = function(c)
	local foe = c:target(45)
	if not foe then
		c:tell("nothing", { target = c.caster })
		c:cooldown(1)
		return
	end
	local ends = os.clock() + 10
	promises[c.caster] = { foe = foe, ends = ends }
	promises[foe] = { foe = c.caster, ends = ends }
	c:add(foe, 1)
	c:tell("tie", { from = c.caster, to = foe })
	local mine = c:buff({ time = 10, look = "promise" })
	local theirs = c:buff({ time = 10, target = foe, look = "promise" })
	c:every(0.1, 100, function()
		local lives = World.living(foe) ~= nil
		if lives and c:alive() then
			return nil
		end
		promises[c.caster], promises[foe] = nil, nil
		mine.stop()
		theirs.stop()
		-- The loser's last ribbons go to the winner.
		local winner = if lives then foe else c.caster
		c:tell("drink", { target = winner, from = c:at(if lives then c.caster else foe), amount = 25 })
		c:heal(winner, 25)
		return false
	end)
end

-- Low blades of ribbon round the body. Loose ribbons are drawn in and make the wheel wider; they fall out again after it.
Blood["Ribbon Mill"] = function(c)
	local swallowed = pay(c, 8)
	c:zone({
		host = c.caster,
		radius = 6.5,
		time = 3,
		every = 0.35,
		height = 3,
		damage = 4.5,
		tag = "mill",
		look = "mill",
		onBeat = function(zone: Cast.Thing)
			for _, ribbon in c:find("ribbon", zone.at, zone.radius + 5) do
				if ribbon.data.amount then
					swallowed += swallow(ribbon)
					zone.radius = math.min(zone.radius + 1, 11)
					c:tell("wider", { target = c.caster, from = ribbon.at, radius = zone.radius })
				end
			end
		end,
		onEnd = function()
			spill(c, c:front(5), swallowed, c.caster, 5)
		end,
	})
end

-- 15-20 --------------------------------------------------------------------------------------------------------------------------

local TRADE = 30

Blood["Fair Trade"] = function(c)
	c:guard({
		time = 0.8,
		keep = 1,
		once = true,
		look = "arms",
		onBlock = function(attacker: Model?)
			local mine = World.living(c.caster)
			local theirs = World.living(attacker)
			if not (attacker and mine and theirs) or not World.hostile(c.caster, attacker) then
				return
			end
			local gap = math.clamp(theirs.Health - mine.Health, -TRADE, TRADE)
			c:tell("trade", { from = attacker, to = c.caster, amount = gap })
			if gap > 0 then
				-- Never through Cast.hit: this is a swap, not a blow, and must not shake ribbons loose as well.
				local took = math.min(gap, theirs.Health - 1)
				theirs.Health -= took
				c:heal(c.caster, took, "")
			else
				local gave = c:pay(-gap)
				c:heal(attacker, gave, "")
			end
			c:add(attacker, 1)
			c:cooldown(60)
		end,
	})
end

Blood["Red Overdrive"] = function(c)
	local beat = 0
	c:buff({
		time = 10,
		speed = 1.35,
		power = 1.2,
		every = 0.5,
		look = "overdrive",
		onTick = function()
			beat += 1
			if beat % 2 == 0 then
				spill(c, c.root.Position - c:flat() * 2, pay(c, 3), c.caster, 3.5)
			end
		end,
		onHit = function(target: Model)
			if restore(c, c.caster, 4) > 0 then
				c:tell("drip", { from = target, target = c.caster })
			end
		end,
	})
end

local fed: { [Model]: boolean } = {} -- who already carries a golden apple

Blood["Golden Apple"] = function(c)
	local paid = pay(c, 30)
	local friend = c:friend(45)
	local from = c.root.Position + UP * 1.5 + c:flat() * 2
	local apple = World.add(c.caster, c.kind, c.name, "apple", from, 1.6, 2)
	c:tell("apple", { base = "zone", thing = apple.id, from = from, at = from, to = friend, time = 1, radius = 1.6 })
	apple.onShot = function(shot: any)
		if World.hostile(shot.caster, c.caster) then
			World.stop(apple, "break")
			for i = 1, 3 do
				local a = i * math.pi * 2 / 3
				spill(c, apple.at + Vector3.new(math.cos(a), 0, math.sin(a)) * 4, paid / 3, nil, 6)
			end
		end
	end
	c:every(0.05, 21, function(i)
		local k = (i - 1) / 20
		if not apple.alive then
			return false
		end
		apple.at = from:Lerp(c:at(friend), k) + UP * 5 * math.sin(k * math.pi)
		return nil
	end)
	c:wait(1.02)
	local humanoid = World.living(friend)
	if not apple.alive then
		return
	end
	World.stop(apple, "go")
	if not humanoid then
		spill(c, apple.at, paid, nil, 6)
		return
	end
	if fed[friend] then
		c:heal(friend, 20)
		return
	end
	fed[friend] = true
	humanoid.MaxHealth += 20
	c:heal(friend, 20)
	c:buff({
		target = friend,
		time = 15,
		every = 0.5,
		look = "golden",
		-- There is no quicker cooldown in the engine; more mana means more casts, which plays the same.
		onTick = function()
			c:mana(3, friend)
		end,
		onEnd = function()
			fed[friend] = nil
			if humanoid.Parent then
				humanoid.MaxHealth -= 20
				humanoid.Health = math.min(humanoid.Health, humanoid.MaxHealth)
			end
		end,
	})
end

-- Every loose ribbon near you stands up as a weak copy of yourself.
Blood["Every Drop Rises"] = function(c)
	local ribbons = c:find("ribbon", c.root.Position, 25)
	if #ribbons == 0 then
		c:tell("nothing", { target = c.caster })
		c:cooldown(1)
		return
	end
	for i = 1, math.min(5, #ribbons) do
		local at = ribbons[i].at
		swallow(ribbons[i])
		c:minion({
			at = at,
			time = 8,
			health = 1,
			speed = 19,
			size = 3,
			every = 1.1,
			goal = "enemy",
			look = "double",
			act = function(minion: Cast.Thing, target: Model?)
				if target and World.gap(target, minion.at) < 4.5 then
					c:tell("cut", { at = minion.at, to = target })
					c:hit(target, 5, { look = "hit" }, minion.at)
				end
			end,
		})
	end
end

-- Bronze from head to foot, with one soft vein down the back. A blow from behind finds the heel.
Blood["Bronze Vein"] = function(c)
	local buff: Cast.Buff
	local last = c.root.Position
	bronze[c.caster] = function()
		c:tell("heel", { target = c.caster })
		buff.stop()
	end
	c.caster:ScaleTo(1.25)
	c:burst({ at = c:floor(c.root.Position), radius = 8, damage = 14, push = 18, look = "stomp" })
	buff = c:buff({
		time = 12,
		speed = 0.9,
		every = 1,
		look = "bronze",
		onTick = function()
			local move = ((c.root.Position - last) * FLAT).Magnitude
			last = c.root.Position
			if move > 4 and c:grounded() then
				c:burst({ at = c:floor(last), radius = 6, damage = 7, push = 10, look = "stomp" })
			end
		end,
		onEnd = function()
			bronze[c.caster] = nil
			if c.caster.Parent then
				c.caster:ScaleTo(1)
			end
		end,
	})
end

local TIDE = { rise = 1.4, far = 42, speed = 30, half = 9 }

-- The sea rises for two seconds, then rolls. It carries every loose ribbon it meets to the friends in its way.
Blood["Great Tide"] = function(c)
	local dir = c:flat()
	local side = dir:Cross(UP)
	local from = c:floor(c.root.Position + dir * 5)
	c:tell("rise", { at = from, dir = dir, time = TIDE.rise, radius = TIDE.half, angle = TIDE.far })
	c:wait(TIDE.rise)
	c:tell("tide", { at = from, dir = dir, time = TIDE.far / TIDE.speed, radius = TIDE.half, angle = TIDE.far })
	local seen: { [Model]: boolean } = {}
	local carried, gone, front = 0, 0, from
	while gone < TIDE.far and c:alive() do
		gone += TIDE.speed * task.wait(0.05)
		front = c:floor(from + dir * gone)
		local function inside(at: Vector3): boolean
			local move = at - front
			return math.abs(move:Dot(side)) < TIDE.half and math.abs(move:Dot(dir)) < 4 and math.abs(move.Y) < 7
		end
		for _, ribbon in c:find("ribbon", front, TIDE.half + 4) do
			if inside(ribbon.at) then
				carried += swallow(ribbon)
			end
		end
		for _, target in c:enemies(front, TIDE.half + 5) do
			if not seen[target] and inside(c:at(target)) then
				seen[target] = true
				carried += math.min(
					8,
					c:hit(target, 32, { layers = 2, push = dir * 42, lift = 12, look = "wash" }) * 0.4
				)
			end
		end
		for _, friend in c:allies(front, TIDE.half + 5) do
			if not seen[friend] and friend ~= c.caster and wounded(friend) and inside(c:at(friend)) and carried > 0 then
				seen[friend] = true
				local share = math.min(25, carried)
				carried -= share
				drink(c, friend, front, share)
			end
		end
	end
	spill(c, front, math.min(carried, 40), nil, 5)
end

return Blood
