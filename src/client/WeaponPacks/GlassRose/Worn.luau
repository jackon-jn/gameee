--!strict
-- What lives on the wielder of the Glass Rose while the daggers are held: thorns that grow up the edges and fall off, a
-- shine that runs up the blades, and a glass rose on the left shoulder that opens as roses are planted on a target. For the block
-- the Rose Window stands in front: eight panes round a small one, set in a frame of thorns.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Glass = require(script.Parent.Glass)
local Roses = require(script.Parent.Roses)
local Stage = require(script.Parent.Stage)

local Worn = {}

local rng = Random.new()

local LOST = 0.3 -- seconds without a sign from the look until all of it goes
local PANES = 8
local HEAL = 1.1 -- seconds until a broken pane is back
local SHINE_EVERY = 2.4
local LAMPS = { Vector3.new(2, 3.6, 3), Vector3.new(-2, 3, -3.4) } -- from the body: over the shoulder, and ahead
local LAMP = 2.6 -- brightness of each, at night
local LONG = { 3.4, 2.7 } -- studs of blade, right and left

local THORNS = 5 -- on each blade

type Pane = { piece: Stage.Piece, turn: number, late: number, gone: number }
type Window = { frame: Stage.Piece, panes: { Pane } }
type Rig = {
	char: Model,
	root: BasePart,
	left: BasePart?,
	scale: number,
	seen: number, -- when the look last spoke
	goal: number,
	shown: number, -- of the rose on the shoulder
	open: number,
	rose: Stage.Piece?,
	leaf: Stage.Piece?,
	thorns: { Stage.Piece },
	window: Window?,
	guard: number, -- 0 no window, 1 whole
	raised: number, -- the clock when the guard went up
	broken: number, -- the clock until which there is no window
	bend: number, -- a hit on it
	shine: number, -- the clock of the next shine
	lamps: { PointLight }, -- only so that dark glass can be read at night
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}

local function own(rig: Rig): boolean
	return rig.char == Players.LocalPlayer.Character
end

local function toward(value: number, goal: number, speed: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-speed * dt))
end

local function closeWindow(rig: Rig)
	local window = rig.window
	if window then
		rig.window = nil
		Stage.shine(window.frame, 1)
		Stage.give(window.frame)
		for _, pane in window.panes do
			Stage.shine(pane.piece, 1)
			Stage.give(pane.piece)
		end
	end
end

local function openWindow(): Window?
	local frame = Stage.take("Frame")
	if not frame then
		return nil
	end
	local panes: { Pane } = {}
	for ring = 1, 2 do
		for i = 1, PANES do
			local piece = Stage.take(if ring == 2 then "PaneClear" elseif i % 2 == 0 then "PaneRose" else "PaneWine")
			if piece then
				table.insert(panes, {
					piece = piece,
					turn = i / PANES * 2 * math.pi,
					late = if ring == 1 then 0.03 * (i % 4) else 0.1,
					gone = 0,
				})
			end
		end
	end
	return { frame = frame, panes = panes }
end

local function drop(rig: Rig)
	rig.alive = false
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	closeWindow(rig)
	for _, piece in rig.thorns do
		Stage.shine(piece, 1)
		Stage.give(piece)
	end
	table.clear(rig.thorns)
	if rig.rose then
		if rig.shown > 0.5 then
			Glass.spill(rig.rose.part.Position, Vector3.new(0, 6, 0), 5, 90)
		end
		Stage.give(rig.rose)
	end
	if rig.leaf then
		Stage.give(rig.leaf)
	end
	rig.rose, rig.leaf = nil, nil
	for _, light in rig.lamps do
		local spot = light.Parent
		if spot then
			spot:Destroy()
		end
	end
end

local function lampsOn(host: BasePart): { PointLight }
	local lamps = {}
	for _, offset in LAMPS do
		local spot = Instance.new("Attachment")
		spot.Name, spot.Position = "RoseLamp", offset
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 196, 206), 6, 0, false
		light.Parent = spot
		spot.Parent = host
		table.insert(lamps, light)
	end
	return lamps
end

