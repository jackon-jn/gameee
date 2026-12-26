--!strict
-- What Constellation wears: a narrow band of night sky that winds round the shaft, stars on the shaft that light up one
-- after another as the combo fills it, three linked stars that turn round the left forearm, and the block: the
-- head of the bull, horns up, drawn from seven linked stars and filled with night sky.
local Client = script.Parent.Parent.Parent
local Players = game:GetService("Players")
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local Head = require(script.Parent.Head)
local Sky = require(script.Parent.Sky)

local Worn = {}

-- The shield is the head at this scale, not as deep as it is wide. Its seven stars: horn tip, horn, brow, brow, horn,
-- horn tip and muzzle; the last two are the eyes.
local SCALE = Vector3.new(1.9, 1.8, 1)
local SHIELD = {}
for index, point in { 1, 2, 3, 7, 8, 9, 5, 10, 11 } do
	SHIELD[index] = Head.POINTS[point] * SCALE
end
local LINKS = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 4, 7 }, { 7, 3 } }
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
	first: number, -- the star that was struck
	run: number, -- when light last ran along the links
	broken: number,
	fall: number?,
}
local rigs: { [Model]: Rig? } = {}

-- Where the shield faces: the way the body stands (the torso is twisted while it blocks), or the way the eyes look.
local function facing(char: Model, near: boolean): Vector3
	local body = char:FindFirstChild("HumanoidRootPart")
	local look = if near
		then workspace.CurrentCamera.CFrame.LookVector
		elseif body and body:IsA("BasePart") then body.CFrame.LookVector
		else Vector3.zAxis
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
end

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
		first = 7,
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
		links[index] = Sky.piece(host, "chain")
		sparks[index] = Sky.piece(host, "star", Sky.CYAN)
	end
	local head = Head.new(host)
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
		local ahead = facing(char, near)
		-- in first person smaller and closer, so that the enemy stands behind it
		local whole = if near then 0.52 else 1
		local far = (if near then 2.5 else 3.4) - rig.bend * 0.7 * whole
		local base = if near
			then workspace.CurrentCamera.CFrame.Position - Vector3.yAxis * 0.55
			else torso.Position + Vector3.yAxis * 1.6
		local plane = CFrame.lookAt(base + ahead * far, base + ahead * 20)
			* CFrame.Angles(0, 0, math.sin(now * 1.3) * 0.03)
		local grown = rig.guard
		local clear = 1 - grown * (if near then 0.85 else 0.95)
		if fall then
			clear = Sky.ease(fall, 0.25, 0.85)
		end
		local spots = {}
		local since = now - rig.run
		for index, spot in SHIELD do
			rig.flare[index] *= math.exp(-6 * dt)
			local sway = 0.06 * math.sin(now * 2.6 + index * 1.7)
			-- a blocked blow runs through the sign as a wave, from the star that was struck
			local late = since - (spot - SHIELD[rig.first]).Magnitude * 0.035
			local wave = if late > 0 then math.sin(late * 26) * math.exp(-8 * late) else 0
			local at = plane
				* (
					Vector3.new(
						spot.X,
						spot.Y + sway + wave * 0.35,
						spot.Z + wave * 1.3 - rig.bend * 0.8 * (1 - spot.Magnitude / 5)
					)
					* whole
					* (0.35 + 0.65 * grown)
				)
			if fall then
				local rest = plane * (spot * whole)
				if fall < dt * 2 then
					drift[index] = plane:VectorToWorldSpace(Vector3.new(spot.X, spot.Y, 2))
						* (0.9 + 0.5 * math.random())
				end
				at = rest + drift[index] * fall + Vector3.yAxis * (3 * fall - 13 * fall * fall)
			end
			spots[index] = at
			local size = (if index >= 8 then 0.8 else 1.25)
				+ 0.15 * math.sin(now * 5 + index * 2)
				+ rig.flare[index] * 2.2
				+ (if fall then 1.1 else 0)
			Sky.star(stars[index], at, size * whole, clear)
		end
		for index, pair in LINKS do
			local a, b = spots[pair[1]], spots[pair[2]]
			local hot = math.max(rig.flare[pair[1]], rig.flare[pair[2]])
			local wide = 0.7 + 0.5 * hot
			Sky.line(links[index], a, b, wide * whole, if fall then 1 else clear + (1 - clear) * 0.1)
			-- the light of a blocked blow runs out along them
			local s = since / 0.32
			local runs = s < 1 and not fall
			Sky.star(sparks[index], a:Lerp(b, math.min(s, 1)), 0.9 * whole, if runs then clear + (1 - clear) * s else 1)
		end
		-- night sky fills the head
		local dark = if fall then Sky.ease(fall, 0.03, 0.3) else 1 - grown * (if near then 0.55 else 0.8)
		-- a broken head bursts outward
		local size = if fall then 1 + 1.6 * fall else 0.35 + 0.65 * grown
		Head.place(head, plane, SCALE * whole * size, dark)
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
	rig.raised = os.clock()
	if rig.raised > rig.broken then
		rig.fall = nil -- a key still held must not stop a broken shield from falling
	end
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
	local near = Players.LocalPlayer.Character == char and ViewAngle.first()
	local ahead = facing(char, near)
	local at = torso.Position + ahead * 2.9 + Vector3.yAxis * 0.7
	local small = if near then 0.45 else 1
	rig.run = now
	if kind == "guardBreak" then
		rig.broken, rig.fall = now + 1, now
		Sky.ring(at, 12, 0.45)
		Sky.flash(at, 6 * small, 0.3)
		Sky.sparks(at, -ahead + Vector3.yAxis, 22, 1.2 * small)
		Kit.flash(at, Sky.NIGHT, 16)
		return
	end
	rig.bend = if kind == "parry" then -0.9 else 1
	for index in rig.flare do
		rig.flare[index] = if kind == "parry" then 1.2 else 0.15
	end
	if kind == "parry" then
		Sky.ring(at + ahead * 0.8, 9, 0.38)
		Sky.flash(at + ahead * 0.8, 4.2 * small, 0.28)
		Sky.sparks(at, ahead, 18, 1.1 * small)
		Kit.flash(at, Sky.NIGHT, 14)
	else
		local struck = { 3, 4, 7 }
		rig.first = struck[math.random(#struck)]
		rig.flare[rig.first] = 1.4
		Sky.sparks(at, ahead, 7, 0.8 * small)
	end
end

return Worn
