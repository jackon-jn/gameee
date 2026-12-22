--!strict
-- What each Time ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Everything pays out later: blows, health and places are remembered here for a few seconds and called back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Abilities = require(game:GetService("ReplicatedStorage").Shared.Abilities)
local Cast = require(script.Parent.Parent.Cast)
local Harm = require(script.Parent.Parent.Parent.Combat.Harm)
local World = require(script.Parent.Parent.World)

local Time: { [string]: (Cast.Cast) -> () } = {}

local UP = Vector3.yAxis

-- What was ---------------------------------------------------------------------------------------------------------------

local STEP = 0.1
local KEPT = 60 -- samples: 6 s
local RUIN_TIME = 25

type Then = { t: number, frame: CFrame, health: number }
-- Where every player (and helper) was and how hurt they were, newest last.
local past: { [Model]: { Then } } = setmetatable({}, { __mode = "k" }) :: any
-- Walls that stand, and where broken ones stood.
local walls: { [World.Thing]: true } = {}
local ruins: { { at: Vector3, t: number } } = {}

local function remember()
	local now = os.clock()
	local bodies = CollectionService:GetTagged("Friend") :: { any }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	for _, body: Model in bodies do
		local root, humanoid = World.root(body), World.living(body)
		if root and humanoid then
			local list = past[body] or {}
			past[body] = list
			table.insert(list, { t = now, frame = root.CFrame, health = humanoid.Health })
			if #list > KEPT then
				table.remove(list, 1)
			end
		else
			past[body] = nil
		end
	end
	for wall in walls do
		if not wall.alive then
			walls[wall] = nil
			table.insert(ruins, { at = wall.at, t = now })
		end
	end
	for _, thing in World.things do
		if thing.tag == "wall" then
			walls[thing] = true
		end
	end
	while ruins[1] and now - ruins[1].t > RUIN_TIME do
		table.remove(ruins, 1)
	end
end

task.spawn(function()
	while true do
		remember()
		task.wait(STEP)
	end
end)

-- The samples of the last `seconds`, oldest first.
local function since(body: Model, seconds: number): { Then }
	local list = {}
	local from = os.clock() - seconds
	for _, sample in past[body] or {} :: { Then } do
		if sample.t >= from then
			table.insert(list, sample)
		end
	end
	return list
end

