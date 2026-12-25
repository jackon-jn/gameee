--!strict
-- What stays with Zero Second while it is held: two moments of the blade that are always a tick late, three dark fins that
-- hover at the shoulder, and the block: five moments of the blade that stand before the wielder like a fan.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Cut = require(script.Parent.Cut)
local Stage = require(script.Parent.Stage)

local Worn = {}

type Late =
	{ piece: Stage.Piece, pose: CFrame, tick: number, every: number, behind: number, veil: number, calm: number }
type Blade = { piece: Stage.Piece, up: number, lost: number, angle: number }
type Rig = {
	char: Model,
	root: BasePart,
	scale: number,
	seen: number,
	goal: number,
	shown: number,
	late: { Late },
	light: PointLight,
	fins: Stage.Piece?,
	fan: { Blade },
	raised: number,
	swung: number,
	broken: number,
	hidden: number,
	mote: number,
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}
local rng = Random.new()

local LOST = 0.3 -- seconds without a word from the weapon before all of it goes
local FAN = { -56, -28, 0, 28, 56 } -- degrees
local LATE = { { every = 0.07, behind = 5, veil = 0.62 }, { every = 0.13, behind = 10, veil = 0.8 } }

local function toward(value: number, goal: number, share: number): number
	return value + (goal - value) * math.clamp(share, 0, 1)
end

local function mine(char: Model): boolean
	return Players.LocalPlayer.Character == char
end

local function clear(rig: Rig)
	rig.alive = false
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	for _, late in rig.late do
		Stage.give(late.piece)
	end
	for _, blade in rig.fan do
		Stage.give(blade.piece)
	end
	if rig.fins then
		Stage.give(rig.fins)
	end
	rig.light:Destroy()
end

local function openFan(rig: Rig)
	for _, angle in FAN do
		local piece = Stage.take("Echo")
		if piece then
			piece.part.Transparency = 1
			table.insert(rig.fan, { piece = piece, up = 0, lost = 0, angle = math.rad(angle) })
		end
	end
end

local function closeFan(rig: Rig)
	for _, blade in rig.fan do
		Stage.give(blade.piece)
	end
	table.clear(rig.fan)
end

-- Where blade `angle` of the fan stands: a hand's breadth before the wielder, its grip low, its edge outwards.
local function fanFrame(base: BasePart, eyes: boolean, angle: number): CFrame
	local from = base.CFrame * CFrame.new(0, -1.2, -2.7)
	if eyes then
		-- close to the eye and wide open: they stand along the edges of the view, the middle stays free
		from = workspace.CurrentCamera.CFrame * CFrame.new(0, -3.1, -4.6)
		angle *= 1.15
	end
	return from
		* CFrame.Angles(math.rad(-7), 0, -angle)
		* CFrame.new(0, 1.35, 0)
		* CFrame.Angles(0, if angle < 0 then math.pi else 0, 0)
end

