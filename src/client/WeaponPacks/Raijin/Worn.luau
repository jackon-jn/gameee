--!strict
-- What hangs round the wielder of Raijin: six thunder drums in an open arch behind the back, each beaten by a blow of
-- its own, lightning that jumps along the blade, three commas round the left wrist, and the great drum of the block.
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local Drums = require(script.Parent.Drums)
local Storm = require(script.Parent.Storm)

local Worn = {}

-- Clockwise as seen from behind, from the lower left; degrees from the top. The middle stays open for the eye.
local PLACES = { -122, -78, -32, 32, 78, 122 }
local SIZES = { 0.78, 0.92, 1.06, 1.06, 0.92, 0.78 }
local RADIUS = 4.3
local BEHIND = CFrame.new(0, 1.5, 2.5)
local LEAP = 0.42 -- seconds a beaten drum is out of its place

type Slot = { drum: Drums.Drum, beat: number, lit: number, goal: number, from: number, at: CFrame }
type Rig = {
	host: Part,
	on: BasePart, -- the shaft
	seen: number,
	goal: number,
	level: number,
	place: CFrame, -- of the arch, a little behind the body
	slots: { Slot },
	hits: number, -- time of the last blow that landed
	away: number, -- the drums are elsewhere until then
	guard: number,
	raised: number,
	dent: number,
	speed: number,
	rung: number,
	broken: number,
	fall: number?,
}
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local function flat(way: Vector3): Vector3
	local level = Vector3.new(way.X, 0, way.Z)
	return if level.Magnitude > 0.05 then level.Unit else Vector3.zAxis
end

local function isNear(char: Model): boolean
	return Players.LocalPlayer.Character == char and ViewAngle.first()
end

-- Where the body looks; in first person, where the eye looks.
local function facing(char: Model, near: boolean): Vector3
	local body = char:FindFirstChild("HumanoidRootPart")
	return flat(
		if near or not (body and body:IsA("BasePart"))
			then workspace.CurrentCamera.CFrame.LookVector
			else body.CFrame.LookVector
	)
end

-- How much must be clear so that nothing large stands right before the camera.
local function close(at: Vector3, size: number): number
	local far = (at - workspace.CurrentCamera.CFrame.Position).Magnitude
	return 1 - Storm.ease(far, 1 + size, 3.5 + size)
end

local function bodyAt(rig: Rig, char: Model): CFrame
	local body = char:FindFirstChild("HumanoidRootPart")
	local at = if body and body:IsA("BasePart") then body.CFrame else rig.on.CFrame
	return CFrame.lookAt(at.Position, at.Position + flat(at.LookVector))
end

-- A beaten drum in first person, at the edge of the view.
local function edge(index: number): CFrame
	local side = if index <= 3 then -1 else 1
	local high = ({ -0.9, 0.9, 2, 2, 0.9, -0.9 })[index]
	return workspace.CurrentCamera.CFrame * CFrame.new(side * 3.9, high, -5.6) * CFrame.Angles(0, side * -0.5, 0)
end

local BLADE =
	{ Vector3.new(0.1, 5.5, 0), Vector3.new(-0.42, 4.6, 0), Vector3.new(-0.36, 3.7, 0), Vector3.new(0, 2.8, 0) }

