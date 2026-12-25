--!strict
-- The Last Card: the five open cards nail the ground round the target, one giant card rises behind it, turns over, opens
-- its eye and slams down.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Light = require(script.Parent.Light)
local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)
local Worn = require(script.Parent.Worn)

local Storm = {}

local FALL = 1.1 -- `delay` of the storm in Shared.WeaponPacks.FateCards: the slam is the damage
local TALL = 1.7 -- height of a card of size 1
local SLOPE = math.rad(18) -- how much further than flat it falls: its near edge hangs low before the target
local LIE = 0.1 -- seconds the cracked card lies there with light in its cracks
local ROUND = { -52, 52, -118, 118, 180 } -- degrees from the wielder's side; that side stays free

local ease = Stage.ease

-- One of the five: flies from the wielder, stabs the ground at `spot` and stands there until the slam.
local function nail(
	name: string,
	from: CFrame,
	spot: Vector3,
	middle: Vector3,
	wait: number,
	size: number,
	rich: number
)
	local out = Vector3.new(spot.X - middle.X, 0, spot.Z - middle.Z).Unit
	local stands = CFrame.lookAlong(spot + Vector3.new(0, 0.55 * size, 0), -out) * CFrame.Angles(math.rad(-14), 0, 0)
	local flight, struck = 0.2, false
	Stage.fly(name, FALL + 0.02, function(t)
		local u = math.clamp((t - wait) / flight, 0, 1)
		if u >= 1 then
			if not struck then
				struck = true
				local floor = Kit.floor(spot + Vector3.yAxis)
				if floor then
					Kit.fling(floor, math.ceil(3 * rich), 15, 0.25)
				end
				Stage.star(spot + Vector3.new(0, 0.5, 0), 0.7, Vector3.yAxis, math.ceil(5 * rich))
				Voice.nail(spot)
			end
			local shake = 0.1 * math.exp(-12 * (t - wait - flight)) * math.sin((t - wait) * 90)
			-- the ground quakes under them as the great card comes
			shake += 0.03 * math.sin(t * 80 + wait * 40) * ease(t, 0.85, FALL)
			return stands * CFrame.Angles(0, 0, shake), size
		end
		local k = u * u
		local high = Vector3.new(0, 7 * math.sin(math.pi * math.min(u, 1)), 0)
		local at = from.Position:Lerp(stands.Position, k) + high * (1 - k)
		return CFrame.new(at) * from.Rotation:Lerp(stands.Rotation, u) * CFrame.Angles(0, (1 - u) * 9, 0),
			0.75 + (size - 0.75) * u
	end)
	task.delay(FALL + 0.02, function()
		Stage.leaf(spot + Vector3.new(0, size * 0.7, 0), out * 13 + Vector3.new(0, 9, 0), math.ceil(5 * rich), 0.7, 1.3)
	end)
end