local function stepFan(rig: Rig, dt: number, now: number, eyes: boolean)
	local base = rig.char.PrimaryPart
	local up = rig.goal > 0
		and now > rig.broken
		and (rig.char:GetAttribute("Blocking") == true or now - rig.raised < 0.35)
	if up and #rig.fan == 0 then
		openFan(rig)
	end
	if #rig.fan == 0 or not base then
		return
	end
	local left = 0
	for i, blade in rig.fan do
		-- one after another from the middle outwards, each at once
		local wait = math.abs(i - 3) * 0.035
		local goal = if up and now - rig.raised > wait and now > blade.lost then 1 else 0
		blade.up = toward(blade.up, goal, dt * (if goal == 1 then 34 else 16))
		left = math.max(left, blade.up, goal)
		-- a parry: every moment of the blade strikes at once
		local since = now - rig.swung
		local swing = if since < 0.3 then math.sin(math.clamp(since / 0.3, 0, 1) * math.pi) else 0
		local frame = fanFrame(base, eyes, blade.angle)
			* CFrame.Angles(-1.15 * swing, 0, 0)
			* CFrame.new(0, -0.6 * (1 - blade.up), 0)
		local solid = if not eyes then 0.76 - 0.1 * math.abs(i - 3) elseif i == 3 then 0 else 0.72
		blade.piece.part.Transparency = 1 - blade.up * solid
		blade.piece.part.CFrame = Stage.at(blade.piece, frame, (if eyes then 0.8 else 0.92) * (0.55 + 0.45 * blade.up))
	end
	if left < 0.03 and not up then
		closeFan(rig)
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	if now - rig.seen > LOST or not rig.root.Parent or not rig.char.Parent then
		clear(rig)
		return
	end
	local away = now < rig.hidden
	rig.shown = toward(rig.shown, if away then 0 else rig.goal, dt * (if away then 60 else 9))
	local eyes = mine(rig.char) and ViewAngle.first()
	local handle = rig.root.CFrame
	for _, late in rig.late do
		if now >= late.tick then
			-- it does not follow, it jumps: one tick behind, and held there
			late.tick = now + late.every
			local pose = rig.char.PrimaryPart and rig.char.PrimaryPart.CFrame:ToObjectSpace(handle) or CFrame.identity
			-- in a stroke the moments of the cut take over (Cut.moments); both together were one white lump
			late.calm = if late.pose.YVector:Dot(pose.YVector) > 0.9 then 1 else 0
			late.pose = pose
		end
		local base = rig.char.PrimaryPart
		if base then
			local frame = base.CFrame * late.pose * CFrame.Angles(0, 0, math.rad(late.behind))
			local seen = if eyes then (if #rig.fan > 0 then 0 else 0.5) else Cut.clear(frame, 0.94)
			late.piece.part.Transparency = 1 - (1 - late.veil) * rig.shown * late.calm * seen
			late.piece.part.CFrame = Stage.at(late.piece, frame, 0.94)
		end
	end
	local torso = rig.char:FindFirstChild("Torso") or rig.char.PrimaryPart
	local fins = rig.fins
	if fins and torso and torso:IsA("BasePart") then
		local beat = math.floor(now * 1.6) % 2 -- it does not drift, it ticks
		local place = torso.CFrame
			* CFrame.new(-1.45, 1.25 + 0.07 * beat, 0.5)
			* CFrame.Angles(0, math.rad(20), math.rad(14 + 5 * beat))
		fins.part.Transparency = if eyes or rig.shown < 0.05 then 1 else 0
		fins.part.CFrame = Stage.at(fins, place, math.max(rig.shown, 0.05))
	end
	rig.light.Brightness = 0.9 * rig.shown
	rig.mote -= dt * rig.scale
	if rig.mote < 0 and rig.shown > 0.6 then
		rig.mote = 0.3
		Cut.slivers(
			(handle * CFrame.new(rng:NextNumber(-0.2, 0.3), rng:NextNumber(1, 5.6), 0)).Position,
			rng:NextUnitVector() * 3,
			1
		)
	end
	stepFan(rig, dt, now, eyes)
end

-- Starts it on `char`, whose sword has the handle `root`.
function Worn.wear(char: Model, root: BasePart, scale: number)
	local old = rigs[char]
	if old then
		clear(old)
	end
	local rig: Rig = {
		char = char,
		root = root,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		shown = 0,
		late = {},
		light = Instance.new("PointLight"),
		fins = Stage.take("Shoulder"),
		fan = {},
		raised = -9,
		swung = -9,
		broken = 0,
		hidden = 0,
		mote = 0.3,
		alive = true,
	}
	-- a little cold light at the guard, so that the dark blade can be read at night
	rig.light.Color, rig.light.Range, rig.light.Brightness = Stage.GLOW, 7, 0
	rig.light.Parent = root
	for _, how in LATE do
		local piece = Stage.take("Echo")
		if piece then
			piece.part.Transparency = 1
			table.insert(rig.late, {
				piece = piece,
				pose = CFrame.identity,
				tick = 0,
				every = how.every,
				behind = how.behind,
				veil = how.veil,
				calm = 1,
			})
		end
	end
	if rig.fins then
		rig.fins.part.Transparency = 1
	end
	rigs[char] = rig
	local loop: RBXScriptConnection
	loop = RunService.PreRender:Connect(function(dt)
		if rig.alive then
			step(rig, dt)
		else
			loop:Disconnect()
		end
	end)
	return {
		step = function(_: number, goal: number, _: number)
			rig.seen = os.clock()
			rig.goal = goal
		end,
		drop = function()
			clear(rig)
		end,
	}
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised = os.clock()
	end
end

-- All of it is gone for `seconds`, with the one who carries it.
function Worn.hide(char: Model, seconds: number)
	local rig = rigs[char]
	if rig then
		rig.hidden = os.clock() + seconds
	end
end

-- A blow met the block.
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	local base = char.PrimaryPart
	if not rig or not base then
		return
	end
	local now = os.clock()
	local eyes = mine(char) and ViewAngle.first()
	-- it happens before the eye, or before the breast
	local front = if eyes
		then workspace.CurrentCamera.CFrame * CFrame.new(0, -0.3, -6)
		else base.CFrame * CFrame.new(0, 0.9, -3.2)
	if kind == "parry" then
		rig.swung = now
		rig.raised = now
		Cut.star(front.Position, 5, false)
		-- and the cut they made lands half a beat later
		local across = front:VectorToWorldSpace(Vector3.new(0.86, -0.5, 0))
		local at = (front * CFrame.new(0, 0, -2.4)).Position
		Cut.debt(function()
			return at
		end, across, 11, 0.13, 0.3, 14)
		Cut.debt(function()
			return at
		end, front:VectorToWorldSpace(Vector3.new(-0.9, -0.42, 0)), 9, 0.1, 0.36, 10)
	elseif kind == "guardBreak" then
		rig.broken = now + 1
		-- time runs again, and the blades fall
		for _, blade in rig.fan do
			local piece = blade.piece
			local from = fanFrame(base, eyes, blade.angle)
			local down = math.max(from.Position.Y - Kit.ground(from.Position, 12).Y, 0)
			local turn = rng:NextNumber(-1, 1)
			Stage.run(0.62, function(t)
				local fall = math.min(26 * t * t * 1.4, down)
				local gone = Stage.ease(t, 0.36, 0.62)
				piece.part.Transparency = 0.3
				piece.part.CFrame = Stage.stretch(
					piece,
					(CFrame.new(0, -fall, 0) * from)
						* CFrame.Angles(-math.min(t * 3.4, 1.35), 0, turn * math.min(t, 0.4)),
					Vector3.new(0.8 * (1 - gone), 0.8 * (1 - 0.6 * gone), 0.8)
				)
			end, function()
				Stage.give(piece)
			end)
		end
		table.clear(rig.fan)
		Cut.dashes(front.Position, Vector3.yAxis * 22, 16, 70)
	elseif #rig.fan > 0 then
		local blade = rig.fan[if rng:NextInteger(0, 1) == 0 then 2 else #rig.fan - 1]
		blade.lost = now + 0.28
		blade.up = 0
		local frame = fanFrame(base, eyes, blade.angle)
		local at = (frame * CFrame.new(0, 3, 0)).Position
		Cut.star(at, 3.4, false)
		Cut.slivers(at, frame.YVector * 30, 8)
		Cut.slivers(at, frame.YVector * -24, 6)
	end
end

return Worn
