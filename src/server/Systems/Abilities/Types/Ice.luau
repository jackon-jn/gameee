--!strict
-- What each Ice ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Ice stays: whatever is made here is a thing with the tag "ice" that can be stood on, hit and broken, and that Calving
-- finds. Chill has to be built up first: an enemy without any takes only small damage.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Ice: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local COLD = 9 -- the most one blow does to an enemy without Chill
local GLASS = 3 -- a body of water (Glass Body) freezes through

Cast.rules.Ice = function(c, target, damage)
	if c:marked(target, "glass") then
		return damage * GLASS
	end
	return if c:layers(target) > 0 then damage else math.min(damage * 0.6, COLD)
end

-- Shared --------------------------------------------------------------------------------------------------------------------

local function speedOf(model: Model): number
	local root = World.root(model)
	return if root then (root.AssemblyLinearVelocity * FLAT).Magnitude else 0
end

local function isPlayer(model: Model): boolean
	return Players:GetPlayerFromCharacter(model) ~= nil
end

local function foreign(c: Cast, shot: Cast.Shot): boolean
	return shot.caster ~= c.caster and World.hostile(c.caster, shot.caster)
end

-- Takes a shot out of the air.
local function catch(shot: Cast.Shot)
	shot.alive = false
	shot.cast:tell("shotEnd", { at = shot.at, shot = shot.id })
end

-- A floor that carries off everyone who runs on it; walking is safe.
local function slick(c: Cast, at: Vector3, radius: number, time: number, look: string): Cast.Thing
	local slid: { [Model]: number } = {}
	return c:zone({
		at = c:floor(at),
		radius = radius,
		time = time,
		every = 0.1,
		height = 3,
		tag = "ice",
		look = look,
		onTick = function(target: Model)
			local root = World.root(target)
			local person = isPlayer(target)
			if not root or speedOf(target) < (if person then 18 else 9) or os.clock() < (slid[target] or 0) then
				return
			end
			slid[target] = os.clock() + 2.5
			local way = (root.AssemblyLinearVelocity * FLAT).Unit
			c:tell("slide", { target = target, time = 1 })
			c:push(target, way * 30, if person then 0.7 else 1)
			c:add(target, 1)
		end,
	})
end

-- Water on the ground freezes to a floor, anyone's water.
local function seal(c: Cast, at: Vector3, radius: number)
	for _, pool in c:find("puddle", at, radius) do
		c:stop(pool, "freeze")
		slick(c, pool.at, pool.radius, 10, "floor")
	end
end

-- 1-5 -----------------------------------------------------------------------------------------------------------------------

-- Five needles that stay in what they hit.
Ice["Needle Fan"] = function(c)
	local count: { [Model]: number } = {}
	c:volley(5, 7, 0, {
		speed = 120,
		range = 62,
		radius = 0.9,
		damage = 6,
		layers = 0,
		look = "needle",
		onHit = function(target: Model)
			count[target] = (count[target] or 0) + 1
			if count[target] > 3 then -- five at arm's length would freeze at once
				return
			end
			c:add(target, 1)
			local stuck: Cast.Buff
			stuck = c:buff({
				target = target,
				time = 6,
				every = 0.1,
				look = "stuck",
				onTick = function()
					if speedOf(target) > 45 then -- a roll or a dash knocks it out
						c:take(target, 1)
						stuck.stop()
					end
				end,
			})
		end,
	})
end

