--!strict
-- Fire abilities that reach out: burst mage, battle mage, shooter, controller, support, trickster and summoner.
-- Damage counts in weapon blows. Simple prototype of `references/fire-v12.md` in the skill ability-design.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Parent.Cast)
local Kit = require(script.Parent.Kit)
local Status = require(script.Parent.Parent.Parent.Status)
local World = require(script.Parent.Parent.Parent.World)

type Cast = Cast.Cast

local UP, FLAT = Kit.UP, Kit.FLAT
local blow = Kit.blow
local Fire: { [string]: (c: Cast) -> () } = {}

-- Burst mage ----------------------------------------------------------------------------------------------------------

-- A fireball: as big as a head in the hand, as big as a house after 100 studs.
Fire["Flicked Sun"] = function(c)
	c:tell("wind", { time = 0.4 })
	c:wait(0.4)
	if not c:alive() then
		return
	end
	local start = c:hand()
	local burst = false
	local function land(at: Vector3)
		if burst then
			return
		end
		burst = true
		local far = math.clamp((at - start).Magnitude / 100, 0, 1)
		local radius = 12 + 16 * far
		c:tell("sunburst", { at = at, radius = radius })
		for _, enemy in c:enemies(at, radius) do
			blow(c, enemy, 4 + 3 * far, true, at, "lit", 20)
		end
		Kit.scorch(c, c:floor(at), radius, 7)
	end
	c:shot({
		from = start,
		dir = (c:spot(130) + UP * 2 - start).Unit,
		speed = 130,
		range = 130,
		radius = 3,
		look = "sun",
		onHit = function(target)
			land(c:at(target))
		end,
		onEnd = land,
	})
end

-- A breath, then a huge flame for 2 s wherever you look.
Fire["Breathe Out"] = function(c)
	c:tell("inhale", { time = 0.35 })
	c:wait(0.35)
	local beat = 0
	Kit.loop(c, 2, 0.25, function()
		beat += 1
		local from = c.root.Position
		local dir = c:flat()
		c:tell("breath", { dir = dir, range = 60, time = 0.3 })
		for _, enemy in c:enemies(from + dir * 30, 40) do
			local out = (c:at(enemy) - from) * FLAT
			local along = out:Dot(dir)
			if along > -2 and along < 62 and (out - dir * along).Magnitude < 5 + 15 * math.max(0, along) / 60 then
				blow(c, enemy, 0.75, true, nil, if beat % 2 == 1 then "lit" else "")
			end
		end
		if beat % 2 == 1 then
			for i, along in { 16, 34, 52 } do
				Kit.scorch(c, c:floor(from + dir * along), 4 + i * 4, 7)
			end
		end
	end)
end

-- A wave of fire from your feet: it grows as it runs, and its whole track burns.
Fire["Running Fire"] = function(c)
	c:wait(0.15)
	local from, dir = c.root.Position, c:flat()
	local side = dir:Cross(UP)
	c:tell("wave", { at = c:floor(from), dir = dir, range = 100, time = 1.6 })
	local met: { [Model]: boolean } = {}
	local patches = { 10, 30, 56, 86 }
	Kit.loop(c, 1.75, 0, function(gone)
		local front = math.min(100, gone / 1.6 * 100)
		local share = front / 100
		for _, enemy in c:enemies(from + dir * front, 20 + 35 * share) do
			local out = c:at(enemy) - from
			local along = out:Dot(dir)
			if not met[enemy] and along > -3 and along < front + 3 and math.abs(out:Dot(side)) < 15 + 35 * share then
				met[enemy] = true
				blow(c, enemy, 3 + 3 * share, true, nil, "lit", 25)
			end
		end
		if patches[1] and front >= patches[1] then
			local at = table.remove(patches, 1) :: number
			Kit.scorch(c, c:floor(from + dir * at), 13 + at * 0.3, 7)
		end
		return gone >= 1.7
	end)
end

-- All ground that you set on fire stands up at once.
Fire["Lift the Field"] = function(c)
	local spots = Kit.patches(c.caster)
	table.insert(spots, { at = c:floor(c:spot(100)), radius = 20, ends = 0 })
	c:tell("glow", { spots = spots, time = 0.7 })
	c:wait(0.7)
	if not c:alive() then
		return
	end
	Kit.lift(c, c.root.Position, 400)
	c:tell("towers", { spots = spots })
	local met: { [Model]: boolean } = {}
	for _, spot in spots do
		for _, enemy in c:enemies(spot.at + UP * 3, spot.radius + 2) do
			if not met[enemy] then
				met[enemy] = true
				blow(c, enemy, 8)
				if not Kit.isBig(enemy) then
					c:push(enemy, UP * 60, 0.25)
				end
			end
		end
	end
