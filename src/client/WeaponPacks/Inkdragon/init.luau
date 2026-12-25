--!strict
-- How the Inkdragon looks in play: every cut is a brush stroke of black ink with one line of light along it. The strokes are
-- made by Ink, the dragon by Dragon, the opening and the summon by Show, the sounds by Voice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Feel = require(Client.Feel)
local Ink = require(script.Ink)
local Kit = require(Client.FireballFx.Kit)
local Ribbon = require(Shared.Ribbon)
local Show = require(script.Show)
local Sight = require(script.Sight)
local SlashPath = require(Shared.SlashPath)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)
local Voice = require(script.Voice)
local WeaponAnims = require(Shared.WeaponAnims)
local WeaponStyles = require(Shared.WeaponStyles)

local ID = "Inkdragon"
local rad = math.rad
local UP = Vector3.yAxis

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local function bodyOf(char: Model): BasePart?
	return (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart) :: BasePart?
end

-- What is worn --------------------------------------------------------------------------------------------------------------

-- The braided cord with its brush of hair: `step(dt, at, body)`, `at` = where the handle is drawn.
local function cord(model: Model, root: BasePart): ((number, CFrame, { any }) -> ())?
	local part = model:FindFirstChild("Tassel") :: BasePart?
	local weld = part and part:FindFirstChildOfClass("Weld")
	if not part or not weld then
		return nil
	end
	local bones: { Bone } = {}
	for _, bone in part:GetDescendants() do
		if bone:IsA("Bone") then
			table.insert(bones, bone)
		end
	end
	if #bones < 2 then
		return nil
	end
	table.sort(bones, function(a, b)
		return a.Name < b.Name
	end)
	local rest = weld.C0 -- `Sight` moves the weld, and the cord goes along with it
	local knot = CFrame.new(part:GetAttribute("Middle") :: Vector3)
	local ribbon = Ribbon.new(#bones, part.Size.Y / (#bones - 1), root.CFrame * knot)
	return function(dt, at, body)
		Ribbon.step(ribbon, dt, at * knot, body)
		local base = at * rest
		for i, frame in Ribbon.frames(ribbon) do
			local bone = bones[i]
			bone.Transform = (base * bone.CFrame):Inverse() * frame * CFrame.Angles(0, math.pi, 0)
		end
	end
end

-- Along the back of the blade, s = 0 at the guard and 1 at the points.
local function spine(s: number): Vector3
	return Vector3.new(-0.3 - 0.42 * s * s, 1 + 4.7 * s, 0)
end

local function wear(held: Held, model: Model): SoulKit.Worn?
	local root = held.root
	local swing = cord(model, root)
	-- ink that runs along the blade from the guard to the points
	local runs: { Ink.Strip } = {}
	for i = 1, 2 do
		local run = Ink.strip(root, 4, if i == 1 then Ink.DRY else Ink.TORN, Ink.BLACK, 0)
		local off = if i == 1 then -0.05 else 0.12
		Ink.lay(run, function(s)
			return spine(s) + Vector3.new(off, 0, 0)
		end, if i == 1 then 0.62 else 0.42, nil, 0.3)
		Ink.wipe(run, 0, 1, 1)
		runs[i] = run
	end
	local light = Ink.strip(root, 1, Ink.EDGE, Ink.JADE, 1)
	Ink.lay(light, function(s)
		return spine(s * 0.8) + Vector3.new(0.1, 0, 0)
	end, 0.24)
	Ink.wipe(light, 0, 1, 1)
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(-0.4, 5.4, 0)
	tip.Parent = root
	local lamp = Instance.new("PointLight") -- a little light on the one who holds it, at night
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Ink.GLOW, 9, 0, false
	lamp.Parent = tip
	local drip = Ink.drip()
	drip.Rate = 0
	drip.Parent = tip
	-- a line of ink winds round the forearm of the sword's hand
	local arm = held.char:FindFirstChild("Right Arm") :: BasePart?
	local line: Ink.Strip? = nil
	if arm then
		local wound = Ink.strip(arm, 7, Ink.WET, Ink.BLACK, 0)
		Ink.lay(wound, function(s)
			local a = s * rad(610)
			return Vector3.new(math.cos(a) * 0.72, -0.95 + 1.35 * s, math.sin(a) * 0.72)
		end, 0.34)
		Ink.wipe(wound, 0, 0, 1)
		line = wound
	end

	local level, t = 0, 0
	return {
		step = function(dt, goal, power, pose)
			dt = math.clamp(dt, 1e-3, 0.1)
			t += dt
			level += math.clamp(goal - level, -dt / 0.25, dt / 0.35)
			if swing then
				swing(dt, if pose then pose.at else root.CFrame, if pose then pose.body else {})
			end
			for i, run in runs do
				Ink.wipe(run, 0, level * 1.1, 0.1)
				for k, beam in run.beams do
					beam:SetTextureOffset((1 - k / 4 - t * (if i == 1 then 0.55 else 0.9)) % 1)
				end
			end
			-- the light creeps down the blade as the strokes add up
			Ink.wipe(light, 0, level * (0.25 + 0.85 * power), 0.45 - 0.35 * power)
			drip.Rate = if level > 0.9 then (2.5 + 7 * power) * math.max(held.scale, 0.5) else 0
			lamp.Brightness = level * (0.6 + 0.8 * power)
			if line then
				Ink.wipe(line, 0, level * 1.1, 0)
			end
		end,
		drop = function()
			tip:Destroy()
			for _, strip in { runs[1], runs[2], light, line or light } do
				for _, beam in strip.beams do
					beam:Destroy()
				end
				for _, node in strip.nodes do
					node:Destroy()
				end
			end
		end,
	}
end

local function back(model: Model, root: BasePart): SoulKit.Worn?
	local swing = cord(model, root)
	if not swing then
		return nil
	end
	return {
		step = function(dt, _goal, _power, pose)
			swing(math.clamp(dt, 1e-3, 0.1), if pose then pose.at else root.CFrame, if pose then pose.body else {})
		end,
		drop = function() end,
	}
end

-- Cuts ----------------------------------------------------------------------------------------------------------------------

local WIDTH = { 1.7, 1.6, 1.7, 1.8, 1.8, 1.8 } -- by blow; a giant gets longer strokes, never wider ones
local WET = { 0.26, 0.26, 0.32, 0.26, 0.34, 0.4 }
local LEAN = { 62, 8, -74, -12, 4, 20 } -- degrees the mark on the enemy, and the stroke before the eye, leans
local AHEAD = rad(8)
local VIEW = Vector3.new(0, -0.3, -0.95).Unit

-- `frame` (a cut's plane, its middle along X) turned as little as needed to be seen from behind the fighter.
local function shown(frame: CFrame, open: number): CFrame
	local ahead = frame:VectorToObjectSpace(Vector3.new(0, 0.15, -1))
	local off = math.atan2(ahead.Y, ahead.X)
	frame *= CFrame.Angles(0, 0, off - math.clamp(off, -AHEAD, AHEAD))
	local seen = frame.ZVector:Dot(VIEW)
	local axis = frame.ZVector:Cross(VIEW)
	if math.abs(seen) >= open or axis.Magnitude < 1e-3 then
		return frame
	end
	local turn = math.asin(open) - math.asin(math.abs(seen))
	return CFrame.fromAxisAngle(axis.Unit, if seen < 0 then -turn else turn) * frame
end

-- The body that was struck last: the strokes against a giant are drawn larger.
local struck = { size = 1, at = 0 }

-- First person: a stroke of its own right across the view, below the middle, so that both its ends are in the picture and
-- the enemy stays in sight above it.
local function slit(step: number, draw: number)
	local lean = rad(LEAN[step] or 0)
	local half = math.min(3.8, 2.1 / math.max(math.abs(math.sin(lean)), 0.1))
	local plane = workspace.CurrentCamera.CFrame * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, lean)
	Ink.stroke({
		path = function(s)
			local t = (s - 0.5) * 2
			return plane * Vector3.new(t * half, 0.8 * (1 - t * t), -4.5 + 0.5 * t * t)
		end,
		count = 4,
		width = if step == 6 then 1.25 else 0.85,
		draw = draw,
		wet = 0.1,
		dry = 0.22,
		inner = plane * Vector3.new(0, -3, -4.5),
		drops = 3,
	})
end

local function cut(root: BasePart, path: SlashPath.Path, step: number, speed: number)
	local eyes = ViewAngle.first()
		and root:IsDescendantOf(workspace)
		and (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 6
	local big = if os.clock() - struck.at < 1.5 then math.clamp(struck.size, 1, 1.6) else 1
	local width, wet, dry = WIDTH[step] or 1.6, WET[step] or 0.26, if step == 6 then 0.55 else 0.4
	Kit.flash(root.CFrame * Vector3.new(0, 1, -3), Ink.GLOW, 4) -- light on the fighter
	local draw = math.clamp((path.to - path.from) / speed, 0.07, 0.15)
	if eyes then
		slit(step, draw)
		return
	end
	if path.thrust or step == 5 then
		-- one long bow of the brush round the enemy, from low on one side to high on the other; it stays where it was pulled
		local from = root.CFrame -- all of it ahead of the body, so that it never covers the fighter
		Ink.stroke({
			path = function(s)
				return from
					* Vector3.new((6.4 - 12.8 * s) * big, -1.7 + 5.2 * s * big, -2.4 - 8.5 * math.sin(s * math.pi))
			end,
			count = 4,
			width = width,
			draw = draw * 1.2,
			wet = wet,
			dry = dry,
			drops = 9,
		})
		return
	end
	if step == 1 or step == 6 then
		-- the rising cut, up the side of the sword arm and over: broadside to the player, and running forward for whoever
		-- stands beside the fight. The last one is its answer: from over there down the other side, longer, with a dry brush
		local last = step == 6
		local from, wide = root.CFrame, if last then 6.6 else 5.2
		local first, turn = if last then 50 else -62, if last then 168 else 150
		local low = if last then 0.62 else 0.88 -- its lowest point stays on the ground, also when it is drawn for a giant
		Ink.stroke({
			path = function(s)
				local a = rad(first + turn * s)
				return from
					* Vector3.new(
						-0.5 + wide * big * math.cos(a),
						5 * big * (math.sin(a) + low) - (if last then 2.6 else 4),
						-1.6 - (if last then 5.5 else 4.5) * s
					)
			end,
			count = if last then 5 else 4,
			width = width * 0.6, -- it swells as it goes
			grow = width * 0.4,
			draw = draw,
			wet = wet,
			dry = dry,
			drops = if last then 16 else 6,
			inner = from * Vector3.new(-0.5, 0.4 * big, -3.8),
			streaky = last,
		})
		return
	end
	local whole = step == 4
	local flat = math.abs(path.frame.ZVector.Y) > 0.75
	local radius = if whole
		then 6.4
		else math.min(path.radius * 1.12, if step == 3 then 7 elseif flat then 9 else 8) * big
	local sweep = if whole
		then rad(300)
		else math.min(
			math.max(path.sweep + rad(35), rad(150)),
			rad(if step == 3 then 125 elseif flat then 215 else 175)
		)
	local lead = CFrame.Angles(0, 0, sweep / 6)
	local aim: CFrame
	if whole then
		-- the blade's own circle stands steep and would pass right before the camera: this one lies almost level, open behind
		local up = UP * (if path.frame.ZVector.Y < 0 then -1 else 1)
		local ahead = Vector3.new(0, 0, -1)
		aim = CFrame.new(0, -0.2, -1.8)
			* CFrame.Angles(0, 0, rad(16))
			* CFrame.fromMatrix(Vector3.zero, ahead, up:Cross(ahead), up)
	else
		aim = shown(path.frame * lead, 0.5)
		aim += Vector3.new(-(aim.X + aim.XVector.X * radius) * 0.85, 0, 0)
		aim *= lead:Inverse()
		-- no part of it lies far behind the fighter, where it would fill the view
		local limit, near = if step == 3 then -1.5 else 1.5, -math.huge
		for s = -0.5, 0.5, 0.25 do
			near = math.max(near, (aim * (Vector3.new(math.cos(s * sweep), math.sin(s * sweep), 0) * radius)).Z)
		end
		aim += Vector3.new(0, 0, math.min(limit - near, 0))
	end
	Ink.stroke({
		path = function(s)
			local a = (s - 0.5) * sweep
			local r = radius * (0.9 + 0.1 * math.sin(s * math.pi)) -- a hand draws no perfect circle
			return Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
		end,
		count = math.max(math.ceil(sweep / rad(45)), 4),
		width = width,
		draw = draw,
		wet = wet,
		dry = dry,
		frame = function()
			return root.CFrame * aim
		end,
		inner = Vector3.zero,
		grow = width * 0.25,
		drops = 8,
	})
end

local function swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, _full: boolean)
	local root = bodyOf(held.char)
	if not root then
		return
	end
	if Sight.own(held.char) then
		Sight.drop()
	end
	local set, reach = WeaponAnims.SETS[ID], WeaponStyles.DATA[ID].reach
	for _, stroke in SlashPath.strokes(clip) do
		local path = SlashPath.read(clip, reach, stroke, if stroke.side == 1 then set.wrist else set.leftWrist)
		if path then
			task.delay(math.max(path.from / speed - 0.02, 0), function()
				if root.Parent then
					cut(root, path, step, speed)
				end
			end)
		end
	end
end

-- Hits ----------------------------------------------------------------------------------------------------------------------

local function mark(at: CFrame, lean: number, long: number, width: number, dry: number)
	local turned = at * CFrame.Angles(0, 0, rad(lean))
	Ink.stroke({
		path = function(s)
			return turned * Vector3.new((s - 0.5) * long, math.sin(s * math.pi) * long * 0.12, 0.6)
		end,
		count = 2,
		width = width,
		draw = 0.05,
		wet = 0.05,
		dry = dry,
		drops = 4,
	})
end

local function hit(held: Held, target: Model, at: Vector3, step: number, stab: boolean, heavy: boolean)
	local root = bodyOf(held.char)
	if not root then
		return
	end
	local size = Show.size(target)
	struck.size, struck.at = size, os.clock()
	local way = (at - root.Position) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 0.1 then way.Unit else root.CFrame.LookVector
	local middle = at + UP * (size - 1) * 1.2
	local frame = CFrame.lookAlong(middle, way)
	local lean = (LEAN[step] or 0) + math.random(-8, 8)
	local near = ViewAngle.first()
	local k = size * (if near then 0.7 else 1)
	local thin = if near then 0.25 else 1 -- right before the eye the enemy stays in sight
	mark(
		frame,
		lean,
		(if heavy then 8 else 5.6) * k,
		(if heavy then 1.7 else 1.05) * k * thin,
		if near then 0.16 elseif heavy then 0.45 else 0.3
	)
	Ink.star(middle, rad(lean), (if heavy then 6.5 elseif step == 4 then 5.5 else 4) * k, if heavy then 0.26 else 0.18)
	Ink.struck(Show.body(target), if heavy then 0.8 else 0.6, size)
	if heavy and not stab then
		mark(frame, lean + 68, 6.5 * k, 1.3 * k * thin, if near then 0.16 else 0.4)
	end
	local along = (frame * CFrame.Angles(0, 0, rad(lean))).XVector
	Ink.splash(
		middle,
		(along + way * 0.8 + UP * 0.3).Unit,
		(if heavy then 1.1 else 0.75) * k * (if near then 0.6 else 1),
		if heavy then 18 else 9
	)
	if heavy or math.random() < 0.6 then
		Ink.blot(at + way * 1.5, (if heavy then 6 else 3.2) * size, 1.8)
	end
end

-- The block -----------------------------------------------------------------------------------------------------------------

type Guard = { strokes: { Ink.Stroke }, struck: number } -- when it was struck last
local guards: { [Model]: Guard } = {}

local function lower(char: Model)
	local guard = guards[char]
	if guard then
		guards[char] = nil
		for _, stroke in guard.strokes do
			stroke.dry()
		end
	end
end

-- Two wet strokes that wind about each other across the chest and keep flowing as long as the block is held: running water
-- of ink across the body at the height of the chest, and both ends show from behind.
local function guardPath(side: number): Ink.Path
	return function(s)
		local across = (s - 0.5) * 2
		local wave = math.sin(s * 7 - os.clock() * 5 + (if side < 0 then math.pi else 0))
		return Vector3.new(across * 4.2, 0.15 + 1.2 * across + wave * 0.55, -3.3 + 1.5 * across * across - wave * 0.3)
	end
end

local function raise(held: Held)
	local char, root = held.char, bodyOf(held.char)
	if not root then
		return
	end
	lower(char)
	local strokes = {}
	local guard: Guard = { strokes = strokes, struck = 0 }
	local eyes = Sight.own(char)
	local function frame()
		-- a blow drives it back toward the body, and it swings forward again
		local since = os.clock() - guard.struck
		local give = if since < 0.5 then 1.3 * math.exp(-since * 9) * math.cos(since * 14) else 0
		return root.CFrame * CFrame.new(0, if eyes then -0.5 else 0, give)
	end
	local thin = if eyes then 0.9 else 1
	for i, width in { 0.85, 0.5 } do
		strokes[i] = Ink.stroke({
			path = guardPath(3 - 2 * i),
			count = 7,
			width = width * thin,
			draw = 0.1 + 0.05 * i,
			dry = 0.32,
			frame = frame,
			hold = true,
			drops = 6,
		})
	end
	guards[char] = guard
	local born, seen = os.clock(), false
	if eyes then
		-- low across the view, the tip to the left
		Sight.hold(held.root, function()
			return CFrame.new(2.2, -2, -5.2) * CFrame.Angles(rad(-8), rad(12), rad(75))
		end, function()
			return char:GetAttribute("Blocking") == true or os.clock() - born < 0.6
		end)
	end
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function()
		local on = char:GetAttribute("Blocking") == true
		seen = seen or on
		if guards[char] ~= guard then
			link:Disconnect()
		elseif not root.Parent or (not on and (seen or os.clock() - born > 0.6)) then
			link:Disconnect()
			lower(char)
		end
	end)