local function shoulder(rig: Rig, torso: BasePart, now: number, dt: number)
	local hidden = own(rig) and ViewAngle.first()
	rig.shown = toward(rig.shown, if rig.goal > 0 and not hidden then 1 else 0, 9, dt)
	rig.open = toward(rig.open, 0.25 + 0.75 * Roses.level(rig.char), 7, dt)
	if rig.shown < 0.04 then
		for _, piece in { rig.rose, rig.leaf } do
			if piece then
				piece.part.Transparency = 1
			end
		end
		return
	end
	rig.rose = rig.rose or Stage.take("Bloom")
	rig.leaf = rig.leaf or Stage.take("StemTip")
	local breath = 1 + 0.03 * math.sin(now * 1.9)
	local frame = torso.CFrame * CFrame.new(-1.12, 0.98, 0.12) * CFrame.Angles(0.18, 0, 0.42)
	local veil = Glass.veil(frame.Position)
	if rig.rose then
		local size = 0.72 * rig.shown
		local wide = size * (0.55 + 0.45 * rig.open) * breath
		local place = frame * CFrame.Angles(0, rig.open * 1.2, 0)
		rig.rose.part.CFrame = Stage.stretch(rig.rose, place, Vector3.new(wide, size * (1.25 - 0.3 * rig.open), wide))
		rig.rose.part.Transparency = veil
	end
	if rig.leaf then -- it winds in from the back, under the rose
		local place = torso.CFrame * CFrame.new(-0.75, 0.35, 0.62) * CFrame.Angles(-0.5, 0, 0.55)
		rig.leaf.part.CFrame = Stage.at(rig.leaf, place, 0.95 * rig.shown)
		rig.leaf.part.Transparency = veil
	end
end

-- Thorns of glass climb both edges of a blade: each one comes out of the glass, leans away from it and is gone at the
-- point. They follow the blade, so a cut draws them along.
local function thorns(rig: Rig, now: number)
	local shown = if own(rig) and ViewAngle.first() then (if rig.guard > 0 then 0 else rig.shown) else rig.shown -- they go with the blades
	local hands: { BasePart } = if rig.left then { rig.root, rig.left } else { rig.root }
	while #rig.thorns < THORNS * #hands do
		local piece = Stage.take(if #rig.thorns % 2 == 0 then "Splinter" else "SplinterClear")
		if not piece then
			return
		end
		table.insert(rig.thorns, piece)
	end
	for n, piece in rig.thorns do
		local k = (n - 1) // THORNS + 1
		local hand, long = hands[k], LONG[k]
		local v = (n / THORNS + now * 0.42) % 1
		local size = shown * math.sin(math.pi * v) ^ 0.7
		if not hand or size < 0.05 then
			piece.part.Transparency = 1
			continue
		end
		local side = if n % 2 == 0 then 1 else -1
		local at = hand.CFrame * Vector3.new(side * (0.3 - 0.14 * v), 0.5 + (long - 0.7) * v, 0)
		local way = hand.CFrame:VectorToWorldSpace(Vector3.new(side * (0.75 - 0.35 * v), 1, 0.25 * math.sin(n * 2.4)))
		local frame = Kit.facing(at + way * 0.2 * size, way.Unit)
		piece.part.CFrame = Stage.stretch(piece, frame, Vector3.new(1.2, 0.95, 1.2) * size)
		piece.part.Transparency = Glass.veil(frame.Position)
		Stage.shine(piece, 1 + 1.6 * v)
	end
end

local function windowAt(rig: Rig, torso: BasePart): (CFrame, number)
	local body = rig.char.PrimaryPart or torso
	if own(rig) and ViewAngle.first() then
		return workspace.CurrentCamera.CFrame * CFrame.new(0, -0.25, -2.9 + 0.3 * rig.bend), 1.12 -- its open middle frames whom he looks at
	end
	return CFrame.new(torso.Position) * body.CFrame.Rotation * CFrame.new(0, 0.95, -2.3 + 0.4 * rig.bend), 2.1 -- wide enough to be seen from behind the wielder
end

local function guard(rig: Rig, torso: BasePart, now: number, dt: number)
	local up = (rig.char:GetAttribute("Blocking") == true or now - rig.raised < 0.35) and now > rig.broken
	rig.guard = math.clamp(rig.guard + (if up then dt / 0.16 else -dt / 0.12), 0, 1)
	rig.bend = toward(rig.bend, 0, 9, dt)
	if rig.guard <= 0 then
		closeWindow(rig)
		return
	end
	local window = rig.window or openWindow()
	rig.window = window
	if not window then
		return
	end
	local at, size = windowAt(rig, torso)
	local g = rig.guard
	-- the frame turns shut like a lens while the panes shoot in from outside
	local whole = at * CFrame.Angles(-0.12 * rig.bend, 0, (1 - g) ^ 2 * 1.3)
	-- the wielder has to see who strikes, all of him in first person
	local near = own(rig) and ViewAngle.first()
	local clear = if near then 0.7 elseif own(rig) then 0.26 else 0.08
	-- the side turned to the attacker lies in the wielder's shade by day and would look like dark plum
	local lit = if near
		then 1
		elseif whole:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position).Z < 0 then 3.4
		else 2.1
	window.frame.part.CFrame = Stage.at(window.frame, whole, size * (0.45 + 0.55 * g))
	window.frame.part.Transparency = math.max(if near then 0.15 else clear * 0.5, 1 - g * 3)
	Stage.shine(window.frame, 1 + 1.6 * (1 - g) + 1.2 * rig.bend)
	for _, pane in window.panes do
		local there = Stage.ease(g, pane.late * 2, 0.7 + pane.late * 2)
		if now < pane.gone then
			pane.piece.part.Transparency = 1
			continue
		end
		local back = Stage.ease(now, pane.gone, pane.gone + 0.16) -- it grows back from its middle
		local place = whole * CFrame.Angles(0, 0, pane.turn) * CFrame.new(1.5 * (1 - there), 0, -0.7 * (1 - there))
		pane.piece.part.CFrame = Stage.at(pane.piece, place, size * (0.3 + 0.7 * back) * (0.6 + 0.4 * there))
		pane.piece.part.Transparency = math.max(clear, 1 - there * 2)
		-- lit from within, as if the sun stood behind it: dark panes turn brown before grass
		Stage.shine(pane.piece, lit + 1.4 * (1 - there) + 0.3 * math.sin(now * 3 + pane.turn * 2))
	end
