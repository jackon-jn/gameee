--!strict
-- How Heaven's Harp comes. The first time it is played into being: strings of light stand up in the empty hand, and every
-- stroke of the other hand calls another part of the bow to them. Later it is torn from the back with one stroke.
local Client = script.Parent.Parent.Parent
local Players = game:GetService("Players")

local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Rings = require(script.Parent.Rings)
local Stage = require(script.Parent.Stage)
local Worn = require(script.Parent.Worn)

local Show = {}

local WHOLE = 1.1 -- the last stroke: the bow is whole
local SCALE = 1.18

-- Which parts come with which stroke, and from where they fly in (in the space of the bow).
local PARTS = {
	{ name = "Body", at = 0.34, from = Vector3.new(-2.6, 1, 0) },
	{ name = "Eye", at = 0.4, from = Vector3.new(-4, 2, 0) },
	{ name = "WingR", at = 0.66, from = Vector3.new(1.5, 2, -4.5) },
	{ name = "WingL", at = 0.7, from = Vector3.new(1.5, 2, 4.5) },
	{ name = "GlassTop", at = 0.84, from = Vector3.new(-1, 5, 1) },
	{ name = "GlassLow", at = 0.88, from = Vector3.new(1, -4, -1) },
}
local FLY = 0.2

local function footOf(char: Model): Vector3
	local root = char.PrimaryPart
	return Kit.ground(if root then root.Position else char:GetPivot().Position)
end

local function lost(char: Model): boolean
	return not char.Parent or Worn.frame(char) == nil
end

function Show.first(char: Model, scale: number)
	local foot = footOf(char)
	local eyes = char == Players.LocalPlayer.Character and ViewAngle.first()
	Worn.pluck(char, 0, 1.2)
	-- the floor rings under the feet before anything is there
	if not eyes then
		Rings.open(CFrame.new(foot + Vector3.yAxis * 0.15), 1, 3.6, 1, 0.34)
	end

	local flying: { { piece: Stage.Piece, from: Vector3, at: number } } = {}
	for _, part in PARTS do
		local copy = Stage.take(part.name)
		if copy then
			copy.part.Transparency = 1
			table.insert(flying, { piece = copy, from = part.from, at = part.at })
		end
	end
	local post: { Stage.Piece } = {}
	for _, color in { Stage.GLOW, Stage.DEEP } do
		local belly = Stage.take("Belly", color)
		if belly then
			table.insert(post, belly)
		end
	end
	Stage.run(WHOLE + 0.12, function(t)
		local frame = Worn.frame(char)
		if not frame then
			for _, one in flying do
				one.piece.part.Transparency = 1
			end
			for _, belly in post do
				belly.part.Transparency = 1
			end
			return
		end
		-- the first note stands in the hand as one great swinging string
		local stand = Stage.ease(t, 0.02, 0.2) * (1 - Stage.ease(t, 0.86, WHOLE))
		local swing = 0.25
		for _, beat in { 0.04, 0.34, 0.66 } do
			if t > beat then
				swing = math.max(swing, math.exp(-(t - beat) * 5))
			end
		end
		swing *= math.abs(math.cos(t * 44)) * 0.7 + 0.3
		for i, belly in post do
			-- near the eye it is one slim string, so that the parts are seen flying in behind it
			local wide = swing * (if eyes then 0.4 else 1.5) * stand * (if i == 2 then 1.3 else 1) + 0.02
			belly.part.CFrame = Stage.stretch(
				belly,
				frame * CFrame.new(0.2, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0, t * 3),
				Vector3.new(wide, wide * 0.85, 4.6 * stand + 0.05)
			)
			belly.part.Transparency = if stand < 0.02 then 1 elseif i == 2 then 0.5 else 0.15
		end
		for _, one in flying do
			local x = Stage.ease(t, one.at, one.at + FLY)
			local part = one.piece.part
			if x <= 0 then
				part.Transparency = 1
			else
				local off = one.from * (1 - x) ^ 2
				local turn = CFrame.Angles(0, (1 - x) * 2.4, (1 - x) * 1.6)
				part.CFrame = Stage.at(one.piece, frame * CFrame.new(off) * turn, SCALE * (0.6 + 0.4 * x))
				part.Transparency = if t < WHOLE - 0.02
					then 1 - math.min(x * 3, 1)
					else Stage.ease(t, WHOLE - 0.02, WHOLE + 0.1)
			end
		end
	end, function()
		for _, one in flying do
			Stage.give(one.piece)
		end
		for _, belly in post do
			Stage.give(belly)
		end
	end)

	for i, beat in { 0.34, 0.66 } do
		Worn.pluck(char, beat)
		task.delay(beat, function()
			local frame = Worn.frame(char)
			if frame then
				Worn.chord(char, 2, 0.8 + 0.4 * i, 0.3, 0)
				Rings.dashes(
					frame.Position,
					nil,
					math.ceil((if eyes then 4 else 10) * scale),
					if eyes then 0.2 else 0.9
				)
			end
		end)
	end
	Worn.pluck(char, WHOLE)
	task.delay(WHOLE, function()
		local frame = Worn.frame(char)
		if lost(char) or not frame then
			return
		end
		local ground = footOf(char)
		-- all of it at once: a chord through the whole bow, string after string
		if eyes then
			Worn.chord(char, 3, 2, 0.4, 0.04)
		else
			Worn.chord(char, 7, 2.5, 0.75, 0.05)
		end
		if not eyes then
			Rings.open(CFrame.new(ground + Vector3.yAxis * 0.2), 4, 1.5, 4.8, 0.5)
		end
		Rings.dashes(frame.Position, nil, math.ceil((if eyes then 5 else 20) * scale), if eyes then 0.2 else 1)
		Kit.flash(frame.Position, Stage.GLOW, if eyes then 6 else 14)
		local floor = Kit.floor(ground + Vector3.yAxis)
		if floor then
			Kit.fling(floor, math.ceil(5 * scale), 22, 0.5)
		end
	end)
end

function Show.again(char: Model, scale: number)
	Worn.rise(char)
	Worn.pluck(char, 0.2, 0.4)
	task.delay(0.2, function()
		local frame = Worn.frame(char)
		if frame then
			Worn.chord(char, 3, 2, 0.32, 0.03)
			Rings.open(CFrame.new(footOf(char) + Vector3.yAxis * 0.2), 3, 0.8, 3.4, 0.34)
			Rings.dashes(frame.Position, nil, math.ceil(9 * scale), 0.9)
		end
	end)
end

return Show