local function crackle(rig: Rig, near: boolean)
	local index = math.random(#BLADE - 1)
	local shaft = rig.on
	local out = Vector3.new(-0.12, 0, (math.random() - 0.5) * 0.7)
	Storm.bolt(function()
		return shaft.CFrame * (BLADE[index] + out)
	end, function()
		return shaft.CFrame * (BLADE[index + 1] + out)
	end, 0.75, 0.16, if near then 0.4 else 0.1)
end

local function guardOf(rig: Rig, char: Model, great: Drums.Drum, near: boolean, now: number, dt: number)
	local up = (char:GetAttribute("Blocking") == true or now - rig.raised < 0.3) and now > rig.broken
	rig.guard += ((if up then 1 else 0) - rig.guard) * (1 - math.exp(-(if up then 17 else 11) * dt))
	-- the skin swings like a spring
	rig.speed += (-rig.dent * 900 - rig.speed * 9) * dt
	rig.dent = math.clamp(rig.dent + rig.speed * dt, -1, 1)
	local torso = char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local ahead = facing(char, near)
	local whole = if near then 1.35 else 2.7
	local base = if near
		then workspace.CurrentCamera.CFrame.Position - Vector3.yAxis * 0.75
		else torso.Position + Vector3.yAxis * 0.7
	local plane = CFrame.lookAt(base + ahead * (if near then 3.4 else 3.6), base + ahead * 20)
	local fall = if rig.fall then now - rig.fall else nil
	if fall and fall > 0.95 then
		rig.fall, fall = nil, nil
	end
	if fall then
		-- its skins are torn; the empty hoop drops, lands on its edge and rolls off
		local down = math.min(1.3, 13 * fall * fall) * whole * 0.45
		local roll = CFrame.new(plane.RightVector * 7 * fall * fall * whole / 2.7 - Vector3.yAxis * down)
		local at = roll * plane * CFrame.Angles(0, 0, -fall * fall * 4)
		Drums.place(great, at, whole, { clear = math.max(0.1, Storm.ease(fall, 0.5, 0.95)), skin = 1 })
		return
	end
	-- it opens out of the arch behind the wielder, over the head and down before the body
	local grown = rig.guard
	local ring = math.max(0, 1 - (now - rig.rung) / 0.35)
	local at = plane * CFrame.new(0, (1 - grown) * 2.5, (1 - grown) * 3) * CFrame.Angles((1 - grown) * -1.1, 0, 0)
	Drums.place(great, at, whole * (0.3 + 0.7 * grown), {
		clear = 1 - grown * (if near then 0.75 else 1),
		skin = 1 - grown * ((if near then 0.22 else 0.42) + 0.3 * ring),
		lit = 0.45 + 0.55 * ring,
		swell = rig.dent,
	})
end

local function build(char: Model, root: BasePart): Rig
	local host = Storm.host()
	local rig: Rig = {
		host = host,
		on = root,
		seen = os.clock(),
		goal = 0,
		level = 0,
		place = CFrame.identity,
		slots = {},
		hits = -10,
		away = -10,
		guard = 0,
		raised = -10,
		dent = 0,
		speed = 0,
		rung = -10,
		broken = -10,
		fall = nil,
	}
	rig.place = bodyAt(rig, char)
	for index in PLACES do
		rig.slots[index] =
			{ drum = Drums.new(host), beat = -10, lit = 0, goal = 0, from = -10, at = rig.place * BEHIND }
	end
	local great, seal = Drums.new(host), Drums.new(host).Sign
	local spark = os.clock() + 0.6

	Storm.run(3600, function(_, dt)
		local now = os.clock()
		if not rig.on.Parent or not char.Parent then
			return false
		end
		local goal = if now - rig.seen > 0.3 then 0 else rig.goal
		rig.level += (goal - rig.level) * (1 - math.exp(-8 * dt))
		if rig.level < 0.01 and now - rig.seen > 0.8 and rig.guard < 0.01 and not rig.fall then
			return false
		end
		if not great.Hoop then -- the models came after the wielder
			great, seal = Drums.new(host), Drums.new(host).Sign
			for _, slot in rig.slots do
				slot.drum = Drums.new(host)
			end
		end
		local near = isNear(char)
		local body = bodyAt(rig, char)
		local soft = rig.place:Lerp(body, 1 - math.exp(-14 * dt))
		local lag = soft.Position - body.Position
		rig.place = soft - lag + (if lag.Magnitude > 1.6 then lag.Unit * 1.6 else lag)
		local rest = now - rig.hits
		for index, slot in rig.slots do
			if rest > 1.6 then
				slot.goal = 0
			end
			slot.lit += (slot.goal - slot.lit) * (1 - math.exp(-(if slot.goal > slot.lit then 30 else 5) * dt))
			local open = Storm.ease(rig.level, 0.08 * (index - 1), 0.5 + 0.08 * (index - 1))
			if now < rig.away or now < slot.from then
				open = 0
			elseif now - slot.from < 0.24 then
				open *= Storm.ease(now - slot.from, -0.05, 0.16) * (1 + 0.2 * math.sin(
					(now - slot.from) / 0.24 * math.pi
				))
			end
			local since = now - slot.beat
			local leap = if since < LEAP then math.sin(math.min(since / 0.09, 1) * math.pi / 2) else 0
			leap *= 1 - Storm.ease(since, 0.16, LEAP)
			local swell = if since < 0.7 then math.sin(since * 55) * math.exp(-6 * since) else 0
			local breath = 0.09 * math.sin(now * 1.7 + index * 0.9)
			local turn = math.rad(PLACES[index])
			local at = rig.place
				* BEHIND
				* CFrame.Angles(0, 0, -turn * math.min(open, 1))
				* CFrame.new(0, RADIUS * (0.35 + 0.65 * open) + breath + leap * 0.7, -leap * 1.6)
				* CFrame.Angles(-0.16 + leap * 0.3, 0.05 * math.sin(now * 1.3 + index), 0)
			local size = SIZES[index] * math.max(open, 0.02) * (1 + 0.28 * leap)
			local clear = if open < 0.03 then 1 else 0
			if near then -- behind the eye the arch is not seen: only a beaten drum looks in from the side
				at, size, clear = edge(index), 0.8 * (0.7 + 0.3 * leap), 1 - 0.8 * leap
			end
			slot.at = at
			Drums.place(slot.drum, at, size, {
				clear = math.max(clear, close(at.Position, size)),
				lit = math.max(slot.lit, leap, 0.22),
				swell = swell,
			})
		end
		-- the commas of the drum turn round the left wrist, as a seal
		local arm = char:FindFirstChild("Left Arm")
		if seal and arm and arm:IsA("BasePart") then
			seal.Size = seal.MeshSize * Vector3.new(1.75, 1.75, 0.22)
			seal.CFrame = arm.CFrame
				* CFrame.new(0, -0.62, 0)
				* CFrame.Angles(math.pi / 2, 0, 0)
				* CFrame.Angles(0, 0, now * 1.6)
			seal.Color = Storm.GOLD
			seal.Transparency = 1 - rig.level * (if near then 0.45 else 0.9)
		end
		if now > spark and rig.level > 0.6 then
			spark = now + 0.28 + math.random() * 0.5
			crackle(rig, near)
		end
		guardOf(rig, char, great, near, now, dt)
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
		step = function(_dt: number, goal: number, _power: number)
			local rig = rigOf(char, root)
			rig.seen, rig.goal = os.clock(), goal
		end,
		drop = function()
			local rig = rigs[char]
			if rig then
				rig.goal = 0
			end
		end,
	}
end

-- The first draw: every drum comes at its own moment, `times` in seconds from now.
function Worn.assemble(char: Model, root: BasePart, times: { number })
	local rig = rigOf(char, root)
	local now = os.clock()
	rig.level, rig.goal, rig.seen, rig.away = 1, 1, now + 1.2, -10
	for index, slot in rig.slots do
		slot.from = now + times[index]
	end
end

-- Where drum `index` hangs at this moment.
function Worn.spot(char: Model, root: BasePart, index: number): CFrame
	return rigOf(char, root).slots[index].at
end

-- One drum is beaten: it leaps forward, its skins swing.
function Worn.beat(char: Model, root: BasePart, index: number, wave: boolean)
	local slot = rigOf(char, root).slots[index]
	slot.beat = os.clock()
	if wave then
		local near = isNear(char)
		task.delay(0.05, function()
			local out = -flat(workspace.CurrentCamera.CFrame.LookVector)
			local at = slot.at.Position + out * 0.6
			Storm.wave(CFrame.lookAt(at, at - out), if near then 2.4 else 4.4, 0.3, if near then 0.5 else 0.1)
		end)
	end
end

-- The blow landed: its drum stays lit until the summon or a pause.
function Worn.light(char: Model, root: BasePart, index: number)
	local rig = rigOf(char, root)
	rig.slots[index].goal, rig.hits = 1, os.clock()
end

-- All six leave for `seconds`. Answers where they were.
function Worn.send(char: Model, root: BasePart, seconds: number): { CFrame }
	local rig = rigOf(char, root)
	local list = {}
	for index, slot in rig.slots do
		list[index] = slot.at
		slot.goal, slot.lit = 0, 0
		slot.from = os.clock() + seconds + index * 0.05
	end
	rig.away = os.clock() + seconds
	return list
end

function Worn.raise(char: Model, root: BasePart)
	local rig = rigOf(char, root)
	rig.raised = os.clock()
	if rig.raised > rig.broken then
		rig.fall = nil -- a key still held must not stop a broken drum from falling
		rig.rung, rig.speed = rig.raised, -9
	end
end

-- The great drum is struck: `kind` "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, root: BasePart, kind: string)
	local rig = rigOf(char, root)
	local torso = char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local now, near = os.clock(), isNear(char)
	local ahead = facing(char, near)
	local small = if near then 0.45 else 1
	local at = if near
		then workspace.CurrentCamera.CFrame.Position + ahead * 4.2 - Vector3.yAxis * 0.75
		else torso.Position + ahead * 4.6 + Vector3.yAxis * 0.7
	local plane = CFrame.lookAt(at, at + ahead)
	rig.rung = now
	if kind == "guardBreak" then
		rig.broken, rig.fall = now + 1, now
		Storm.shards(at, ahead + Vector3.yAxis * 0.5, 14, 1.2 * small)
		Storm.shards(at, -ahead + Vector3.yAxis, 10, 1 * small)
		Storm.clouds(at, 9, small)
		Storm.wave(plane, 9 * small, 0.4, if near then 0.4 else 0)
	elseif kind == "parry" then
		rig.speed = 34
		Storm.wave(plane, 11 * small, 0.42, if near then 0.35 else 0)
		Storm.burst(at + ahead * 0.6, 6.5 * small, 0.3, if near then 0.35 else 0)
		Storm.bolt(at, at + ahead * 11 + Vector3.yAxis * 0.4, 3.4 * small, 0.3)
		Storm.shards(at, ahead, 14, small)
		Kit.flash(at, Storm.GOLD, 13)
	else
		rig.speed = -26
		Storm.wave(plane, 6.5 * small, 0.3, if near then 0.5 else 0.1)
		Storm.shards(at, ahead + Vector3.yAxis * 0.3, 6, 0.8 * small)
	end
end

return Worn
