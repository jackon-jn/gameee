--!strict
-- How a body casts: plays an ability's `move` (Shared.Abilities) over whatever the character does. A light layer: legs
-- keep their stride, a held weapon stays in the hand, and a swing, dodge or new cast takes over at once.
-- Players: CharacterAnims calls `pose` for each character. Others (rivals, practice dummies): posed here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

type Rig = {
	root6: Motor6D,
	neck: Motor6D,
	LeftHip: Motor6D,
	RightHip: Motor6D,
	LeftShoulder: Motor6D,
	RightShoulder: Motor6D,
}
type Cast = {
	name: string,
	phase: string?, -- one of Casting's clips; nil: the ability's own move
	keys: { WeaponAnims.Row },
	stop: number, -- where a held cast waits
	t: number,
	w: number, -- how much of the body it has
	held: number, -- seconds it may still wait at `hold`
	over: boolean, -- something took over: fades out quickly
	from: WeaponAnims.Row?, -- the pose of the cast it cut short
	last: WeaponAnims.Row?,
}

local FADE_IN, FADE_OUT, CUT = 0.07, 0.16, 0.08 -- seconds
local NECK_COUNTER = 0.6 -- share of the body turn the head takes back
local Body = {}
local casts: { [Model]: Cast } = {}
local rigs: { [Model]: Rig } = {}

local function begin(char: Model, name: string, phase: string?, keys: { WeaponAnims.Row }, stop: number, held: number)
	local before = casts[char]
	casts[char] = {
		name = name,
		phase = phase,
		keys = keys,
		stop = stop,
		t = 0,
		w = if before then before.w else 0,
		held = held,
		over = false,
		from = if before and before.w > 0.1 then before.last else nil,
		last = nil,
	}
end

-- One of the shared body moves (Casting), done with the weapon in hand. `held`: seconds it may wait at its `hold`.
function Body.phase(char: Model, name: string, phase: string, held: number?)
	local clip = Casting.clip(select(2, Weapons.held(char)), phase)
	if clip then
		begin(char, name, phase, clip.keys, clip.hold or clip.hit, held or 0)
	end
end

-- Starts an ability's body move. `held`: it waits until Body.release. An ability that stays in hand is taken out, one
-- that is placed is raised; every other has its own move.
function Body.play(char: Model, name: string, held: boolean?)
	local ability = Abilities.BY_NAME[name]
	if not ability then
		return
	end
	local move = ability.move
	if move.ready then
		Body.phase(char, name, if move.channel then "low" else "draw", move.ready)
	else
		local wait = if held then (move.charge or 0) + (move.channel or 0) + 1.6 else 0
		if move.place then
			Body.phase(char, name, "raise", wait)
		else
			begin(char, name, nil, move.keys, move.hold or move.hit, wait)
		end
	end
end

-- The key came up (or the ability ended): the rest of the move plays.
function Body.release(char: Model, name: string?)
	local cast = casts[char]
	if cast and (name == nil or cast.name == name) then
		cast.held = 0
	end
end

-- Something else needs the body now (a swing, a dash).
function Body.cut(char: Model)
	local cast = casts[char]
	if cast then
		cast.over = true
	end
end

function Body.casting(char: Model): string?
	local cast = casts[char]
	return if cast and not cast.over then cast.name else nil
end

function Body.phaseOf(char: Model): string?
	local cast = casts[char]
	return if cast and not cast.over then cast.phase else nil
end

-- How far the cast bends the right wrist, in degrees, and how much of the body it has (0: nothing plays).
function Body.wrist(char: Model): (number, number)
	local cast = casts[char]
	if cast and cast.last and cast.phase then
		return cast.last[4], cast.w
	end
	return 0, 0
end

local function toTransform(c0: CFrame, pose: CFrame): CFrame
	local r = c0.Rotation
	return r:Inverse() * pose * r
end