-- Skates on a rail that grows ahead of the feet. The rail stays, and carries anyone.
Ice["Rink Rail"] = function(c)
	local STEP = 5.5
	local rail: { Cast.Thing } = {}
	local way = c:flat()
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	force.MaxAxesForce = Vector3.new(1e6, 0, 1e6) -- gravity stays
	force.VectorVelocity = way * 38
	force.Parent = c.root
	-- The turn is a constraint too: placing the body from here every frame would hold it where it stands.
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.Responsiveness = 40
	turn.CFrame = CFrame.lookAlong(Vector3.zero, way)
	turn.Parent = c.root
	c:tell("skate", { target = c.caster, time = 3 })
	local last: Vector3? = nil
	local ends = os.clock() + 3
	c:every(0.25, 32, function()
		for _, model in World.around(c.caster, c.root.Position, 90, "all") do
			for _, piece in rail do
				local at = c:at(model)
				if
					piece.alive
					and model ~= c.caster
					and ((at - piece.at) * FLAT).Magnitude < 3.6
					and math.abs(at.Y - piece.at.Y) < 5
				then
					c:slow(model, 1.45, 0.4)
					break
				end
			end
		end
		return nil
	end)
	while c.held and c:alive() and os.clock() < ends do
		local want = (c.aim - c.root.Position) * FLAT
		if want.Magnitude > 2 then
			local turned = way:Lerp(want.Unit, 0.16)
			way = if turned.Magnitude > 0.05 then turned.Unit else want.Unit
		end
		force.VectorVelocity = way * 38
		turn.CFrame = CFrame.lookAlong(Vector3.zero, way)
		local foot = c:floor(c.root.Position + way * 3.4)
		if (not last or (foot - last).Magnitude >= STEP) and math.abs(foot.Y - c.root.Position.Y) < 6 then
			last = foot
			table.insert(
				rail,
				c:wall({
					at = foot,
					dir = way,
					length = 3,
					height = 0.3,
					thick = STEP + 0.6,
					time = 5,
					health = 14,
					tag = "ice",
					look = "rail",
				})
			)
			seal(c, foot, 2)
		end
		if World.ray(c.root.Position, way * 3) then
			break
		end
		task.wait()
	end
	force:Destroy()
	turn:Destroy()
	attachment:Destroy()
	c:tell("stopSkate", { target = c.caster })
end

-- Three blocks of ice jump up, each taller. Whoever stands there goes up and off.
Ice["Winter Stair"] = function(c)
	local dir = c:flat()
	local from = c.root.Position
	for i = 1, 3 do
		local at = c:floor(from + dir * (2.5 + 5 * i))
		local tall = 4 * i
		c:tell("square", { at = at, dir = dir, radius = 2.5, time = 0.3 })
		c:after(0.3, function()
			for _, target in c:enemies(at + UP * 2, 3.4) do
				c:hit(target, 14, { layers = 2, push = dir:Cross(UP) * 22, lift = 30 + 8 * i }, at)
			end
			c:wall({
				at = at,
				dir = dir,
				length = 5,
				height = tall,
				thick = 5,
				time = 8,
				health = 90,
				tag = "ice",
				look = "block",
			})
			seal(c, at, 3)
		end)
		c:wait(0.2)
	end
end

-- The blade stops on the arm, and the frost goes up it.
Ice["Rime Catch"] = function(c)
	local caught = false
	c:guard({
		time = 0.45,
		ranged = false,
		once = true,
		look = "arm",
		onBlock = function(attacker: Model?)
			caught = true
			if attacker then
				c:tell("rime", { target = attacker, from = c.root.Position, time = 1 })
				c:add(attacker, 2)
				c:rooted(attacker, 1)
				c:silence(attacker, 1)
			end
		end,
	})
	c:wait(0.5)
	if not caught then
		c:cooldown(6)
	end
end

Ice["Black Ice"] = function(c)
	local at = c:spot(26)
	slick(c, at, 6, 12, "black")
	seal(c, at, 6)
end

-- 6-10 ----------------------------------------------------------------------------------------------------------------------

-- Leaves the own shape behind, in snow.
Ice["Snow Maiden"] = function(c)
	local at = c.root.Position
	c:minion({
		at = at,
		time = 10,
		health = 8,
		goal = "stay",
		speed = 0,
		tag = "ice",
		look = "maiden",
		every = 1.5,
		act = function(maiden: Cast.Thing)
			for _, target in c:enemies(maiden.at, 7) do
				if c:layers(target) < 4 then -- she chills, she does not freeze
					c:add(target, 1)
				end
			end
		end,
		onEnd = function(maiden: Cast.Thing)
			local humanoid = maiden.model and maiden.model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health <= 0 then
				c:burst({ at = maiden.at, radius = 9, damage = 14, layers = 2, look = "flakes" })
			end
		end,
	})
	c:hide(1)
	c:dash({ dir = -c:flat(), distance = 11, time = 0.22, look = "" })