end

-- Battle mage ---------------------------------------------------------------------------------------------------------

-- Two streams of flame from your hands, and you whirl around twice.
Fire["Fire Dance"] = function(c)
	local time, reach = 1.2, 40
	local look = c:flat()
	local first = math.atan2(look.Z, look.X)
	c:tell("dance", { time = time, radius = reach, first = first })
	local passed: { [Model]: number } = {}
	Kit.loop(c, time + 0.1, 0, function(gone)
		local turned = math.min(1, gone / time) * math.pi * 4
		for _, enemy in c:enemies(c.root.Position, reach) do
			local out = c:at(enemy) - c.root.Position
			local ahead = (math.atan2(out.Z, out.X) - first) % math.pi
			local passes = math.min(4, math.floor((turned - ahead) / math.pi) + 1)
			if passes > (passed[enemy] or 0) then
				passed[enemy] = passes
				blow(c, enemy, 1.5, true, nil, "lit", 6)
			end
		end
		return gone >= time
	end)
end

-- Both hands into the ground: the fire gets away from you in every direction and jumps up everybody it finds.
Fire["It Got Away"] = function(c)
	c:wait(0.2)
	local at = c:floor(c.root.Position)
	c:tell("tongues", { at = at, radius = 45, time = 0.6 })
	Kit.scorch(c, at, 12, 5)
	local met: { [Model]: boolean } = {}
	local outer = false
	Kit.loop(c, 0.75, 0, function(gone)
		local front = math.min(45, gone / 0.6 * 45)
		for _, enemy in c:enemies(at, front) do
			if not met[enemy] then
				met[enemy] = true
				blow(c, enemy, 3, true, nil, "climb")
				c:after(0.3, function()
					blow(c, enemy, 3)
				end)
			end
		end
		if front > 26 and not outer then
			outer = true
			for i = 1, 6 do
				local way = CFrame.Angles(0, i * math.pi / 3, 0).LookVector
				Kit.scorch(c, c:floor(at + UP * 3 + way * 27), 12, 5)
			end
		end
		return gone >= 0.7
	end)
end

-- For 5 s every step you take bursts open.
Fire["Every Step Burns"] = function(c)
	c:buff({ time = 5, speed = 1.33, look = "" })
	local fresh = Kit.pace(0.5)
	local last: Vector3? = nil
	Kit.loop(c, 5, 0.05, function()
		local at = c.root.Position
		if last and ((at - last) * FLAT).Magnitude < 8 then
			return
		end
		last = at
		local floor = c:floor(at)
		c:tell("step", { at = floor, radius = 13 })
		for _, enemy in c:enemies(at, 13) do
			if fresh(enemy) then
				blow(c, enemy, 1.2, true, nil, "lit", 8)
			end
		end
		Kit.scorch(c, floor, 9, 5)
	end)
end