-- Steps the clip; nil when nothing is playing.
local function advance(char: Model, dt: number): (WeaponAnims.Row?, number)
	local cast = casts[char]
	if not cast then
		return nil, 0
	end
	local keys = cast.keys
	local length = keys[#keys][1]
	local stop = cast.stop
	if cast.held > 0 and cast.t + dt >= stop then
		cast.held -= dt
		cast.t = stop
	else
		cast.t += dt
	end
	if cast.over then
		cast.w -= dt / CUT
	elseif cast.t > length - FADE_OUT then
		cast.w = math.min(cast.w, (length - cast.t) / FADE_OUT)
	else
		cast.w = math.min(1, cast.w + dt / FADE_IN)
	end
	if cast.w <= 0 or not char.Parent then
		casts[char] = nil
		return nil, 0
	end
	local row = WeaponAnims.sample(keys, cast.t)
	if cast.held > 0 and cast.t >= stop then -- a held pose breathes
		local breath = math.sin(os.clock() * 9)
		row[1] += breath * 1.5
		row[5] -= breath * 1.5
		row[8] += breath * 0.8
	end
	if cast.from and cast.t < 0.1 then
		row = WeaponAnims.takeOver(cast.from, row, cast.t / 0.1)
	end
	cast.last = row
	local w = cast.w
	return row, w * w * (3 - 2 * w)
end

-- Lays the cast over the pose the body has this frame. `share`: how free the body is (0 while climbing or swimming).
function Body.pose(char: Model, rig: Rig, share: number, moving: number, dt: number)
	local row, w = advance(char, dt)
	w *= share
	if not row or w <= 0 then
		return
	end
	local stance = row[11] * (1 - moving * 0.8) * w
	local body = WeaponAnims.body(row[8] * w, row[9] * w, row[10] * w)
	local torso = CFrame.new(0, -WeaponAnims.stanceDrop(stance), 0) * body
	local whole = WeaponAnims.whole(row)
	if w < 1 then -- a finished spin does not unwind
		local eased = table.clone(row)
		eased[12] = WeaponAnims.wrap(row[12]) * w
		eased[13] = row[13] * w
		eased[14] = WeaponAnims.wrap(row[14]) * w
		whole = WeaponAnims.whole(eased)
	end
	local r1 = rig.root6.C1.Rotation
	rig.root6.Transform = rig.root6.Transform * (r1:Inverse() * (whole * torso) * r1)
	for _, side in { -1, 1 } do
		local hip = if side < 0 then rig.LeftHip else rig.RightHip
		local split = CFrame.Angles(math.rad(-side * stance / 2), 0, 0)
		hip.Transform = toTransform(hip.C0, WeaponAnims.hipCounter(side, body))
			* toTransform(hip.C0, split)
			* hip.Transform
	end
	local headBack = CFrame.new():Lerp(body.Rotation:Inverse(), NECK_COUNTER)
	rig.neck.Transform = toTransform(rig.neck.C0, headBack) * rig.neck.Transform
	local right = toTransform(rig.RightShoulder.C0, WeaponAnims.arm(1, row[1], row[2], row[3]))
	local left = toTransform(rig.LeftShoulder.C0, WeaponAnims.arm(-1, row[5], row[6], row[7]))
	rig.RightShoulder.Transform = rig.RightShoulder.Transform:Lerp(right, w)
	rig.LeftShoulder.Transform = rig.LeftShoulder.Transform:Lerp(left, w)
end

local function rigOf(char: Model): Rig?
	local known = rigs[char]
	if known and known.root6.Parent then
		return known
	end
	local root, torso = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Torso")
	if not (root and torso) then
		return nil
	end
	local found = {
		root6 = root:FindFirstChild("RootJoint"),
		neck = torso:FindFirstChild("Neck"),
		LeftHip = torso:FindFirstChild("Left Hip"),
		RightHip = torso:FindFirstChild("Right Hip"),
		LeftShoulder = torso:FindFirstChild("Left Shoulder"),
		RightShoulder = torso:FindFirstChild("Right Shoulder"),
	}
	for _, name in { "root6", "neck", "LeftHip", "RightHip", "LeftShoulder", "RightShoulder" } do
		local joint = found[name]
		if not (joint and joint:IsA("Motor6D")) then
			return nil
		end
	end
	rigs[char] = found :: any
	return found :: any
end

function Body.start()
	RunService.PreSimulation:Connect(function(dt)
		for char in casts do
			if not Players:GetPlayerFromCharacter(char) then
				local rig = rigOf(char)
				if rig then
					for _, joint in rig :: any do
						joint.Transform = CFrame.new() -- no Animator writes these bodies
					end
					Body.pose(char, rig, 1, 0, dt)
				else
					casts[char] = nil
				end
			end
		end
		for char in rigs do
			if not char.Parent then
				rigs[char] = nil
			end
		end
	end)
end

return Body
