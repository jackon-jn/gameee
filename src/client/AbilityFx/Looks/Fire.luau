--!strict
-- How the four Fire abilities look: PROTOTYPE. Plain parts and the drawn flames that already exist, enough to read what
-- happens. The final models, motion and sounds replace this file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
type Look = (Fx) -> ()
type Piece = { at: CFrame, size: Vector3, color: Color3, round: boolean?, dull: boolean? }

local UP = Vector3.yAxis
local WHITE = Color3.fromHex("fffaf0")
local GOLD = Color3.fromHex("ffc94a")
local ORANGE = Color3.fromHex("ff7a2e")
local COAL = Color3.fromHex("2a1512")
local BLUE = Color3.fromHex("4aa8ff")

-- Shared pieces -------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number): Vector3
	local a = i / amount * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- 0 to 1: how much of something at this place may show, so that no fire hides the player's own view.
local function clear(at: Vector3): number
	return math.clamp(((workspace.CurrentCamera.CFrame.Position - at).Magnitude - 6) / 18, 0, 1)
end

local function flame(fx: Fx, at: Vector3, tall: number, time: number?)
	tall = math.min(tall, 1.5 + 14 * clear(at))
	fx:card("flame", {
		at = at,
		stand = true,
		size = tall * (0.8 + 0.3 * math.random()),
		tall = tall,
		time = time,
		fps = 15 + 7 * math.random(),
		mirror = math.random() < 0.5,
	})
end

-- A model of a few blocks that follows `place` (its size as second answer) until the look ends.
local function model(fx: Fx, pieces: { Piece }, place: () -> (CFrame?, number?), time: number?)
	local parts = {}
	for i, piece in pieces do
		local part = Kit.part("Piece")
		part.Transparency = 0
		part.Color = piece.color
		part.Material = if piece.dull then Enum.Material.Slate else Enum.Material.Neon
		part.Shape = if piece.round then Enum.PartType.Ball else Enum.PartType.Block
		parts[i] = part
	end
	fx:each(time, function(): boolean?
		local cf, size = place()
		if cf then
			for i, piece in pieces do
				parts[i].Size = piece.size * (size or 1)
				parts[i].CFrame = cf * (piece.at.Rotation + piece.at.Position * (size or 1))
			end
		end
		return nil
	end, function()
		for _, part in parts do
			part:Destroy()
		end
	end)
	return parts
end

local function rides(fx: Fx): () -> (CFrame?, number?)
	return function()
		return if fx.part.Parent then fx.part.CFrame else nil, 1
	end
end

