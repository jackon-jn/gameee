--!strict
-- Two types on one target: both statuses are used up and something new happens. Same for any pair of casters, so two
-- players (or one with a mixed loadout) make them on purpose. Designs: docs/MVP-SPEC.md "Abilities".
local Harm = require(script.Parent.Parent.Combat.Harm)
local Cast = require(script.Parent.Cast)
local Status = require(script.Parent.Status)
local World = require(script.Parent.World)

local Reactions = {}

local late: { [Model]: { by: Model, ends: number } } = setmetatable({}, { __mode = "k" }) :: any -- Late Thunder: the next hit is kept
local dreams: { [Model]: { by: Model, ends: number } } = setmetatable({}, { __mode = "k" }) :: any -- Bad Dream: attacks come back
local haunted: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Haunted Song: how many of this caster's sound abilities still echo; takes one off.
function Reactions.echo(caster: Model): boolean
	local left = haunted[caster] or 0
	if left > 1 then
		haunted[caster] = left - 1
	else
		haunted[caster] = nil
	end
	if left > 0 then
		Cast.new(caster, "Haunted Song", Vector3.zero):count(if left > 1 then "1 echo" else nil)
	end
	return left > 0
end

local function react(name: string, fn: (c: Cast.Cast, target: Model, n: number) -> ())
	Status.reactions[name] = function(target, by, n)
		local root = World.root(target)
		if root and World.root(by) then
			local c = Cast.new(by, name, root.Position)
			c:tell("react", { target = target, at = root.Position })
			task.spawn(fn, c, target, n)
		end
	end
end

function Reactions.start()
	react("Steam", function(c, target)
		c:hit(target, 6, { layers = 0 })
		c:zone({
			at = c:floor(c:at(target)),
			radius = 11,
			time = 4,
			tag = "cloud",
			look = "cloud",
			every = 0.3,
			onBeat = function(zone)
				for _, body in World.around(c.caster, zone.at, zone.radius, "all") do
					c:hide(0.5, body)
				end
			end,
		})
	end)
	react("Shatter", function(c, target, n)
		if not c:breakGuard(target) then
			c:hit(target, 14 + 3 * n, { layers = 0, pierce = true, slow = 0.6, slowTime = 1 })
		end
	end)
	react("Live Water", function(c, target, n)
		local from, power = target, 10 + n
		local seen = { [target] = true }
		c:hit(target, power, { layers = 0 })
		for _ = 1, 5 do
			local nextOne: Model? = nil
			for _, other in c:enemies(c:at(from), 22) do
				if not seen[other] and c:layers(other, "Water") > 0 then
					nextOne = other
					break
				end
			end
			if not nextOne then
				return
			end
			c:wait(0.1)
			power *= 0.82
			seen[nextOne] = true
			c:tell("jump", { from = from, target = nextOne })
			c:hit(nextOne, power, { layers = 0 })
			from = nextOne
		end
	end)
	react("Wildfire", function(c, target, n)
		local at = c:at(target)
		local way = (at - c.root.Position) * Vector3.new(1, 0, 1)
		local dir = if way.Magnitude > 0.5 then way.Unit else c:flat()
		c:tell("wind", { at = at, dir = dir, radius = 26, time = 0.5 })
		c:wait(0.5)
		Status.add(target, "Fire", c.caster, n)
		for _, other in c:enemies(at, 26) do
			local move = (c:at(other) - at) * Vector3.new(1, 0, 1)
			if other ~= target and move.Magnitude > 0.1 and move.Unit:Dot(dir) > 0.6 then
				c:hit(other, 6, { layers = 0 })
				Status.add(other, "Fire", c.caster, n)
			end
		end
	end)
	react("Overgrowth", function(c, target)
		local at = c:floor(c:at(target))
		local plants = c:find("plant", at, 14)
		for _, plant in plants do
			if not plant.data.grown then
				plant.data.grown = true
				plant.radius *= 2
				plant.ends += 5
				c:tell("grow", { thing = plant.id, at = plant.at, radius = plant.radius, time = 5 })
			end
		end
		c:zone({
			at = at,
			radius = 9,
			time = 7,
			tag = "plant",
			look = "garden",
			heal = 1.5,
			onTick = function(enemy)
				c:slow(enemy, 0.7, 0.7)
			end,
			onBeat = function(zone)
				for _, fire in c:find("fuel", zone.at, zone.radius) do
					if fire.kind == "Fire" then
						c:stop(zone, "burn")
						return
					end
				end
			end,
		})
	end)
	react("Eclipse", function(c, target)
		local at = c:at(target)
		c:tell("ring", { at = at, radius = 14, time = 1 })
		c:wait(1)
		c:burst({ at = at, radius = 14, damage = 20, layers = 0, look = "eclipse" })
		for _, friend in c:allies(at, 14) do
			c:heal(friend, 14)
		end
	end)
	react("Late Thunder", function(c, target)
		late[target] = { by = c.caster, ends = os.clock() + 5 }
	end)
	react("Haunted Song", function(c)
		haunted[c.caster] = 2
		c:count("2 echoes")
	end)
	react("Falling Sky", function(c, target)
		local at = c:at(target)
		c:tell("omen", { at = c:floor(at), radius = 12, time = 0.5 })
		for _, other in c:enemies(at, 16) do
			c:pull(other, at, 40, 0.4)
		end
		c:wait(0.5)
		c:burst({ at = c:floor(at), radius = 12, damage = 24, layers = 0, lift = 22, look = "star" })
	end)
	react("Bad Dream", function(c, target)
		dreams[target] = { by = c.caster, ends = os.clock() + 4 }
		c:tell("dream", { target = target, time = 4 })
	end)

	Harm.onDealt(function(attacker, target, damage, kind)
		if kind == "tick" then
			return
		end
		local kept = late[target]
		if kept then
			late[target] = nil
			if kept.ends > os.clock() and damage > 2 then
				task.wait(2)
				if World.living(target) then
					World.tell(kept.by, "Late Thunder", "thunder", 0, { target = target })
					Harm.deal(kept.by, target, damage / 2, "ability")
				end
			end
		end
		local dream = attacker and dreams[attacker]
		if attacker and dream then
			if dream.ends < os.clock() then
				dreams[attacker] = nil
			else
				task.wait(0.35)
				World.tell(dream.by, "Bad Dream", "shadow", 0, { target = attacker })
				Harm.deal(dream.by, attacker, math.min(damage * 0.4, 15), "tick")
			end
		end
	end)
end

return Reactions
