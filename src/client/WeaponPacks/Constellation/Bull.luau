--!strict
-- The summon of Constellation: the stars of the combo fly beside the enemy and are linked to the sign of Taurus, night
-- sky fills it, and the bull gallops through the enemy and throws it on its horns. Then it breaks into stars again.
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Gallop = require(script.Parent.Gallop)
local Sky = require(script.Parent.Sky)

local Bull = {}

type Skin = { name: string, mesh: number, middle: Vector3 }
local PIECES: { Skin } = {
	{ name = "Body", mesh = 92200643204848, middle = Vector3.new(0, 2.7928, -0.9819) },
	{ name = "Horns", mesh = 110018841702887, middle = Vector3.new(0, 2.7739, -1.8004) },
	{ name = "Stars", mesh = 110323475503252, middle = Vector3.new(0, 2.5557, -1.2092) },
}
local TURN = CFrame.Angles(0, math.pi, 0) -- the import turns a model half round
local VEIL = 0.12 -- how much shows through it
local SCALE = 1.45 -- for a foe 5 studs tall
local HIT = 1.25 -- seconds until the horns strike (storm.delay)
local FORMED, OFF = 0.42, 0.55 -- the sign is linked; it breaks into a gallop
local WAY = 15 -- studs it runs, at SCALE 1
local HEAD = 4.4 -- studs from its middle to its horns

-- The sign: stars at bones, some a little away from them, and what is linked with what.
type Point = { bone: string, off: Vector3, size: number }
local POINTS: { Point } = {
	{ bone = "Head", off = Vector3.new(1.7, 1.5, -0.7), size = 2 }, -- horn tips
	{ bone = "Head", off = Vector3.new(-1.7, 1.5, -0.7), size = 2 },
	{ bone = "Head", off = Vector3.new(0, 0.1, -0.2), size = 1.7 },
	{ bone = "Head", off = Vector3.new(0, -0.9, -0.9), size = 1 },
	{ bone = "Neck1", off = Vector3.new(0, 1.5, 0), size = 1.5 },
	{ bone = "Waist", off = Vector3.new(0, 0.9, -0.4), size = 1.1 },
	{ bone = "Hip", off = Vector3.new(0, 0.5, 0.2), size = 1.6 },
	{ bone = "ArmL", off = Vector3.zero, size = 1.1 },
	{ bone = "ArmR", off = Vector3.zero, size = 1.1 },
	{ bone = "ForeL", off = Vector3.new(0, -1, 0), size = 1 },
	{ bone = "ForeR", off = Vector3.new(0, -1, 0), size = 1 },
	{ bone = "ShinL", off = Vector3.zero, size = 1.1 },
	{ bone = "ShinR", off = Vector3.zero, size = 1.1 },
	{ bone = "HockL", off = Vector3.new(0, -1.1, 0), size = 1 },
	{ bone = "HockR", off = Vector3.new(0, -1.1, 0), size = 1 },
	{ bone = "Tail4", off = Vector3.zero, size = 1.3 },
}
local LINKS = {
	{ 1, 3 },
	{ 2, 3 },
	{ 3, 4 },
	{ 3, 5 },
	{ 5, 6 },
	{ 6, 7 },
	{ 5, 8 },
	{ 5, 9 },
	{ 8, 10 },
	{ 9, 11 },
	{ 7, 12 },
	{ 7, 13 },
	{ 12, 14 },
	{ 13, 15 },
	{ 7, 16 },
}
local ORDER: { [string]: number } = {}
for index, bone in Gallop.bones do
	ORDER[bone.name] = index
end

