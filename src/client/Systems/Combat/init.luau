--!strict
-- Weapon combat, client half (specs: docs/anims/<weapon>.md): poses every character holding a weapon Tool from
-- Shared.WeaponAnims, plays its slashes, sparks and sounds. CharacterAnims calls
-- Combat.pose after its movement pose. The local player's clicks play at once (the same combo rule the server runs);
-- other players' clips start from their `Attack` attribute. The server owns every hit: Combat.Hit brings the sparks.
-- With no Tool in hand a click punches (Combat.Punch tells the server). Bare hands (FistStyle) pose the whole body
-- through Combat.fistPose instead. While the right mouse button (gamepad: L2) is held the weapon blocks.
-- A weapon that is put away turns to light and is gone (nothing hangs on the back); a click has it back at once.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local FeelConfig = require(ReplicatedStorage.Shared.FeelConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Shots = require(ReplicatedStorage.Shared.Shots)
local StormLift = require(ReplicatedStorage.Shared.StormLift)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local MoveAnims = require(ReplicatedStorage.Shared.MoveAnims)
local Pvp = require(ReplicatedStorage.Shared.Pvp)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local CombatHud = require(script.Parent.CombatHud)
local Parkour = require(script.Parent.Parkour)
local Body = require(script.Parent.Parent.AbilityFx.Body)
local Feel = require(script.Parent.Parent.Feel)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local SoulKit = require(script.Parent.Parent.WeaponFx.SoulKit)
local WeaponFx = require(script.Parent.Parent.WeaponFx)
local WeaponPacks = require(script.Parent.Parent.WeaponPacks)

local Back = require(script.Back)
local EyesHold = require(script.EyesHold)
local FistStyle = require(script.FistStyle)
local Look = require(script.Look)
local Voice = require(script.Voice)

local SOUL = "SoulSword" -- its souls, crown and flames are its own
local SAND = "SunSpear" -- and so is the sand of the staff

local Combat = {}

local player = Players.LocalPlayer
local T = Kit.T

local GOLD = Color3.fromRGB(255, 211, 128)
local IVORY = Color3.fromRGB(255, 247, 230)
local HITSTOP_GAP = 0.08 -- seconds: at most one freeze this often
local NECK_COUNTER = 0.7 -- share of the body turn the head undoes, so the eyes stay on the target

local SPARKS: Kit.Spec = {
	texture = T.emberStreak,
	size = { 0.32, 0.22, 0 },
	life = { 0.18, 0.34 },
	speed = { 18, 34 },
	spread = 55,
	drag = 6,
	accel = Vector3.new(0, -12, 0),
	emission = 1,
	brightness = 4,
	tint = GOLD,
	shades = { 0.6, 0, -0.2 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
local STAR: Kit.Spec = {
	texture = T.impactStar,
	size = { 0.4, 2.2, 2.4 },
	life = { 0.07, 0.1 },
	speed = { 0, 0 },
	rot = { 0, 360 },
	emission = 1,
	brightness = 6,
	tint = IVORY,
	alpha = { 0.1, 0.3, 1 },
}

type Trails = { Trail }
-- Something that changed what it follows: `shown` last frame, and the turn that was left then, which fades out: first
-- `yaw` about `up`, then `angle` about `axis`.
type Slip = { shown: CFrame?, axis: Vector3, angle: number, up: Vector3, yaw: number }
-- A whole-body attack (WeaponAnims.Clip.body) that is playing: the newest lies on top of the one it cut short, and both
-- keep moving while they cross over.
type Layer = { name: string, t: number, release: number }
local NO_TRAILS: Trails = {}
type CharState = {
	key: Instance?, -- what it fights with (Weapons.held)
	name: string?,
	clip: WeaponAnims.Clip?,
	t: number,
	freeze: number, -- os.clock() until which the clip clock stands still (hit-stop)
	attack: string?, -- last `Attack` attribute seen
	guard: any, -- last `Guard` attribute seen
	last: WeaponAnims.Row?, -- the pose shown last frame
	from: WeaponAnims.Row?, -- the pose of the clip this one cut short
	look: Look.Look?, -- the model in its hands
	crown: SoulKit.Worn?, -- the soul crown over the head of whoever holds it
	flared: boolean?, -- the aura has shot up for this draw
	seat: CFrame, -- where its handle was last, seen from the character
	eyes: EyesHold.State, -- first person: where it is on the way to its resting hold
	trails: Trails?,
	trailOn: boolean,
	used: number, -- os.clock() of the last fighting: a while later the weapon is put away
	out: number, -- 1 = arms hold the weapon, 0 = arms follow the stride
	stowed: boolean, -- put away: on the back
	backed: number, -- 0..1, how far it is from the hand to the back
	backAxis: Vector3?, -- what it turns about on that way
	dropped: CFrame?, -- Torso space: where it was when its Tool left the hand
	ready: boolean, -- its model is loaded and was drawn
	shown: number, -- 0..1, how far it has formed out of light
	whole: boolean, -- this clip is the blow of the blade full of souls
	step: number?, -- which clip plays, counted as in WeaponAnims.clips (nil: none)
	clipW: number, -- 0..1, how much of the pose is that clip
	turn: CFrame, -- how WeaponGuard turned the weapon in the hand last frame
	ground: { at: Vector3, normal: Vector3 }?, -- the floor under the blade's end, eased
	raised: Layer?, -- the block clip, while the guard is up
	jolt: number, -- 1 when a blow just landed on it, falling to 0
	speed: number, -- how fast this attack plays (Weapons.speed)
	layers: { Layer },
	stance: number, -- 0..1, how far the body stands ready to fight
	still: number, -- seconds into the stance's loop
	body: MoveAnims.Pose?, -- the whole-body pose shown this frame
	bodyW: number, -- 0..1, how much of the pose is that one
	walk: number, -- 0..1, how much the legs walk, faded so a blow on the run does not pop
	source: Layer | string, -- what torso, arms and blade follow: an attack, the "stance" or the plain "hold"
	lead: Layer | string, -- the same, last frame
	leadT: number, -- seconds since that changed
	root: Slip,
	right: Slip,
	reach: CFrame, -- from where the arm is to where it is going, Torso space
	left: Slip,
	blade: Slip, -- in Torso space
}
local function noSlip(): Slip
	return { axis = Vector3.yAxis, angle = 0, up = Vector3.yAxis, yaw = 0 }
end
local states: { [Model]: CharState } = setmetatable({}, { __mode = "k" }) :: any
local stillUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- Combat.freeze

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by key, like the server
local blockHeld, blocking = false, false -- the block key is down; the local player blocks
local stunnedUntil, brokenUntil = 0, 0 -- os.clock() until which being struck stops attacks, a broken guard also blocks
local lastFreeze = -math.huge
local dashing: { dir: Vector3, speed: number, from: number, to: number, yields: boolean? }? = nil

local function comboOf(key: Instance): Weapons.State
	local state = combos[key]
	if not state then
		state = Weapons.newState()
		combos[key] = state
	end
	return state
end

-- The last hit of a combo is heavy, and so is a power (step 0).
local function isHeavy(data: Weapons.Weapon, step: number): boolean
	return step == 0 or data.shake[step] > 0 -- the falling blow and the last hit
end

local function tierScale(): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string]
	return if tier == nil then 1 elseif tier.motes >= 1 then 1 elseif tier.motes > 0 then 0.6 else 0.35
end
Combat.quality = tierScale -- share of the particles this machine gets

local function stateOf(char: Model): CharState
	local s = states[char]
	if not s then
		s = {
			t = 0,
			freeze = 0,
			trailOn = false,
			used = os.clock(),
			out = 1,
			stowed = false,
			backed = 0,
			ready = false,
			shown = 0,
			whole = false,
			clipW = 0,
			turn = CFrame.new(),
			seat = CFrame.new(),
			eyes = EyesHold.new(),
			jolt = 0,
			speed = 1,
			layers = {},
			stance = 0,
			still = 0,
			bodyW = 0,
			walk = 0,
			source = "hold",
			lead = "hold",
			leadT = math.huge,
			root = noSlip(),
			right = noSlip(),
			reach = CFrame.new(),
			left = noSlip(),
			blade = noSlip(),
		}
		states[char] = s
	end
	return s
end

local function trailPair(parent: Instance, a0: Attachment, a1: Attachment, tip: Attachment, scale: number): Trails
	local function trail(from: Attachment, color: Color3, alpha: number, life: number): Trail
		local t = Instance.new("Trail")
		t.Name = "CombatTrail"
		t.Attachment0, t.Attachment1 = from, tip
		t.Color = ColorSequence.new(color)
		t.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, alpha),
			NumberSequenceKeypoint.new(0.4, (alpha + 1) / 2),
			NumberSequenceKeypoint.new(1, 1),
		})
		t.WidthScale = NumberSequence.new(1, 0.15) -- tapers into a thin crescent tail
		t.Lifetime = life * scale
		t.LightEmission = 1
		t.LightInfluence = 0
		t.FaceCamera = true
		t.MinLength = 0.05
		t.Enabled = false
		t.Parent = parent
		return t
	end
	return { trail(a0, GOLD, 0.7, 0.1), trail(a1, IVORY, 0.25, 0.07) }
