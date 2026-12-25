--!strict
-- What lives on the Clockwork Titan and its wielder: gears that turn faster with every hit, plates that unfold when it
-- is full, the rocket behind the head, a gauge at the free shoulder, the two gears of the block "Deadlock", and the
-- first draw, in which the machine is built around its owner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)
local WeaponModels = require(Client.WeaponModels)
local Feel = require(Client.Feel)
local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local Machine = require(script.Parent.Machine)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Worn = {}

local ID = "ClockworkTitan"
local HEAD = Vector3.new(0, 3, 0) -- the middle of the head from the grip
local AXLE = Vector3.new(-0.12, 3, 0)
local PINION = Vector3.new(-0.868, 3.957, 0)
local RATIO = 1.96 -- turns of the small gear for one of the big one
Worn.NOZZLE = CFrame.lookAlong(Vector3.new(-2.05, 3, 0), -Vector3.xAxis)
Worn.HEAD = HEAD

-- How each piece opens when the hammer unfolds: a hinge, the angle about the axle, and a shift.
type Hinge = { at: Vector3, turn: number, by: Vector3 }
local HINGES: { [string]: Hinge } = {
	Brow = { at = Vector3.new(-0.3, 3.8, 0), turn = math.rad(20), by = Vector3.new(0, 0.1, 0) },
	Chin = { at = Vector3.new(-0.2, 2.2, 0), turn = math.rad(-20), by = Vector3.new(0, -0.05, 0) },
	Anvil = { at = HEAD, turn = 0, by = Vector3.new(0.3, 0, 0) },
	Nozzle = { at = HEAD, turn = 0, by = Vector3.new(-0.25, 0, 0) },
	FinTop = { at = Vector3.new(-1, 3.5, 0), turn = math.rad(-32), by = Vector3.new(-0.1, 0.05, 0) },
	FinLow = { at = Vector3.new(-1, 2.5, 0), turn = math.rad(32), by = Vector3.new(-0.1, -0.05, 0) },
}

type Shot = { from: number, to: number, might: number }
type State = {
	heat: number, -- how fast the gears run, 0 to 1: every hit adds to it
	at: number, -- when it was last fed
	kick: number, -- 1 at a blow, gone 0.4 s later: plates jump, gears race
	raised: number, -- when the block went up
	jam: number, -- Deadlock's gears stand still until then
	spin: number, -- and turn back this fast after a parry
	reel: number, -- when a blow was caught
	broken: boolean,
	shots: { Shot }, -- when the rocket burns
}
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(char: Model): State
	local state = states[char]
	if not state then
		state = {
			heat = 0,
			at = 0,
			kick = 0,
			raised = -9,
			jam = 0,
			spin = 0,
			reel = -9,
			broken = false,
			shots = {},
		}
		states[char] = state
	end
	return state
end

function Worn.feed(char: Model, amount: number)
	local state = stateOf(char)
	state.heat = math.min(state.heat + amount, 1)
	state.at = os.clock()
end

function Worn.kick(char: Model, amount: number)
	local state = stateOf(char)
	state.kick = math.max(state.kick, amount)
end

-- The rocket burns from `from` to `to` seconds from now.
function Worn.fire(char: Model, from: number, to: number, might: number)
	local now = os.clock()
	table.insert(stateOf(char).shots, { from = now + from, to = now + to, might = might })
end

function Worn.raise(char: Model)
	stateOf(char).raised = os.clock()
end

-- A blow on the block: the gears jam on it, or (a parry) throw it back, or (broken) fly apart.
function Worn.catch(char: Model, kind: string)
	local state, now = stateOf(char), os.clock()
	state.jam = now + (if kind == "parry" then 0.07 else 0.22)
	state.spin = if kind == "parry" then 1 else 0
	state.reel, state.broken = now, kind == "guardBreak"
	if state.broken then
		state.raised = -9
	end
end

local function weldsOf(model: Model): { [string]: { weld: Weld, home: CFrame } }
	local welds = {}
	for _, piece in model:GetChildren() do
		local weld = piece:FindFirstChildOfClass("Weld")
		if weld then
			welds[piece.Name] = { weld = weld, home = weld.C0 }
		end
	end
	return welds
end

