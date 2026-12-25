--!strict
-- The Last Card: the five open cards nail the ground round the target, one giant card rises behind it, turns over, opens
-- its eye and slams down.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)
local Worn = require(script.Parent.Worn)

local Storm = {}

local FALL = 1.1 -- `delay` of the storm in Shared.WeaponPacks.FateCards: the slam is the damage
local TALL = 1.7 -- height of a card of size 1
local LIE = 0.13 -- seconds the cracked card lies there with light in its cracks
local ROUND = { -52, 52, -118, 118, 180 } -- degrees from the wielder's side; that side stays free
local DUST = Color3.fromRGB(176, 158, 128)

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
					Kit.mark(floor, Kit.T.crack, 3.2, 1.3, Stage.DEEP, 0.25)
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

-- The slam: the card is down, cracked over the target, and goes up in pieces.
local function slam(frame: CFrame, s: number, at: Vector3, rich: number)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))
	local middle = frame * Vector3.new(0, 0.85 * s * 0, 0)
	Kit.flash(middle + Vector3.new(0, 3, 0), Stage.GOLD, s * 3.4)
	Voice.slam(at)
	-- light under the cracked card: seen only in the gaps between its pieces
	local plate = Kit.part("Cracks")
	plate.Material, plate.Color, plate.Transparency = Enum.Material.Neon, Stage.GOLD, 0
	plate.Size = Vector3.new(0.94 * s, 1.64 * s, 0.04 * s)
	plate.CFrame = frame
	plate.Parent = Kit.folder()
	Stage.run(LIE + 0.1, function(t)
		plate.Transparency = ease(t, LIE, LIE + 0.1)
	end, function()
		plate:Destroy()
	end)
	local up = -frame.LookVector * -1
	if up.Y < 0 then
		up = -up
	end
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
		local push = away * 1.5 + up * (15 + 9 * math.noise(i * 1.7, 3)) + Vector3.new(0, 3, 0)
		local axis = (away:Cross(up) + Vector3.new(0.01, 0, 0)).Unit
		local spin = -(3 + (i % 3) * 1.6)
		local gap = 1 + 0.012 * s
		Stage.fly(name, LIE + 0.95, function(t)
			if t < LIE then -- the pieces lie a crack apart
				return frame.Rotation + (middle + (frame * own - middle) * gap - frame:VectorToWorldSpace(own)), s
			end
			local u = t - LIE
			local place = center + push * u - Vector3.new(0, 24 * u * u, 0)
			return CFrame.new(place) * CFrame.fromAxisAngle(axis, spin * u) * frame.Rotation * CFrame.new(
				-model.middle * s * (1 - ease(u, 0.35, 0.95))
			),
				s * (1 - ease(u, 0.35, 0.95))
		end)
	end
	Stage.leaf(at + Vector3.new(0, 1.5, 0), Vector3.new(0, 34, 0), math.ceil(38 * rich), 0.95, 1.9)
	Stage.star(at + Vector3.new(0, 2.5, 0), 2.6, Vector3.yAxis, math.ceil(26 * rich))
	if not floor then
		return
	end
	Kit.mark(floor, Kit.T.crack, s * 2.3, 2.2, Stage.DEEP, 0.1)
	Kit.crater(floor, s * 0.85, math.ceil(11 * rich), 1.1, true)
	Kit.fling(floor, math.ceil(14 * rich), 38, 0.6)
	for i = 1, 14 do -- the wind of the slam rolls out along the ground
		local turn = CFrame.Angles(0, i / 14 * math.pi * 2, 0)
		local out = CFrame.new(floor.position) * turn * CFrame.new(0, 0.8, -s * 0.5)
		Kit.shoot(
			SoulKit.PUFF,
			Kit.facing(out.Position, out.LookVector + Vector3.new(0, 0.3, 0)),
			DUST,
			math.ceil(2 * rich),
			15,
			30
		)
		if i % 2 == 0 then
			Kit.shoot(
				SoulKit.LINES,
				Kit.facing(out.Position, out.LookVector + Vector3.new(0, 1, 0)),
				Stage.GOLD,
				math.ceil(3 * rich),
				30,
				62
			)
		end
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
		local _, size = Stage.box(first)
		tall, half = size.Y, math.max(size.X, size.Z) / 2
	end
	local s = math.clamp((tall + 7) / TALL, 7.6, 14)
	local close = math.clamp(far - 2, 2, s * TALL / 2) -- how far this side of the target it reaches
	local hinge = ground + ahead * (s * TALL - close) + Vector3.new(0, 0.12, 0)
	local stand = CFrame.lookAlong(hinge, -ahead)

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
		local rise = ease(t, 0.06, 0.4)
		local turn = math.pi * (1 - ease(t, 0.34, 0.66))
		local fall = math.clamp((t - 0.88) / (FALL - 0.88), 0, 1)
		-- it leans back for a moment, then comes down ever faster
		local angle = -0.12 * ease(t, 0.7, 0.88) * (1 - fall) + math.pi / 2 * fall ^ 2.6
		local low0 = -(1 - rise) * s * TALL * 0.98
		frame = stand * CFrame.Angles(-angle, 0, 0) * CFrame.new(0, 0.85 * s + low0, 0) * CFrame.Angles(0, turn, 0)
		slit.Transparency = math.max(1 - ease(t, 0, 0.06), ease(t, 0.42, 0.62))
		slit.Size = Vector3.new(s * 1.12 * ease(t, 0, 0.1), 0.12, 0.35)
		slit.CFrame = stand
		if great then
			great.part.CFrame = Stage.at(great, frame, s)
		end
		local open = ease(t, 0.62, 0.78)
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
			Stage.leaf(edge, Vector3.new(0, 20, 0) - ahead * 4, math.ceil(3 * rich), 0.5, 1.5)
			Kit.burst(SoulKit.PUFF, CFrame.new(edge), DUST, 1, math.ceil(2 * rich))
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
		local down = stand * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(0, 0.85 * s, 0.1 * s)
		slam(down, s, ground, rich)
	end)
end

return Storm