end

local function attachment(parent: Instance, name: string, at: Vector3): Attachment
	local found = parent:FindFirstChild(name)
	if found and found:IsA("Attachment") then
		return found
	end
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = at
	a.Parent = parent
	return a
end

-- A short pair of native trails on each fist. A weapon's slashes are painted (WeaponFx).
local function makeTrails(char: Model): Trails
	local list: Trails = {}
	for _, armName in { "Right Arm", "Left Arm" } do
		local arm = char:FindFirstChild(armName)
		if arm and arm:IsA("BasePart") then
			local base = attachment(arm, "FistBase", Vector3.new(0, -0.5, 0))
			local mid = attachment(arm, "FistMid", Vector3.new(0, -0.75, 0))
			local tip = attachment(arm, "FistTip", Vector3.new(0, -1, 0))
			for _, t in trailPair(arm, base, mid, tip, 0.7) do
				table.insert(list, t)
			end
		end
	end
	return list
end

-- The look (Shared.WeaponStyles id) of what a character fights with, or nil for bare hands.
local function styleOf(char: Model): string?
	local key = Weapons.held(char)
	local id = key and key:GetAttribute("Style")
	return if type(id) == "string" and WeaponStyles.DATA[id] then id else nil
end

-- The hooks of the weapon in `char`'s hands and what they get; nil when it is no pack or its model is not there yet.
local function packOf(char: Model): (WeaponPacks.Pack?, WeaponPacks.Held?)
	local s = states[char]
	local pack = WeaponPacks.of(s and s.name)
	if not (pack and s and s.look) then
		return nil, nil
	end
	return pack, { char = char, root = s.look.root, left = s.look.left, scale = tierScale() }
end

local function setTrails(s: CharState, on: boolean)
	if on ~= s.trailOn then
		s.trailOn = on
		for _, t in s.trails or NO_TRAILS do
			t.Enabled = on
		end
	end
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Whether the local prediction may strike `target` (the server decides with Combat.Harm): no player in a safe zone.
local function mayHit(char: Model, target: Model): boolean
	if not Players:GetPlayerFromCharacter(target) then
		return true
	end
	return not (Pvp.safe(char:GetPivot().Position) or Pvp.safe(target:GetPivot().Position))
end

-- Is the blade full of souls, so that its next blow is the huge one?
local function isFull(key: Instance, name: string): boolean
	local charge = key:GetAttribute("Charge")
	return type(charge) == "number" and WeaponPowers.full(name, charge)
end

local function playClip(s: CharState, clip: WeaponAnims.Clip, step: number, from: WeaponAnims.Row?)
	s.clip, s.step, s.from, s.t, s.freeze, s.whole, s.speed = clip, step, from, 0, 0, false, 1
	if clip.body then
		table.insert(s.layers, { name = clip.body, t = 0, release = 0 })
	end
end

local function startClip(char: Model, name: string, step: number)
	local set = WeaponAnims.SETS[name]
	local data = Weapons.DATA[name]
	local root = rootOf(char)
	if not data then
		return
	end
	local s = stateOf(char)
	Body.cut(char) -- a swing ends a cast's pose at once
	stillUntil[char] = nil -- and a hold, or its clip would fall behind its hit
	local heavy, volume = isHeavy(data, step), if char == player.Character then 1 else 0.7
	if data.bare then
		local lunge = step == data.hits
		FistStyle.play(char, if lunge then "lunge" else `punch{step}`)
		s.freeze = 0
		if root then
			Kit.play("cloth", root)
			local cue = if heavy then "blade_heavy" else "punch_swing"
			if lunge then
				task.delay(data.hitAt[step] - 0.1, Kit.play, cue, root, { volume = volume }) -- the lunge swings late
			else
				Kit.play(cue, root, { volume = volume })
			end
		end
	elseif set and set.combo[step] then
		local clip = set.combo[step]
		playClip(s, clip, step, if s.clip then s.last else nil) -- cut short: the new clip starts from there
		s.used = os.clock()
		s.whole = step == data.hits and s.key ~= nil and isFull(s.key, name)
		s.speed = Weapons.pace(data, s.whole, Weapons.speed(char, data))
		local id = styleOf(char)
		if id and root then
			local pack, held = packOf(char)
			if pack and held and pack.swing then
				pack.swing(held, step, clip, s.speed, s.whole)
			else
				WeaponFx.swing(char, id, step, clip, tierScale(), s.speed)
			end
			if pack and held and pack.voice and pack.voice.swing then
				pack.voice.swing(held, step, clip, heavy, s.speed)
			else
				Voice.swing(root, id, clip, heavy, volume, s.speed)
			end
		end
	end
end

-- Which of the moments of its blow an attacker is in, and all of them. Only a full blade's stab and the moment it is torn
-- out again count on their own, because they come before the cut; any other blow is in its last one.
local function momentOf(s: CharState?, data: Weapons.Weapon, step: number): (number, { number })
	local moments = Weapons.strokes(data, step)
	local moment = #moments
	if s and s.whole and step == data.hits then
		for i, when in moments do
			if math.abs(s.t - when) < math.abs(s.t - moments[moment]) then
				moment = i
			end
		end
	end
	return moment, moments
end

