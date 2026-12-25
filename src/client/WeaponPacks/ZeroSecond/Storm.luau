--!strict
-- The stopped second (docs/anims/zerosecond.md). The first cut stops time: whoever stands there freezes, stones hang in
-- the air, the wielder is gone, and one cut after another is left standing in the air without a sound. Then the wielder
-- is back on one knee, the blade clicks home, and all ten land.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Numbers = require(ReplicatedStorage.Shared.WeaponPacks.ZeroSecond)

local Cut = require(script.Parent.Cut)
local Images = require(script.Parent.Images)
local Stage = require(script.Parent.Stage)
local Worn = require(script.Parent.Worn)

local Storm = {}

local RULES = Numbers.powers.burst.storm
local GONE, BACK = 0.12, 0.86 -- seconds the wielder is away
-- When each cut appears: two, a breath, three quick ones, a breath, and faster to the end.
local PLACED = { 0.14, 0.2, 0.34, 0.39, 0.44, 0.58, 0.64, 0.69, 0.73, 0.77 }
Storm.PLACED = PLACED
Storm.CLICK = RULES.beats[1]
-- The way of each cut: degrees round the target, degrees up.
local WAYS = {
	{ 8, 14 },
	{ 95, -24 },
	{ 40, 48 },
	{ 140, 6 },
	{ 170, -40 },
	{ 65, -8 },
	{ 20, -52 },
	{ 118, 34 },
	{ 155, 22 },
	{ 80, 62 },
}
local STONES = 15
-- Where the five moments of the wielder stand: degrees round the enemy from where the wielder was, studs away, studs up.
local STANDS = {
	{ 92, 6.6, 0 },
	{ -88, 6.8, 0 },
	{ 176, 5.4, 4.6 },
	{ -136, 7.2, 0 },
	{ 134, 7, 0 },
}

-- The body and the sword of `char` are not drawn from GONE to BACK.
local function vanish(char: Model)
	local before: { [any]: number } = {}
	for _, thing in char:GetDescendants() do
		if thing:IsA("BasePart") or thing:IsA("Decal") then
			before[thing] = (thing :: any).LocalTransparencyModifier
		end
	end
	Worn.hide(char, BACK - GONE)
	Stage.run(BACK - GONE, function()
		for thing in before do
			thing.LocalTransparencyModifier = 1
		end
	end, function()
		for thing, value in before do
			thing.LocalTransparencyModifier = value
		end
	end)
end