local template: Model?

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "Taurus"
	local skins = script.Parent:WaitForChild("Skins")
	for _, piece in PIECES do
		local part = AssetService:CreateMeshPartAsync(
			Content.fromAssetId(piece.mesh),
			{ CollisionFidelity = Enum.CollisionFidelity.Box }
		)
		part.Name = piece.name
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.CastShadow = false
		part.CFrame = CFrame.new(piece.middle) * TURN
		local skin = skins:FindFirstChild(piece.name)
		if skin then
			skin:Clone().Parent = part
		end
		local base = (CFrame.new(piece.middle) * TURN):Inverse()
		for _, rest in Gallop.bones do
			local bone = Instance.new("Bone")
			bone.Name = rest.name
			bone.CFrame = base * CFrame.new(rest.rest)
			bone.Parent = part
		end
		part.Parent = model
	end
	return model
end

-- Loads the bull and shows it once, tiny and almost unseen, so that its first charge has its skin. Yields.
function Bull.warm()
	local ok, result = pcall(build)
	if not ok then
		warn(`[Constellation] bull: {result}`)
		return
	end
	template = result
	local small = result:Clone()
	small:ScaleTo(0.1)
	for _, part in small:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 0.98
		end
	end
	small.Parent = Kit.folder()
	Sky.run(20, function()
		small:PivotTo(workspace.CurrentCamera.CFrame * CFrame.new(0, 1, -9))
		return true
	end, function()
		small:Destroy()
	end)
end