-- Moves the machine's parts: `open` 0 folded to 1 unfolded, `turn` radians of the great gear.
local function pose(welds: { [string]: { weld: Weld, home: CFrame } }, open: number, turn: number)
	for name, hinge in HINGES do
		local row = welds[name]
		if row then
			row.weld.C0 = CFrame.new(hinge.at + hinge.by * open)
				* CFrame.Angles(0, 0, hinge.turn * open)
				* CFrame.new(-hinge.at)
				* row.home
		end
	end
	for name, axle in { Gear = AXLE, Pinion = PINION } :: { [string]: Vector3 } do
		local row = welds[name]
		if row then
			local angle = if name == "Gear" then turn else -turn * RATIO
			row.weld.C0 = CFrame.new(axle) * CFrame.Angles(0, 0, angle) * CFrame.new(-axle) * row.home
		end
	end
	local collar = welds.Collar
	if collar then
		collar.weld.C0 = CFrame.Angles(0, turn * 0.5, 0) * collar.home
	end
end

local function jointsOf(char: Model): { [string]: Motor6D }
	local joints = {}
	for _, holder in { "HumanoidRootPart", "Torso" } do
		local part = char:FindFirstChild(holder)
		if part then
			for _, joint in part:GetChildren() do
				if joint:IsA("Motor6D") then
					joints[joint.Name] = joint
				end
			end
		end
	end
	return joints
end

local function armOf(joints: { [string]: Motor6D }): CFrame
	local at = CFrame.identity
	for _, name in { "RootJoint", "Right Shoulder" } do
		local joint = joints[name]
		if joint then
			at = at * joint.C0 * joint.Transform * joint.C1:Inverse()
		end
	end
	return at
end

local function add(joint: Motor6D?, turn: CFrame)
	if joint then
		joint.Transform = AnimSets.toTransform(joint.C0, turn) * joint.Transform
	end
end

-- The body gives way to a blow on the block: a short lean back, or a long stagger when the guard broke.
local function knock(joints: { [string]: Motor6D }, broken: boolean, t: number, first: boolean): boolean
	local seconds = if broken then 1.2 else 0.32
	if t > seconds then
		return false
	end
	local rise, hold = if broken then 0.1 else 0.05, if broken then 0.45 else 0.08
	local hit = Machine.ease(t / rise) * (1 - Machine.ease((t - hold) / (seconds - hold)))
	local much = (if broken then 1 else 0.42) * (if first then 0.4 else 1)
	add(joints.RootJoint, CFrame.new(0, -0.35 * hit * much, 0.3 * hit * much) * CFrame.Angles(0.42 * hit * much, 0, 0))
	add(joints.Neck, CFrame.Angles(-0.25 * hit * much, 0, 0))
	for _, name in { "Right Shoulder", "Left Shoulder" } do
		add(joints[name], CFrame.Angles((if broken then 0.95 else 0.4) * hit * much, 0, 0))
	end
	return true
end

-- Held ------------------------------------------------------------------------------------------------------------------