end

local function block(held: Held, kind: string, mine: boolean)
	local root = bodyOf(held.char)
	if not root then
		return
	end
	local at = root.CFrame * CFrame.new(0, 0.3, -2.7)
	local eyes = mine and Sight.own(held.char)
	local small = if eyes then 0.55 else 1
	if eyes then
		Sight.knock(if kind == "blockHit" then 0.5 elseif kind == "parry" then -0.4 else 1.4)
	end
	if kind == "blockHit" then
		-- the wet stroke splashes where it was struck, and gives way
		local guard = guards[held.char]
		if guard then
			guard.struck = os.clock()
		end
		Kit.play("ink_hit", at.Position, { pitch = 1.12, volume = 0.8 })
		Ink.splash(at.Position, at.LookVector, 0.9 * small, 14)
		Ink.star(at.Position, rad(-46), 4 * small, 0.18)
		mark(at, -46, 3.4 * small, 0.9 * small, 0.3)
	elseif kind == "parry" then
		-- the stroke closes to a circle, and the blow runs off it
		Kit.play("ink_brush", at.Position, { pitch = 1.15, volume = 1.4 })
		Kit.play("ink_heavy", at.Position, { pitch = 1.2, volume = 0.8 })
		lower(held.char)
		Ink.stroke({
			path = function(s)
				local a = rad(225) + s * rad(350)
				local r = 3.1 * small * (1 + 0.08 * s)
				return Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
			end,
			count = 6,
			width = 1.15 * small,
			draw = 0.12,
			wet = 0.12,
			dry = 0.5,
			frame = function()
				return root.CFrame * CFrame.new(0, 0.3, -2.7)
			end,
			inner = Vector3.zero,
			drops = 12,
		})
		Ink.splash(at.Position, at.LookVector, 1.1 * small, 22)
		Ink.star(at.Position, rad(30), if small < 1 then 2.2 else 6, 0.3)
	else
		-- it tears in two
		Kit.play("ink_heavy", at.Position)
		Kit.play("ink_hit", at.Position, { pitch = 0.8, volume = 1.2 })
		lower(held.char)
		for side = -1, 1, 2 do
			Ink.stroke({
				path = function(s)
					return at * Vector3.new(side * (0.3 + 3.4 * s), side * (0.3 + 2.4 * s) - 2.5 * s * s, 0.4 * s)
				end,
				count = 2,
				width = 1.8 * small,
				draw = 0.06,
				wet = 0,
				dry = 0.55,
				drops = 9,
			})
		end
		Ink.splash(at.Position, UP, 1.2 * small, 24)
	end
	if mine then
		Feel.shake(if kind == "blockHit" then 0.15 elseif kind == "parry" then 0.3 else 0.45)
	end
end

return {
	form = Ink.BLACK, -- it takes shape out of wet ink
	rest = CFrame.fromMatrix(
		Vector3.new(3.4, -2.9, -3.6),
		Vector3.new(0.929, 0.368, -0.044),
		Vector3.new(-0.281, 0.621, -0.732)
	),
	voice = Voice,
	wear = wear,
	back = back,
	reveal = function(held: Held)
		local root = bodyOf(held.char)
		if root then
			Show.reveal(root, held.root)
		end
	end,
	draw = function(held: Held)
		local hand = held.root
		Ink.stroke({
			path = function(s)
				return Vector3.new(-0.6 * s * s, -1.2 + s * 7.6, 0)
			end,
			count = 2,
			width = 1.3,
			draw = 0.16,
			wet = 0.08,
			dry = 0.3,
			frame = function()
				return hand.CFrame
			end,
			drops = 7,
		})
	end,
	swing = swing,
	hit = hit,
	storm = function(held: Held, at: Vector3, caught: { Model })
		local root = bodyOf(held.char)
		if root then
			Show.storm(root, held.char, at, caught)
		end
	end,
	raise = raise,
	block = block,
}