-- Fire breaks out of you for 5 s, farther each time, and eats you too.
Fire["Lose Control"] = function(c)
	c.caster:SetAttribute("LostControl", true)
	c:tell("wild", { time = 5 })
	local beat = 0
	Kit.loop(c, 5, 0.5, function()
		beat += 1
		c:pay(3)
		local reach = 20 + 4.4 * (beat - 1)
		local goals = {}
		for _, enemy in c:enemies(c.root.Position, reach) do
			if #goals < 8 then
				table.insert(goals, c:at(enemy))
			end
			blow(c, enemy, 1, true, nil, if #goals < 8 then "lit" else "", 5)
		end
		for i = 1, 5 do
			local way = CFrame.Angles(0, (i + math.random()) * math.pi * 0.4, 0).LookVector
			table.insert(goals, c:floor(c.root.Position + way * reach) + UP * 2)
		end
		c:tell("outbreak", { goals = goals })
	end)
	c.caster:SetAttribute("LostControl", nil)
	if not c:alive() then
		return
	end
	local at = c.root.Position
	c:tell("burst", { at = c:floor(at), radius = 50 })
	for _, enemy in c:enemies(at, 50) do
		blow(c, enemy, 6, true, nil, "lit", 30)
	end
end

-- Shooter -------------------------------------------------------------------------------------------------------------

-- Every shot that hits sprays sparks to the next bodies.
Fire["Sparks Fly"] = function(c)
	c:buff({ time = 7, speed = 1.2, look = "" })
	c:tell("sparkling", { time = 7 })
	local fresh = Kit.pace(0.5)
	local off = Kit.on(Kit.hurts, function(attacker, target, _, kind)
		if attacker ~= c.caster or kind ~= "weapon" then
			return
		end
		local at = c:at(target)
		local met = 0
		for _, enemy in c:enemies(at, 30) do
			if enemy ~= target and met < 6 then
				met += 1
				if fresh(enemy) then
					c:tell("hop", { from = at, at = c:at(enemy), time = 0.15 })
					blow(c, enemy, 0.6)
				end
			end
		end
		if met == 0 and fresh(target) then
			c:tell("hop", { from = at + UP * 6, at = at, time = 0.15 })
			blow(c, target, 0.6)
		end
	end)
	Kit.loop(c, 7, 0.1, function() end)
	off()
end

-- Controller ----------------------------------------------------------------------------------------------------------

-- Four walls of fire around a place; they creep inwards until they meet.
Fire["The Burning House"] = function(c)
	local at = c:floor(c:spot(80))
	local time, wide = 3.5, 30
	c:tell("house", { at = at, half = wide, time = time })
	local dashed: { [Model]: number } = {}
	local off = Kit.on(Kit.dashes, function(character)
		dashed[character] = os.clock() + 0.7
	end)
	local function out(body: Model): number
		local gap = c:at(body) - at
		return math.max(math.abs(gap.X), math.abs(gap.Z))
	end
	local inside: { [Model]: boolean } = {}
	for _, enemy in c:enemies(at, wide * 1.5) do
		if out(enemy) <= wide then
			inside[enemy] = true
			blow(c, enemy, 2)
		end
	end
	local fresh = Kit.pace(0.5)
	Kit.loop(c, time, 0.1, function(gone)
		local half = math.max(5, wide * (1 - gone / time))
		for enemy in table.clone(inside) do
			if not World.living(enemy) then
				inside[enemy] = nil
			elseif out(enemy) > half - 2 then
				if fresh(enemy) then
					blow(c, enemy, 0.5, true, nil, "")
				end
				if (dashed[enemy] or 0) > os.clock() then
					inside[enemy] = nil -- through the flames and out, burning
				elseif not Kit.isBig(enemy) then
					local home = (at - c:at(enemy)) * FLAT
					if home.Magnitude > 1 then
						c:push(enemy, home.Unit * (14 + 2 * math.max(0, out(enemy) - half)), 0.12)
					end
				end
			end
		end
	end)
	off()
	c:tell("burst", { at = at, radius = 14 })
	for _, enemy in c:enemies(at, 14) do
		blow(c, enemy, 5, true, nil, "lit", 15)
	end
end

-- Support -------------------------------------------------------------------------------------------------------------

-- You are a torch: each friend you run past burns with you and cannot die, each enemy just burns.
Fire["Carry the Fire"] = function(c)
	c:buff({ time = 6, speed = 1.33, look = "" })
	c:tell("torch", { time = 6 })
	local safe: { [Model]: number } = {}
	local met: { [Model]: boolean } = {}
	Kit.camps[c.caster] = {
		save = function(friend)
			return (safe[friend] or 0) > os.clock()
		end,
	}
	local off = Kit.on(Kit.hurts, function(attacker, target, _, kind)
		if kind == "weapon" and attacker and (safe[attacker] or 0) > os.clock() then
			Status.add(target, "Fire", c.caster)
		end
	end)
	local function kindle(friend: Model)
		if met[friend] then
			return
		end
		met[friend] = true
		safe[friend] = os.clock() + 4
		c:heal(friend, 35, "")
		c:tell("kindle", { target = friend, at = c:at(friend), time = 4 })
	end
	kindle(c.caster)
	Kit.loop(c, 6, 0.1, function()
		for _, friend in c:allies(c.root.Position, 9) do
			kindle(friend)
		end
		for _, enemy in c:enemies(c.root.Position, 9) do
			if not met[enemy] then
				met[enemy] = true
				blow(c, enemy, 3, true, nil, "lit", 12)
			end
		end
	end)
	task.wait(4)
	off()
	Kit.camps[c.caster] = nil
end

-- Trickster -----------------------------------------------------------------------------------------------------------

-- Hot air: they see you in each other and set about each other.
Fire["Seeing Things"] = function(c)
	local at = c:floor(c:spot(50))
	local radius = 28
	c:tell("haze", { at = at, radius = radius, time = 5 })
	Kit.loop(c, 5, 0.5, function()
		local crowd = c:enemies(at, radius)
		for _, enemy in crowd do
			c:hide(0.8, enemy)
			local other = Kit.nearest(c, c:at(enemy), radius, function(body)
				return body ~= enemy and World.gap(body, at) <= radius
			end)
			local from = if other then c:at(other) else c:at(enemy) + UP * 4
			if other and not Kit.isBig(enemy) and (from - c:at(enemy)).Magnitude > 5 then
				c:pull(enemy, from, 12, 0.4)
			end
			Kit.show(enemy, "Lure", from, 0.7)
			c:tell("swipe", { from = from, at = c:at(enemy) })
			blow(c, enemy, 0.6, true, nil, "")
		end
	end)
end

-- Summoner ------------------------------------------------------------------------------------------------------------

-- Whoever is hurt sheds ash, whoever hurt them; out of each heap comes a burning bird, and what it burns sheds ash again.
Fire["Out of the Ash"] = function(c)
	local time, most, sight = 20, 8, 60
	local start, flying = os.clock(), 0
	local fresh = Kit.pace(1)
	c:tell("ashfall", { time = time })
	local function bird(at: Vector3, big: boolean)
		if flying >= most then
			return
		end
		flying += 1
		task.spawn(function()
			c:tell("heap", { at = c:floor(at), size = if big then 2.4 else 1 })
			task.wait(0.5)
			local prey: Model? = nil
			for _ = 1, 20 do
				prey = if c:alive() then Kit.nearest(c, at, sight) else nil
				if prey or not c:alive() then
					break
				end
				task.wait(0.3)
			end
			if prey then
				c:tell("bird", { at = at, target = prey, time = 0.9, size = if big then 2.4 else 1 })
				task.wait(0.9)
				if World.living(prey) then
					blow(c, prey, if big then 3 else 1)
				end
			end
			flying -= 1
		end)
	end
	local off = Kit.on(Kit.wounds, function(target: Model)
		local root = World.root(target)
		if not root or (root.Position - c.root.Position).Magnitude > sight then
			return
		end
		local humanoid = target:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then
			bird(root.Position, true)
		elseif fresh(target) then
			bird(root.Position, false)
		end
	end)
	bird(c:front(5), false)
	bird(c:front(5, 4), false)
	Kit.loop(c, time, 0.2, function()
		return os.clock() - start > time
	end)
	off()
end

-- Passives ------------------------------------------------------------------------------------------------------------

-- A player has one free slot for a passive, beside the six abilities. Each belongs to a type and works with any mix of
-- abilities, best with its own type. Until the real choice exists, the player attribute `FirePassive` says which is on.
local function passive(character: Model): string?
	local player = Players:GetPlayerFromCharacter(character)
	return player and player:GetAttribute("FirePassive") :: string?
end

-- Tells the player's own screen (client CombatHud Passive) how the passive stands: "ready", "on" with its level, or "wait",
-- and how many seconds that still lasts if it ends by itself.
local function tellState(character: Model, state: string, left: number?, level: number?)
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		player:SetAttribute("PassiveLevel", level or 1)
		player:SetAttribute("PassiveEnds", if left then workspace:GetServerTimeNow() + left else nil)
		player:SetAttribute("PassiveState", state)
	end
end

-- Gone in Ash: the first enemy who hits you hits only ash.
local ASH_TIME, ASH_WAIT = 2, 20
local ready: { [Model]: { at: number, guard: any } } = setmetatable({}, { __mode = "k" }) :: any
local function ash(character: Model, root: BasePart)
	local mine: any = ready[character] or { at = 0, guard = nil }
	ready[character] = mine
	if mine.guard and mine.guard.alive then
		return
	elseif os.clock() < mine.at then
		if mine.at - os.clock() <= ASH_WAIT - ASH_TIME then
			tellState(character, "wait", mine.at - os.clock())
		end
		return
	end
	tellState(character, "ready")
	local c = Cast.new(character, "Breathe Out", root.Position + root.CFrame.LookVector * 20)
	c:tell("drift", { on = true })
	mine.guard = c:guard({
		time = 600,
		look = "",
		once = true,
		onBlock = function()
			mine.at = os.clock() + ASH_WAIT
			mine.guard = nil
			tellState(character, "on", ASH_TIME)
			local at = c.root.Position
			c:tell("drift", { on = false })
			c:tell("fog", { at = at, radius = 18, time = 3 })
			c:hide(ASH_TIME)
			c:buff({ time = ASH_TIME, speed = 1.33, look = "" })
			for i = 0, 5 do
				c:after(i * 0.5, function()
					for _, enemy in c:enemies(at, 18) do
						Status.blind(enemy, 0.7)
					end
				end)
			end
		end,
	})
end

-- At Home in the Fire: you heal on your own ground, of whatever type it is, and twice as fast where it is on fire.
local function onOwnGround(character: Model, at: Vector3): boolean
	for _, thing in World.find(nil, at, 0, character) do
		if thing.tag ~= "wall" and thing.tag ~= "minion" then
			return true
		end
	end
	return false
end

local function home(character: Model, root: BasePart)
	local humanoid = World.living(character)
	if not humanoid or character:GetAttribute("LostControl") then
		tellState(character, "wait")
		return
	end
	local heal = if Kit.onOwnFire(character) then 1.5 elseif onOwnGround(character, root.Position) then 0.75 else 0
	tellState(character, if heal > 0 then "on" else "wait", nil, if heal > 1 then 2 else 1)
	if heal > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + heal)
		Cast.new(character, "Fire Dance", root.Position):tell("hair", { time = 0.8 })
	end
