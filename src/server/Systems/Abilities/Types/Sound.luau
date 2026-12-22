--!strict
-- What each Sound ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- The beat falls on every whole second of the server clock, so all singers and drums share it. A cast on the beat comes
-- out wider or longer; five Ringing burst in a chime.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Cast = require(script.Parent.Parent.Cast)
local Pace = require(script.Parent.Parent.Parent.Combat.Pace)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Sound: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FULL = 5 -- Ringing that bursts
local SONG = 4 -- casts the Conductor remembers

-- Abilities that can sound from somewhere else than your body (Thrown Voice, The Conductor).
local CARRIES = {
	["Clap Ring"] = true,
	["Humming Mark"] = true,
	["Broken Chord"] = true,
	["Split Shout"] = true,
	["Dance Fever"] = true,
	["Watchman's Horn"] = true,
}

-- The rule ----------------------------------------------------------------------------------------------------------------

-- True when this moment is on the beat. A little late is fine: the ring reaches the player after the server's clock.
local function onTime(at: number): boolean
	local phase = at % 1
	return phase < 0.26 or phase > 0.84
end

local function toBeat(): number
	return 1 - os.clock() % 1
end

-- How much wider or longer this cast comes out.
local function swell(c: Cast): number
	return if c.mem.beatOf == c.id then 1.3 else 1
end

-- A bodiless mouth: shots and shapes of `c` start here instead of at the caster.
local function speakFrom(c: Cast, at: Vector3)
	local mouth = Instance.new("Part")
	mouth.Name = "Voice"
	mouth.Size = Vector3.one
	mouth.Transparency = 1
	mouth.Anchored = true
	mouth.CanCollide = false
	mouth.CanQuery = false
	mouth.CanTouch = false
	mouth.CFrame = CFrame.new(at + UP * 3)
	mouth.Parent = World.folder
	Debris:AddItem(mouth, 12)
	local foe = c:enemies(at, 45)[1]
	c.aim = if foe then c:at(foe) else c.aim
	mouth.CFrame =
		CFrame.lookAlong(mouth.Position, (c.aim - mouth.Position) * Vector3.new(1, 0, 1) + Vector3.zAxis * 0.01)
	c.root = mouth
end

Cast.casting.Sound = function(c: Cast)
	c:reveal(c.caster) -- a singer can never be quiet
	local ability = Abilities.BY_NAME[c.name]
	local on = onTime(os.clock() - ability.move.hit)
	c.mem.beatOf = if on then c.id else nil
	World.tell(c.caster, "Sound", if on then "onBeat" else "heard", c.id, { at = c.root.Position })
	local voice = c.mem.voice
	if voice and voice.ends > os.clock() and CARRIES[c.name] then
		c.mem.voice = nil
		c:tell("fromVoice", { at = voice.at })
		speakFrom(c, voice.at)
	end
	if CARRIES[c.name] or c.name == "Seventh Blast" or c.name == "Sung Into the Marsh" then
		local song = c.mem.song or {}
		c.mem.song = song
		table.insert(song, { name = c.name, at = c:floor(c.root.Position), when = os.clock() })
		if #song > SONG then
			table.remove(song, 1)
		end
	end
end

Cast.ticking.Sound = function(c: Cast)
	local beat = math.floor(os.clock())
	if c.mem.told ~= beat then
		c.mem.told = beat
		World.tell(c.caster, "Sound", "beat", c.id, { target = c.caster, time = toBeat() })
	end
end

Cast.rules.Sound = function(c: Cast, target: Model, damage: number, hit: Cast.Hit): number
	if (hit.layers or 1) <= 0 or c:layers(target) < FULL then
		return damage
	end
	c:take(target, FULL)
	local at = c:at(target)
	World.tell(c.caster, "Sound", "chime", c.id, { target = target, at = at, radius = 9 })
	for _, other in c:enemies(at, 9) do
		if other ~= target then
			c:hit(other, 8, { layers = 0 }, at, true)
		end
	end
	return damage + 12 * c.power