local function hand(fx: Fx): CFrame?
	local arm = fx.caster:FindFirstChild("Right Arm") or fx.caster:FindFirstChild("RightHand")
	local root = fx.caster.PrimaryPart
	if arm and arm:IsA("BasePart") and root then
		return root.CFrame.Rotation + (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil
end

local function point(value: any, other: Vector3): Vector3
	return if typeof(value) == "Vector3" then value else other
end

-- Looks that every ability can cause ----------------------------------------------------------------------------------

local COMMON: { [string]: Look } = {
	fuel = function(fx)
		local a, r = Paint.ground(fx.at), fx.radius
		local b = if typeof(fx.data.to) == "Vector3" then Paint.ground(fx.data.to) else a
		local long = (b - a).Magnitude
		local amount = if long > 1 then math.clamp(math.ceil(long / 3), 2, 6) else math.clamp(math.floor(r), 3, 6)
		for i = 1, amount do
			local at = if long > 1 then a:Lerp(b, (i - 0.5) / amount) else a + round(i, amount, r * 0.55)
			flame(fx, at, 2.4 + r * 0.2)
			if long > 1 then
				fx:flat("markScorch", { at = at + UP * 0.06, size = r * 2.4, color = COAL, fadeOut = 0.5 })
			end
		end
		if long <= 1 then
			fx:flat("markScorch", { at = a + UP * 0.06, size = r * 2.3, color = COAL, fadeOut = 0.5 })
		end
		fx:onEnd(function(how)
			if how == "eaten" then
				fx:puff("ember", { at = a:Lerp(b, 0.5) + UP, amount = 14, dir = UP, spread = 30, speed = { 10, 24 } })
			end
		end)
	end,
	flare = function(fx)
		local from = point(fx.data.from, fx.at)
		local time = 0.45
		model(
			fx,
			{ { at = CFrame.new(), size = Vector3.one, color = GOLD, round = true } },
			(function()
				local started = os.clock()
				return function()
					local k = math.min(1, (os.clock() - started) / time)
					local goal = Paint.where(fx.target) or fx.at
					return CFrame.new(from:Lerp(goal, k * k) + UP * math.sin(k * math.pi) * 5), 1
				end
			end)(),
			time
		)
	end,
}

local Fire: { [string]: { [string]: Look } } = {}

-- The mage ------------------------------------------------------------------------------------------------------------

local function ball(size: number, color: Color3): Look
	return function(fx)
		model(fx, {
			{ at = CFrame.new(), size = Vector3.one * size, color = WHITE, round = true },
			{ at = CFrame.new(0, 0, size * 0.35), size = Vector3.one * size * 0.85, color = color, round = true },
		}, rides(fx))
		fx:stream(
			"flame",
			{ on = fx.part, rate = 40, scale = 0.6 + size * 0.3, dir = -fx.dir, spread = 12, color = color }
		)
		fx:light({ on = fx.part, range = 14 })
	end
end

Fire["Flicked Sun"] = {
	cast = function(fx)
		-- the wind-up: a sun grows on the fingers and turns from orange to blue
		local time = Abilities.BY_NAME[fx.name].move.hit or 0.5
		local started = os.clock()
		local parts: { Part }
		parts = model(fx, {
			{ at = CFrame.new(0, 0, -0.8), size = Vector3.one * 1.4, color = ORANGE, round = true },
			{ at = CFrame.new(0, 0, -0.8), size = Vector3.one * 1.5, color = WHITE, round = true },
		}, function()
			local k = math.clamp((os.clock() - started) / time, 0, 1)
			if parts then
				parts[1].Color = ORANGE:Lerp(BLUE, k)
				parts[2].Transparency = 0.6
			end
			return hand(fx), 0.3 + k
		end, time)
		fx:puff("ember", { at = fx:hand(), amount = 10 })
		fx:sound("guard_up", { volume = 0.5, pitch = 1.3 })
	end,
	sun = ball(2, BLUE),
}

-- A body catches fire.
local function lit(fx: Fx)
	local at = Paint.ground(Paint.where(fx.target) or fx.at)
	flame(fx, at, 8, 0.6)
	fx:puff("ember", { at = at + UP * 2, amount = 10, dir = UP, spread = 40 })
end

Fire["Flicked Sun"].lit = lit
Fire["Flicked Sun"].run = function(fx)
	-- fire runs over the ground and leaves a line of flames, higher with every body
	local from, to = Paint.ground(point(fx.data.from, fx.at)), Paint.ground(fx.at)
	local size = math.max(1, fx.radius)
	local amount = math.clamp(math.ceil((to - from).Magnitude / 3), 2, 6)
	for i = 1, amount do
		fx:after(math.max(fx.time, 0.03) * i / amount, function()
			flame(fx, from:Lerp(to, i / amount), 3 + size * 1.5, 0.7)
		end)
	end
	fx:light({ range = 12 + size * 3 })
	fx:sound("snap", { volume = 0.4, pitch = 0.8 + size * 0.1 })
end

Fire["Gathering Flame"] = {
	gather = function(fx)
		local part = fx.part
		part.CFrame = CFrame.new(Paint.ground(fx.at))
		local flames = {}
		for i = 1, 36 do
			local piece = Kit.part("Flame")
			piece.Shape = Enum.PartType.Ball
			piece.Material = Enum.Material.Neon
			piece.Color = if i % 3 == 0 then GOLD else ORANGE
			piece.Transparency = 0.35
			flames[i] = piece
		end
		-- a leaning, turning column of fire that follows the hand; ponytail: plain balls until the real flame is made
		fx:each(nil, function(_, dt, age)
			local goal = fx.data.goal
			if typeof(goal) == "Vector3" then
				part.CFrame = CFrame.new(part.Position:Lerp(goal, math.min(1, dt * 12)))
			end
			local r = (fx.data.size or fx.radius) * math.min(1, age * 5)
			for i, piece in flames do
				-- each spark climbs and turns, wide at the foot and thin at the top
				local k = (i / 36 + age * 0.9) % 1
				local wide = r * 0.32 * (1 - 0.75 * k)
				local a = age * 6 + i * 2.4 + k * 5
				local sway = Vector3.new(math.cos(a), 0, math.sin(a)) * r * (0.8 - 0.65 * k)
				local at = part.Position + sway + UP * (wide * 0.4 + k * r * 2)
				piece.Size = Vector3.one * wide
				piece.Transparency = 1 - 0.7 * clear(at)
				piece.CFrame = CFrame.new(at)
			end
			return nil
		end, function()
			for _, piece in flames do
				piece:Destroy()
			end
		end)
		fx:stream("flame", { on = part, rate = 45, area = fx.radius, scale = 2.4, dir = UP, spread = 14 })
		fx:stream("ember", { on = part, rate = 30, area = fx.radius * 1.6, dir = UP, spread = 30 })
		fx:light({ on = part, range = 30 })
		fx:sound("trap_set")
		fx:hum(nil, 0.5)
	end,
	flareup = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		for i = 1, 8 do
			flame(fx, floor + round(i, 8, r * 0.7), r * 1.8, 0.8)
		end
		fx:puff("ember", { at = floor + UP * 3, amount = 30, area = r, dir = UP, spread = 40 })
		fx:light({ range = 40 })
		fx:shake(0.25, fx.at)
		fx:sound("trap_go", { volume = 0.6 })
	end,
	lit = lit,
}

Fire["Flashover"] = {
	flash = function(fx)
		-- no blast: the whole floor stands in flames at the same moment, then it is black
		local floor, r = Paint.ground(fx.at), fx.radius
		local hot = math.clamp((fx.data.fires or 0) / 8, 0, 1)
		fx:mark("scorch", { at = floor, size = r * 2, time = 5, color = COAL })
		for ring = 1, 3 do
			local amount = ring * 5
			for i = 1, amount do
				flame(fx, floor + round(i + ring * 0.4, amount, r * (ring - 0.4) / 2.8), 18 + 20 * hot, 0.9)
			end
		end
		fx:puff("ember", { at = floor + UP * 4, amount = 60, area = r, dir = UP, spread = 25 })
		fx:light({ range = 60 })
		fx:shake(0.35 + 0.3 * hot, fx.at)
		fx:sound("trap_go", { volume = 0.9, pitch = 0.8 })
	end,
	rim = function(fx)
		local r, floor, amount = fx.radius, Paint.ground(fx.at), 28
		local posts = {}
		for i = 1, amount do
			local part = Kit.part("Rim")
			part.Color, part.Material = if i % 2 == 0 then ORANGE else GOLD, Enum.Material.Neon
			part.Transparency = 0.35
			posts[i] = part
		end
		fx:each(nil, function(_, _, age)
			for i, part in posts do
				local out = round(i, amount, 1)
				local tall = (2.5 + math.sin(age * 9 + i * 1.7)) * math.min(1, age * 5)
				part.Size = Vector3.new(r * 0.19, math.max(0.1, tall), 0.8)
				part.CFrame = CFrame.lookAlong(floor + out * r + UP * tall / 2, out)
			end
			return nil
		end, function()
			for _, part in posts do
				part:Destroy()
			end
		end)
		for i = 1, 10 do
			flame(fx, floor + round(i, 10, r), 4)
		end
		fx:hum(nil, 0.4)
	end,
	lit = lit,
}

Fire["Rekindle"] = {
	kindle = function(fx)
		local floor = Paint.ground(fx.at)
		fx:puff("glow", { at = floor + UP * 2, amount = 2, scale = 4, color = WHITE })
		flame(fx, floor, 6, 0.4)
		fx:light({ range = 18 })
	end,
	rekindle = function(fx)
		local from, floor = point(fx.data.from, fx.at), Paint.ground(fx.at)
		fx:puff("ember", { at = from, amount = 16, dir = UP, spread = 60 })
		for i = 1, 9 do
			flame(fx, floor + round(i, 9, 9), 8, 0.6)
		end
		fx:puff("ember", { at = floor + UP * 2, amount = 30, area = 8, dir = UP, spread = 40 })
		fx:mark("scorch", { at = floor, size = 24, time = 2, color = COAL })
		fx:light({ range = 30 })
		fx:shake(0.2, fx.at)
		fx:sound("trap_go", { volume = 0.6, pitch = 1.2 })
	end,
	lit = lit,
}

for _, looks in Fire do
	for look, draw in COMMON do
		looks[look] = looks[look] or draw
	end
end

return Fire