-- Up to eight places of a walk, for the thread that is drawn along it. Newest first.
local function trail(list: { Then }): { Vector3 }
	local path = {}
	local step = math.max(1, math.floor(#list / 7))
	for i = #list, 1, -step do
		table.insert(path, list[i].frame.Position)
	end
	if list[1] and path[#path] ~= list[1].frame.Position then
		table.insert(path, list[1].frame.Position)
	end
	return path
end

-- Takes a body back along its own steps.
local function rewind(body: Model, list: { Then }, time: number)
	local steps = math.max(1, math.floor(time / 0.04))
	for i = 1, steps do
		local sample = list[math.max(1, math.ceil(#list * (1 - i / steps)))]
		if not (sample and body.Parent and World.living(body)) then
			return
		end
		local here = body:GetPivot().Position
		if World.ray(here, sample.frame.Position - here) then
			break -- a wall has gone up since
		end
		body:PivotTo(sample.frame)
		task.wait(0.04)
	end
	local root = World.root(body)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- The strongest ability each fighter used last: its damage to one body, summed over the cast.
type Deed = { t: number, sums: { [Model]: number }, best: number }
local deeds: { [Model]: Deed } = setmetatable({}, { __mode = "k" }) :: any
local DEED_GAP = 1.2

Harm.onDealt(function(attacker, target, damage, kind)
	if not attacker or kind ~= "ability" then
		return
	end
	local old = deeds[attacker]
	local deed: Deed = if old and os.clock() - old.t <= DEED_GAP then old else { t = 0, sums = {}, best = 0 }
	deeds[attacker] = deed
	deed.t = os.clock()
	deed.sums[target] = (deed.sums[target] or 0) + damage
	deed.best = math.max(deed.best, deed.sums[target])
end)

-- Rust: every ability of a rusted body comes later, whatever its type.
local RUST = 0.4
task.delay(1, function()
	for _, kind in Abilities.TYPES do
		local before = Cast.casting[kind]
		Cast.casting[kind] = function(c)
			if c:marked(c.caster, "rust") then
				c:wait(RUST)
			end
			if before then
				before(c)
			end
		end
	end
end)

-- Pressing again; rivals have no key, so theirs goes by itself after `auto` seconds.
local function again(c: Cast.Cast, time: number, auto: number, fn: (now: Cast.Cast) -> ())
	if c.slot == 0 then
		c:after(auto, function()
			fn(c)
		end)
	else
		c:recast(time, fn)
	end
end

-- Abilities --------------------------------------------------------------------------------------------------------------

Time["Second Knock"] = function(c)
	local spot = c.root.Position + c:flat() * 5
	c:cone({ range = 8, angle = 80, damage = 9, push = 6, look = "punch" })
	c:tell("wait", { at = spot, dir = c:flat(), time = 1 })
	c:after(1, function()
		c:burst({ at = spot, radius = 5, damage = 13, push = 30, look = "knock" })
	end)
end

local HANG_TIME = 8
local HANG_MOST = 3
local CLAP_PAUSE = 1

-- One splinter flies to just before the aimed spot and stops dead in the air.
local function hang(c: Cast.Cast, held: { any })
	local from = c.root.Position + UP * 0.8 + c:dir() * 2
	local dir = c:dir()
	local range = math.max(6, (c.aim - from).Magnitude - 7)
	c:shot({
		from = from,
		dir = dir,
		speed = 95,
		range = range,
		damage = 6,
		radius = 1,
		onEnd = function(at: Vector3, _: Cast.Shot, target: Model?)
			if target or held[1] == "gone" then
				return
			end
			local floor = c:floor(at)
			local splinter = c:minion({
				at = at,
				time = HANG_TIME + 1,
				health = 3,
				speed = 0,
				fly = math.max(0, at.Y - floor.Y - 0.6),
				size = 1.2,
				goal = "stay",
				tag = "echo",
				look = "hung",
			})
			splinter.data.dir = dir
			table.insert(held, splinter)
		end,
	})
end

Time["Hung Arrow"] = function(c)
	local held: { any } = {}
	local thrown, last = 1, os.clock()
	local done = false
	local function clap(now: Cast.Cast)
		if done then
			return
		end
		done = true
		c:count(nil)
		now:tell("clap", { at = now.root.Position, time = 0 })
		for _, splinter in held do
			if splinter.alive then
				local at, dir = splinter.at, splinter.data.dir
				World.stop(splinter, "go")
				c:shot({
					from = at,
					dir = dir,
					speed = 140,
					range = 45,
					damage = 14,
					radius = 1.8,
					push = 14,
					look = "loose",
				})
			end
		end
	end
	hang(c, held)
	c:count("1")
	local function press(now: Cast.Cast)
		if thrown < HANG_MOST and os.clock() - last < CLAP_PAUSE and now.slot ~= 0 then
			thrown += 1
			last = os.clock()
			c:count(tostring(thrown))
			hang(now, held)
			now:recast(HANG_TIME, press)
		else
			clap(now)
		end
	end
	if c.slot == 0 then -- a rival throws all three by itself
		for i = 1, 2 do
			c:after(i * 0.16, function()
				hang(c, held)
			end)
		end
	end
	again(c, HANG_TIME, 1.4, press)
	c:after(HANG_TIME, function()
		clap(c)
	end)
end

Time["Thread Back"] = function(c)
	local list = since(c.caster, 3)
	if #list < 2 then
		return
	end
	c:tell("thread", { path = trail(list), at = c.root.Position, to = list[1].frame.Position, time = 0.55 })
	c:wait(0.16)
	local health = c:guard({ time = 0.35, look = "" })
	rewind(c.caster, list, 0.28)
	health.stop()
	c:tell("back", { at = c.root.Position })
end

local BEADS = 6

Time["Pay Later"] = function(c)
	local owed = 0
	c:count("0")
	local guard = c:guard({
		time = 2,
		onBlock = function(_, damage: number)
			owed += damage
			c:count(tostring(math.ceil(owed)))
			c:tell("bead", { target = c.caster, time = 0 })
		end,
	})
	c:wait(2)
	guard.stop()
	if owed <= 0 then
		c:count(nil)
		return
	end
	local share = owed / BEADS
	local left = BEADS
	local debt
	debt = c:buff({
		time = 6.2,
		look = "owing",
		every = 1,
		onHit = function()
			if left > 0 then
				left -= 1
				c:tell("forgiven", { target = c.caster })
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
	c:every(1, BEADS, function()
		if left <= 0 then
			debt.stop()
			return false
		end
		left -= 1
		c:pay(share)
		c:count(tostring(math.ceil(left * share)))
		c:tell("paid", { target = c.caster })
		return nil
	end)
end

Time["Turned Glass"] = function(c)
	local at = c:spot(40)
	c:zone({
		at = at,
		radius = 14,
		time = 4,
		every = 0.25,
		look = "sand",
		onTick = function(target: Model)
			c:slow(target, 0.7, 0.4)
		end,
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) then
				c:turn(shot, shot.velocity * 0.7)
			end
		end,
		onEnd = function()
			c:zone({
				at = at,
				radius = 14,
				time = 3,
				every = 0.25,
				look = "leap",
				onAlly = function(ally: Model)
					c:slow(ally, 1.2, 0.4)
				end,
			})
		end,
	})
end

Time["Rust Touch"] = function(c)
	c:cone({
		range = 10,
		angle = 70,
		damage = 8,
		look = "twist",
		each = function(target: Model)
			c:mark(target, "rust", 5)
			c:tell("rust", { target = target, time = 5, thing = World.id() })
			if not Players:GetPlayerFromCharacter(target) then
				c:slow(target, 0.65, 5)
			end
		end,
	})
end

Time["Golden Seam"] = function(c)
	local at = c:spot(20)
	local rubble = 0
	for i = #ruins, 1, -1 do
		if (ruins[i].at - at).Magnitude < 18 then
			rubble += 1
			table.remove(ruins, i)
		end
	end
	-- Standing cover close by is mended as well.
	for _, wall in c:find("wall", at, 14) do
		local humanoid = wall.model and World.living(wall.model)
		if humanoid and not World.hostile(c.caster, wall.owner) then
			humanoid.Health = humanoid.MaxHealth
			c:tell("mended", { at = wall.at })
		end
	end
	local rich = rubble > 0
	c:wall({
		at = at,
		length = if rich then 18 else 12,
		height = 3.6,
		thick = if rich then 2.6 else 1.4,
		health = if rich then 130 else 55,
		time = 6,
		look = "seam",
	})
end

local LATE = 5

Time["Yesterday's Self"] = function(c)
	local blows: { { t: number, target: Model, damage: number } } = {}
	local copying = false -- its own late blows are not copied again
	local copy
	copy = c:minion({
		at = c.root.Position - c:flat() * 4,
		time = 10,
		health = 40,
		speed = 30,
		size = 3,
		every = 0.1,
		goal = "stay",
		look = "yesterday",
		act = function(self: Cast.Thing)
			local list = since(c.caster, LATE)
			if list[1] then
				self.data.goal = list[1].frame.Position
			end
			while blows[1] and os.clock() - blows[1].t >= (if c.slot == 0 then 1 else LATE) do
				local blow = table.remove(blows, 1) :: any
				if World.living(blow.target) and (c:at(blow.target) - self.at).Magnitude < 60 then
					c:tell("late", { from = self.at, target = blow.target, at = c:at(blow.target) })
					copying = true
					c:hit(blow.target, blow.damage / 2, nil, self.at)
					copying = false
				end
			end
		end,
	})
	local buff = c:buff({
		time = 10,
		look = "",
		onHit = function(target: Model, damage: number)
			if copy.alive and not copying and damage > 1 then
				table.insert(blows, { t = os.clock(), target = target, damage = damage })
			end
		end,
	})
	table.insert(copy.onStop, function()
		buff.stop()
	end)
	if c.slot == 0 then
		local target = c:target(40)
		if target then
			table.insert(blows, { t = os.clock(), target = target, damage = 24 })
		end
	end
end

Time["Forerunner"] = function(c)
	local goal = c:spot(45)
	local double = c:minion({
		at = c.root.Position + c:flat() * 2,
		time = 3,
		health = 1,
		speed = 30,
		size = 3,
		every = 0.2,
		goal = "stay",
		look = "double",
		act = function(self: Cast.Thing)
			if not self.data.cast and (goal - self.at).Magnitude < 9 then
				self.data.cast = true
				self.data.goal = self.at
				c:tell("bluff", { at = self.at, to = goal, time = 1 })
			end
		end,
	})
	double.data.goal = goal
end

Time["Hurried Heart"] = function(c)
	c:tell("beat", { at = c.root.Position, radius = 22 })
	for _, ally in c:allies(c.root.Position, 22) do
		local theirs: Cast.Cast = if ally == c.caster then c else Cast.new(ally, c.name, c.aim)
		c:buff({
			target = ally,
			time = 5,
			speed = 1.25,
			look = "hurried",
			-- A quarter more blows: each weapon blow leaves one of a quarter behind it.
			onHit = function(target: Model, damage: number, kind: string)
				if kind == "weapon" then
					task.wait(0.15)
					theirs:hit(target, damage / 4, { layers = 0, look = "second" })
				end
			end,
			onEnd = function()
				if World.living(ally) then
					c:slow(ally, 0.85, 2)
					c:tell("spent", { target = ally, time = 2, thing = World.id() })
				end
			end,
		})
	end
end

Time["Sun Noose"] = function(c)
	local target = c:target(40)
	if not target then
		c:tell("miss", { at = c:spot(40) })
		return
	end
	c:hit(target, 8, { look = "caught" })
	c:slow(target, 0.5, 1)
	local rope = c:link({ a = c.caster, b = target, time = 4, length = 48, every = 0.25, look = "rope" })
	c:slow(c.caster, 0.6, 4)
	local held
	held = c:buff({
		time = 4,
		look = "",
		onHurt = function()
			c:stop(rope, "break")
			held.stop()
		end,
		onEnd = function()
			c:slow(c.caster, 1, 0.1)
		end,
	})
	c:after(1, function()
		c:every(0.25, 12, function()
			if not rope.alive then
				return false
			end
			c:slow(target, 0.8, 0.4)
			return nil
		end)
	end)
	local bound = c:buff({ target = target, time = 4, look = "bound" })
	table.insert(rope.onStop, function()
		held.stop()
		bound.stop()
	end)
end

local BOX_TIME = 12
local BOX_SWAPS = 3

Time["Keeper's Box"] = function(c)
	local ends = os.clock() + BOX_TIME
	local swaps = 0
	local old = false
	local form: Cast.Buff?
	local function become(now: Cast.Cast)
		if form then
			form.stop()
		end
		old = not old
		local left = ends - os.clock()
		if left < 0.5 then
			return
		end
		now:slow(c.caster, 0.5, 0.4) -- the smoke leaves you open
		if old then
			now:tell("smoke", { at = c.root.Position, old = true })
			form = now:buff({
				time = left,
				power = 1.35,
				armour = 0.7,
				speed = 0.8,
				look = "old",
				onHit = function(target: Model, _, kind: string)
					if kind == "weapon" then
						now:push(target, c:flat() * 34 + UP * 8)
						now:tell("heavy", { at = now:at(target), dir = c:flat() })
					end
				end,
			})
		else
			now:tell("smoke", { at = c.root.Position })
			form = now:buff({ time = left, power = 0.8, armour = 1.2, speed = 1.35, look = "young" })
			now:dash({ distance = 16, time = 0.2, damage = 10, look = "dart" })
		end
	end
	local function turn(now: Cast.Cast)
		if swaps >= BOX_SWAPS or os.clock() >= ends then
			return
		end
		swaps += 1
		become(now)
		c:count(tostring(BOX_SWAPS - swaps))
		if swaps < BOX_SWAPS then
			again(now, math.max(0.1, ends - os.clock()), 1.1, turn)
		end
	end
	become(c)
	c:count(tostring(BOX_SWAPS))
	again(c, BOX_TIME, 1.1, turn)
	c:after(BOX_TIME, function()
		c:count(nil)
	end)
end

-- Still Hour: blows inside the dome wait in here until it ends.
type Dome = { owner: Model, at: Vector3, radius: number, sums: { [Model]: number }, tell: (target: Model) -> () }
local domes: { Dome } = {}

Harm.filter(function(attacker, target, damage, kind)
	if not attacker or kind == "tick" or damage < 1 then
		return damage
	end
	for _, dome in domes do
		local root = World.root(target)
		if
			root
			and World.master(attacker) == dome.owner
			and World.hostile(dome.owner, target)
			and (root.Position - dome.at).Magnitude <= dome.radius
		then
			dome.sums[target] = (dome.sums[target] or 0) + damage
			dome.tell(target)
			return 0
		end
	end
	return damage
end)

local DOME_MOST = 80

Time["Still Hour"] = function(c)
	local at = c.root.Position
	local dome: Dome
	dome = {
		owner = c.caster,
		at = at,
		radius = 20,
		sums = {},
		tell = function(target: Model)
			c:tell("spark", { target = target, at = c:at(target), from = c.root.Position, time = 4 })
		end,
	}
	table.insert(domes, dome)
	c:zone({
		at = at,
		radius = 20,
		time = 4,
		every = 0.25,
		height = 14,
		look = "still",
		onTick = function(target: Model)
			c:slow(target, 0.85, 0.4)
		end,
		onEnd = function()
			local index = table.find(domes, dome)
			if index then
				table.remove(domes, index)
			end
			for target, sum in dome.sums do
				if World.living(target) then
					c:hit(target, math.min(sum, DOME_MOST), { look = "all", push = 24, lift = 14 }, at)
				end
			end
		end,
	})
	-- The hour itself strikes everyone once, so it is never empty.
	c:after(0.3, function()
		for _, target in c:enemies(at, 20) do
			c:hit(target, 12)
		end
	end)
end

Time["Buried Moment"] = function(c)
	local before = c.mem.buried :: Cast.Thing?
	if before then
		c:stop(before)
	end
	local deed = deeds[c.caster]
	local damage = math.clamp(if deed then deed.best else 0, 16, 45)
	c.mem.buried = c:trap({
		at = c:floor(c.root.Position),
		radius = 5.5,
		arm = 0.5,
		time = 20,
		look = "marble",
		onTrigger = function(_, trap: Cast.Thing)
			c:tell("rise", { at = trap.at, radius = 6 })
			c:wait(0.35)
			c:burst({ at = trap.at, radius = 7, damage = damage, push = 20, lift = 34, look = "deed" })
		end,
	})
end

Time["Borrowed Morning"] = function(c)
	local friend = c:friend(30)
	local lost, last = 0, nil :: number?
	for _, sample in since(friend, 4) do
		if last and sample.health < last then
			lost += last - sample.health
		end
		last = sample.health
	end
	c:tell("apple", { from = c.root.Position, target = friend, time = 0.45 })
	c:wait(0.45)
	if World.living(friend) then
		c:heal(friend, math.max(6, lost / 2), "morning")
	end
end

Time["Lifeline"] = function(c)
	local friend = c:friend(60)
	local list = since(friend, 2)
	local humanoid = World.living(friend)
	if #list < 2 or not humanoid then
		return
	end
	c:tell("line", {
		base = "lifeline",
		path = trail(list),
		target = friend,
		from = c.root.Position,
		at = c:at(friend),
		to = list[1].frame.Position,
		time = 0.8,
	})
	local refused = false
	for _ = 1, 6 do
		c:wait(0.05)
		refused = refused or humanoid.Jump
	end
	if refused then
		c:tell("refused", { target = friend })
		return
	end
	c:cleanse(friend)
	local safe = c:guard({ target = friend, time = 0.5, look = "" })
	rewind(friend, list, 0.3)
	safe.stop()
	c:tell("safe", { target = friend, at = c:at(friend) })
end

local ROT_LEFT = 0.25

Time["Dry Rot"] = function(c)
	local rotten: { [any]: boolean } = {}
	local function rot(at: Vector3)
		for _, thing in c:find(nil, at, 7) do
			if not rotten[thing] and World.hostile(c.caster, thing.owner) then
				rotten[thing] = true
				local left = math.max(0, thing.ends - os.clock()) * ROT_LEFT
				thing.ends = os.clock() + left
				task.delay(left, World.stop, thing)
				c:tell("rot", { at = thing.at, radius = math.clamp(thing.radius, 2, 8), time = left })
			end
		end
	end
	local drift = c:shot({
		from = c.root.Position + c:flat() * 2.5 + UP * 0.6,
		dir = c:flat(),
		speed = 22,
		range = 36,
		radius = 3.4,
		damage = 6,
		through = 9,
		slow = 0.8,
		slowTime = 2,
		look = "drift",
		onHit = function(target: Model)
			c:breakGuard(target)
			c:tell("rot", { at = c:at(target) - UP * 2, radius = 2.5, time = 1 })
		end,
	})
	c:every(0.1, 17, function()
		if not drift.alive then
			return false
		end
		rot(drift.at)
		return nil
	end)
end

local SWING = 1.5

Time["Great Pendulum"] = function(c)
	local at = c:spot(45)
	local side = c:flat():Cross(UP).Unit
	c:tell("weight", { at = at, dir = side, radius = 17, time = SWING * 3 })
	for i, damage in { 12, 17, 24 } do
		-- the weight is over the middle of the lane at the half of each swing
		c:after(SWING * (i - 0.5), function()
			local way = if i % 2 == 1 then side else -side
			c:line({
				from = at - way * 13 + UP * 2.5,
				to = at + way * 13 + UP * 2.5,
				width = 4.5,
				damage = damage,
				push = way * (26 + i * 12) + UP * 10,
				look = "pass",
			})
		end)
	end
end

Time["Send It Back"] = function(c)
	local caught = false
	local safe: Cast.Guard?
	local palm
	palm = c:zone({
		host = c.caster,
		radius = 8,
		time = 0.9,
		every = 0.1,
		look = "palm",
		onShot = function(shot: Cast.Shot)
			if caught or not World.hostile(c.caster, shot.caster) then
				return
			end
			caught = true
			local thrower = shot.caster
			local steps = past[thrower]
			local v0, t0 = shot.velocity, os.clock()
			c:tell("caught", { at = shot.at, dir = -v0.Unit, time = 0.35 })
			task.wait()
			task.wait()
			-- Its curve: what gravity did to it in the meantime.
			local fall = math.clamp((v0.Y - shot.velocity.Y) / math.max(os.clock() - t0, 0.01), 0, 200)
			local curve = if shot.home then 0 else fall
			local at, velocity = shot.at, shot.velocity
			shot.alive = false
			c:wait(0.3)
			local goal = if steps and steps[1] then steps[math.max(1, #steps - 8)].frame.Position else c:at(thrower)
			c:shot({
				from = at,
				dir = if curve > 5 then -velocity else goal - at,
				speed = math.max(velocity.Magnitude, 60),
				gravity = curve,
				range = 110,
				radius = 1.8,
				damage = math.clamp(shot.damage * 1.2, 12, 45),
				push = 20,
				look = "back",
			})
			c:stop(palm)
		end,
		onEnd = function()
			if safe then
				safe.stop()
			end
		end,
	})
	safe = c:guard({ time = 0.9, melee = false, look = "" })
	if c.slot == 0 and not caught then -- a rival with nothing to catch still shows the hand
		c:after(0.5, function()
			local target = c:target(50)
			if not caught and target then
				c:tell("caught", { at = c:front(2.5) + UP * 3, dir = c:flat(), time = 0.35 })
			end
		end)
	end
end

local BEAT = 2
local EARLY, AFTER = 0.35, 0.2

Time["The Ripe Moment"] = function(c)
	local start = os.clock()
	local busy = false
	c:buff({
		time = 8.3,
		look = "ripe",
		onHit = function(target: Model, damage: number)
			local phase = (os.clock() - start) % BEAT
			if busy or os.clock() - start < 1 or (phase > AFTER and phase < BEAT - EARLY) then
				return
			end
			busy = true
			c:tell("cut", { target = target, at = c:at(target) })
			c:hit(target, damage, { look = "" })
			c:wait(0.5)
			c:hit(target, damage, { look = "twice" })
			task.wait()
			busy = false
		end,
	})
end

return Time
