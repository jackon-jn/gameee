--!strict
-- Raijin, the glaive of the thunder god (docs/anims/raijin.md): six drums hang behind the wielder, every blow beats one
-- and sends its lightning into the enemy, and the last blow makes all of them strike together.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)
local ViewAngle = require(Client.ViewAngle)
local Cut = require(script.Cut)
local Drums = require(script.Drums)
local Roll = require(script.Roll)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

-- WeaponPacks.Held; written out, because WeaponPacks loads this module and must not be loaded by it
type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local REACH = 6.2 -- shared style.reach
local LAST = 6
local BEATS: { { number } } = { { 3 }, { 4 }, { 2 }, { 5 }, { 1, 6 }, { 1, 2, 3, 4, 5, 6 } } -- drums of a blow
local WIDE = { 3.4, 3.4, 2.8, 2.8, 3.8, 4.4 }
local APPEAR = { 0.05, 0.25, 0.42, 0.56, 0.67, 0.76 } -- the drums of the first draw
local ORDER = { 3, 4, 2, 5, 1, 6 } -- in which they come

local function first(held: Held): boolean
	return Players.LocalPlayer.Character == held.char and ViewAngle.first()
end

local function bodyOf(held: Held): BasePart
	return (held.char:FindFirstChild("HumanoidRootPart") or held.root) :: BasePart
end

local paths: { [any]: { SlashPath.Path } } = {}
local function pathsOf(clip: any): { SlashPath.Path }
	local known: { SlashPath.Path }? = paths[clip]
	if known then
		return known
	end
	local list: { SlashPath.Path } = {}
	for _, stroke in SlashPath.strokes(clip) do
		local path = SlashPath.read(clip, REACH, stroke)
		if path then
			table.insert(list, path)
		end
	end
	paths[clip] = list
	return list
end

-- A level cut is drawn a little below the eye and leans to a viewer behind the fighter, else it is only a line.
local function planeOf(step: number, path: SlashPath.Path, near: boolean): CFrame
	local normal = path.frame.ZVector
	if math.abs(normal.Y) < 0.75 then
		return if near then path.frame + Vector3.new(0, -1, -0.6) else path.frame
	end
	local x = Vector3.new(path.frame.XVector.X, 0, path.frame.XVector.Z).Unit
	local turning = if normal.Y > 0 then 1 else -1
	local lean = CFrame.Angles(0, 0, math.rad(if step % 2 == 0 then 8 else -8)) * CFrame.Angles(math.rad(18), 0, 0)
	local ahead = lean * x
	local along = (lean * Vector3.yAxis):Cross(ahead) * turning
	return CFrame.fromMatrix(Vector3.new(0, if near then -2.2 else -0.7, -0.6), ahead, along)
end

local function landing(held: Held)
	local body = bodyOf(held)
	local floor = Kit.floor(body.CFrame * Vector3.new(0, -2, -5.2))
	if not (body.Parent and floor) then
		return
	end
	local near = first(held)
	Storm.scorch(floor.position, if near then 7 else 10, 0.9)
	Storm.wave(
		CFrame.lookAt(floor.position + floor.normal * 0.2, floor.position + floor.normal * 9),
		12,
		0.35,
		if near then 0.4 else 0.1
	)
	Storm.shards(floor.position, floor.normal, 12, if near then 0.6 else 1)
	Kit.fling(floor, 5, 22, 0.7)
end

local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- the blow whose drums are lit already