end

-- One long breath from left to right. It lies on the ground: who is in the air is not caught.
Ice["Breath of the White Lady"] = function(c)
	local REACH, WIDE, TIME = 24, 130, 0.55
	local dir = c:flat()
	c:tell("breath", { at = c.root.Position, dir = dir, radius = REACH, angle = WIDE, time = TIME })
	local seen: { [Model]: boolean } = {}
	c:every(TIME / 8, 8, function(i)
		local from = c.root.Position
		local a = math.rad(WIDE) * (0.5 - (i - 0.5) / 8)
		local way = CFrame.fromAxisAngle(UP, a):VectorToWorldSpace(dir)
		for _, target in c:enemies(from, REACH) do
			local move = (c:at(target) - from) * FLAT
			local humanoid = World.living(target)
			local flying = humanoid and humanoid.FloorMaterial == Enum.Material.Air and isPlayer(target)
			if
				not seen[target]
				and not flying
				and (move.Magnitude < 3 or move.Unit:Dot(way) > math.cos(math.rad(12)))
			then
				seen[target] = true
				c:hit(target, 12, { layers = 2, root = if isPlayer(target) then 0.8 else 1, look = "hem" })
			end
		end
		for far = 6, REACH, 6 do
			seal(c, from + way * far, 2)
		end
		return nil
	end)
end

-- A tap. The line creeps to them, waits, and what is cold in them goes to pieces.
Ice["Hairline Crack"] = function(c)
	local target = c:target(32)
	local at = if target then c:at(target) else c:spot(20)
	c:tell("crack", { at = c.root.Position, to = at, target = target, time = 0.6 })
	if not target then
		return
	end
	c:wait(0.6)
	local chill = c:layers(target)
	c:tell("shatter", { target = target, at = c:at(target), radius = chill })
	c:hit(target, 8 + 7 * chill, { layers = 0, look = "" })
	c:take(target, chill)
end