end

-- Shared pieces -----------------------------------------------------------------------------------------------------------

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

-- Monsters walk to a sound; players only hear it.
local function lure(target: Model, at: Vector3)
	local humanoid = World.living(target)
	if humanoid and not isPlayer(target) and not target:HasTag("Summon") then
		humanoid:MoveTo(at)
	end
end

-- Sleep: like a stun, but any blow ends it.
local function sleep(c: Cast, target: Model, monster: number, person: number)
	local time = if isPlayer(target) then person else monster
	if not c:stun(target, time) then
		return
	end
	local buff: Cast.Buff
	buff = c:buff({
		target = target,
		time = time,
		look = "sleep",
		onHurt = function()
			target:SetAttribute("Stunned", nil)
			Pace.set(target, "stun")
			buff.stop()
		end,
	})
end

-- Distance of a point from the line between two others, along the ground.
local function offLine(a: Vector3, b: Vector3, p: Vector3): number
	local flat = Vector3.new(1, 0, 1)
	local line, to = (b - a) * flat, (p - a) * flat
	local k = if line.Magnitude > 0.1 then math.clamp(to:Dot(line) / line:Dot(line), 0, 1) else 0
	return (to - line * k).Magnitude
end

-- Low ----------------------------------------------------------------------------------------------------------------------

-- The hoop grows as it flies and thins out. Once wide, whoever stands in the middle of it is missed.
Sound["Clap Ring"] = function(c)
	local grow = 0.1 * swell(c)
	local spec: Cast.ShotSpec =
		{ speed = 72, range = 72, radius = 1.8, damage = 16, through = 9, push = 18, size = swell(c), look = "hoop" }
	local shot = c:shot(spec)
	local from = shot.at
	c:every(0.04, 30, function()
		if not shot.alive then
			return false
		end
		local gone = (shot.at - from).Magnitude
		spec.radius = 1.8 + gone * grow
		shot.damage = 16 - gone * 0.12
		if gone > 38 then
			for _, target in c:enemies(shot.at + shot.velocity * 0.08, 2.2) do
				shot.seen[target] = true
			end
		end
		return nil
	end)
end

