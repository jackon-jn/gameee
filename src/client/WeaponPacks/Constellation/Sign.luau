--!strict
-- The sign of the bull that a combo writes on its enemy: every blow leaves a star where it struck, the star glides to
-- its place round the enemy and a line links it with the one before. Five stars make horns and face of Taurus;
-- with the fifth its eyes open and the night sky fills the head.
local Client = script.Parent.Parent.Parent
local Players = game:GetService("Players")
local ViewAngle = require(Client.ViewAngle)
local Sky = require(script.Parent.Sky)

local Sign = {}

-- right and up of the enemy's middle, for a body 5 studs tall: horn tip, brow, muzzle, brow, horn tip. It stands above
-- the head, so that it hides neither the enemy nor itself behind the fighter's back; own eyes see a smaller one
local PLACES = {
	Vector2.new(-3.7, 7.2),
	Vector2.new(-1.3, 5.1),
	Vector2.new(0, 3.2),
	Vector2.new(1.3, 5.1),
	Vector2.new(3.7, 7.2),
}
local EYES = { Vector2.new(-0.55, 4.6), Vector2.new(0.55, 4.6) }
local GLIDE = 0.26 -- seconds from the wound to its place
local STAY = 1.5 -- seconds without a new blow until the sign goes out
local OUT = 0.6

type Dot = { piece: Sky.Piece, link: Sky.Piece?, from: Vector3, born: number, at: Vector3 }
type Written = {
	host: Part,
	dots: { [number]: Dot },
	skull: Sky.Skull?,
	eyes: { Sky.Piece },
	at: Vector3,
	target: Model?,
	size: number,
	seen: number,
	ending: number?,
}
local signs: { [Model]: Written? } = {}

local function draw(sign: Written, mine: boolean, dt: number)
	local now = os.clock()
	if not sign.ending and now - sign.seen > STAY then
		sign.ending = now
	end
	local target = sign.target
	if target and target.Parent then
		local middle, tall = Sky.bodyBox(target)
		sign.at = sign.at:Lerp(middle, 1 - math.exp(-14 * dt))
		sign.size = math.clamp(tall / 5, 0.8, 2.6)
	end
	local gone = if sign.ending then (now - sign.ending) / OUT else 0
	local near = mine and ViewAngle.first()
	local view = workspace.CurrentCamera.CFrame
	local back = view.Position - sign.at
	back = Vector3.new(back.X, 0, back.Z)
	back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
	local right = Vector3.new(0, 1, 0):Cross(back)
	for index = 1, #PLACES do
		local dot = sign.dots[index]
		if not dot then
			continue
		end
		local age = now - dot.born
		local place = PLACES[index] * sign.size * (if near then 0.62 else 1)
		local home = sign.at + right * place.X + Vector3.yAxis * place.Y + back * (1.2 * sign.size)
		local out = math.clamp(gone * 1.5 - index * 0.08, 0, 1)
		dot.at = dot.from:Lerp(home, Sky.ease(age, 0.05, GLIDE)) + Vector3.yAxis * (out * 1.2)
		-- it opens wide, then settles and breathes
		local size = (3.4 - 1.8 * Sky.ease(age, 0.06, 0.3)) * math.min(age / 0.05, 1)
		size *= 1 + 0.12 * math.sin(now * 7 + index * 2)
		size *= if near then 0.45 else 1
		Sky.star(dot.piece, dot.at, size * math.sqrt(sign.size), if near then 0.3 + 0.7 * out else out, index)
		local before = sign.dots[index - 1]
		if dot.link and before then
			local reach = Sky.ease(age, GLIDE * 0.4, GLIDE + 0.12)
			local glow = 1 - Sky.ease(age, GLIDE, GLIDE + 0.35) -- a fresh line shines wider
			Sky.line(
				dot.link,
				before.at,
				before.at:Lerp(dot.at, reach),
				(0.7 + 0.5 * glow) * (if near then 0.4 else 1),
				if reach < 0.03 then 1 else math.max(out, if near then 0.35 else 0.08)
			)
		end
	end
	local last = sign.dots[#PLACES]
	local spots = {}
	for index = 1, #PLACES do
		local dot = sign.dots[index]
		if last and dot then
			table.insert(spots, dot.at)
		end
	end
	if last and #spots == #PLACES then
		local wake = Sky.ease(now - last.born, GLIDE, GLIDE + 0.12)
		local clear = math.max(1 - wake, math.min(gone * 1.6, 1), if near then 0.4 else 0.05)
		sign.skull = sign.skull or Sky.skull(sign.host)
		Sky.head(sign.skull :: Sky.Skull, spots, clear)
		for index, place in EYES do
			sign.eyes[index] = sign.eyes[index] or Sky.piece(sign.host, "star")
			local spot = place * sign.size * (if near then 0.62 else 1)
			local at = sign.at + right * spot.X + Vector3.yAxis * spot.Y + back * (1.3 * sign.size)
			Sky.star(sign.eyes[index], at, 1.1 * wake * sign.size * (if near then 0.5 else 1), clear, now * 2)
		end
	end
	return gone < 1.3
end

local function close(char: Model)
	local sign = signs[char]
	signs[char] = nil
	if sign then
		sign.ending = sign.ending or os.clock()
	end
end

local function open(char: Model, at: Vector3): Written
	local sign: Written = {
		host = Sky.host(),
		dots = {},
		skull = nil,
		eyes = {},
		at = at,
		target = nil,
		size = 1,
		seen = os.clock(),
		ending = nil,
	}
	signs[char] = sign
	local mine = Players.LocalPlayer.Character == char
	Sky.run(60, function(_, dt)
		return sign.host.Parent ~= nil and draw(sign, mine, dt)
	end, function()
		sign.host:Destroy()
		if signs[char] == sign then
			signs[char] = nil
		end
	end)
	return sign
end

-- The star of blow `step`, which struck at `at` (on `target`, or in the air). Only the first strike of a blow counts,
-- but a body that is struck takes over a sign that was written in the air.
function Sign.add(char: Model, step: number, at: Vector3, target: Model?)
	if step > #PLACES then
		return
	end
	local sign = signs[char]
	local old = sign and sign.dots[step]
	if sign and (sign.ending or (step == 1 and old and os.clock() - old.born > 0.3)) then -- a new combo
		close(char)
		sign = nil
	end
	local middle = if target then (Sky.bodyBox(target)) else at
	local mark = sign or open(char, middle)
	mark.seen = os.clock()
	if target and (not mark.target or not mark.target.Parent) then
		mark.target = target
	elseif not target and not mark.target then
		mark.at = mark.at:Lerp(at, 0.5)
	end
	if mark.dots[step] then
		return
	end
	mark.dots[step] = {
		piece = Sky.piece(mark.host, "star"),
		link = if mark.dots[step - 1] then Sky.piece(mark.host, "chain") else nil,
		from = at,
		born = os.clock(),
		at = at,
	}
end

-- Takes the stars off the enemy for the summon: where they are now, in order.
function Sign.take(char: Model): { Vector3 }
	local sign = signs[char]
	local list = {}
	if sign then
		for index = 1, #PLACES do
			local dot = sign.dots[index]
			if dot then
				table.insert(list, dot.at)
			end
		end
		signs[char] = nil
		sign.host:Destroy()
	end
	return list
end

return Sign