-- One plate for every second of standing still. The first step throws them off.
Ice["Plate on Plate"] = function(c)
	local plates: { Cast.Buff } = {}
	local still, ends = os.clock(), os.clock() + 14
	c:tell("still", { target = c.caster, time = 1 })
	while c:alive() and os.clock() < ends do
		if speedOf(c.caster) > 4 then
			if #plates > 0 then
				break
			end
			still = os.clock()
		elseif #plates < 5 and os.clock() - still >= 1 then
			still = os.clock()
			table.insert(plates, c:buff({ time = ends - os.clock(), armour = 0.87, look = "plate" }))
			c:count(tostring(#plates))
		end
		task.wait(0.1)
	end
	c:count(nil)
	local n = #plates
	for _, plate in plates do
		plate.stop()
	end
	if n > 0 and c:alive() then
		c:burst({
			at = c.root.Position,
			radius = 5 + 1.2 * n,
			damage = 5 * n,
			layers = 1 + n // 3,
			push = 20,
			look = "shed",
		})
	end
end

-- A heavy round stone: out along the floor, and home again.
Ice["Curling Stone"] = function(c)
	local TALL = 3.4
	local dir = c:flat()
	local pos = c:floor(c.root.Position + dir * 6)
	local stone = c:wall({
		at = pos,
		dir = dir,
		length = 5.4,
		height = TALL,
		thick = 5.4,
		time = 6,
		health = 160,
		tag = "ice",
		look = "stone",
	})
	local out, gone, speed = true, 0, 46
	local seen: { [Model]: boolean } = {}
	while stone.alive and stone.model and stone.model.PrimaryPart do
		local dt = task.wait()
		local body = stone.model and stone.model.PrimaryPart
		if not body then
			break -- broken while we waited
		end
		speed = math.max(speed - 9 * dt, 20)
		local home = (c.root.Position - pos) * FLAT
		if not out then
			if home.Magnitude < 7 or not c:alive() then
				break
			end
			dir = home.Unit
		end
		local step = speed * dt
		gone += step
		if out and (gone > 46 or World.ray(pos + UP * 1.5 + dir * 2.9, dir * (step + 0.4))) then
			out, speed, seen = false, 40, {}
			c:tell("knock", { at = pos + dir * 2.7 + UP * 1.5, dir = -dir })
			continue
		end
		pos = World.floor(pos + dir * step, 1) -- from inside the stone, or it would climb on its own top
		stone.at = pos
		body.CFrame = CFrame.lookAlong(pos + UP * TALL / 2, dir)
		for _, target in c:enemies(pos + UP * 1.5, 3.6) do
			if not seen[target] then
				seen[target] = true
				c:hit(target, 15, { layers = 2, push = dir * 48, lift = 12 }, pos)
			end
		end
	end
	if stone.alive then
		c:stop(stone)
	end
end

-- 11-15 ---------------------------------------------------------------------------------------------------------------------

-- Three hares run to whoever is near, hidden ones first, and sit down beside them.
Ice["Snowfield Hares"] = function(c)
	local taken: { [Model]: boolean } = {}
	for i = 1, 3 do
		local prey: Model? = nil
		local hare: Cast.Thing
		hare = c:minion({
			at = c:front(4, (i - 2) * 3),
			time = 10,
			health = 4,
			speed = 34,
			size = 1.6,
			goal = "stay",
			sight = 90,
			every = 0.2,
			tag = "hare",
			look = "hare",
			act = function()
				if prey and not World.living(prey) then
					prey = nil
				end
				if not prey then
					for _, wanted in { true, false } do -- hidden ones first
						for _, target in c:enemies(hare.at, 90) do
							if not prey and not taken[target] and (target:GetAttribute("Hidden") ~= nil) == wanted then
								prey = target
								taken[target] = true
							end
						end
					end
				end
				if not prey then
					hare.data.goal = c.root.Position + c:flat() * 24 + c:flat():Cross(UP) * (i - 2) * 12
					return
				end
				local at = c:at(prey)
				hare.data.goal = at + Vector3.new(math.cos(i * 2.1), 0, math.sin(i * 2.1)) * 3.5
				if ((at - hare.at) * FLAT).Magnitude < 6 then
					c:reveal(prey)
					if os.clock() > (hare.data.told or 0) then
						hare.data.told = os.clock() + 1.5
						c:tell("found", { target = prey, at = hare.at, time = 1.6 })
					end
				end
			end,
		})
	end
end

-- Blowing snow that hides everyone in it. Only the footprints show.
Ice["Whiteout"] = function(c)
	local last: { [Model]: Vector3 } = {}
	local beats = 0
	c:zone({
		at = c:floor(c.root.Position),
		radius = 17,
		time = 6,
		every = 0.25,
		tag = "ice",
		look = "whiteout",
		onBeat = function(zone: Cast.Thing)
			beats += 1
			for _, model in World.around(c.caster, zone.at, zone.radius, "all") do
				c:hide(0.6, model)
				local at = c:at(model)
				if not last[model] or (at - last[model]).Magnitude > 2.4 then
					local dir = if last[model] then at - last[model] else c:flat()
					last[model] = at
					c:tell("print", { at = c:floor(at), dir = dir })
				end
				if beats % 8 == 0 and World.hostile(c.caster, model) then
					c:add(model, 1)
				end
			end
		end,
	})
end

-- A sheet of clear ice. The first shot goes straight back where it came from.
Ice["Clear Pane"] = function(c)
	local dir = c:flat()
	local pane: Cast.Thing
	local at = c:floor(c:front(5))
	pane = c:wall({
		at = at,
		dir = dir,
		length = 10,
		height = 8,
		thick = 0.5,
		time = 10,
		health = 6,
		tag = "ice",
		look = "pane",
		onShot = function(shot: Cast.Shot)
			if not pane.alive or not foreign(c, shot) or shot.velocity:Dot(dir) > 0 then
				return -- only its front gives shots back
			end
			c:tell("web", { at = shot.at, dir = dir, time = 0.5 })
			c:turn(shot, -shot.velocity, c.caster)
			c:stop(pane, "break")
			for _, target in c:enemies(at, 9) do
				c:add(target, 2)
			end
		end,
	})
	pane.radius = 1.5 -- a shot has to come close to the sheet itself
	pane.data.to = at + UP * 6
end

-- An egg of milky ice. Nothing gets in, nothing gets out, and it heals.
Ice["Hush Cocoon"] = function(c)
	local friend = c:friend(16)
	local own = friend == c.caster
	local egg = c:guard({ target = friend, time = if own then 3.1 else 2.5, pool = 80, look = "cocoon" })
	local ends = os.clock() + (if own then 3 else 2.5)
	while egg.alive and c:alive() and os.clock() < ends and (not own or c.held) do
		c:slow(friend, 0, 0.3)
		c:silence(friend, 0.3)
		c:heal(friend, if own then 3 else 4, "")
		c:wait(0.25)
	end
	egg.stop()
end

-- Half of every wound is felt later.
Ice["Numbing Frost"] = function(c)
	local friend = c:friend(14)
	local owed = 0
	c:buff({
		target = friend,
		time = 5,
		armour = 0.5,
		look = "numb",
		onHurt = function(_, damage)
			owed += damage -- as much was held back as came through
			c:tell("owe", { target = friend })
		end,
		onEnd = function()
			if owed < 1 then
				return
			end
			c:tell("thaw", { target = friend, time = 6 })
			local part = owed / 12
			task.spawn(function() -- owed even when the caster is gone
				for _ = 1, 12 do
					local humanoid = World.living(friend)
					if not humanoid then
						return
					end
					humanoid.Health = math.max(1, humanoid.Health - part) -- pain that comes late never kills
					task.wait(0.5)
				end
			end)
		end,
	})
end

-- 16-20 ---------------------------------------------------------------------------------------------------------------------

-- Every blow that lands makes the blade longer. The fifth breaks it.
Ice["Brittle Blade"] = function(c)
	local mem = c.mem
	if os.clock() - (mem.swung or 0) > 12 then
		mem.grown = 0
	end
	mem.swung = os.clock()
	local grown = mem.grown or 0
	local reach = 8 + 1.2 * grown
	c:tell("swing", { at = c.root.Position, dir = c:flat(), radius = reach, grown = grown })
	local landed, blocked = nil :: Model?, false
	for _, target in c:enemies(c.root.Position, reach) do
		local move = (c:at(target) - c.root.Position) * FLAT
		if move.Magnitude < 3 or move.Unit:Dot(c:flat()) > 0.35 then
			if c:hit(target, 11 + 3 * grown, { push = 12 }) > 0 then
				landed = landed or target
			else
				blocked = true
			end
		end
	end
	if landed then
		grown += 1
	end
	if grown >= 5 or (blocked and not landed) then
		local whole = grown >= 5
		local at = if landed then c:at(landed) else c.root.Position + c:flat() * 5
		c:burst({
			at = at,
			radius = if whole then 9 else 4,
			damage = if whole then 16 else 5,
			layers = if whole then 2 else 1,
			look = if whole then "snap" else "chip",
		})
		grown = 0
	end
	mem.grown = grown
	c:count(if grown > 0 then tostring(grown) else nil)
end

-- All your ice groans, and a second later it lets go.
Ice["Calving"] = function(c)
	local pieces = {}
	for _, piece in c:find("ice", c.root.Position, 120, true) do
		if #pieces < 14 then
			table.insert(pieces, piece)
			local size: Vector3? = piece.data.size
			c:tell("groan", { at = piece.at, radius = piece.radius, tall = if size then size.Y else 1, time = 1 })
		end
	end
	if #pieces == 0 then
		c:tell("nothing")
		c:cooldown(2)
		return
	end
	c:wait(1)
	local struck: { [Model]: number } = {}
	for _, piece in pieces do
		if piece.alive then
			local at = piece.at
			local radius = math.clamp(piece.radius + 3, 5, 10)
			c:stop(piece, "break")
			c:tell("calve", { at = at, radius = radius })
			for _, target in c:enemies(at + UP, radius) do
				local times = struck[target] or 0
				struck[target] = times + 1
				if times < 4 then
					c:hit(target, 26 / (1 + times), { layers = 1, push = 24, lift = 14 }, at)
				end
			end
			c:wait(0.05)
		end
	end
end

-- A shell of old blue ice. Blows leave blocks where they land.
Ice["First Giant"] = function(c)
	local last, blocks = 0, 0
	local shell: Cast.Buff
	c:tell("rise", { at = c.root.Position, time = 0.5 })
	shell = c:buff({
		time = 8,
		speed = 0.65,
		armour = 0.45,
		power = 1.25,
		every = 0.5,
		look = "giant",
		onHit = function(target: Model, _, kind: string)
			if kind ~= "weapon" or os.clock() - last < 0.5 or blocks >= 6 then
				return
			end
			last = os.clock()
			blocks += 1
			c:add(target, 1)
			c:wall({
				at = c:floor(c:at(target) + c:flat() * 3.4),
				dir = c:flat(),
				length = 3,
				height = 3,
				thick = 3,
				time = 6,
				health = 40,
				tag = "ice",
				look = "block",
			})
		end,
		onTick = function()
			if c:layers(c.caster, "Fire") > 0 then
				shell.ends -= 0.5 -- melts twice as fast
			end
		end,
	})
end

-- Everything that flies turns white and hangs there. Fighters go on.
Ice["The Held Breath"] = function(c)
	local at = c.root.Position
	c:tell("breathe", { at = at, radius = 26, time = 0.5 })
	c:wait(0.5)
	local ends = os.clock() + 3
	c:zone({
		at = at,
		radius = 26,
		time = 3,
		every = 1,
		tag = "breath",
		look = "silence",
		onShot = function(shot: Cast.Shot)
			local damage = math.max(shot.damage, 8)
			local spot = shot.at
			catch(shot)
			c:wall({
				at = spot - UP * 0.6,
				dir = shot.velocity,
				length = 3,
				height = 1.2,
				thick = 3,
				time = math.max(ends - os.clock(), 0.3),
				health = 1,
				tag = "ice",
				look = "hang",
				-- Whoever strikes it sends it on, the way the caster looks.
				onBreak = function()
					c:shot({
						from = spot,
						dir = c.aim - spot,
						speed = 90,
						range = 60,
						damage = damage,
						layers = 2,
						look = "needle",
					})
				end,
			})
		end,
	})
end

-- A ball of snow that grows while it is pushed, and takes along whoever it meets.
Ice["Rolling Snow"] = function(c)
	local size, away = 2, false
	local ball = c:minion({
		at = c:front(3.5),
		time = 6,
		health = 60,
		goal = "stay",
		speed = 0,
		size = 2,
		tag = "ice",
		look = "ball",
	})
	local root = ball.model and ball.model.PrimaryPart
	if not root then
		return
	end
	local dir, speed = c:flat(), 0
	local pos = c:front(3.5)
	local left = 1.5
	local carried: { [Model]: boolean } = {}
	while ball.alive and left > 0 do
		local dt = task.wait()
		if not away then
			if c.held and c:alive() then
				dir = c:flat()
				size = math.min(size + 2.8 * dt, 8)
				c:slow(c.caster, 0.7, 0.2)
				pos = c.root.Position + dir * (2 + size / 2)
			else
				away = true
				c:tell("off", { at = pos, dir = dir, radius = size })
			end
		else
			left -= dt
			speed = math.min(speed + 90 * dt, 46)
			if World.ray(pos, dir * (size / 2 + 0.5)) then
				break
			end
			pos += dir * speed * dt
		end
		root.Size = Vector3.one * size
		pos = c:floor(pos) + UP * size / 2
		root.CFrame = CFrame.lookAlong(pos, dir)
		ball.at = pos
		for _, target in c:enemies(pos, size / 2 + 0.8) do
			if away then
				if not carried[target] then
					carried[target] = true
					c:hit(target, 7 + 3 * size, { layers = if size > 5 then 3 else 1 }, pos)
				end
				c:push(target, dir * (speed + 6), 0.12)
			end
		end
	end
	if ball.alive then
		c:stop(ball, "break")
		c:burst({ at = pos, radius = size * 0.8 + 2, damage = 1.5 * size, layers = 1, push = 16, look = "burstSnow" })
	end
end

return Ice