end

-- A small light that runs up both blades.
local function shine(rig: Rig)
	local hands: { BasePart } = { rig.root }
	if rig.left then
		table.insert(hands, rig.left)
	end
	for k, hand in hands do
		local long = LONG[k]
		local spark: Kit.Spec = {
			texture = Kit.T.dot,
			size = { 0.24, 0.16, 0 },
			life = { 0.12, 0.2 },
			speed = { 0, 0 },
			emission = 0.9,
			brightness = 1,
			shades = { 0.7, 0.2 },
			alpha = { 0.25, 0.5, 1 },
			zOffset = 0.3,
		}
		local unit = Kit.stream(spark, hand.CFrame, Stage.GLOW, 1, 60)
		Stage.run(0.3, function(t)
			if hand.Parent then
				unit.attachment.WorldPosition = (hand.CFrame * CFrame.new(0, 0.5 + (long - 0.5) * t / 0.3, 0)).Position
			end
		end, function()
			Kit.finish(unit)
		end)
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	local torso = rig.char:FindFirstChild("Torso") or rig.char.PrimaryPart
	if now - rig.seen > LOST or not rig.root.Parent or not torso or not torso:IsA("BasePart") then
		drop(rig)
		return
	end
	shoulder(rig, torso, now, dt)
	thorns(rig, now)
	guard(rig, torso, now, dt)
	local dusk = math.clamp(math.abs(Lighting.ClockTime - 12) - 5.2, 0, 1)
	for _, light in rig.lamps do
		light.Brightness = toward(light.Brightness, LAMP * dusk * rig.goal, 6, dt)
	end
	if now > rig.shine then
		rig.shine = now + SHINE_EVERY * rng:NextNumber(0.9, 1.2)
		if rig.goal > 0.5 then
			shine(rig)
		end
	end
end

local function rigOf(char: Model, root: BasePart, left: BasePart?, scale: number): Rig
	local known = rigs[char]
	if known and known.alive and known.root == root then
		return known
	end
	if known then
		drop(known)
	end
	local rig: Rig = {
		char = char,
		root = root,
		left = left,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		shown = 0,
		open = 0.25,
		rose = nil,
		leaf = nil,
		thorns = {},
		window = nil,
		guard = 0,
		raised = 0,
		broken = 0,
		bend = 0,
		shine = os.clock() + 1.4,
		lamps = lampsOn(char.PrimaryPart or root),
		alive = true,
	}
	rigs[char] = rig
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		if rig.alive then
			step(rig, dt)
		else
			link:Disconnect()
		end
	end)
	return rig
end