local Pack = {
	form = Storm.GOLD,
	eyes = true,

	wear = function(held: Held)
		return Worn.wear(held.char, held.root)
	end,

	-- The first draw: drum after drum appears in a quickening roll, lightning leaps from each to the next, then all of
	-- them send it into the raised hands, where the glaive is forged from foot to point; its foot strikes the ground.
	reveal = function(held: Held)
		local near = first(held)
		local char, root = held.char, held.root
		local least = if near then 0.35 else 0
		local small = if near then 0.45 else 1
		local times = {}
		for place, index in ORDER do
			times[index] = APPEAR[place]
		end
		Worn.assemble(char, root, times)
		local come, forged, struckGround = 0, 0, false
		-- in first person the show is ahead of the eye, not behind it
		local function spot(index: number): Vector3
			if near then
				local side = if index <= 3 then -1 else 1
				local high = ({ -1.4, 1, 2.8, 2.8, 1, -1.4 })[index]
				return workspace.CurrentCamera.CFrame * Vector3.new(side * (4.6 - math.abs(high) * 0.5), high, -8)
			end
			return Worn.spot(char, root, index).Position
		end
		Storm.run(1.5, function(t)
			if not root.Parent or not char.Parent then
				return false
			end
			if come < 6 and t >= APPEAR[come + 1] then
				come += 1
				local index, before = ORDER[come], ORDER[come - 1]
				Worn.beat(char, root, index, true)
				Storm.clouds(spot(index), 4, 0.8 * small)
				Storm.shards(spot(index), Vector3.yAxis, 5, 0.7 * small)
				if before then
					Storm.bolt(spot(before), function()
						return spot(index)
					end, 1.7 * small, 0.22, least)
				end
			end
			-- the shaft is written by short bolts, each a little higher
			if t > 0.78 and forged < 6 and t > 0.78 + forged * 0.055 then
				local low = -3.4 + forged * 1.55
				forged += 1
				local shaft = root
				Storm.bolt(spot(ORDER[forged]), function()
					return shaft.CFrame * Vector3.new(0, low + 0.8, 0)
				end, 2 * small, 0.2, least)
				Storm.bolt(function()
					return shaft.CFrame * Vector3.new(0, low, 0)
				end, function()
					return shaft.CFrame * Vector3.new(0, low + 1.7, 0)
				end, 1.5 * small, 0.3, least)
				Storm.shards(shaft.CFrame * Vector3.new(0, low + 1.5, 0), shaft.CFrame.UpVector, 4, 0.6 * small)
			end
			if not struckGround and t >= 1.25 then
				struckGround = true
				local body = bodyOf(held)
				local floor = Kit.floor(body.CFrame * Vector3.new(0.6, -2, -2.4))
				for index = 1, 6 do
					Worn.beat(char, root, index, not near)
				end
				if floor then
					Storm.scorch(floor.position, 9 * (if near then 0.7 else 1), 0.9)
					Storm.wave(
						CFrame.lookAt(floor.position + floor.normal * 0.2, floor.position + floor.normal * 9),
						13,
						0.4,
						if near then 0.4 else 0.1
					)
					Storm.shards(floor.position, floor.normal, 14, 0.9 * small)
					Storm.clouds(floor.position, 6, 0.8 * small)
				end
				Kit.flash(root.Position, Storm.GOLD, 12)
			end
			return true
		end)
	end,

	-- Later: two quick beats, and one bolt runs up the shaft.
	draw = function(held: Held)
		local small = if first(held) then 0.45 else 1
		local root = held.root
		Voice.draw(root)
		Worn.beat(held.char, root, 3, false)
		task.delay(0.16, function()
			if not root.Parent then
				return
			end
			Worn.beat(held.char, root, 4, not first(held))
			Storm.bolt(function()
				return root.CFrame * Vector3.new(0, -3.4, 0)
			end, function()
				return root.CFrame * Vector3.new(0, 5.8, 0)
			end, 1.8 * small, 0.24, if small < 1 then 0.3 else 0)
			Storm.shards(root.CFrame * Vector3.new(0, 5, 0), root.CFrame.UpVector, 6, 0.7 * small)
		end)
	end,

	swing = function(held: Held, step: number, clip: any, speed: number, _full: boolean)
		struck[held.char] = 0
		for index, path in pathsOf(clip) do
			task.delay(path.from / speed, function()
				local body = bodyOf(held)
				if not (held.root.Parent and body.Parent) then
					return
				end
				local near = first(held)
				local seconds = math.max((path.to - path.from) / speed, 0.07)
				Cut.arc(body, {
					frame = planeOf(step, path, near),
					radius = math.max(path.radius, REACH) + 0.8,
					sweep = path.sweep,
					seconds = seconds,
					wide = WIDE[step] or 3,
				}, near)
				if index == 1 then
					for _, drum in BEATS[step] or BEATS[1] do
						Worn.beat(held.char, held.root, drum, step < LAST)
					end
				end
				if step == LAST then
					task.delay(seconds * 0.8, landing, held)
				end
			end)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _torn: boolean, heavy: boolean)
		Storm.struck(target, heavy)
		if step >= LAST then
			return -- the drums do the rest
		end
		local near = first(held)
		local body = bodyOf(held).CFrame
		local small, least = if near then 0.5 else 1, if near then 0.25 else 0
		local list = BEATS[step] or BEATS[1]
		if struck[held.char] ~= step then
			struck[held.char] = step
			for _, drum in list do
				Worn.light(held.char, held.root, drum)
			end
		end
		-- beside the fighter's own body, so that it is seen from behind
		local side = if list[1] <= 3 then -1 else 1
		local mark = at + body.RightVector * side * 1.1 + Vector3.yAxis * 0.8 - body.LookVector * 0.4
		for _, drum in list do
			local from = Worn.spot(held.char, held.root, drum).Position
			Storm.bolt(from, mark, (if heavy then 3.4 else 2.6) * small, 0.24, least)
		end
		Storm.burst(mark, (if heavy then 7 else 5.4) * small, 0.26, least)
		Storm.shards(mark, body.LookVector + Vector3.yAxis * 0.4, if heavy then 14 else 9, small)
		Kit.flash(mark, Storm.GOLD, if heavy then 11 else 8)
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		local near = first(held)
		local from = Worn.send(held.char, held.root, 2.1)
		if near then -- behind the eye nobody sees them leave: they come from above the view
			for index in from do
				from[index] = workspace.CurrentCamera.CFrame * CFrame.new((index - 3.5) * 2, 4.5, -5)
			end
		end
		Roll.play(at, bodyOf(held).CFrame.LookVector, from, caught[1], near, {
			grow = function()
				Voice.grow(at)
			end,
			beat = function(index: number)
				Voice.beat(at, index)
				for _, target in caught do
					if target.Parent then
						Storm.struck(target, false)
					end
				end
			end,
			strike = function()
				Voice.strike(at)
				for _, target in caught do
					if target.Parent then
						Storm.struck(target, true)
					end
				end
			end,
		})
	end,

	raise = function(held: Held)
		Worn.raise(held.char, held.root)
	end,

	block = function(held: Held, kind: string, _mine: boolean)
		Worn.struck(held.char, held.root, kind)
		Voice.struck(held.root.Position, kind)
	end,

	rest = CFrame.fromMatrix( -- first person: the blade lies in the lower right, its flat side to the eye
		Vector3.new(3.6, -2.9, -3.6),
		Vector3.new(0.947, 0.299, 0.119),
		Vector3.new(-0.03, 0.45, -0.892)
	),

	voice = {
		swing = Voice.swing,
		hit = Voice.hit,
		reveal = Voice.reveal,
		stow = Voice.stow,
		raise = Voice.raise,
	},
}

if RunService:IsClient() and RunService:IsRunning() then
	task.delay(1, Drums.warm)
	task.delay(1, Storm.warm)
end

return Pack