function Worn.wear(held: Held, model: Model): SoulKit.Worn
	local char, handle = held.char, held.root
	local state = stateOf(char)
	local welds, joints = weldsOf(model), jointsOf(char)
	local jet: Machine.Jet? = nil
	local gauge: MeshPart?, needle: MeshPart? = nil, nil
	local gears: { MeshPart } = {}
	local level, turn, open, burn, guard, mesh, dial = 0, 0, 0, 0, 0, 0, 0
	local worn = {}

	function worn.step(dt: number, goal: number, power: number, at: any?)
		local now = os.clock()
		local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
		if not (root and root:IsA("BasePart") and handle.Parent) then
			return
		end
		local eyes = char == Players.LocalPlayer.Character and ViewAngle.first()
		level += math.clamp(goal - level, -dt / 0.4, dt / 0.3)
		state.kick = math.max(state.kick - dt / 0.4, 0)
		if now - state.at > 5 then
			state.heat = math.max(state.heat - dt * 0.5, 0)
		end
		local charge = math.max(state.heat, power * 0.85)
		local full = power > 0.98

		-- the machine: nobody sees it slow down by itself, a blow makes it race
		turn += dt * (0.7 + 13 * charge ^ 1.5 + 22 * state.kick)
		local wide = math.clamp((if full then 0.85 else charge * 0.12) + state.kick * 0.3, 0, 1.15)
		open += (wide - open) * (1 - math.exp(-dt * (if wide > open then 26 else 8)))
		pose(welds, open + (if full then math.sin(now * 31) * 0.012 else 0), turn)

		local steel: CFrame = if at then at.at else handle.CFrame
		local since = now - state.reel
		if since < 1.3 then
			local was = armOf(joints)
			if knock(joints, state.broken, since, eyes) then
				local base = root.CFrame
				steel = base * armOf(joints) * was:Inverse() * base:Inverse() * steel
			end
		end

		-- the rocket: a pilot flame when it is full, all of it during a blow
		local want = if full then 0.2 + 0.09 * math.noise(now * 6, 3) else 0
		for i = #state.shots, 1, -1 do
			local shot = state.shots[i]
			if now > shot.to then
				table.remove(state.shots, i)
			elseif now > shot.from then
				want = math.max(want, shot.might)
			end
		end
		burn += (want * level - burn) * (1 - math.exp(-dt * (if want > burn then 40 else 13)))
		if not jet then
			jet = Machine.jet(0.95)
		end
		(jet :: Machine.Jet).set(steel * CFrame.new(-0.3 * open, 0, 0) * Worn.NOZZLE, burn * (if eyes then 0.7 else 1))

		-- the gauge floats at the free shoulder; its needle shows the charge
		local joint = joints.RootJoint
		if not gauge then
			gauge, needle = Machine.piece("Gauge", 1.15), Machine.piece("Needle", 1.35)
		end
		if gauge and needle and joint then
			dial += (charge - dial) * (1 - math.exp(-dt * 9))
			local torso = root.CFrame * joint.C0 * joint.Transform * joint.C1:Inverse()
			local place = torso
				* CFrame.new(-1.95, 1.75 + math.sin(now * 1.7) * 0.07, 0.35)
				* CFrame.Angles(math.rad(-8), math.rad(-14), 0)
			local shake = if full then math.noise(now * 19) * 0.16 else 0
			local size = Machine.sizeOf("Gauge") * 1.15 * math.max(level, 0.01)
			gauge.Size, gauge.CFrame = size, place
			needle.Size = Machine.sizeOf("Needle") * 1.35 * math.max(level, 0.01)
			needle.CFrame = place * CFrame.Angles(0, 0, math.rad(125 - 250 * dial) + shake) * CFrame.new(0, 0.12, 0)
			local hidden = if eyes or level < 0.03 then 1 else 0
			gauge.LocalTransparencyModifier, needle.LocalTransparencyModifier = hidden, hidden
		end

		-- Deadlock: two gears lock into each other before the wielder
		local up = now - state.raised
		local holding = level > 0.5 and (up < 0.35 or (char:GetAttribute("Blocking") == true and up < 60))
		guard += math.clamp((if holding then 1 else 0) - guard, -dt / 0.16, dt / 0.14)
		if guard > 0 then
			if #gears == 0 then
				for _ = 1, 2 do
					local gear = Machine.piece("Wheel", 1)
					if gear then
						table.insert(gears, gear)
					end
				end
			end
			state.spin = math.max(state.spin - dt / 0.5, 0)
			local pace = if now < state.jam then 0 elseif state.spin > 0 then -26 * state.spin else 1.1
			mesh += dt * pace
			local size = if eyes then 0.62 else 1.5
			local camera = workspace.CurrentCamera
			local place = if eyes and camera
				then camera.CFrame * CFrame.new(0, -1.02, -2.9) * CFrame.Angles(-0.35, 0, 0)
				else root.CFrame * CFrame.new(0, 0.25, -2.5)
			local shake = if now < state.jam then math.noise(now * 60) * 0.06 else 0
			for i, gear in gears do
				local side = if i == 1 then -1 else 1
				local come = Machine.snap(guard)
				-- each leans back to the wielder's side, so that they read from the front, the back and the side
				gear.Size = Machine.sizeOf("Wheel") * size * math.max(come, 0.02)
				gear.CFrame = place
					* CFrame.new(side * size * (0.93 + (1 - guard) * 0.9), shake * side, 0)
					* CFrame.Angles(0, math.rad(-20) * side, 0)
					* CFrame.Angles(0, 0, side * mesh + (if i == 2 then math.pi / 14 else 0))
				gear.LocalTransparencyModifier = 0
			end
		elseif #gears > 0 then
			for _, gear in gears do
				gear:Destroy()
			end
			table.clear(gears)
		end
	end

	local dropped = false
	function worn.drop()
		if dropped then
			return
		end
		dropped = true
		if jet then
			jet.drop()
		end
		for _, part in { gauge or false, needle or false, table.unpack(gears) } :: { any } do
			if part then
				part:Destroy()
			end
		end
	end
	model.Destroying:Connect(worn.drop)
	return worn