-- The slam: the card lies cracked over the target with light in its cracks, then bursts outward along the ground.
-- `inside` is how far from the middle the target's body reaches: the pieces start outside it.
local function slam(frame: CFrame, s: number, at: Vector3, inside: number, rich: number)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))
	local middle = frame.Position
	local up = frame.LookVector
	if up.Y < 0 then
		up = -up
	end
	Kit.flash(middle + Vector3.new(0, 3, 0), Stage.EMBER, s * 1.6)
	Voice.slam(at)
	for i = 1, 9 do
		local name = `Shard{i}`
		local model = Stage.take(name)
		if not model then
			break
		end
		local own = model.middle * s
		Stage.give(model)
		local center = frame * own
		local away = center - middle
		local shake = 1 + 0.035 * s / 10
		Stage.fly(name, LIE + 0.05, function() -- a crack apart, until the pieces that fly are on screen
			return frame.Rotation + (middle + away * shake - frame:VectorToWorldSpace(own)), s
		end)
		local flat = Vector3.new(away.X, 0, away.Z)
		local out = if flat.Magnitude > 0.3 then flat.Unit else frame.RightVector
		if i % 2 == 0 then -- light shoots out between them
			Light.ray(middle + away * 0.7, (up + out * 0.8).Unit * s * 0.5, 0.05 * s, 0.24)
		end
		task.delay(LIE, function()
			for j = 1, if rich < 0.6 then 2 else 3 do
				local turn = (j - 2) * 0.5 + 0.3 * math.noise(i * 3.1, j * 1.7)
				local way = CFrame.Angles(0, turn, 0) * out
				local speed = 30 + 16 * math.noise(i * 1.3, j * 2.9)
				local start = Vector3.new(middle.X, center.Y, middle.Z) + way * math.max(flat.Magnitude, inside)
				local axis = way:Cross(Vector3.yAxis)
				local spin, size = -(6 + 3 * j), s * (0.28 + 0.06 * ((i + j) % 3))
				local rise = 5 + 3 * ((i + j) % 3)
				local life = 0.5 + 0.06 * ((i * j) % 3)
				Stage.fly(name, life, function(t)
					local gone = (1 - math.exp(-2.4 * t)) / 2.4
					local place = start + way * speed * gone + Vector3.new(0, rise * t - 26 * t * t, 0)
					place = Vector3.new(place.X, math.max(place.Y, at.Y + 0.3), place.Z)
					local eye = (place - workspace.CurrentCamera.CFrame.Position).Magnitude
					local big = size * (1 - Stage.ease(t, life * 0.45, life)) * math.clamp(eye / 16, 0.2, 1)
					local turned = CFrame.fromAxisAngle(axis, spin * t) * frame.Rotation
					return turned + place - turned:VectorToWorldSpace(model.middle * big), big
				end)
			end
		end)
	end
	local near = Vector3.new(frame.UpVector.X, 0, frame.UpVector.Z).Unit -- the top of the card points at the wielder
	Stage.star(middle + up * 0.5, 2.6, Vector3.yAxis, math.ceil(22 * rich))
	if inside > 0 then -- on a tall one the blow is up here: gold is torn off all round its head
		Stage.leaf(middle, Vector3.new(0, 34, 0), math.ceil(24 * rich), 1.6, 0.16 * s, 1.2)
	end
	if not floor then
		return
	end
	for i = 1, 7 do -- light and torn gold run out along the ground; the wielder's side (the first) stays free
		local way = CFrame.fromAxisAngle(Vector3.yAxis, (i + 0.35 * math.noise(i * 2.3)) / 8 * math.pi * 2) * near
		local from = floor.position + way * math.max(s * 0.3, inside) + Vector3.new(0, 1.3, 0)
		Light.ray(from, way * s * (0.7 + 0.4 * math.noise(i * 1.9, 4)), 0.055 * s, 0.28)
		Stage.leaf(from, way * 44 + Vector3.new(0, 6, 0), math.ceil(3 * rich), 0.25, 0.9, 0.6)
	end
end

