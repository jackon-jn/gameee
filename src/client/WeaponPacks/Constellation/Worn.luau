--!strict
-- What Constellation wears: a narrow band of night sky that winds round the shaft, stars on the shaft that light up one
-- after another as the combo fills it, three linked stars that turn round the left forearm, and the block: a shield
-- drawn from seven linked stars.
local Client = script.Parent.Parent.Parent
local Players = game:GetService("Players")
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local Sky = require(script.Parent.Sky)

local Worn = {}

-- The seven stars of the shield, right and up of the chest: the horns and the face of the bull.
local SHIELD = {
	Vector2.new(-3.7, 3.1),
	Vector2.new(-1.55, 0.9),
	Vector2.new(1.55, 0.9),
	Vector2.new(3.7, 3.1),
	Vector2.new(1.15, -1.2),
	Vector2.new(0, -3),
	Vector2.new(-1.15, -1.2),
}
local LINKS = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 3, 5 }, { 5, 6 }, { 6, 7 }, { 7, 2 } }
-- night sky between them, `foot` and `top` studs wide at its ends
local FILM = {
	{ from = Vector2.new(0, -2.9), to = Vector2.new(0, 1), foot = 0.7, top = 3.3 },
	{ from = Vector2.new(-0.9, 0.6), to = Vector2.new(-3.6, 3), foot = 1.7, top = 0.1 },
	{ from = Vector2.new(0.9, 0.6), to = Vector2.new(3.6, 3), foot = 1.7, top = 0.1 },
}
local SHAFT = { -2.6, -1.3, 0.5, 1.6, 2.5 } -- where the lamps sit along the shaft
local TURNS = 7 -- pieces of the band round the shaft

type Rig = {
	host: Part, -- world space
	on: BasePart, -- the handle: what winds round the shaft
	seen: number,
	goal: number,
	level: number,
	power: number,
	guard: number,
	raised: number,
	bend: number,
	flare: { number },
	run: number, -- when light last ran along the links
	broken: number,
	fall: number?,
}
local rigs: { [Model]: Rig? } = {}