end

-- On the back only the gears turn, slowly.
function Worn.back(model: Model): SoulKit.Worn
	local welds, turn = weldsOf(model), 0
	return {
		step = function(dt: number)
			turn += dt * 0.6
			pose(welds, 0, turn)
		end,
		drop = function() end,
	}
end

-- Draws -----------------------------------------------------------------------------------------------------------------

-- First draw, in seconds: two great gears rise at the wielder's sides, the parts come off them one after another and
-- lock round the shaft, the core lights, the rocket coughs, and it drives the hammer into the ground.
local RISE, FIRST, APART, FLIGHT = 0.08, 0.2, 0.078, 0.27
local PARTS = { "Collar", "Gear", "Pinion", "Core", "Chin", "Brow", "Anvil", "Nozzle", "FinTop", "FinLow" }
Worn.LOCKS = table.create(#PARTS) :: { number }
for i in PARTS do
	Worn.LOCKS[i] = FIRST + APART * (i - 1) + FLIGHT * 0.8
end
Worn.LIT, Worn.LANDED = 1.15, 1.42
local SHOWN = 1.5

function Worn.reveal(held: Held)
	local char, handle = held.char, held.root
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not (root and root:IsA("BasePart")) then
		return
	end
	local hub = Kit.part("Build")
	hub.Size = Vector3.one * 0.1
	hub.CFrame = handle.CFrame
	local copy = WeaponModels.attach(ID, hub, CFrame.identity, Kit.folder())
	if not copy then
		hub:Destroy()
		return
	end
	for _, piece in copy:GetChildren() do
		if piece:IsA("BasePart") and piece.Name ~= "Shaft" then
			piece.Transparency = 1
		end
	end
	local welds = weldsOf(copy)
	local floor = Kit.floor(root.Position)
	local wheels: { MeshPart } = {}
	local size = 2.5
	if floor then
		for side = -1, 1, 2 do
			local wheel = Machine.piece("Wheel", size)
			if wheel then
				table.insert(wheels, wheel)
				wheel.CFrame = CFrame.new(0, -500, 0)
				Machine.fling(floor, 4, 15, 0.45)
				Machine.steam(floor.position + root.CFrame.RightVector * side * 3.4, Vector3.yAxis, 3, 1.1)
			end
		end
	end
	local locked, lit, landed, coughs = 0, false, false, 0
	local jet = Machine.jet(0.95)

	Machine.run(SHOWN, function(_, _, t)
		if not (handle.Parent and root.Parent) then
			return
		end
		local eyes = char == Players.LocalPlayer.Character and ViewAngle.first()
		local camera = workspace.CurrentCamera
		if eyes and camera then -- built before the eye, then it goes into the hand
			local show = camera.CFrame * CFrame.new(0.9, -3.2, -5.2) * CFrame.Angles(-0.25, 0.5, -0.2)
			hub.CFrame = show:Lerp(handle.CFrame, Machine.ease((t - 1) / 0.3))
		else
			hub.CFrame = handle.CFrame
		end
		local form = held.root.Parent and held.root.Parent:FindFirstChild("Form", true)
		if form and form:IsA("BasePart") then
			form.Transparency = 1
		end

		-- the great gears
		for i, wheel in wheels do
			local side = if i == 1 then -1 else 1
			local up = Machine.ease((t - RISE) / 0.3) - Machine.ease((t - 1.05) / 0.4) ^ 2 * 1.2
			local ground = (floor :: Kit.Floor).position.Y - root.Position.Y
			wheel.CFrame = root.CFrame
				* CFrame.new(side * 4.3, ground + size * (-1.05 + 1.45 * up), 0.6)
				* CFrame.Angles(0, math.rad(-24) * side, 0)
				* CFrame.Angles(0, 0, -side * (t * 5 + t * t * 5))
			Machine.clear(wheel)
		end

		-- the parts: each from its great gear, round the shaft in an arc, into its place
		local turn = t * t * 14
		pose(welds, 0, turn)
		for i, name in PARTS do
			local piece = copy:FindFirstChild(name) :: BasePart?
			local row = welds[name]
			if not (piece and row) then
				continue
			end
			local come = math.clamp((t - FIRST - APART * (i - 1)) / FLIGHT, 0, 1)
			local far = 1 - Machine.snap(come)
			piece.Transparency = if come <= 0 then 1 else 0
			local side = if i % 2 == 0 then 1 else -1
			local arc = CFrame.Angles(0, far * 2.6 * side, far * 0.8 * side)
			row.weld.C0 = CFrame.new(HEAD)
				* arc
				* CFrame.new(Vector3.new(side * 3.6, -1.6, 0) * far)
				* arc
				* CFrame.new(-HEAD)
				* row.weld.C0
			if come >= 0.8 and i > locked then
				locked = i
				local at = hub.CFrame * HINGES.Anvil.at
				Machine.star(at, Machine.PALE, 0.7)
				Machine.sparks(
					at,
					hub.CFrame.UpVector * 0.4 + Vector3.new(math.random() - 0.5, 0.3, math.random() - 0.5),
					5,
					0.7
				)
			end
		end

		-- the core lights, the rocket coughs three times and catches
		local nozzle = hub.CFrame * Worn.NOZZLE
		if t > Worn.LIT and not lit then
			lit = true
			Machine.star(hub.CFrame * HEAD, Machine.BLUE, 1.5)
			Kit.flash(hub.CFrame * HEAD, Machine.BLUE, 9)
		end
		local cough = math.floor((t - 0.9) / 0.085)
		if cough > coughs and cough <= 3 then
			coughs = cough
			Machine.steam(nozzle.Position, nozzle.LookVector, 2, 0.8)
		end
		local fire = if t < 0.9
			then 0
			elseif t < Worn.LIT then (if (t - 0.9) % 0.085 < 0.035 then 0.4 else 0.05)
			else 1.2
		jet.set(nozzle, if t > Worn.LANDED then 1.2 * (1 - (t - Worn.LANDED) / 0.08) else fire)

		if t > Worn.LANDED and not landed then
			landed = true
			local head = handle.CFrame * HEAD
			local ground = Kit.floor(head + Vector3.new(0, 2, 0))
			if ground and head.Y - ground.position.Y < 6 then
				Machine.gearCrater(ground, 3.4, 10, 1.8)
				Kit.mark(ground, Kit.T.crack, 9, 2, Color3.fromRGB(60, 44, 30), 0.15)
				Machine.fling(ground, 9, 24, 0.7)
				Machine.scrap(ground.position + Vector3.yAxis, Vector3.yAxis, 5, 0.5, 26)
				Machine.steam(ground.position + Vector3.yAxis * 0.5, root.CFrame.RightVector, 3, 1.2)
				Machine.steam(ground.position + Vector3.yAxis * 0.5, -root.CFrame.RightVector, 3, 1.2)
				Feel.shake(0.6, head, 40)
			end
			Worn.kick(char, 1)
		end
	end, function()
		jet.drop()
		copy:Destroy()
		hub:Destroy()
		for _, wheel in wheels do
			wheel:Destroy()
		end
	end)
end

-- Every later draw: the plates snap shut round it and a valve lets off.
function Worn.draw(held: Held)
	Worn.kick(held.char, 1)
	Worn.fire(held.char, 0.06, 0.2, 0.6)
	task.delay(0.2, function()
		if held.root.Parent then
			local at = held.root.CFrame
			Machine.star(at * HEAD, Machine.PALE, 0.9)
			Machine.sparks(at * HEAD, Vector3.yAxis, 8, 0.7)
		end
	end)
end

return Worn