function Storm.call(char: Model, at: Vector3, caught: { Model }, rich: number)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))
	local ground = if floor then floor.position else at
	local body = char.PrimaryPart
	local gap = if body then ground - body.Position else Vector3.new(0, 0, -10)
	gap = Vector3.new(gap.X, 0, gap.Z)
	local far = gap.Magnitude
	local ahead = if far > 0.5 then gap.Unit elseif body then body.CFrame.LookVector else -Vector3.zAxis

	local tall, half = 5, 1.5
	local first = caught[1]
	if first then
		local middle, size = Stage.box(first)
		tall, half = middle.Y + size.Y / 2 - ground.Y, math.max(size.X, size.Z) / 2
	end
	local s = math.clamp((tall + 10.5) / TALL, 9.4, 13)
	local close = math.clamp(far - 2, 2, s * TALL / 2) -- how far this side of the target it reaches
	local hinge = ground + ahead * (s * TALL - close) + Vector3.new(0, 0.12, 0)
	local stand = CFrame.lookAlong(hinge, -ahead)
	-- it rises off the ground and comes down on the head of its target, whatever its height, and breaks there
	local lands = math.pi / 2 + SLOPE
	local lift = tall + 0.3 + (s * TALL - close) * math.sin(SLOPE)

	local ring = math.clamp(half + 1.6, 3.4, 9)
	local dealt = Worn.deal(char, FALL + 0.35)
	for i, card in dealt do
		local a = math.rad(ROUND[i])
		local out = CFrame.lookAlong(Vector3.zero, -ahead) * CFrame.Angles(0, a, 0)
		local spot = Kit.ground(ground + out.LookVector * ring + Vector3.new(0, 2, 0))
		nail(card.name, card.at, spot, ground, 0.02 + 0.055 * i, math.clamp(ring * 0.45, 1.6, 3), rich)
	end
	Voice.storm(ground)

	-- the line of light it rises from
	local slit = Kit.part("Slit")
	slit.Material, slit.Color = Enum.Material.Neon, Stage.GOLD
	-- a warm light before its face, so that the gold is read at night too
	local lamp = Instance.new("Attachment")
	lamp.Position = Vector3.new(0, 0.7 * s, -0.55 * s)
	local glow = Instance.new("PointLight")
	glow.Shadows, glow.Color, glow.Range, glow.Brightness = false, Stage.GOLD, 1.6 * s, 0
	glow.Parent = lamp
	lamp.Parent = slit
	slit.Parent = Kit.folder()
	local great = Stage.take("Great")
	local eye, top, low = Stage.take("Eyeball"), Stage.take("LidTop"), Stage.take("LidLow")
	local parts = { great or false, eye or false, top or false, low or false }
	for _, piece in parts do
		if piece then
			(piece :: Stage.Piece).part.CFrame = CFrame.new(0, -400, 0)
		end
	end
	local shed, looked = 0, false
	local frame = stand
	Stage.run(FALL, function(t)
		local rise = ease(t, 0.03, 0.31)
		local turn = math.pi * (1 - ease(t, 0.25, 0.53))
		local fall = math.clamp((t - 0.7) / (FALL - 0.7), 0, 1)
		-- it leans back for a moment, then comes down ever faster
		local angle = -0.16 * ease(t, 0.54, 0.7) * (1 - fall) + lands * fall ^ 2.3
		local low0 = -(1 - rise) * s * TALL * 0.98
		local high = Vector3.new(0, lift * (0.35 * ease(t, 0.52, 0.72) + 0.65 * fall), 0)
		frame = (stand + high)
			* CFrame.Angles(-angle, 0, 0)
			* CFrame.new(0, 0.85 * s + low0, 0)
			* CFrame.Angles(0, turn, 0)
		slit.Transparency = math.max(1 - ease(t, 0, 0.06), ease(t, 0.34, 0.54))
		slit.Size = Vector3.new(s * 1.12 * ease(t, 0, 0.1), 0.12, 0.35)
		slit.CFrame = stand
		glow.Brightness = 1.2 * rise
		if great then
			great.part.CFrame = Stage.at(great, frame, s)
		end
		local open = ease(t, 0.49, 0.64)
		local pivot = frame * CFrame.new(0, 0.1 * s, 0)
		local back = CFrame.new(0, -0.1 * s, 0)
		if eye then
			eye.part.CFrame = Stage.at(eye, frame, s)
		end
		if top then
			top.part.CFrame = Stage.at(top, pivot * CFrame.Angles(1.05 * open, 0, 0) * back, s)
		end
		if low then
			low.part.CFrame = Stage.at(low, pivot * CFrame.Angles(-1.05 * open, 0, 0) * back, s)
		end
		if rise < 1 and t > 0.05 + shed * 0.04 then -- earth and leaf run off its edges as it comes up
			shed += 1
			local side = if shed % 2 == 0 then 0.5 else -0.5
			local edge = stand * Vector3.new(side * s, 0.6, 0)
			Stage.leaf(edge, Vector3.new(0, 20, 0) - ahead * 4, math.ceil(4 * rich), 0.5, 1.2)
		end
		if open > 0.4 and not looked then -- the eye opens on its victim
			looked = true
			Stage.star(frame * Vector3.new(0, 0.1 * s, -0.12 * s), 1.6, -ahead, math.ceil(12 * rich))
		end
	end, function()
		slit:Destroy()
		for _, piece in parts do
			if piece then
				Stage.give(piece :: Stage.Piece)
			end
		end
		local down = (stand + Vector3.new(0, lift, 0)) * CFrame.Angles(-lands, 0, 0) * CFrame.new(0, 0.85 * s, 0.1 * s)
		slam(down, s, ground, if tall > 8 then half else 0, rich)
	end)
end

return Storm