local function stones(at: Vector3, from: Vector3, falls: number, size: number, amount: number)
	local rng = Random.new()
	for i = 1, amount do
		local piece = Stage.take(`Stone{(i - 1) % 3 + 1}`)
		if not piece then
			return
		end
		local angle = i * 2.4 + rng:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(2.4, 8) * size
		-- a stone right before the eye or the wielder would hide the fight: it hangs on the far side
		if (at + out - workspace.CurrentCamera.CFrame.Position).Magnitude < 15 or (at + out - from).Magnitude < 4 then
			out = -out
		end
		local high = rng:NextNumber(0.6, 4.6) * size
		local turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local spin = rng:NextUnitVector()
		local big = rng:NextNumber(0.5, 1.3) * math.min(size, 1.5)
		-- thrown up and out by the last cut
		local lift, away = rng:NextNumber(12, 24), out.Unit * rng:NextNumber(8, 20)
		local fall = (lift + math.sqrt(lift * lift + 180 * high)) / 90
		Stage.run(falls + fall + 0.35, function(t)
			local up = high * Stage.ease(t, -0.02, 0.13)
			local past = math.max(t - falls, 0)
			local flown = math.min(past, fall)
			local gone = Stage.ease(past, fall, fall + 0.35)
			local high2 = up + lift * flown - 45 * flown * flown
			local place = CFrame.new(at + out + away * flown + Vector3.yAxis * (high2 + 0.1)) * turn
			if past > 0 then
				place *= CFrame.fromAxisAngle(spin, flown * 9)
			end
			piece.part.CFrame = Stage.at(piece, place, math.max(big * (1 - gone), 0.02))
			local near = (place.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
			piece.part.Transparency = 1 - math.clamp((near - 6) / 3, 0, 1)
		end, function()
			Stage.give(piece)
		end)
	end
end

-- What the ten leave behind: thin cuts in the ground that cool down and close.
local function scars(at: Vector3, size: number)
	for i = 1, 5 do
		local piece = Stage.take(if i % 2 == 0 then "Line" else "Scar")
		if not piece then
			return
		end
		local angle = math.rad(i * 71)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local side = -way:Cross(Vector3.yAxis) * (i - 3) * 1.1 * size
		local long = (12 + i) * size
		Stage.run(1.3 + 0.1 * i, function(t)
			local shut = Stage.ease(t, 0.35, 1.3 + 0.1 * i)
			piece.part.CFrame = Stage.stretch(
				piece,
				Kit.facing(at + side + Vector3.yAxis * 0.4, way),
				Vector3.new(
					(0.62 * (1 - shut) + 0.02) * Cut.away(at + side, way, long / 2),
					long * (1 - shut * 0.7),
					0.4
				)
			)
		end, function()
			Stage.give(piece)
		end)
	end
end

-- `char` calls it with its middle at `at` on the ground; `root` is the handle of the sword.
function Storm.call(char: Model, root: BasePart, at: Vector3, caught: { Model }, scale: number)
	local bodies = {}
	local tall = 5
	for _, target in caught do
		local middle, size = Cut.box(target)
		table.insert(bodies, middle)
		tall = math.max(tall, size.Y)
		Cut.flash(target, RULES.beats[1])
	end
	if #bodies == 0 then
		bodies = { at + Vector3.yAxis * 2.8 }
	end
	local size = math.clamp(tall / 5, 1, 2.6)
	local base = char.PrimaryPart
	task.delay(GONE, function()
		if char.Parent and base then
			Cut.puff(base.Position, 5 * scale, 1)
			vanish(char)
		end
	end)
	task.delay(BACK, function()
		if char.Parent and base then
			Cut.puff(base.Position - Vector3.yAxis * 1.6, 6 * scale, 1)
			if root.Parent then
				Cut.moments(root, 0.3, 0.42, 0.14, 5)
			end
		end
	end)
	task.delay(RULES.beats[1], function()
		if root.Parent then
			Cut.star(root.Position, 3, false)
		end
	end)
	stones(
		at,
		if base then base.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * at.Y else at,
		RULES.delay,
		size,
		math.ceil(STONES * math.clamp(scale, 0.5, 1))
	)
	-- the ways are read from where the wielder stood, so that they cross in front of the eye
	local ahead = Vector3.zAxis
	if base then
		local flat = (at - base.Position) * Vector3.new(1, 0, 1)
		ahead = if flat.Magnitude > 0.5 then flat.Unit else base.CFrame.LookVector
	end
	local right = ahead:Cross(Vector3.yAxis)
	for i, when in PLACED do
		local lands = RULES.beats[i] or RULES.delay
		local turn, rise = math.rad(WAYS[i][1]), math.rad(WAYS[i][2])
		local way = (
			(right * math.cos(turn) + ahead * math.sin(turn)) * math.cos(rise) + Vector3.yAxis * math.sin(rise)
		).Unit
		local body = bodies[(i - 1) % #bodies + 1]
		local middle = body + (right * ((i % 3) - 1) * 0.8 + Vector3.yAxis * ((i % 4) - 1.5) * 0.7) * size
		local long = (17 + (i % 4) * 2.5) * size
		task.delay(when, function()
			Cut.debt(function()
				return middle
			end, way, long, 0.3 * size ^ 0.3, lands - when, math.ceil(9 * scale))
			if i % 3 == 1 then
				Cut.star(middle, 2.6 * size, false)
			end
		end)
	end
	if base then
		local height = base.Position.Y
		for i, stand in STANDS do
			local first = 2 * i - 1
			local body = bodies[(i - 1) % #bodies + 1]
			local round = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(stand[1])):VectorToWorldSpace(-ahead)
			local far = stand[2]
			-- nobody may stand between the eye and the enemy: such a one stands behind it instead
			local view = workspace.CurrentCamera.CFrame.Position - body
			if stand[3] == 0 and (view * Vector3.new(1, 0, 1)).Unit:Dot(round) > 0.8 then
				round, far = -round, far + 3
			end
			-- and nobody beside the eye: seen from the wielder's own eyes, they stand to the left and right behind it
			local beside = Vector3.new(body.X, height, body.Z) + round * far * size
			if (beside - workspace.CurrentCamera.CFrame.Position).Magnitude < 10 then
				round, far = (round + ahead * 1.2).Unit, far + 3
			end
			local spot = Vector3.new(body.X, height, body.Z) + round * far * size + Vector3.yAxis * stand[3] * size
			local goal = if stand[3] > 0 then body else Vector3.new(body.X, height, body.Z)
			task.delay(PLACED[first], function()
				Cut.puff(spot - Vector3.yAxis * 2, 2 * scale, 0.8)
				Images.stand(char, i, CFrame.lookAt(spot, goal), RULES.beats[first] - PLACED[first], goal)
			end)
		end
	end
	task.delay(RULES.delay, function()
		local view = workspace.CurrentCamera.CFrame
		for i, middle in bodies do
			local first = i == 1
			local chest = middle + Vector3.yAxis * 0.8
			Cut.star(chest, (if first then 11 else 4.5) * size ^ 0.6, true, 1.9)
			Cut.dashes(middle, Vector3.yAxis * 60 * size, (if first then 26 else 10) * scale, 180)
			-- one great cross over the first, a single thinner cut over each other one, no two at the same angle
			local tilts: { number } = if first then { 28, 146 } else { 28 + i * 47 }
			local long, wide = (if first then 34 else 20) * size ^ 0.7, (if first then 0.42 else 0.2) * size ^ 0.3
			for _, tilt in tilts do
				local way = view:VectorToWorldSpace(Vector3.new(math.cos(math.rad(tilt)), math.sin(math.rad(tilt)), 0))
				Cut.land(chest, way, long, wide, 0, 10 * scale, 2.4)
			end
		end
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			Cut.puff(at + Vector3.new(math.cos(a), 0.12, math.sin(a)) * 4.5 * size, 2 * scale, 1.3)
		end
		scars(at, size)
	end)
end

return Storm