local function build(char: Model, root: BasePart): Rig
	local host = Sky.host()
	local mine = Players.LocalPlayer.Character == char
	local rig: Rig = {
		host = host,
		on = root,
		seen = os.clock(),
		goal = 0,
		level = 0,
		power = 0,
		guard = 0,
		raised = 0,
		bend = 0,
		flare = table.create(#SHIELD, 0),
		run = -10,
		broken = -10,
		fall = nil,
	}
	local lamps, wrist, wristLinks, stars, links, sparks = {}, {}, {}, {}, {}, {}
	for index in SHAFT do
		lamps[index] = Sky.piece(host, "star")
	end
	for index = 1, 3 do
		wrist[index] = Sky.piece(host, "star", if index == 2 then Sky.CYAN else nil)
		wristLinks[index] = Sky.piece(host, "link")
	end
	for index in SHIELD do
		stars[index] = Sky.piece(host, "star")
	end
	for index in LINKS do
		links[index] = Sky.piece(host, "link")
		sparks[index] = Sky.piece(host, "star", Sky.CYAN)
	end
	local film = {}
	for index in FILM do
		film[index] = Sky.piece(host, "veil")
	end
	local band = {}
	for index = 1, TURNS do
		band[index] = Sky.piece(host, "veil")
	end
	local drift = table.create(#SHIELD, Vector3.zero)

	Sky.run(3600, function(_, dt)
		local now = os.clock()
		if not rig.on.Parent or not char.Parent then
			return false
		end
		local goal = if now - rig.seen > 0.3 then 0 else rig.goal
		rig.level += (goal - rig.level) * (1 - math.exp(-9 * dt))
		if rig.level < 0.01 and now - rig.seen > 0.8 and rig.guard < 0.01 then
			return false
		end
		local near = mine and ViewAngle.first()
		local shaft = rig.on.CFrame
		local hidden = 1 - rig.level

		-- the band: a slow screw round the shaft, narrow, wider near the head
		for index, piece in band do
			local function on(i: number): (Vector3, Vector3)
				local s = i / TURNS
				local angle = s * math.pi * 3.2 - now * 2.4
				local out = 0.3 + 0.2 * s
				local at = shaft * Vector3.new(math.cos(angle) * out, -0.9 + 4.2 * s, math.sin(angle) * out)
				local step =
					Vector3.new(-math.sin(angle) * out * math.pi * 3.2, 4.2, math.cos(angle) * out * math.pi * 3.2)
				return at, shaft:VectorToWorldSpace(step / TURNS)
			end
			local a, goA = on(index - 1)
			local b, goB = on(index)
			Sky.fade(piece, if near then 1 else hidden + rig.level * 0.1)
			local beam = piece.beam
			beam.Segments = 6
			beam.TextureLength = TURNS
			beam:SetTextureOffset((index - 1) / TURNS)
			local swell = math.sin(math.pi * (index - 0.5) / TURNS)
			beam.Width0 = 0.7 * math.sin(math.pi * (index - 1) / TURNS) + 0.02
			beam.Width1 = 0.7 * math.sin(math.pi * index / TURNS) + 0.02
			beam.CurveSize0, beam.CurveSize1 = goA.Magnitude / 3, goB.Magnitude / 3
			local side = if swell > 0 then shaft.RightVector else shaft.LookVector
			piece.from.CFrame = CFrame.fromMatrix(a, goA.Unit, goA.Unit:Cross(side).Unit)
			piece.to.CFrame = CFrame.fromMatrix(b, goB.Unit, goB.Unit:Cross(side).Unit)
		end
		-- the lamps: one more for every blow
		for index, lamp in lamps do
			local lit = math.clamp(rig.power * #SHAFT - index + 1, 0, 1)
			local size = (0.28 + 0.4 * lit) * (1 + 0.15 * math.sin(now * 6 + index))
			local out = workspace.CurrentCamera.CFrame.Position - shaft.Position
			local at = shaft * Vector3.new(0, SHAFT[index], 0) + (if out.Magnitude > 0.1 then out.Unit * 0.25 else out)
			Sky.star(lamp, at, size * (if near then 0.5 else 1), hidden + rig.level * (0.55 - 0.5 * lit))
		end
		-- three linked stars round the left forearm
		local arm = char:FindFirstChild("Left Arm")
		if arm and arm:IsA("BasePart") then
			local spots = {}
			for index = 1, 3 do
				local angle = now * 1.5 + index * math.pi * 2 / 3
				spots[index] = arm.CFrame
					* Vector3.new(
						math.cos(angle) * 1.05,
						-0.45 + 0.22 * math.sin(angle * 2 + 1),
						math.sin(angle) * 1.05
					)
				Sky.star(wrist[index], spots[index], if near then 0.3 else 0.62, hidden + rig.level * 0.1)
			end
			for index, link in wristLinks do
				Sky.line(link, spots[index], spots[index % 3 + 1], 0.09, if near then 1 else hidden + rig.level * 0.35)
			end
		end

		-- the shield
		local holds = char:GetAttribute("Blocking") == true
		local up = (holds or now - rig.raised < 0.3) and now > rig.broken
		rig.guard += ((if up then 1 else 0) - rig.guard) * (1 - math.exp(-(if up then 16 else 10) * dt))
		rig.bend *= math.exp(-7 * dt)
		local torso = char:FindFirstChild("Torso")
		local fall = if rig.fall then now - rig.fall else nil
		if fall and fall > 0.9 then
			rig.fall, fall = nil, nil
		end
		if not (torso and torso:IsA("BasePart")) then
			return true
		end
		local ahead = Vector3.new(torso.CFrame.LookVector.X, 0, torso.CFrame.LookVector.Z)
		ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zAxis
		local far = (if near then 3.4 else 2.9) - rig.bend * 0.7
		local plane = CFrame.lookAt(torso.Position + ahead * far + Vector3.yAxis * 0.2, torso.Position + ahead * 20)
			* CFrame.Angles(0, 0, math.sin(now * 1.3) * 0.03)
		local grown = rig.guard
		local clear = 1 - grown * (if near then 0.6 else 0.95)
		if fall then
			clear = Sky.ease(fall, 0.25, 0.85)
		end
		local spots = {}
		for index, spot in SHIELD do
			rig.flare[index] *= math.exp(-6 * dt)
			local sway = 0.06 * math.sin(now * 2.6 + index * 1.7)
			local at = plane
				* (
					Vector3.new(spot.X, spot.Y + sway, -rig.bend * 0.8 * (1 - spot.Magnitude / 4))
					* (0.35 + 0.65 * grown)
				)
			if fall then
				local rest = plane * Vector3.new(spot.X, spot.Y, 0)
				if fall < dt * 2 then
					drift[index] = plane:VectorToWorldSpace(Vector3.new(spot.X, spot.Y, 2))
						* (0.9 + 0.5 * math.random())
				end
				at = rest + drift[index] * fall + Vector3.yAxis * (3 * fall - 13 * fall * fall)
			end
			spots[index] = at
			local size = 0.95 + 0.15 * math.sin(now * 5 + index * 2) + rig.flare[index] * 2.2
			Sky.star(stars[index], at, size * (if near then 0.7 else 1), clear)
		end
		local since = now - rig.run
		for index, pair in LINKS do
			local a, b = spots[pair[1]], spots[pair[2]]
			local hot = math.max(rig.flare[pair[1]], rig.flare[pair[2]])
			local wide = 0.42 + 0.5 * hot
			Sky.line(
				links[index],
				a,
				b,
				wide * (if near then 0.6 else 1),
				if fall then 1 else clear + (1 - clear) * 0.1
			)
			-- the light of a blocked blow runs out along them
			local s = since / 0.32
			local runs = s < 1 and not fall
			Sky.star(sparks[index], a:Lerp(b, math.min(s, 1)), 0.9, if runs then clear + (1 - clear) * s else 1)
		end
		-- thin night sky between the stars
		local tint = if fall then 1 else 1 - grown * (if near then 0.3 else 0.72 + 0.2 * math.abs(rig.bend))
		for index, piece in film do
			local sheet = FILM[index]
			local from, to = sheet.from, sheet.to
			Sky.line(
				piece,
				plane * (Vector3.new(from.X, from.Y, 0.05) * grown),
				plane * (Vector3.new(to.X, to.Y, 0.05) * grown),
				sheet.top * grown,
				tint,
				sheet.foot * grown
			)
		end
		return true
	end, function()
		host:Destroy()
		if rigs[char] == rig then
			rigs[char] = nil
		end
	end)
	return rig
end

local function rigOf(char: Model, root: BasePart): Rig
	local old = rigs[char]
	local rig = if old and old.host.Parent then old else build(char, root)
	rigs[char] = rig
	rig.on = root
	return rig
end

function Worn.wear(char: Model, root: BasePart)
	return {
		step = function(_dt: number, goal: number, power: number)
			local rig = rigOf(char, root)
			rig.seen, rig.goal, rig.power = os.clock(), goal, power
		end,
		drop = function()
			local rig = rigs[char]
			if rig then
				rig.goal = 0
			end
		end,
	}
end

function Worn.raise(char: Model, root: BasePart)
	local rig = rigOf(char, root)
	rig.raised, rig.fall = os.clock(), nil
	for index in rig.flare do
		rig.flare[index] = 0.5
	end
end

-- The shield is struck: `kind` "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, root: BasePart, kind: string)
	local rig = rigOf(char, root)
	local torso = char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local now = os.clock()
	local look = torso.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit
	local at = torso.Position + ahead * 2.9 + Vector3.yAxis * 0.7
	local near = Players.LocalPlayer.Character == char and ViewAngle.first()
	local small = if near then 0.45 else 1
	rig.run = now
	if kind == "guardBreak" then
		rig.broken, rig.fall = now + 1, now
		Sky.flash(at, 5 * small, 0.3)
		Sky.sparks(at, -ahead + Vector3.yAxis, 12, small)
		return
	end
	rig.bend = if kind == "parry" then -0.9 else 1
	for index in rig.flare do
		rig.flare[index] = if kind == "parry" then 1.2 else 0.15
	end
	if kind == "parry" then
		Sky.flash(at + ahead * 0.6, 9 * small, 0.36)
		Sky.sparks(at, ahead, 18, 1.1 * small)
		Kit.flash(at, Sky.GOLD, 16)
		-- the horns of the shield thrust forward
		local host = Sky.host()
		local pair = { Sky.piece(host, "thrust"), Sky.piece(host, "thrust") }
		local right = ahead:Cross(Vector3.yAxis)
		Sky.run(0.34, function(t)
			local head = 1 - (1 - math.clamp(t / 0.12, 0, 1)) ^ 2
			local tail = Sky.ease(t, 0.08, 0.34)
			for index, piece in pair do
				local side = right * (if index == 1 then 1 else -1)
				local a = at + side * 2.6 + Vector3.yAxis * 1.4
				local b = at + side * 0.9 + ahead * 6.5 + Vector3.yAxis * 0.6
				Sky.line(piece, a:Lerp(b, tail), a:Lerp(b, head), 1.5 * small, Sky.ease(t, 0.2, 0.34))
			end
			return true
		end, function()
			host:Destroy()
		end)
	else
		local first = math.random(2, 4)
		rig.flare[first], rig.flare[first % #SHIELD + 1] = 1.1, 0.6
		Sky.flash(at, 3.6 * small, 0.22)
		Sky.sparks(at, ahead, 7, 0.8 * small)
	end
end

return Worn