-- Sparks, sound and (for the local attacker) hit-stop and shake where `target` was struck. `flows`: no hit-stop, because
-- a summon goes on by the clock and a stopped fighter would fall behind it.
local function hitFx(attacker: Model, target: Model, name: string, step: number, flows: boolean?)
	local data = Weapons.DATA[name]
	local aRoot, tRoot = rootOf(attacker), rootOf(target) or target.PrimaryPart -- creatures have only a Root
	if not (data and aRoot) then
		return
	end
	local center = if tRoot then tRoot.Position else target:GetPivot().Position
	local toward = aRoot.Position - center
	if tRoot then
		center = tRoot:GetClosestPointOnSurface(aRoot.Position) -- on a giant, where the blade is and not at its waist
	end
	toward = Vector3.new(toward.X, 0, toward.Z)
	local away = if toward.Magnitude > 1e-3 then -toward.Unit else aRoot.CFrame.LookVector
	local at = center - away * 0.4 + Vector3.new(0, 0.4, 0)
	local s = states[attacker]
	local moment, moments = momentOf(s, data, step)
	local stab = moment < #moments
	local heavy = isHeavy(data, step) and not stab
	local scale = tierScale()
	local id = styleOf(attacker)
	local pack, held = packOf(attacker)
	local own = pack ~= nil and pack.hit ~= nil
	local painted = own or (id ~= nil and WeaponFx.ready(id))
	if pack and held and pack.hit then
		pack.hit(held, target, at, step, stab, heavy)
	elseif id and painted then
		WeaponFx.hit(attacker, id, target, at, step, stab, scale)
	end
	if id then
		if moment == 1 or not stab then
			if pack and pack.voice and pack.voice.hit then
				pack.voice.hit(at, step, heavy, step == data.hits)
			else
				Voice.hit(at, id, heavy, step == data.hits)
			end
		end
		local drains = id == SOUL
		if drains and s and s.look and stab and moment > 1 then
			Feel.shake(0.3, at, 40)
		elseif drains and s and s.look and stab then
			local seconds = (moments[#moments] - moments[1]) / s.speed
			WeaponFx.souls.drain(target, s.look.root, id, scale, seconds)
			Voice.drain(s.look.root, seconds * WeaponFx.souls.HOME)
		elseif drains and s and s.look and s.key and not s.whole then
			local souls, most = s.key:GetAttribute("Charge"), WeaponPowers.DATA[id].burst.every - 1
			WeaponFx.souls.take(id, center, s.look.root, ((tonumber(souls) or 0) + 0.5) / most)
		end
	end
	if not painted then
		Kit.burst(
			SPARKS,
			CFrame.lookAt(at, at + away) * CFrame.Angles(-math.pi / 2, 0, 0),
			GOLD,
			1,
			math.max(1, math.round((if heavy then 20 else 8) * scale))
		)
		local inEyes = target == player.Character and ViewAngle.first() -- struck in first person: it would fill the view
		Kit.burst(STAR, CFrame.new(at), IVORY, (if heavy then 1.3 else 0.8) * (if inEyes then 0.3 else 1), 1)
	end
	if not id then
		Kit.play(if heavy then "heavy_hit" else "punch", at)
		if heavy then
			Kit.play("chime", at)
		end
	end
	if heavy and not painted then
		local floor = Kit.ground(center)
		Kit.shape("ring", {
			cframe = CFrame.new(floor + Vector3.new(0, 0.15, 0)),
			from = Vector3.new(1.5, 0.3, 1.5),
			to = Vector3.new(9, 0.1, 9),
			color = GOLD,
			life = 0.32,
			alpha = { 0.35, 1 },
		})
	end
	if attacker == player.Character and not stab then -- a stopped blade would fall behind its cut
		local stop = data.hitstop[step] or 0
		if data.shots or flows then -- the staff touched nothing
			stop = 0
		end
		local now = os.clock()
		if stop > 0 and now - lastFreeze >= HITSTOP_GAP then
			lastFreeze = now
			stateOf(attacker).freeze = now + stop
			Feel.hitstop(stop, { target })
		end
		local shake = data.shake[step] or 0
		if shake > 0 then
			Feel.shake(shake, at, 60)
		end
	end
end

-- The pose ----------------------------------------------------------------------------------------------------------

export type Rig = {
	root6: Motor6D,
	neck: Motor6D,
	LeftHip: Motor6D,
	RightHip: Motor6D,
	LeftShoulder: Motor6D,
	RightShoulder: Motor6D,
}
export type Info = { move: number, phase: number, special: number, flip: number, dt: number }

local function toTransform(c0: CFrame, pose: CFrame): CFrame
	local r = c0.Rotation
	return r:Inverse() * pose * r
end

local function blend(joint: Motor6D, pose: CFrame, w: number)
	joint.Transform = joint.Transform:Lerp(toTransform(joint.C0, pose), w)
end

-- A limb in Torso space, or the torso in root space, as posed this frame.
local function inTorso(joint: Motor6D): CFrame
	return joint.C0 * joint.Transform * joint.C1:Inverse()
end

-- Putting a weapon away: some seconds after the last blow it goes over the shoulder to the back and stays there, and the
-- arms drop into the stride. A click has it back in the hand at once. Only looks: the server knows nothing of it.
-- `handsBusy` (climbing, swimming, crawling) puts it away at once.
local STAND_WAIT, WALK_WAIT = 6, 3.5 -- seconds armed after the last clip, standing or moving
local FORM = { 0.62, 1.1 } -- seconds into the summon at which the sword begins to form in the hand and is done
-- when the hand is over the shoulder (seconds into `away`), and how long the weapon takes to the back and off it
local BACK = { wait = 0.34, go = 0.26, leave = 0.12 }

-- The weapon `id` comes off the back.
local function comesOff(char: Model, id: string, root: BasePart)
	local pack, held = packOf(char)
	if id == SOUL then
		WeaponFx.souls.draw(char, id, root, tierScale())
	elseif id == SAND then
		WeaponFx.sand.draw(char, root)
	elseif pack and held and pack.draw then
		pack.draw(held)
	end
	if pack and pack.voice and pack.voice.stow then
		pack.voice.stow(root, false)
	else
		Voice.stow(root, id, false)
	end
end

local function stow(
	s: CharState,
	set: WeaponAnims.Set,
	char: Model,
	moving: boolean,
	handsBusy: boolean,
	casting: boolean,
	dt: number
)
	local now = os.clock()
	local leaving = s.clip ~= nil and s.clip == set.away
	if (s.clip and not leaving) or casting then
		s.used = now
	end
	local away = handsBusy or now - s.used > (if moving then WALK_WAIT else STAND_WAIT)
	local look, id = s.look, s.name :: string
	if s.ready and look and away ~= s.stowed then
		if not away then
			s.stowed = false
			if leaving then
				s.clip, s.step = nil, nil
			end
			comesOff(char, id, look.root)
		elseif s.clip == nil or handsBusy then
			s.stowed = true
			s.clip, s.step = nil, nil
			if not handsBusy then
				playClip(s, set.away :: WeaponAnims.Clip, #set.combo + 3)
			end
		end
	end
	local arrived = s.backed >= 1
	if not s.stowed then
		s.backed = math.max(s.backed - dt / BACK.leave, 0)
	elseif s.clip == nil or s.t > BACK.wait then
		s.backed = math.min(s.backed + dt / BACK.go, 1)
	end
	if s.backed >= 1 and not arrived and look then
		Voice.stow(look.root, id, true)
	end
	s.out = math.clamp(s.out + (if s.stowed and s.clip == nil then -dt / 0.4 else dt / 0.07), 0, 1)
	if s.clip == set.summon then
		s.shown = math.clamp((s.t - FORM[1]) / (FORM[2] - FORM[1]), 0, 1)
	else
		s.shown = math.clamp(s.shown + (if s.ready then dt / 0.12 else -dt / 0.25), 0, 1)
	end
end

-- What a weapon and its hands must stay out of, but for the arms (Torso space).
local function blocksOf(rig: Rig): { WeaponGuard.Block }
	local blocks = WeaponGuard.body()
	blocks[2].cf = inTorso(rig.neck)
	table.insert(blocks, WeaponGuard.leg(inTorso(rig.LeftHip)))
	table.insert(blocks, WeaponGuard.leg(inTorso(rig.RightHip)))
	return blocks
end

-- A weapon seated at `seat` (Torso space) and all six limbs, where they will be drawn this frame. Their CFrames still tell
-- of the last one, and in a fast swing a ribbon would be half a stud inside an arm.
local ARM = Vector3.new(0.5, 1, 0.5)
local function poseOf(rig: Rig, root: BasePart, seat: CFrame): SoulKit.Pose
	local torso = root.CFrame * inTorso(rig.root6)
	local body = blocksOf(rig)
	for _, shoulder in { rig.RightShoulder, rig.LeftShoulder } do
		table.insert(body, { cf = inTorso(shoulder), half = ARM })
	end
	for _, block in body do
		block.cf = torso * block.cf
	end
	return { at = torso * seat, body = body }
end

-- How far a character's arms are free of a weapon it put away (CharacterAnims gives them the stride then).
function Combat.free(char: Model): number
	local s = states[char]
	return if s and s.clip == nil then 1 - s.out else 0
end

-- For other systems: the whole pose of a character stands still for `seconds`, at most the longest hit-stop, while its
-- body moves on. CharacterAnims reads `frozen` and holds every pose clock, so it works without a weapon or a blow too.
function Combat.freeze(char: Model, seconds: number)
	local ends = os.clock() + math.min(seconds, FeelConfig.TIERS.large.hitstop)
	stillUntil[char] = math.max(stillUntil[char] or 0, ends)
end
function Combat.frozen(char: Model): boolean
	return os.clock() < (stillUntil[char] or 0)
end

-- For other systems: whether a hit may stop its attacker, by the rules of the hit-stop in `hitFx`: no stab, no shot, no
-- extra hit of a passive (it has no hit-stop) and no blow that raises a summon.
function Combat.stops(attacker: Model, name: string, step: number): boolean
	local data, s = Weapons.DATA[name], states[attacker]
	if not data or data.shots or not data.hitstop[step] then
		return false
	elseif data.bare then
		return true
	elseif not s or s.step ~= step or (data.summons and s.whole) then -- a summon strikes on after its blow is over
		return false
	end
	local moment, moments = momentOf(s, data, step)
	return moment == #moments
end

-- The sand of a Sun Spear in the hand: "calm", or "full" when the next hit is the Sandstorm.
function Combat.sand(char: Model): string?
	local s = states[char]
	if not (s and s.name == SAND and s.key and s.key.Parent == char and s.ready) or s.stowed then
		return nil
	end
	return if isFull(s.key, SAND) then "full" else "calm"
end

-- The sword leaves the hand; the one on the back (Back.step) starts where it was held.
local function putDown(s: CharState)
	s.dropped = if s.look and s.ready and s.backed < 1 then s.seat else nil -- already on the back: it stays there
	Look.drop(s.look)
	s.look = nil
	if s.crown then
		s.crown.drop()
		s.crown = nil
	end
end

-- The state of a character fighting with `key` (Weapons.held), weapon `name`: a new one gets its trails, and a new `Attack` value starts its clip
-- for other players (the local player starts its own at the click).
local function track(char: Model, key: Instance, name: string): CharState
	local s = stateOf(char)
	if s.key ~= key then
		for _, t in s.trails or NO_TRAILS do
			t:Destroy()
		end
		putDown(s)
		s.key, s.name, s.clip, s.step, s.last = key, name, nil, nil, nil
		s.trails, s.trailOn = if key == char then makeTrails(char) else nil, false
		s.used, s.out, s.stowed, s.ready, s.shown = os.clock(), 1, false, false, 0
		s.whole, s.turn, s.ground, s.backed = false, CFrame.new(), nil, 0
		s.stance, s.bodyW, s.body, s.source, s.lead, s.leadT = 0, 0, nil, "hold", "hold", math.huge
		table.clear(s.layers)
		s.raised = nil
		local set = WeaponAnims.SETS[name]
		if set and key:IsA("Tool") then
			s.crown = if name == SOUL then SoulKit.crown(char, tierScale()) else nil
			s.look = Look.wear(key, name, tierScale(), function(first)
				local look, root = s.look, rootOf(char)
				if s.key ~= key or not (look and root) then
					return
				end
				s.ready = true
				if s.clip then
					return -- already fighting: it just forms
				end
				if first then
					playClip(s, set.summon :: WeaponAnims.Clip, #set.combo + 1)
					if name == SOUL then
						WeaponFx.souls.reveal(char, name, look.root, tierScale())
						Voice.reveal(root)
					elseif name == SAND then
						WeaponFx.sand.reveal(char, name, look.root)
					end
					local pack, held = packOf(char)
					if pack and held and pack.reveal then
						pack.reveal(held)
					end
					if pack and held and pack.voice and pack.voice.reveal then
						pack.voice.reveal(held)
					end
				else
					s.backed, s.shown = 1, 1 -- it comes off the back
					playClip(s, set.draw :: WeaponAnims.Clip, #set.combo + 2)
					comesOff(char, name, look.root)
				end
			end)
		end
		local handle = key:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.Massless = true -- the grip turns locally each frame; keep it out of the body's balance
		end
		s.guard, s.raised, s.jolt = char:GetAttribute("Guard"), nil, 0
		if FistStyle.on(char) then
			FistStyle.clear(char)
		end
	end
	if key ~= char then
		WeaponFx.prepare(name)
	end
	local attack = char:GetAttribute("Attack")
	if type(attack) == "string" and attack ~= s.attack then
		s.attack = attack
		local weapon, stepText = string.match(attack, "^(%a+)|(%d+)|")
		if char ~= player.Character and weapon == name and stepText then
			startClip(char, name, tonumber(stepText) :: number)
		end
	end
	return s
end

-- Is this character's guard up?
local function guarding(char: Model): boolean
	return if char == player.Character then blocking else char:GetAttribute("Blocking") == true
end

-- An enemy struck this character: the clip or effect and the sound, and for the local player how long it holds them.
local function onGuard(char: Model, s: CharState)
	local guard = char:GetAttribute("Guard")
	if type(guard) ~= "string" or guard == s.guard then
		return
	end
	s.guard = guard
	local root, kind = rootOf(char), string.match(guard, "^%a+")
	if not (root and kind) then
		return
	end
	local bare, mine = FistStyle.on(char), char == player.Character
	if bare then
		FistStyle.play(char, if kind == "hurt" then `hurt{math.random(2)}` else kind)
		Kit.play(if kind == "blockHit" then "block_hit" elseif kind == "guardBreak" then "heavy_hit" else "punch", root)
	elseif kind == "hurt" then
		Kit.play("punch", root)
	elseif s.name then
		s.jolt = 1
		local pack, held = packOf(char)
		if pack and held and pack.block then
			pack.block(held, kind, mine)
		else
			WeaponFx.block.hit(s.name, char, root, kind, tierScale())
		end
	end
	if mine then
		local now = os.clock()
		if kind == "hurt" and bare then
			stunnedUntil = math.max(stunnedUntil, now + Weapons.GUARD.stun)
		elseif kind == "guardBreak" then
			brokenUntil = now + Weapons.GUARD.broken
			stunnedUntil = brokenUntil
		end
	end
end

-- Bare hands: lays the punches, block and hurt clips over CharacterAnims' whole-body pose. Any other weapon: `pose` as is.
function Combat.fistPose(char: Model, pose: MoveAnims.Pose, weight: number, dt: number): MoveAnims.Pose
	if not FistStyle.on(char) then
		return pose
	end
	local s = track(char, char, Weapons.DEFAULT)
	onGuard(char, s)
	local out, trail = FistStyle.pose(char, pose, guarding(char), os.clock() < s.freeze, weight, dt)
	setTrails(s, trail == true)
	return out
end

local function ease(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Seconds of a whole-body attack: it takes over from the one before, and settles into the stance.
local BODY_IN, BODY_OUT, BODY_RELEASE = 0.12, 0.3, 0.2
-- The block clip goes up, waits here (seconds into it) with a slow breath while the guard is held, then comes down.
local GUARD_HOLD, GUARD_BREATH = 0.34, 0.03
local JOLT = 9 -- degrees a blow on the guard tips the fighter back over the feet, for 0.22 s
local WALK_FADE = 0.15 -- seconds between walking legs and the clip's own

-- Torso, arms and blade follow one thing at a time (CharState.source), never a mix: half a turn apart, a mix flips sides
-- between frames. What is left at the change fades out instead, over these seconds.
local SLIP_BLOW, SLIP_REST = 0.16, 0.25
-- Closer than this to the next pose, a blade never goes the long way round: a whole turn in SLIP_BLOW is a snap.
local SLIP_NEAR = math.pi / 2
-- On its way out of the body a blade may turn this much a second more than its motion does, and this much in all.
local OUT_MORE, OUT_MOST = math.rad(45) * 60, math.rad(100) * 60

local function slipped(slip: Slip, k: number): CFrame
	return CFrame.fromAxisAngle(slip.axis, slip.angle * k) * CFrame.fromAxisAngle(slip.up, slip.yaw * k)
end

-- `clear` (a blade): the straight way may lead through the floor or the body. `up` is the way out of the floor.
local function follow(s: CharState, slip: Slip, want: CFrame, up: Vector3?, clear: ((CFrame) -> boolean)?): CFrame
	local shown = slip.shown
	if s.leadT == 0 and shown then
		local to = want.Rotation
		slip.yaw = 0
		slip.axis, slip.angle = (shown.Rotation * to:Inverse()):ToAxisAngle()
		if up and clear then
			local ways = { table.clone(slip) }
			-- round the body at the height it has, not down through the floor
			local a, b = to.UpVector, shown.UpVector
			a, b = a - up * a:Dot(up), b - up * b:Dot(up)
			if a.Magnitude > 0.1 and b.Magnitude > 0.1 then
				local yaw = a:Angle(b, up)
				local axis, angle = (shown.Rotation * (CFrame.fromAxisAngle(up, yaw) * to):Inverse()):ToAxisAngle()
				table.insert(ways, { axis = axis, angle = angle, up = up, yaw = yaw })
				if math.abs(yaw) > SLIP_NEAR then
					local round = yaw - math.sign(yaw) * 2 * math.pi
					table.insert(ways, { axis = axis, angle = angle, up = up, yaw = round })
				end
			end
			if math.abs(slip.angle) > SLIP_NEAR then
				local far = table.clone(slip)
				far.angle -= math.sign(far.angle) * 2 * math.pi
				table.insert(ways, far)
			end
			local least = math.huge
			for _, way in ways do
				-- a long way round the back in a quarter of a second looks like a snap: every radian counts as one more touch
				local hits = math.abs(way.angle) + math.abs(way.yaw)
				for i = 1, 7 do
					hits += if clear(slipped(way, i / 8) * to) then 0 else 1
				end
				if hits < least then
					least = hits
					slip.axis, slip.angle, slip.up, slip.yaw = way.axis, way.angle, way.up, way.yaw
				end
			end
		end
	end
	local over = if type(s.lead) == "string" then SLIP_REST else SLIP_BLOW
	if s.leadT < over then
		want = CFrame.new(want.Position) * slipped(slip, 1 - ease(s.leadT / over)) * want.Rotation
	end
	slip.shown = want
	return want
end

-- A whole-body blow is under way: until the next click may cut it short.
local function striking(s: CharState): boolean
	return s.clip ~= nil and s.clip.body ~= nil and s.t < (s.clip.gap or 0)
end

-- The player holds a move key.
local function walking(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
end

-- A weapon with real sword animation: lays its stance and attacks over CharacterAnims' whole-body pose. `stand` (0..1) is
-- how firmly the feet are on the ground, `move` (0..1) how much the body walks. The arms wait for Combat.pose. Any
-- other weapon: `pose` as is.
function Combat.bodyPose(
	char: Model,
	pose: MoveAnims.Pose,
	stand: number,
	move: number,
	weight: number,
	dt: number
): MoveAnims.Pose
	local s = states[char]
	local set = if s and s.name then WeaponAnims.SETS[s.name] else nil
	if not (s and set and set.stance and s.key and s.key.Parent == char) then
		return pose
	end
	s.still += dt
	-- The blow's own step forward is not walking: the legs stay with the clip.
	if char == player.Character then
		if not walking(char) then
			move = 0
		end
	elseif striking(s) then
		move = s.walk -- ponytail: whether another player's keys are down is not known; their legs keep what they did
	end
	s.walk += math.clamp(move - s.walk, -dt / WALK_FADE, dt / WALK_FADE)
	move = s.walk
	stand *= 1 - move
	local moving = move > 0.3
	local calm = s.clip == nil or s.clip.body ~= nil -- drawing and putting away pose the arms on their own
	s.stance = math.clamp(s.stance + (if calm then dt else -dt) / 0.25, 0, 1)
	local body, total = MoveAnims.sample(set.stance, s.still), ease(s.stance) * stand
	local step = if os.clock() < s.freeze then 0 else dt * s.speed
	local up = calm and set.block ~= nil and guarding(char)
	if not up then
		s.raised = nil
	elseif not s.raised then
		local guard: Layer = { name = set.block :: string, t = 0, release = 0 }
		s.raised = guard
		table.insert(s.layers, guard)
		local root = rootOf(char)
		if root then
			local pack, held = packOf(char)
			if pack and held and pack.raise then
				pack.raise(held)
			elseif s.name then
				WeaponFx.block.raise(s.name, char, root)
			end
			if pack and held and pack.voice and pack.voice.raise then
				pack.voice.raise(held)
			end
		end
	end
	local source: Layer | string = "stance"
	local covered = 0 -- the newest layer that hides everything under it
	for i, layer in s.layers do
		local newest = i == #s.layers
		local length = MoveAnims.length(layer.name)
		layer.t += step
		if layer == s.raised then
			layer.t = math.min(layer.t, GUARD_HOLD + GUARD_BREATH * math.sin(2.4 * s.still))
		end
		-- walking off after the blow, or putting the weapon away, ends it early
		local clip = s.clip
		local free = newest
			and moving
			and layer ~= s.raised
			and not (clip and clip.body == layer.name and layer.t < (clip.gap or 0))
		if free or not calm or layer.release > 0 then
			layer.release += dt / BODY_RELEASE
		end
		if layer.t >= length or layer.release >= 1 then
			layer.release = math.max(layer.release, 1)
			if newest and clip and clip.body == layer.name then
				s.clip, s.step, s.whole = nil, nil, false
			end
			covered, source = i, "stance"
			continue
		end
		local w = ease(layer.t / BODY_IN) * ease((length - layer.t) / BODY_OUT) * (1 - ease(layer.release))
		source = if layer.t < BODY_IN or w > 0.5 then layer else "stance"
		if layer.t >= BODY_IN then
			covered = math.max(covered, i - 1)
		end
		local both = 1 - (1 - total) * (1 - w)
		if both > 0 then
			body, total = MoveAnims.mix(body, MoveAnims.sample(layer.name, layer.t), w / both), both
		end
	end
	for _ = 1, covered do
		table.remove(s.layers, 1)
	end
	local shown = s.out * weight
	local w = total * shown
	s.bodyW, s.source = w, if shown > 0.5 and (source ~= "stance" or total > 0.5) then source else "hold"
	s.body = if type(source) == "string"
		then MoveAnims.sample(set.stance, s.still)
		else MoveAnims.sample(source.name, source.t)
	local out = MoveAnims.mix(pose, {
		Root = body.Root,
		Head = if pose.Head then body.Head else CFrame.new():Lerp(body.Head :: CFrame, w),
	}, w)
	s.leadT = if s.source ~= s.lead then 0 else s.leadT + dt * s.speed
	s.lead = s.source
	-- On the run the legs carry the body: its height is theirs, and they keep their own way however the torso turns.
	local stride = pose.Root :: CFrame
	local root = (out.Root :: CFrame):Lerp(stride, move)
	local facing = if s.lead ~= "hold" and s.body then s.body.Root :: CFrame else out.Root :: CFrame
	out.Root = follow(s, s.root, CFrame.new(root.Position) * facing.Rotation)
	s.jolt = math.max(s.jolt - dt / 0.22, 0)
	if s.jolt > 0 then
		local tip = CFrame.Angles(math.rad(JOLT * ease(s.jolt)), 0, 0)
		out.Root = CFrame.new(0, -3, 0) * tip * CFrame.new(0, 3, 0) * (out.Root :: CFrame)
	end
	local level = CFrame.new():Lerp((out.Root :: CFrame).Rotation:Inverse() * stride.Rotation, move * w)
	out.LeftHip, out.RightHip = level * (pose.LeftHip :: CFrame), level * (pose.RightHip :: CFrame)
	return MoveAnims.mix(out, { LeftHip = body.LeftHip, RightHip = body.RightHip }, math.min(w, stand))
end

-- Called by CharacterAnims for every character, after its movement pose, before the climb or swim pose.
function Combat.pose(char: Model, rig: Rig, info: Info)
	if FistStyle.on(char) then
		return -- fistPose did it
	end
	local s = states[char]
	local tool = char:FindFirstChildOfClass("Tool")
	local name = if tool then tool:GetAttribute("Weapon") else nil
	local set = if type(name) == "string" then WeaponAnims.SETS[name] else nil
	if not (tool and set and type(name) == "string") then
		if s then
			setTrails(s, false)
			putDown(s)
			s.key, s.clip, s.step = nil, nil, nil
			s.stance, s.bodyW, s.body, s.source, s.lead = 0, 0, nil, "hold", "hold"
			s.leadT = math.huge
			s.root.shown, s.right.shown, s.left.shown, s.blade.shown = nil, nil, nil, nil
			table.clear(s.layers)
			s.raised = nil
		end
		return
	end
	s = track(char, tool, name)
	local clip = s.clip
	local clipW = 0
	local row = WeaponAnims.holdRow(set.hold, info.move, info.phase)
	if clip then
		if os.clock() >= s.freeze then
			s.t += info.dt * s.speed
		end
		local len = WeaponAnims.length(clip)
		if s.t >= len then
			s.clip, s.step, s.whole = nil, nil, false
		else
			clipW = WeaponAnims.clipWeight(clip, s.t)
			if not clip.body then -- a whole-body clip is laid over the arms below; this row stays the plain hold under it
				local now = WeaponAnims.sample(clip.keys, s.t)
				local windup = clip.windup or 0
				if s.from and s.t < windup then
					clipW = 1
					now = WeaponAnims.takeOver(s.from, now, s.t / windup)
				end
				row = WeaponAnims.over(row, now, clipW)
			end
		end
	end
	onGuard(char, s)
	if s.raised then
		s.used = os.clock()
	end
	s.last, s.clipW = row, clipW
	stow(s, set, char, info.move > 0.3, info.special > 0.5, Body.phaseOf(char) ~= nil, info.dt)
	local armW = (1 - info.special) * (1 - info.flip) * s.out
	if armW <= 0 then
		return
	end
	local w = armW * (1 - s.bodyW) -- a whole-body clip has already turned the body and moved the legs
	-- Body turn about the hips; the legs and most of the head stay where they were.
	local still = 1 - info.move
	local stance = row[11] * still * w
	local body = WeaponAnims.body(row[8] * w, row[9] * w, row[10] * w)
	local torso = CFrame.new(0, -WeaponAnims.stanceDrop(stance), 0) * body
	-- spins, leaps and flips turn the whole body, legs too
	local whole = if w >= 1 then WeaponAnims.whole(row) else CFrame.new()
	rig.root6.Transform = rig.root6.Transform * toTransform(rig.root6.C1, whole * torso)
	for _, side in { -1, 1 } do
		local hip = if side < 0 then rig.LeftHip else rig.RightHip
		local split = CFrame.Angles(math.rad(-side * stance / 2), 0, 0) -- left foot forward for + stance
		hip.Transform = toTransform(hip.C0, WeaponAnims.hipCounter(side, body))
			* toTransform(hip.C0, split)
			* hip.Transform
	end
	local back = body.Rotation:Inverse()
	local headBack = CFrame.new():Lerp(back, NECK_COUNTER)
	rig.neck.Transform = toTransform(rig.neck.C0, headBack) * rig.neck.Transform
	-- The arms. A hand never reaches into the body.
	local blocks = blocksOf(rig)
	local function arm(side: number, pitch: number, out: number, roll: number): CFrame
		local pose = WeaponAnims.arm(side, pitch, out, roll)
		return WeaponGuard.arm(Vector3.new(side, 0.5, 0), WeaponAnims.hand(side, pose), blocks) * pose
	end
	blend(rig.RightShoulder, arm(1, row[1], row[2], row[3]), armW)
	local leftW = if not set.hold.leftFree then 1 elseif clip and clip.body then 0 else clipW
	if leftW > 0 then
		blend(rig.LeftShoulder, arm(-1, row[5], row[6], row[7]), armW * leftW)
	end
	if s.lead ~= "hold" and s.body then
		blend(rig.RightShoulder, s.body.RightShoulder :: CFrame, 1)
		blend(rig.LeftShoulder, s.body.LeftShoulder :: CFrame, 1)
	end
	local going = inTorso(rig.RightShoulder).Rotation
	rig.RightShoulder.Transform = follow(s, s.right, rig.RightShoulder.Transform)
	s.reach = going * inTorso(rig.RightShoulder).Rotation:Inverse()
	rig.LeftShoulder.Transform = follow(s, s.left, rig.LeftShoulder.Transform)
end

-- The floor under the end of a blade, in Torso space. Walls and high ledges do not count.
local function floorUnder(s: CharState, torso: CFrame, feet: number, tip: Vector3, dt: number): WeaponGuard.Floor?
	local hit = Kit.floor(Vector3.new(tip.X, math.max(torso.Y, feet + 2), tip.Z))
	if not hit then
		s.ground = nil
		return nil
	end
	local at, normal = hit.position, hit.normal
	if normal.Y < 0.7 or at.Y > feet + 1.5 then
		at, normal = Vector3.new(at.X, math.min(at.Y, feet), at.Z), Vector3.yAxis
	end
	local was = s.ground
	if was then -- a stair or an edge does not kick the blade
		local k = 1 - math.exp(-25 * dt)
		at = Vector3.new(at.X, was.at.Y + (at.Y - was.at.Y) * k, at.Z)
		normal = was.normal:Lerp(normal, k).Unit
	end
	s.ground = { at = at, normal = normal }
	return { normal = torso:VectorToObjectSpace(normal), at = normal:Dot(at - torso.Position) }
end

local TURN_RATE = 9 -- radians a second

-- The weapon that waits on the back while its Tool is in the Backpack (others' Backpacks only the server knows).
local function wearBack(char: Model, rig: Rig, s: CharState?, dt: number)
	local mine, id = char == player.Character, nil :: any
	local held = s and s.key
	if s and held and held:IsA("Tool") and s.look then
		id = if not s.ready and s.name and Back.on(char, s.name) then s.name else nil -- it leaves the back when the one in the hand can be seen
	elseif mine then
		local bag = player:FindFirstChildOfClass("Backpack")
		for _, tool in if bag then bag:GetChildren() else {} do
			id = id or tool:GetAttribute("Weapon")
		end
	else
		id = char:GetAttribute("BackWeapon")
	end
	local from = s and s.dropped
	if s then
		s.dropped = nil
	end
	local worn = if type(id) == "string" and WeaponAnims.SETS[id] then id else nil
	local root = rootOf(char)
	if not root then
		return
	end
	local put = Back.step(
		char,
		worn,
		function()
			return blocksOf(rig)
		end,
		dt,
		mine and ViewAngle.first(),
		from,
		function(seat)
			return poseOf(rig, root, seat)
		end
	)
	if put then
		local pack = WeaponPacks.of(worn)
		if pack and pack.voice and pack.voice.stow then
			task.delay(0.12, pack.voice.stow, root, true)
		else
			task.delay(0.12, Voice.stow, root, worn, true)
		end
	end
end

-- Puts the weapon in the hand after CharacterAnims has posed the arms for good. It turns as much as it must to stay out
-- of its owner and the floor (Shared.WeaponGuard).
function Combat.place(char: Model, rig: Rig, info: Info)
	local s = states[char]
	wearBack(char, rig, s, info.dt)
	local tool = s and s.key
	local name = s and s.name
	local set = if name then WeaponAnims.SETS[name] else nil
	local root = rootOf(char)
	local row = s and s.last
	if not (tool and tool:IsA("Tool") and name and set and root and row) or FistStyle.on(char) then
		return
	end
	local near = char == player.Character and ViewAngle.first()
	local function show(pose: SoulKit.Pose?)
		if not s.look then
			return
		end
		-- on the back the hilt would stand beside the eyes
		Look.show(s.look, tool, info.dt, if near and s.backed > 0.5 then 0 else s.shown, near, s.backed > 0.5, pose)
		if s.crown then
			local drawn = s.ready and not s.stowed and s.shown > 0.5
			if drawn and not s.flared then
				SoulKit.flare(char, tierScale(), near)
			end
			s.flared = drawn
			s.crown.step(info.dt, if drawn and not near then 1 else 0, Look.power(s.look))
		end
	end
	local arm = char:FindFirstChild("Right Arm")
	local grip = arm and arm:FindFirstChild("RightGrip")
	if not (grip and grip:IsA("Weld")) then
		show()
		return
	end
	local torso = root.CFrame * inTorso(rig.root6)
	local castWrist, cast = Body.wrist(char) -- an ability done with the weapon turns it its own way
	local w = (1 - info.special) * (1 - info.flip) * s.out * (1 - cast)
	local points = WeaponGuard.points(name)
	local rightArm = inTorso(rig.RightShoulder)
	local at = rightArm * WeaponAnims.grip(set.wrist or row[4])
	local lead, changed = s.lead ~= "hold", s.leadT == 0
	if lead and s.body and s.body.Grip then
		at = rightArm * CFrame.new(0, -1, 0) * s.body.Grip.Rotation
	end
	if cast > 0 then
		at = at:Lerp(rightArm * WeaponAnims.grip(castWrist), cast)
	end
	local free = not lead or cast > 0 -- whole-body clips are cleared ahead (scripts/retarget.py); all else is kept clear here
	local slide = CFrame.new(0, WeaponGuard.slide(name, set, at.Position, at.UpVector), 0)
	local floor: WeaponGuard.Floor? = nil
	local moved = 0 -- radians the motion itself turned the blade in this frame
	if points then
		local blocks = blocksOf(rig)
		table.insert(blocks, WeaponGuard.sleeve(rightArm))
		table.insert(blocks, WeaponGuard.sleeve(inTorso(rig.LeftShoulder)))
		local plan =
			WeaponGuard.planned(name, 1, info.move, if s.clip and not s.clip.body then s.step else nil, s.t, s.clipW)
		local rest = CFrame.new():Lerp(plan, if lead then 0 else w) * CFrame.new():Lerp(s.reach, 1 - cast) * at.Rotation -- a goal that swings with the arm would lead the blade through the floor
		local tip = torso * (at.Position + rest.UpVector * (set.length or 4))
		floor = floorUnder(s, torso, root.Position.Y - 3, tip, info.dt)
		local from = if changed then CFrame.new() else s.turn
		local turn = CFrame.new()
		if free then
			turn = WeaponGuard.turn(CFrame.new(at.Position) * rest, points, blocks, floor, from, info.dt, slide.Y)
		end
		if not changed and cast <= 0 and (s.clip == nil or s.clip.body or s.clip == set.away) then -- between blows a weapon never snaps
			local _, by = (from:Inverse() * turn):ToAxisAngle()
			turn = from:Lerp(turn, math.min(TURN_RATE * info.dt / math.max(math.abs(by), 1e-3), 1))
		end
		s.turn = turn
		local before = s.blade.shown
		local aim = follow(s, s.blade, turn * rest, if floor then floor.normal else Vector3.yAxis, function(way)
			return WeaponGuard.clear(CFrame.new(at.Position) * way * CFrame.new(0, slide.Y, 0), points, blocks, floor)
		end)
		if floor then -- all of the above is for looks; the ground is not
			aim = WeaponGuard.lift(CFrame.new(at.Position) * aim, points, floor, slide.Y) * aim
		end
		s.blade.shown = aim
		moved = if before then before.UpVector:Angle(aim.UpVector) else math.pi
		at = CFrame.new(at.Position) * aim
	end
	local hand = at.Position
	at *= slide
	if s.backed > 0 then
		at, s.backAxis = Back.between(at, Back.at(char, name, blocksOf(rig), info.dt), s.backed, s.backAxis)
	else
		s.backAxis = nil
	end
	local solid = WeaponGuard.solid(name)
	if solid then
		local blocks = blocksOf(rig)
		table.insert(blocks, WeaponGuard.sleeve(rightArm))
		table.insert(blocks, WeaponGuard.sleeve(inTorso(rig.LeftShoulder)))
		if floor and s.backed <= 0 then
			table.insert(blocks, WeaponGuard.ground(floor))
		end
		if s.backed > 0 then
			at = WeaponGuard.out(at, solid, blocks)
		else
			local most = math.min(moved + OUT_MORE * info.dt, OUT_MOST * info.dt)
			at = WeaponGuard.steady(s.seat, at, solid, blocks, hand, most)
		end
	end
	s.seat = at
	local pack = WeaponPacks.of(name)
	if near and pack and pack.rest then
		local idle = s.clip == nil and s.raised == nil and s.backed <= 0 and cast <= 0 and s.ready
		local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		at = EyesHold.step(s.eyes, name, pack.rest, at, torso, idle, pace, root.Position.Y - 3, info.dt)
	else
		s.eyes.up, s.eyes.left, s.eyes.last = false, 0, at
	end
	grip.C0 = rightArm:Inverse() * at
	if s.look and s.look.left then
		Look.second(s.look, inTorso(rig.LeftShoulder), set.leftWrist or 0, at, s.backed)
	end
	show(poseOf(rig, root, at))
end

-- Local player: clicks, blocking, the HUD ---------------------------------------------------------------------------

local function flatLook(): Vector3
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

local function face(root: BasePart, dir: Vector3)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
end

local function heldWeapon(): (Instance?, string?)
	local char = player.Character
	if char then
		return Weapons.held(char)
	end
	return nil, nil
end

local function stunned(): boolean
	local char = player.Character
	return char ~= nil and char:GetAttribute("Stunned") ~= nil
end

-- Blocking, stunned, just struck or holding an ability (Systems/Abilities): no attack starts (the server checks the same).
local function heldBack(): boolean
	return blocking or stunned() or os.clock() < stunnedUntil or player:GetAttribute("HandsFull") ~= nil
end

-- Bare hands are always up, so they rest under the title screen and while something else moves the body (surfing,
-- ragdoll, a seat).
local function handsFree(humanoid: Humanoid): boolean
	return humanoid.Health > 0
		and not humanoid.PlatformStand
		and not humanoid.Sit
		and player:GetAttribute("IntroDone") == true
end

-- Blocks while the key is held and no blow is still running; tells the server when that changes. Another weapon in hand
-- starts the block again, as on the server.
local blockKey: Instance? = nil
local function stepBlock()
	local on = false
	if blockHeld then
		local char = player.Character
		local key, name = heldWeapon()
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local data = if name then Weapons.DATA[name] else nil
		local now = os.clock()
		on = key ~= nil
			and data ~= nil
			and humanoid ~= nil
			and handsFree(humanoid)
			and now >= brokenUntil
			and not stunned()
			and not player:GetAttribute("HandsFull")
			and Weapons.busy(comboOf(key), data, now, Weapons.speed(char :: Model, data)) <= 0
			and (not blocking or key == blockKey)
		blockKey = key
	end
	if on ~= blocking then
		blocking = on
		Net.fireServer("Combat.Block", on)
	end
end

-- Local-only hit check at the hit time: sparks and hit-stop at once. The server decides the damage on its own.
local function predictHit(char: Model, name: string, step: number)
	local data = Weapons.DATA[name]
	local root = rootOf(char)
	if not (data and root) then
		return
	end
	local s = states[char]
	local calls = data.summons == true and s ~= nil and s.whole -- its last cut raises the summon
	local size, z = Weapons.box(data, step)
	for _, target in Weapons.inBox(char, root.CFrame * CFrame.new(0, 0, -z), size, true) do
		if mayHit(char, target) then
			hitFx(char, target, name, step, calls)
		end
	end
end

-- What the pointer (screen centre without a mouse) is on: a foe near it, else the point behind it.
local function aimPoint(char: Model, range: number): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local at = if UserInputService.MouseEnabled then UserInputService:GetMouseLocation() else camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char, camera }
	params.RespectCanCollide = true
	local far = range + (camera.CFrame.Position - char:GetPivot().Position).Magnitude
	local hit = workspace:Raycast(ray.Origin, ray.Direction * far, params)
	local foes = {}
	for _, foe in CollectionService:GetTagged("Enemy") do
		local humanoid = foe:FindFirstChildOfClass("Humanoid")
		local body = if foe:IsA("Model") then rootOf(foe) or foe.PrimaryPart else nil
		if humanoid and humanoid.Health > 0 and body then
			table.insert(foes, body.Position)
		end
	end
	local reach = if hit then hit.Distance + 6 else far -- not one behind the wall
	return Shots.pick(ray.Origin, ray.Direction, foes, reach)
		or (if hit then hit.Position else ray.Origin + ray.Direction * far)
end

local function wayTo(char: Model, root: BasePart, range: number): Vector3
	local point = aimPoint(char, range)
	local way = if point then point - root.Position else Vector3.zero
	return if way.Magnitude > 1 then way.Unit else flatLook()
end

-- The summon of a full blade of `name` with its middle at `at`: everyone near is caught, by the same rules as on the
-- server (Systems/Combat). The local fighter sees their hits here, the others get `Combat.Hit`.
local function storm(char: Model, name: string, step: number, at: Vector3)
	local rules = WeaponPowers.DATA[name] and WeaponPowers.DATA[name].burst.storm
	if not rules then
		return
	end
	local size = Vector3.new(rules.radius * 2, rules.radius * 1.4, rules.radius * 2)
	local caught = {}
	for _, target in Weapons.inBox(char, CFrame.new(at), size, true) do
		if not target:HasTag(CivilianConfig.TAG) then
			table.insert(caught, target)
		end
	end
	StormLift.order(caught, at)
	local pack, held = packOf(char)
	if not WeaponPacks.of(name) then
		WeaponFx.sand.storm(char, name, at, caught)
	else
		local ground = WeaponFx.sand.carryAll(at, caught, rules)
		if pack and held and pack.storm then
			pack.storm(held, ground, caught)
		end
	end
	if char ~= player.Character then
		return
	end
	local function strike(beat: boolean)
		for _, target in caught do
			if target.Parent and mayHit(char, target) then
				hitFx(char, target, name, step, beat)
			end
		end
	end
	for _, when in rules.beats or {} :: { number } do
		task.delay(when, strike, true)
	end
	task.delay(rules.delay, function()
		local near = Vector3.new(rules.blast * 2, size.Y, rules.blast * 2)
		for _, target in Weapons.inBox(char, CFrame.new(at), near, true) do
			if not target:HasTag(CivilianConfig.TAG) and not table.find(caught, target) then
				table.insert(caught, target)
			end
		end
		strike(false)
	end)
end

-- Draws the shot of hit `step`; the server flies its own. The local player's sparks come at once where it ends, the
-- others' with Combat.Hit.
local function throw(char: Model, name: string, step: number, way: Vector3, full: boolean)
	local data, root, s = Weapons.DATA[name], rootOf(char), states[char]
	local shot = data and data.shots and data.shots[step]
	if not (shot and root) then
		return
	end
	local from = root.Position
	local pack, held = packOf(char)
	local bolt
	if pack and held and pack.throw then
		local hand = held.left or held.root
		local head = hand.CFrame * CFrame.new(pack.head or Vector3.new(0, WeaponStyles.DATA[name].reach, 0))
		bolt = pack.throw(held, head, way, shot, step, full)
	else
		local staff = if s and s.look then s.look.root else nil
		local head = if staff then staff.CFrame * WeaponFx.bolt.HEAD else from + way * 2
		bolt = WeaponFx.bolt.throw(name, head, from, way, shot)
	end
	Shots.fly(char, shot, way, true, {
		moved = bolt.move,
		done = function(at, targets, met)
			bolt.stop(at, met)
			if full and WeaponPowers.DATA[name].burst.storm then
				storm(char, name, step, at)
			elseif char == player.Character then
				for _, target in targets do
					if mayHit(char, target) then
						hitFx(char, target, name, step)
					end
				end
			end
		end,
	})
end

local TALL = 26 -- studs: reaches the trunk of the 64 stud golem

-- How far a blow may carry the body, up to `far`, before it stands `gap` studs from what is in front: nose to nose with
-- a foe the blade passes behind it, and in first person the foe fills the screen.
local function roomAhead(char: Model, far: number, gap: number): number
	local root = rootOf(char)
	if not root then
		return far
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true -- not the glow of a slash or a trigger
	local way = flatLook()
	local hit = workspace:Spherecast(root.Position, 1, way * (far + gap), params)
	local free = if hit then math.max(hit.Distance - gap, 0) else far
	-- The creatures' hidden bodies do not collide, so the cast goes through them. The box is tall because a giant has
	-- nothing between its legs: only its trunk, high above, is in the way.
	local deep = free + gap
	local middle = root.Position + way * (deep / 2) + Vector3.new(0, TALL / 2 - 1, 0)
	for _, foe in Weapons.inBox(char, CFrame.lookAlong(middle, way), Vector3.new(2, TALL, deep), true) do
		local body = foe.PrimaryPart or foe:FindFirstChildWhichIsA("BasePart")
		local ahead = if body then (body:GetClosestPointOnSurface(root.Position) - root.Position):Dot(way) else -1
		if ahead >= 0 then -- who already stands behind its feet may walk out
			free = math.min(free, math.max(ahead - gap, 0))
		end
	end
	return free
end

local AIM_LEAD = 0.06
local queued = false
local LUNGE_TIME = 0.2 -- seconds before its hit that the bare-hand lunge moves the body

-- One click with `expected`: the clicked Tool, or the character itself for bare hands.
local function attack(expected: Instance)
	local char = player.Character
	local key, name = heldWeapon()
	local root = char and rootOf(char)
	if not (char and root and key and name) or key ~= expected then
		return
	end
	local data = Weapons.DATA[name]
	if heldBack() then
		return
	end
	local speed = Weapons.speed(char, data)
	local step = Weapons.next(comboOf(key), data, os.clock(), 0, isFull(key, name), speed)
	if not step then
		-- a click just too early strikes as soon as it may
		local left = Weapons.busy(comboOf(key), data, os.clock(), speed)
		if key ~= char and left < Weapons.EARLY and not queued then
			queued = true
			task.delay(left + 0.01, function()
				queued = false
				attack(expected)
			end)
		end
		return
	end
	local way = if data.shots then wayTo(char, root, data.shots[step].range) else flatLook()
	local flat = Vector3.new(way.X, 0, way.Z)
	face(root, if flat.Magnitude > 0.05 then flat.Unit else flatLook())
	if key == char then
		Net.fireServer("Combat.Punch") -- a Tool's click reaches the server by itself
	end
	startClip(char, name, step)
	local drawn = states[char]
	local whole = drawn ~= nil and drawn.whole
	speed = Weapons.pace(data, whole, speed)
	local strokes = Weapons.strokes(data, step, speed)
	for _, at in strokes do
		if data.shots then
			-- the aim is taken a little before the shot leaves, so that the server has it in time
			task.delay(math.max(at - AIM_LEAD, 0), function()
				if player.Character ~= char or heldWeapon() ~= key or stunned() then
					return
				end
				local now = wayTo(char, root, data.shots[step].range)
				Net.fireServer("Combat.Aim", now)
				task.wait(math.min(at, AIM_LEAD))
				throw(char, name, step, now, whole)
			end)
			continue
		end
		task.delay(at, function()
			if player.Character == char and heldWeapon() == key then
				predictHit(char, name, step)
			end
		end)
	end
	-- the blow carries the body along while the blade moves
	local set = WeaponAnims.SETS[name]
	local clip = set and set.combo[step]
	local carry = if data.shots
		then 0 -- who throws stays where they are
		elseif clip then clip.step or 0
		elseif step == data.hits then data.lunge or 0
		else 0
	if carry > 0 then
		carry = math.min(carry, roomAhead(char, carry, (set and set.length or 4) * 0.7))
	end
	local body = char:FindFirstChildOfClass("Humanoid")
	if body and body:GetAttribute("SpeedShare") == 0 then
		carry = 0 -- rooted: the blow stays, the step does not
	end
	if carry ~= 0 and not (clip and clip.body and walking(char)) then -- who runs carries the blow along
		local from = strokes[1] - LUNGE_TIME
		if clip then
			from = if clip.body and clip.trail then clip.trail[1] / speed * 0.5 else (clip.windup or 0) * 0.6 / speed
		end
		local to = math.max(strokes[1], from + 0.12)
		local now = os.clock()
		dashing = {
			dir = flatLook(),
			speed = carry / (to - from),
			from = now + from,
			to = now + to,
			yields = clip ~= nil and clip.body ~= nil,
		}
	end
end

-- A click on the world with empty hands.
local function punch()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if char and humanoid and handsFree(humanoid) then
		attack(char)
	end
end

-- A drawn weapon counts the hits to its full blow on the attack slot.
local function refreshCharge()
	local tool, name = heldWeapon()
	local power = if name then WeaponPowers.DATA[name] else nil
	local text = if tool and power then `{tool:GetAttribute("Charge") or 0}/{power.burst.every - 1}` else nil
	CombatHud.setCount("Attack", text)
end

-- A blow that carries the body moves it itself, the same way Movement's dash does (velocity set every frame).
local function stepDash()
	local dash = dashing
	if not dash then
		return
	end
	local now = os.clock()
	local char = player.Character
	local root = char and rootOf(char)
	if dash.yields and char and walking(char) then
		dashing = nil -- the move keys take over
		return
	end
	if now > dash.to or not root then
		if root then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * 0.25, v.Y, v.Z * 0.25)
		end
		dashing = nil
		return
	end
	if now >= dash.from then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dash.dir.X * dash.speed, math.min(v.Y, 0), dash.dir.Z * dash.speed)
		face(root, dash.dir)
	end
end

-- Striking on the run: the body faces where the camera looks, as the blow does, and the legs run any way they like.
-- In first person also while standing and until the weapon is back at rest: AutoRotate overshoots there while a heavy
-- weapon still moves, and the body and the hands swing from side to side.
local SETTLE = 2 -- seconds after a clip
local settled = 0
local aiming = false -- we switched AutoRotate off
local function aim()
	local char = player.Character
	local s = if char then states[char] else nil
	local humanoid, root = char and char:FindFirstChildOfClass("Humanoid"), char and rootOf(char)
	if not (char and humanoid and root) then
		aiming = false
		return
	end
	if s and s.clip then
		settled = os.clock() + SETTLE
	end
	local still = ViewAngle.first() and os.clock() < settled and not Parkour.state() and not humanoid.Sit
	local on = s ~= nil and (still or striking(s) and walking(char)) and not char:GetAttribute("Planted")
	if on and (aiming or humanoid.AutoRotate) then -- else the shift lock turns it already
		aiming = true
		humanoid.AutoRotate = false
		face(root, flatLook())
	elseif aiming then
		aiming = false
		humanoid.AutoRotate = true
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Combat"
	local function action(name: string, codes: { Enum.KeyCode }): InputAction
		local act = Instance.new("InputAction")
		act.Name = name
		act.Type = Enum.InputActionType.Bool
		for _, code in codes do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = act
		end
		act.Parent = context
		return act
	end
	local block = action("Block", { Enum.KeyCode.ButtonL2 })
	block.Pressed:Connect(function()
		blockHeld = not player:GetAttribute("HandsFull")
	end)
	block.Released:Connect(function()
		blockHeld = false
	end)
	-- The gamepad triggers are actions, so a panel that sinks them keeps them; mouse and touch need the "was it on the
	-- interface" flag, which only UserInputService gives.
	action("Punch", { Enum.KeyCode.ButtonR2 }).Pressed:Connect(punch)
	UserInputService.InputBegan:Connect(function(input, onInterface)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not onInterface then
			punch()
		elseif
			input.UserInputType == Enum.UserInputType.MouseButton2
			and not onInterface
			and not player:GetAttribute("HandsFull")
		then
			blockHeld = true -- only listened to, so dragging still turns the camera
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			blockHeld = false
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(_position, onInterface)
		if not onInterface then
			punch()
		end
	end)
	context.Parent = ReplicatedStorage -- same home as Movement's context
end

local function watchCharacter(char: Model)
	blocking, stunnedUntil, brokenUntil = false, 0, 0
	local function hook(child: Instance)
		if child:IsA("Tool") and type(child:GetAttribute("Weapon")) == "string" then
			child.Activated:Connect(function()
				attack(child)
			end)
			child:GetAttributeChangedSignal("Charge"):Connect(refreshCharge)
		end
	end
	char.ChildAdded:Connect(function(child)
		hook(child)
		if child:IsA("Tool") then
			refreshCharge()
		end
	end)
	char.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(refreshCharge)
		end
	end)
	for _, child in char:GetChildren() do
		hook(child)
	end
	refreshCharge()
end

function Combat.start()
	makeInput()
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	local RunService = game:GetService("RunService")
	RunService.PreSimulation:Connect(stepDash)
	RunService.PreSimulation:Connect(aim)
	RunService.PreSimulation:Connect(stepBlock)
	Net.onClient("Combat.Shot", function(thrower: Instance, name: string, step: number, way: Vector3, full: boolean)
		if thrower and thrower:IsA("Model") and thrower ~= player.Character then
			throw(thrower, name, step, way, full)
		end
	end)
	Net.onClient("Combat.Storm", function(attacker: Instance, name: string, at: Vector3)
		local data = Weapons.DATA[name]
		if attacker and attacker:IsA("Model") and data and data.hits then
			storm(attacker, name, data.hits, at)
		end
	end)
	Net.onClient("Combat.Hit", function(attacker: Instance, target: Instance, name: string, step: number)
		if not (attacker and target and attacker:IsA("Model") and target:IsA("Model")) then
			return
		end
		local data = Weapons.DATA[name]
		-- the local player's own clicks already showed their sparks at the hit time
		local predicted = attacker == player.Character and step > 0
		if data and not predicted then
			hitFx(attacker, target, name, step)
		end
	end)
end

return Combat