-- One note sticks and leaps to two more. Pressing again rings them all; left alone they ring softly by themselves.
Sound["Humming Mark"] = function(c)
	local marked: { Model } = {}
	local over = false
	local function ring(by: Cast, share: number)
		if over then
			return
		end
		over = true
		local list = {}
		for _, target in marked do
			local from = by.root.Position
			local move = by:at(target) - from
			-- A wall between singer and mark swallows the ring.
			if World.living(target) and move.Magnitude < 90 and not World.ray(from, move * 0.96) then
				table.insert(list, target)
			end
		end
		for _, target in list do
			by:tell("rung", { target = target, amount = #list })
			by:hit(target, (9 + 5 * (#list - 1)) * share, { look = "" }, by.root.Position, true)
		end
	end
	local function mark(target: Model)
		if table.find(marked, target) then
			return
		end
		table.insert(marked, target)
		c:buff({ target = target, time = 8, look = "humming" })
	end
	c:shot({
		speed = 85,
		damage = 6,
		home = true,
		radius = 1.4,
		look = "pluck",
		onHit = function(target: Model)
			mark(target)
			c:recast(8, function(again)
				ring(again, 1)
			end)
			c:after(7.8, function()
				ring(c, 0.5)
			end)
			for _, other in c:enemies(c:at(target), 16 * swell(c)) do
				if other ~= target and #marked < 3 then
					c:tell("leap", { from = target, target = other, time = 0.25 })
					task.wait(0.25)
					if c:alive() and c:hit(other, 4, { look = "" }, c:at(target), true) > 0 then
						mark(other)
					end
				end
			end
		end,
	})
end

-- A long leap off a drum skin. The skin stays and throws up anyone who steps on it.
Sound["Drum Skip"] = function(c)
	local at, wide = c:floor(c.root.Position), swell(c)
	c:burst({ at = at, radius = 7 * wide, damage = 10, push = 20, look = "boom" })
	local thrown: { [Model]: number } = { [c.caster] = os.clock() }
	local function bounce(target: Model)
		if os.clock() - (thrown[target] or 0) < 0.9 then
			return
		end
		thrown[target] = os.clock()
		c:tell("bounce", { at = at })
		c:push(target, UP * 52 * wide, 0.2)
	end
	c:zone({
		at = at,
		radius = 4 * wide,
		time = 3,
		every = 0.1,
		look = "skin",
		onTick = function(target: Model)
			if os.clock() - (thrown[target] or 0) >= 0.9 then
				c:hit(target, 5, { look = "" }, at)
			end
			bounce(target)
		end,
		onAlly = bounce,
	})
	c:dash({ distance = 26 * wide, time = 0.42, up = 34 * wide })
end

-- A thin string at knee height, drawn across the way you look.
Sound["Tripwire String"] = function(c)
	local at, dir = c:spot(26), c:flat()
	local half = dir:Cross(UP) * 10 * swell(c)
	for _, old in c:find("string", nil, nil, true) do
		if #c:find("string", nil, nil, true) >= 3 then
			c:stop(old)
		end
	end
	local a, b = at - half, at + half
	local wall = c:wall({
		at = at,
		dir = dir,
		length = half.Magnitude * 2,
		height = 2.6,
		thick = 0.6,
		time = 20,
		health = 1,
		solid = false,
		tag = "string",
		look = "string",
	})
	task.wait(0.6)
	while wall.alive and c.root.Parent do
		for _, target in c:enemies(at, half.Magnitude + 2) do
			if offLine(a, b, c:at(target)) < 2.2 and math.abs(c:at(target).Y - at.Y) < 5 then
				c:stop(wall, "twang")
				c:hit(target, 10, nil, at)
				c:stun(target, if isPlayer(target) then 0.5 else 1)
				c:reveal(target)
				c:buff({ target = target, time = 4, look = "outlined" })
				return
			end
		end
		task.wait(0.08)
	end
end

-- A great drum floats behind you. Blows struck on its beat land harder.
Sound["War Drum"] = function(c)
	local reach = 18 * swell(c)
	local striking = false -- the extra blow must not feed itself
	local drum = c:minion({
		at = c:front(-1, 6), -- beside the drummer, out of the camera's way
		time = 8,
		health = 45,
		size = 4,
		fly = 2.5,
		speed = 0,
		every = 1,
		sight = 1,
		look = "wardrum",
		act = function(minion: Cast.Thing)
			task.wait(toBeat())
			if not minion.alive or not c:alive() then
				return
			end
			c:tell("boomed", { at = minion.at, radius = reach })
			for _, friend in c:allies(minion.at, reach) do
				if friend:HasTag("Summon") then
					continue
				end
				c:tell("drummed", { target = friend })
				c:buff({
					target = friend,
					time = 1.05,
					speed = 1.15,
					look = "",
					onHit = function(target: Model, damage: number)
						if striking or not onTime(os.clock()) then
							return
						end
						striking = true
						c:hit(target, math.min(damage * 0.35, 10), { look = "onDrum" }, c:at(friend))
						striking = false
					end,
				})
			end
		end,
	})
	local root = drum.model and drum.model.PrimaryPart
	c:every(0.03, 270, function()
		if not drum.alive or not root then
			return false
		end
		local want = c.root.CFrame * CFrame.new(1.5, 3.4, 6.5)
		root.CFrame = root.CFrame:Lerp(want, 0.12)
		return nil
	end)
end

-- Your voice lands somewhere else and goes on talking. Pressing again sends your next song from there.
Sound["Thrown Voice"] = function(c)
	local spot = c:spot(50)
	local from = c.root.Position + UP * 1.5
	local time = math.clamp((spot - from).Magnitude / 55, 0.35, 0.9)
	local throw = (spot - from) / time + UP * 35 * time
	c:shot({
		from = from,
		dir = throw,
		speed = throw.Magnitude,
		gravity = 70,
		range = throw.Magnitude * time * 1.4,
		damage = 6,
		look = "wobble",
		onEnd = function(at: Vector3)
			local ground, lasts = c:floor(at), 6 * swell(c)
			c:burst({ at = ground, radius = 7, damage = 8, look = "shout" })
			local voice = c:zone({
				at = ground,
				radius = 24,
				time = lasts,
				every = 1.2,
				look = "voice",
				onTick = function(target: Model)
					lure(target, ground)
				end,
			})
			c:recast(lasts, function(again)
				if voice.alive then
					again.mem.voice = { at = ground, ends = voice.ends }
					again:tell("armed", { at = ground })
				end
			end)
		end,
	})
end

-- Three strings snap one after another, rolling from one side to the other.
Sound["Broken Chord"] = function(c)
	local seen: { [Model]: boolean } = {}
	local count = 0
	local ability = Abilities.BY_NAME[c.name]
	local dir, reach = c:flat(), 13 * swell(c)
	c:every(0.15, 3, function(i)
		local way = CFrame.fromAxisAngle(UP, math.rad((2 - i) * 26)):VectorToWorldSpace(dir)
		c:cone({
			range = reach,
			angle = 70,
			dir = way,
			damage = 8,
			push = if i == 3 then 26 else 4,
			look = "string" .. i,
			each = function(target: Model)
				if not seen[target] then
					seen[target] = true
					count += 1
				end
			end,
		})
		return nil
	end)
	c:after(0.5, function()
		if count > 0 then
			c:cooldown(math.max(1.5, ability.cooldown - 0.6 - 0.8 * count))
		end
	end)
end

-- A shout at arm's length: cuts whatever the other one was casting.
Sound["Split Shout"] = function(c)
	local wide = swell(c)
	c:cone({
		range = 10 * wide,
		angle = 75,
		damage = 25,
		push = 34,
		look = "shout",
		each = function(target: Model)
			c:silence(target, 0.6)
			if wide > 1 then
				c:stun(target, if isPlayer(target) then 0.5 else 0.9)
			end
		end,
	})
end

-- Middle --------------------------------------------------------------------------------------------------------------------

-- A carved blade on a cord sings round your head: it bumps people away and knocks small shots down.
Sound["Whirling Roarer"] = function(c)
	local radius, time = 9 * swell(c), 5
	c:buff({ time = time, speed = 0.75, armour = 0.85, look = "" })
	c:zone({
		host = c.caster,
		radius = radius,
		time = time,
		every = 0.5,
		damage = 5,
		push = 24,
		look = "roarer",
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			if shot.damage <= 16 and World.hostile(c.caster, shot.caster) then
				shot.alive = false
				c:tell("swat", { at = shot.at, from = zone.at })
			end
		end,
	})
end

-- A ribbon of song to a friend. It heals on every beat; whoever walks through it cuts it.
Sound["Paean"] = function(c)
	local friend = c:friend(40)
	local lasts = if swell(c) > 1 then 8 else 6
	if friend == c.caster then -- nobody to sing to: you hum for yourself
		c:mend(c.caster, 5 * lasts, lasts)
		c:tell("alone", { target = c.caster, time = lasts })
		return
	end
	local born = os.clock()
	local due = born
	local link: Cast.Thing
	link = c:link({
		a = c.caster,
		b = friend,
		time = lasts,
		length = 46,
		every = 0.1,
		look = "staff",
		onTick = function()
			local a, b = c.root.Position, c:at(friend)
			if os.clock() >= due then
				due += 1
				c:heal(friend, 8, "sung")
				for _, other in c:allies((a + b) / 2, (a - b).Magnitude / 2 + 3) do
					if other ~= friend and not other:HasTag("Summon") and offLine(a, b, c:at(other)) < 3 then
						c:heal(other, if other == c.caster then 3 else 6, "sung")
					end
				end
			end
			if os.clock() - born < 0.6 then
				return
			end
			for _, enemy in c:enemies((a + b) / 2, (a - b).Magnitude / 2) do
				local p = c:at(enemy)
				-- Standing next to one of you is not crossing.
				if offLine(a, b, p) < 1.3 and (p - a).Magnitude > 5 and (p - b).Magnitude > 5 then
					c:tell("cut", { at = p })
					c:stop(link)
					return
				end
			end
		end,
	})
end

-- For a blink no spell can sound near you. Whoever tried loses the voice for a moment.
Sound["Hush"] = function(c)
	local time = 0.6 * swell(c)
	local caught = 0
	local function fall(shotAt: Vector3, by: Model?)
		caught += 1
		c:tell("fallen", { at = shotAt })
		if by and World.hostile(c.caster, by) then
			c:silence(by, 1)
			c:add(by, 2)
			c:tell("muted", { target = by, time = 1 })
		end
		if caught == 1 then
			c:mana(12)
		end
	end
	c:guard({
		time = time,
		melee = false,
		look = "hush",
		onBlock = function(attacker: Model?)
			fall(c.root.Position + UP, attacker)
		end,
	})
	c:zone({
		host = c.caster,
		radius = 13,
		time = time,
		every = 0.05,
		look = "none",
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) then
				shot.alive = false
				fall(shot.at, shot.caster)
			end
		end,
	})
end

-- High ----------------------------------------------------------------------------------------------------------------------

-- Heads get heavy the longer they listen; after two seconds they sleep.
Sound["Lullaby"] = function(c)
	local radius = 16 * swell(c)
	local heard: { [Model]: number } = {}
	local pace = c:buff({ time = 3.1, speed = 0.6, look = "" })
	local zone = c:zone({
		host = c.caster,
		radius = radius,
		time = 3.1,
		every = 0.25,
		look = "lullaby",
		onTick = function(target: Model)
			local so = (heard[target] or 0) + 0.25
			heard[target] = so
			c:slow(target, math.max(0.5, 1 - so * 0.22), 0.5)
			if so % 1 == 0 then
				c:hit(target, 3, { look = "nod" }, nil, true)
			end
			if so == 2 then
				sleep(c, target, 4, 1)
			end
		end,
	})
	while c.held and zone.alive do
		c:wait(0.1)
	end
	pace.stop()
	c:stop(zone)
end

-- A temple bell drops over you. Nothing gets in; every blow makes it toll. Pressing again lifts it.
Sound["Bronze Bell"] = function(c)
	local wide = swell(c)
	c:burst({ radius = 7, damage = 8, push = 26, look = "drop" })
	c:buff({ time = 3, speed = 0, look = "" })
	local last = 0
	local guard = c:guard({
		time = 3,
		look = "bell",
		onBlock = function()
			if os.clock() - last < 0.25 then
				return
			end
			last = os.clock()
			c:burst({ radius = 10 * wide, damage = 6, push = 44, look = "toll" })
		end,
		onEnd = function()
			c:slow(c.caster, 1, 0.05)
			if c:alive() then
				c:burst({ radius = 11 * wide, damage = 14, push = 40, lift = 12, look = "toll" })
			end
		end,
	})
	c:recast(2.9, function()
		guard.stop()
	end)
end

-- One long note: friends stand firm, monsters come for you, nobody stays unseen.
Sound["Watchman's Horn"] = function(c)
	local at, reach, lasts = c.root.Position, 26 * swell(c), 5
	c:tell("horn", { at = at, radius = reach, time = 0.9 })
	for _, friend in c:allies(at, reach) do
		if not friend:HasTag("Summon") then
			c:buff({ target = friend, time = lasts, armour = 0.75, look = "firm" })
		end
	end
	local called: { Model } = {}
	for _, target in c:enemies(at, reach) do
		if c:hit(target, 6, { look = "called" }, at, true) > 0 then
			table.insert(called, target)
			c:reveal(target)
			c:buff({ target = target, time = 3, look = "outlined" })
		end
	end
	c:every(0.5, lasts * 2, function()
		for _, target in called do
			lure(target, c.root.Position)
		end
		return nil
	end)
end

-- Three small players follow you: the drum shields, the flute heals, the lute shoots.
Sound["Little Orchestra"] = function(c)
	local time = 12 * swell(c)
	local function player(
		look: string,
		right: number,
		back: number,
		fly: number,
		every: number,
		act: (Cast.Thing) -> ()
	)
		local one = c:minion({
			at = c:front(-back, right),
			time = time,
			health = 24,
			size = 2.4,
			fly = fly,
			speed = 24,
			every = every,
			sight = 45,
			look = look,
			tag = "player",
			act = act,
		})
		c:every(0.15, math.ceil(time / 0.15), function()
			if not one.alive then
				return false
			end
			one.data.goal = (c.root.CFrame * CFrame.new(right, 0, back)).Position
			return nil
		end)
	end
	player("lute", 4.5, 2.5, 0, 1, function(minion: Cast.Thing)
		task.wait(toBeat())
		local target = c:enemies(minion.at, 45)[1]
		if minion.alive and target then
			c:tell("play", { at = minion.at })
			c:shot({
				from = minion.at + UP * 0.8,
				home = target,
				dir = c:at(target) - minion.at,
				damage = 7,
				speed = 60,
				look = "note",
			})
		end
	end)
	player("drum", -4.5, 2.5, 0, 3, function(minion: Cast.Thing)
		c:tell("play", { at = minion.at })
		for _, friend in c:allies(minion.at, 14) do
			if not friend:HasTag("Summon") then
				c:guard({ target = friend, time = 2.9, pool = 10, look = "beatShield" })
			end
		end
	end)
	player("flute", 0, 5, 3, 2, function(minion: Cast.Thing)
		local weakest: Model?, least = nil, 0.995
		for _, friend in c:allies(minion.at, 24) do
			local humanoid = World.living(friend)
			if humanoid and not friend:HasTag("Summon") and humanoid.Health / humanoid.MaxHealth < least then
				weakest, least = friend, humanoid.Health / humanoid.MaxHealth
			end
		end
		if weakest then
			c:tell("play", { at = minion.at })
			c:tell("tune", { from = minion.at, target = weakest, time = 0.4 })
			c:heal(weakest, 9, "sung")
		end
	end)
end

-- Six soft notes while the ring walks with you; on the seventh, walls of air fall inward.
Sound["Seventh Blast"] = function(c)
	local radius = 14 * swell(c)
	local walks = c.root:IsDescendantOf(c.caster) -- a replayed one stays where it was sung
	local march = c:zone({
		host = if walks then c.caster else nil,
		at = c:floor(c.root.Position),
		radius = radius,
		time = 3.3,
		every = 1,
		look = "march",
	})
	c:every(0.45, 6, function(i)
		c:tell("blast" .. i, { base = "blast", at = c:floor(c.root.Position), radius = radius, amount = i })
		return nil
	end)
	c:wait(3)
	c:stop(march)
	local at = c:floor(c.root.Position)
	for _, thing in c:find(nil, at, radius + 6) do
		if thing.model and World.hostile(c.caster, thing.owner) then
			c:stop(thing, "break")
		end
	end
	for _, target in c:enemies(at, radius) do
		c:breakGuard(target)
	end
	c:burst({
		at = at,
		radius = radius,
		damage = 40,
		lift = 26,
		look = "seventh",
		each = function(target: Model)
			c:pull(target, at, 30, 0.3)
		end,
	})
end

-- Everyone on the floor has to dance. Monsters can do nothing else; players are stung when they stand still on a beat.
Sound["Dance Fever"] = function(c)
	local at, radius = c:spot(32), 11 * swell(c)
	c:silence(c.caster, 3)
	c:zone({
		at = at,
		radius = radius,
		time = 3.2,
		every = 0.5,
		look = "floor",
		onEnter = function(target: Model)
			if not isPlayer(target) then
				c:stun(target, 3)
				c:buff({ target = target, time = 3, look = "dancing" })
			end
		end,
	})
	for _ = 1, 3 do
		c:wait(toBeat())
		c:tell("step", { at = at, radius = radius })
		for _, target in c:enemies(at, radius) do
			local root = World.root(target)
			if not isPlayer(target) then
				c:hit(target, 7, { lift = 14, look = "stung" }, at)
			elseif root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude < 3 then
				c:hit(target, 8, { look = "stung" }, at)
			end
		end
	end
end

-- Blows on the beat go on by themselves: a sweep, a flip, a spinning kick. One off the beat and it starts over.
Sound["Fighting Rhythm"] = function(c)
	local step, last, dancing = 0, 0, false
	local moves = { "sweep", "flip", "kick" }
	local function go(i: number)
		dancing = true
		c:burst({
			at = c.root.Position + c:flat() * 3,
			radius = if i == 3 then 9 else 7,
			damage = 6 + 4 * i,
			slow = if i == 1 then 0.6 else nil,
			lift = if i == 2 then 26 else nil,
			push = if i == 3 then 38 else nil,
			look = moves[i],
		})
		dancing = false
	end
	c:buff({
		time = 10 * swell(c),
		speed = 1.15,
		look = "rhythm",
		onHit = function()
			if dancing or os.clock() - last < 0.45 then
				return
			end
			last = os.clock()
			if onTime(last) then
				step = step % 3 + 1
				c:count(tostring(step))
				go(step)
			else
				step = 0
				c:count(nil)
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
	go(1)
end

-- The ground goes soft while you sing and lets go of everyone at the last note. One solid hit breaks the song.
Sound["Sung Into the Marsh"] = function(c)
	local at, radius = c:floor(c.root.Position), 17 * swell(c)
	local born, broken = os.clock(), false
	local listen = c:buff({
		time = 4.2,
		look = "",
		speed = 0.5,
		onHurt = function(_: Model?, damage: number)
			broken = broken or damage >= 12
		end,
	})
	local marsh = c:zone({
		at = at,
		radius = radius,
		time = 4.2,
		every = 0.5,
		look = "marsh",
		onTick = function(target: Model)
			local sung = os.clock() - born
			c:slow(target, math.max(if isPlayer(target) then 0.5 else 0.2, 0.85 - 0.18 * sung), 0.8)
			c:hit(target, 2, { layers = if sung % 1 < 0.5 then 1 else 0, look = "" }, at)
			if c:at(target).Y - at.Y > 5 then
				c:push(target, UP * -45, 0.12) -- nobody jumps out of a marsh
			end
		end,
	})
	while c.held and marsh.alive and not broken do
		c:wait(0.05)
	end
	listen.stop()
	c:slow(c.caster, 1, 0.05)
	c:stop(marsh)
	if broken then
		c:tell("choked", { at = at })
		return
	end
	local share = math.clamp((os.clock() - born) / 4, 0.25, 1)
	c:burst({ at = at, radius = radius, damage = 30 * share, lift = 30 + 26 * share, look = "lift" })
end

-- What you sang just now is played again, each song from the place where it was first sung.
Sound["The Conductor"] = function(c)
	local song = {}
	for _, one in c.mem.song or {} do
		if os.clock() - one.when < 45 then
			table.insert(song, one)
		end
	end
	if #song == 0 then
		table.insert(song, { name = "Clap Ring", at = c:front(-3, 5), when = 0 })
	end
	c:buff({ time = 8, speed = 0.6, look = "podium" })
	c:every(2, 4, function(i)
		local one = song[(i - 1) % #song + 1]
		c:tell("spot", { at = one.at, time = 1, amount = i })
		c:after(1, function()
			local again = c:like(one.name)
			again.power = c.power * 0.7
			again.held = false
			speakFrom(again, one.at)
			c:tell("replay", { at = one.at })
			Sound[one.name](again)
		end)
		return nil
	end)
end

return Sound