end

-- Hungry: each blow of your weapon grows the flames on your back, twice as fast on something that burns, and your swings
-- throw them.
local hunger: { [Model]: { grown: number, last: number } } = setmetatable({}, { __mode = "k" }) :: any
Kit.on(Kit.hurts, function(attacker, target, _, kind)
	if kind == "weapon" and attacker and passive(attacker) == "Hungry" then
		local mine: any = hunger[attacker] or { grown = 0, last = 0 }
		hunger[attacker] = mine
		if os.clock() - mine.last > 0.25 then
			mine.grown = math.min(
				4,
				(if os.clock() - mine.last > 5 then 0 else mine.grown) + (if Kit.burning(target) then 2 else 1)
			)
			mine.last = os.clock()
			attacker:SetAttribute("Hunger", mine.grown)
			tellState(attacker, "on", 5, mine.grown)
		end
	end
end)
Kit.on(Kit.swings, function(character: Model)
	local mine = hunger[character]
	local root = World.root(character)
	if not mine or not root or passive(character) ~= "Hungry" or os.clock() - mine.last > 5 then
		return
	end
	local look = root.CFrame.LookVector
	local reach = 8 + 4 * mine.grown
	local c = Cast.new(character, "Dry Wood", root.Position + look * 20)
	c:tell("sweep", { at = root.Position, dir = look, radius = reach, arc = 120, step = 1, heat = 0 })
	for _, enemy in c:enemies(root.Position, reach) do
		local out = (c:at(enemy) - root.Position) * FLAT
		if out.Magnitude < 4 or out.Unit:Dot(look) > 0.5 then
			blow(c, enemy, 0.5, true, nil, "")
		end
	end
end)

task.spawn(function()
	while task.wait(0.5) do
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and World.root(character)
			if not character or not root or not World.living(character) then
				continue
			end
			local kind = passive(character)
			local mine = ready[character]
			if kind == "Gone in Ash" then
				if mine and mine.guard and mine.guard.alive then
					tellState(character, "ready") -- again after another passive was tried
				end
				ash(character, root)
			elseif mine and mine.guard then
				mine.guard.stop()
				mine.guard = nil
				Cast.new(character, "Breathe Out", root.Position):tell("drift", { on = false })
			end
			if kind == "At Home in the Fire" then
				home(character, root)
			end
			local eaten = hunger[character]
			if eaten and (kind ~= "Hungry" or os.clock() - eaten.last > 5) then
				hunger[character] = nil
				character:SetAttribute("Hunger", nil)
			end
			if kind == "Hungry" and not hunger[character] then
				tellState(character, "wait")
			end
		end
	end
end)

return Fire