local function sheds(root: BasePart, model: Model, long: number): ParticleEmitter
	local box = Kit.part("Edge")
	box.Anchored, box.Massless = false, true
	box.Size = Vector3.new(0.5, long - 0.6, 0.2)
	box.CFrame = root.CFrame * CFrame.new(0, 0.6 + (long - 0.6) / 2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, box, box
	local emitter = Glass.trickle()
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Rate = 0
	emitter.Enabled = true
	emitter.Parent = box
	box.Parent = model
	return emitter
end

function Worn.wear(
	char: Model,
	root: BasePart,
	left: BasePart?,
	scale: number,
	model: Model,
	second: Model?
): SoulKit.Worn
	local emitters = { sheds(root, model, LONG[1]) }
	if left and second then
		table.insert(emitters, sheds(left, second, LONG[2]))
	end
	local blades: { BasePart } = {}
	local function note(holder: Model)
		for _, part in holder:GetDescendants() do
			if part:IsA("BasePart") and (tonumber(part:GetAttribute("Veil")) or part.Transparency) < 1 then
				table.insert(blades, part) -- "Veil" is its real transparency: a new model starts out hidden
			end
		end
	end
	note(model)
	if second then
		note(second)
	end
	return {
		step = function(_, goal, power)
			local rig = rigOf(char, root, left, scale)
			rig.seen, rig.goal = os.clock(), goal
			if rig.guard > 0 and own(rig) and ViewAngle.first() then
				for _, part in blades do -- raised right before the eye: the window is the block. Half see-through they are grainy
					part.LocalTransparencyModifier = 1
				end
			end
			for _, emitter in emitters do
				emitter.Rate = goal * (4 + 9 * power) * math.max(scale, 0.5)
			end
		end,
		drop = function()
			local rig = rigs[char]
			if rig then
				drop(rig)
			end
		end,
	}
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised = os.clock()
	end
end

-- The way the window faces, and its middle.
local function face(rig: Rig): (Vector3, CFrame, number)
	local torso = rig.char:FindFirstChild("Torso") or rig.char.PrimaryPart
	local at, size = windowAt(rig, torso :: BasePart)
	return at.LookVector, at, size
end

-- Breaks up to `amount` whole panes and throws them forward.
local function breakPanes(rig: Rig, amount: number, speed: number, away: number)
	local window = rig.window
	if not window then
		return
	end
	local ahead, at, size = face(rig)
	local now = os.clock()
	local near = own(rig) and ViewAngle.first()
	local first = rng:NextInteger(0, #window.panes - 1)
	for i = 1, #window.panes do
		if amount <= 0 then
			return
		end
		local pane = window.panes[(first + i * 5) % #window.panes + 1]
		if now < pane.gone then
			continue
		end
		amount -= 1
		pane.gone = now + away
		local where = (at * CFrame.Angles(0, 0, pane.turn) * CFrame.new(pane.piece.middle * size)).Position
		local out = (where - at.Position).Unit
		for _ = 1, if near then 1 else 2 do
			Glass.shard(where, ahead * speed * rng:NextNumber(0.7, 1.2) + out * 8 + rng:NextUnitVector() * 5, {
				size = if near then 0.5 else 0.8,
				life = 0.6,
				fall = 40,
			})
		end
		Glass.spill(where, ahead * speed, math.ceil(5 * rig.scale), 45)
	end
end

-- What the window does when it was struck: "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	if not rig then
		return
	end
	local ahead, at, size = face(rig)
	if kind == "parry" then -- every pane flies at the enemy, the empty frame stands a moment longer
		breakPanes(rig, 99, 34, 0.7)
		Glass.star(at.Position + ahead * 0.6 + Vector3.new(0, 1.9, 0), 1.7)
		Glass.needles(at.Position, ahead, math.ceil(16 * rig.scale), 1.2)
		Glass.light(at.Position, 14)
		rig.bend = 1
	elseif kind == "guardBreak" then
		breakPanes(rig, 99, -9, 1)
		rig.broken = os.clock() + 1
		rig.guard = 0
		Glass.spill(at.Position, ahead * -10, math.ceil(24 * rig.scale), 90)
	else
		breakPanes(rig, 3, 20, HEAL)
		Glass.star(
			at.Position + ahead * 0.4 + at.RightVector * size * (if rng:NextNumber() < 0.5 then -0.85 else 0.85),
			0.9
		)
		rig.bend = 1
	end
end

return Worn