-- Where every bone stands `at` frames into `move` (it goes round when `round`), from its rest place.
local function poseOf(move: { { number } }, at: number, round: boolean): { CFrame }
	local count = #move
	local low = math.floor(at)
	local first = if round then move[low % count + 1] else move[math.clamp(low + 1, 1, count)]
	local next_ = if round then move[(low + 1) % count + 1] else move[math.clamp(low + 2, 1, count)]
	local list = table.create(#Gallop.bones)
	for index = 1, #Gallop.bones do
		local o = (index - 1) * 7
		local a =
			CFrame.new(first[o + 1], first[o + 2], first[o + 3], first[o + 4], first[o + 5], first[o + 6], first[o + 7])
		local b =
			CFrame.new(next_[o + 1], next_[o + 2], next_[o + 3], next_[o + 4], next_[o + 5], next_[o + 6], next_[o + 7])
		list[index] = a:Lerp(b, at - low)
	end
	return list
end

type Body = { model: Model?, parts: { BasePart }, bones: { { Bone } }, clear: number }

local function bodyOf(scale: number): Body
	local body: Body = { model = nil, parts = {}, bones = {}, clear = 1 }
	local source = template
	if source then
		local model = source:Clone()
		model:ScaleTo(scale)
		for index, piece in PIECES do
			local part = model:FindFirstChild(piece.name) :: BasePart
			part.Transparency = 1
			body.parts[index] = part
			body.bones[index] = {}
			for number, rest in Gallop.bones do
				body.bones[index][number] = part:FindFirstChild(rest.name) :: Bone
			end
		end
		model.Parent = Kit.folder()
		body.model = model
	end
	return body
end

local function place(body: Body, frame: CFrame, pose: { CFrame }, scale: number, clear: number)
	for index, part in body.parts do
		part.CFrame = frame * CFrame.new(PIECES[index].middle * scale) * TURN
		if math.abs(body.clear - clear) > 0.01 then
			part.Transparency = clear
		end
		for number, bone in body.bones[index] do
			local turn = pose[number]
			bone.Transform = CFrame.new(turn.Position * scale) * turn.Rotation
		end
	end
	if math.abs(body.clear - clear) > 0.01 then
		body.clear = clear
	end
end

-- The horns' throw: two tall curved streaks that rise from the foe like a pair of horns.
local function horns(host: Part, at: Vector3, across: Vector3, scale: number)
	local pair = { Sky.piece(host, "thrust"), Sky.piece(host, "thrust") }
	return function(age: number)
		for index, piece in pair do
			local side = across * (if index == 1 then 1 else -1)
			local head = 1 - (1 - math.clamp(age / 0.16, 0, 1)) ^ 2
			local tail = Sky.ease(age, 0.1, 0.5)
			local function on(s: number): Vector3
				return at + (side * math.sin(s * 2.1) * 3.4 + Vector3.yAxis * (s * 9 - 2)) * scale
			end
			Sky.fade(piece, if age < 0 then 1 else Sky.ease(age, 0.32, 0.55))
			local beam = piece.beam
			beam.Segments = 24
			beam.Width0, beam.Width1 = 0.4 * scale, 2.6 * scale * (1 - tail * 0.6)
			for node = 1, 2 do
				local s = if node == 1 then tail else head
				local along = (on(s + 0.02) - on(s - 0.02)) / 0.04
				local spot = on(s)
				local up = if math.abs(along.Unit.Y) > 0.95 then side else Vector3.yAxis
				local frame = CFrame.lookAt(spot, spot + along, up) * CFrame.Angles(0, math.pi / 2, 0) -- X along
				if node == 1 then
					piece.from.CFrame, beam.CurveSize0 = frame, along.Magnitude * (head - tail) / 3
				else
					piece.to.CFrame, beam.CurveSize1 = frame, along.Magnitude * (head - tail) / 3
				end
			end
		end
	end
end

-- The ground under the foe becomes a sky: stars open round it and are linked, and lines hold the foe.
local MAP = { { 0, 3 }, { 47, 7.5 }, { 98, 4.6 }, { 139, 8.6 }, { 188, 5.2 }, { 231, 8 }, { 276, 4.4 }, { 322, 7.8 } }
local function map(host: Part, ground: Vector3, scale: number)
	local stars, ring, ropes, spots = {}, {}, {}, {}
	for index, spot in MAP do
		local angle = math.rad(spot[1])
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle)) * spot[2] * scale
		local floor = Kit.floor(ground + way + Vector3.yAxis * 3)
		spots[index] = (if floor then floor.position else ground + way) + Vector3.yAxis * 0.35
		stars[index] = Sky.piece(host, "star", if index % 3 == 0 then Sky.CYAN else nil)
		ring[index] = Sky.piece(host, "link")
		if index % 2 == 0 then
			ropes[index] = Sky.piece(host, "link", Sky.CYAN)
		end
	end
	-- night sky that turns on the ground between them
	local floor = CFrame.new(ground + Vector3.yAxis * 0.3) * CFrame.Angles(-math.pi / 2, 0, 0)
	local pools = { Sky.band(host, "veil"), Sky.band(host, "night"), Sky.band(host, "veil") }
	return function(t: number, middle: Vector3)
		local clear = Sky.ease(t, HIT, HIT + 0.45)
		for index, pool in pools do
			local open = Sky.ease(t, 0.04 * index, 0.3 + 0.04 * index)
			local from = index * math.pi * 2 / 3 + t * 1.5
			Sky.sweep(pool, floor, 8.6 * scale, from, from + 2.7 * open + 0.02, 6.4 * scale * open, 0.2 + 0.8 * clear)
		end
		for index, star in stars do
			local late = 0.02 + index * 0.025
			local age = t - late
			Sky.star(
				star,
				spots[index],
				2.4 * scale * math.clamp(age / 0.08, 0, 1) * (1 + 0.15 * math.sin(t * 9 + index)),
				clear
			)
			local before = spots[(index - 2) % #spots + 1]
			local reach = Sky.ease(age, 0.03, 0.18)
			Sky.line(
				ring[index],
				before,
				before:Lerp(spots[index], reach),
				0.6 * scale,
				if reach < 0.03 then 1 else 0.1 + 0.9 * clear
			)
			local rope = ropes[index]
			if rope then
				local hold = Sky.ease(age, 0.12, 0.26)
				Sky.line(
					rope,
					spots[index],
					spots[index]:Lerp(middle, hold),
					0.7 * scale,
					if hold < 0.03 then 1 else 0.15 + 0.85 * clear
				)
			end
		end
	end
end

-- Which side of the foe has room for the bull: the left of the fighter, unless a wall stands there.
local function sideOf(at: Vector3, left: Vector3, way: number): Vector3
	local eye = at + Vector3.yAxis * 4
	if Kit.ray(eye, left * way) and not Kit.ray(eye, -left * way) then
		return -left
	end
	return left
end

export type Beats = { gallop: () -> (), strike: () -> () }

-- `at` on the ground is the middle of the caught, `way` where the fighter looks, `stars` where the combo's stars are,
-- `near` when the fighter sees it with its own eyes.
function Bull.charge(at: Vector3, way: Vector3, stars: { Vector3 }, target: Model?, near: boolean, beats: Beats)
	local middle, tall = at + Vector3.yAxis * 2.6, 5
	if target then
		middle, tall = Sky.bodyBox(target)
	end
	local grown = math.clamp(tall / 5, 1, 2.3)
	local scale = SCALE * grown
	local shine = math.sqrt(grown) -- light adds up: at full size the last blow on a giant is one white blot
	local flat = Vector3.new(way.X, 0, way.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	local from = sideOf(at, Vector3.new(0, 1, 0):Cross(flat), WAY * scale)
	local small = if near then 0.5 else 1
	local host = Sky.host()
	local body = bodyOf(scale)
	local floorStep = map(host, at, math.sqrt(grown))
	local hornStep = horns(host, middle, flat:Cross(Vector3.yAxis), grown)
	local dots, lines = {}, {}
	for index in POINTS do
		dots[index] = Sky.piece(host, "star", if index % 4 == 0 then Sky.CYAN else nil)
	end
	for index in LINKS do
		lines[index] = Sky.piece(host, "link")
	end
	local wake = { Sky.piece(host, "veil"), Sky.piece(host, "night"), Sky.piece(host, "veil") }
	local heading = CFrame.lookAt(Vector3.zero, -from).Rotation
	local stop = at + from * (HEAD * scale)
	local spots: { Vector3 } = table.create(#POINTS)
	local free: { Vector3 } = {} -- where the stars were when it broke
	local ran, struck, stepped = false, false, 0

	Sky.run(2.5, function(t)
		floorStep(t, middle)
		hornStep(t - HIT)
		local run = math.clamp((t - OFF) / (HIT - OFF), 0, 1)
		local done = run ^ 1.7
		local base = stop + from * (WAY * scale * (1 - done))
		local floor = Kit.floor(base + Vector3.yAxis * 5)
		if floor and math.abs(floor.position.Y - at.Y) < 4 then
			base = Vector3.new(base.X, floor.position.Y, base.Z)
		else
			base = Vector3.new(base.X, at.Y, base.Z)
		end
		local after = math.max(t - HIT, 0)
		base -= from * (after * 6 * scale) -- it goes on through the foe while it breaks
		local frame = CFrame.new(base) * heading

		-- the gallop, and from 0.3 s before the blow the head goes down and is thrown up
		local ram = Sky.ease(t, HIT - 0.42, HIT - 0.24)
		local pose = poseOf(Gallop.run, math.max(t - OFF, 0) * 30, true)
		if ram > 0 then
			local throw = poseOf(Gallop.ram, (t - (HIT - 0.36)) * 22, false)
			for index, turn in pose do
				pose[index] = turn:Lerp(throw[index], ram)
			end
		end
		local clear = 1 - (1 - VEIL) * Sky.ease(t, 0.26, FORMED + 0.08)
		clear += (1 - clear) * Sky.ease(t, HIT + 0.04, HIT + 0.34)
		if body.model then
			place(body, frame, pose, scale, clear)
		end

		for index, point in POINTS do
			local number = ORDER[point.bone]
			local turn = pose[number]
			local home = frame * ((Gallop.bones[number].rest + turn.Position + turn.Rotation * point.off) * scale)
			local late = index * 0.012
			local spot = home
			if t < FORMED then
				-- the stars of the combo fly over in a bow, the others come out of the ground
				local start = stars[(index - 1) % math.max(#stars, 1) + 1] or (at + Vector3.yAxis)
				local fly = Sky.ease(t, late, 0.26 + late)
				spot = start:Lerp(home, fly) + Vector3.yAxis * math.sin(fly * math.pi) * 3
			elseif t >= HIT + 0.06 then
				local age = t - HIT - 0.06
				free[index] = free[index] or home
				local out = (free[index] - middle) * 0.5
				spot = free[index] + (out + Vector3.yAxis * (3 + index % 4)) * (1 - math.exp(-2.2 * age))
			end
			spots[index] = spot
			local gone = Sky.ease(t, HIT + 0.35 + (index % 5) * 0.12, HIT + 0.65 + (index % 5) * 0.12)
			local dim = if t < FORMED or t > HIT then 0 else 0.25
			Sky.star(
				dots[index],
				spot,
				point.size
					* scale
					* (if t > HIT then 0.85 * small else 0.85)
					* (1 + 0.2 * math.sin(t * 11 + index))
					* math.clamp(t / 0.08, 0, 1),
				dim + (1 - dim) * gone
			)
		end
		for index, pair in LINKS do
			local reach = Sky.ease(t, 0.2 + index * 0.008, 0.36 + index * 0.008)
			local a, b = spots[pair[1]], spots[pair[2]]
			local shown = if t < FORMED then 0 else 0.55 * Sky.ease(t, FORMED, OFF)
			shown += (1 - shown) * Sky.ease(t, HIT, HIT + 0.14)
			Sky.line(lines[index], a, a:Lerp(b, reach), 0.42 * scale, if reach < 0.03 then 1 else shown)
		end
		-- night sky streams from its back while it runs
		for index, piece in wake do
			local long = (2 + 9 * run) * scale * (0.75 + 0.25 * index / 3)
			local high = (2.1 + index * 0.95) * scale
			local head = base + Vector3.yAxis * high + from * (1.2 * scale)
			local tail = head + from * long + Vector3.yAxis * (math.sin(t * 13 + index * 2) * 0.5 * scale)
			local seen = math.min(Sky.ease(run, 0.08, 0.4), 1 - Sky.ease(t, HIT - 0.02, HIT + 0.22))
			Sky.line(piece, tail, head, 1.9 * scale, 1 - 0.75 * seen, 0.3 * scale)
		end

		if not ran and t >= OFF then
			ran = true
			beats.gallop()
		end
		if ran and run < 1 and t - stepped > 0.12 then -- white puffs under its hooves
			stepped = t
			Kit.burst(Bull.DUST, CFrame.new(base + from * 1.5 * scale), Color3.fromRGB(236, 238, 250), scale, 3)
		end
		if not struck and t >= HIT then
			struck = true
			Sky.flash(middle + Vector3.yAxis * 1.5 * grown, 12 * shine * small, 0.42)
			Sky.sparks(middle, -from + Vector3.yAxis * 1.4, math.round(26 / shine), 1.5 * shine * small)
			Kit.flash(middle, Sky.NIGHT, 22)
			Kit.burst(Bull.DUST, CFrame.new(at + Vector3.yAxis * 0.4), Color3.fromRGB(236, 238, 250), 1.5 * grown, 9)
			local ground = Kit.floor(at + Vector3.yAxis * 3)
			if ground and not near then
				Kit.fling(ground, 5, 30, 0.6 * grown)
			end
			beats.strike()
		end
		return true
	end, function()
		host:Destroy()
		if body.model then
			body.model:Destroy()
		end
	end)
end

Bull.DUST = {
	texture = "rbxasset://textures/particles/smoke_main.dds",
	size = { 0.8, 2.2, 2.8 },
	life = { 0.3, 0.6 },
	speed = { 3, 9 },
	spread = 70,
	drag = 4,
	rot = { 0, 360 },
	alpha = { 0.55, 0.7, 1 },
} :: Kit.Spec

if RunService:IsClient() then
	task.delay(1, Bull.warm)
	task.delay(1, Sky.warm)
end

return Bull
