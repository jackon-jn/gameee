--!strict
-- Weapon combat, client half (specs: docs/anims/<weapon>.md): poses every character holding a weapon Tool from
-- Shared.WeaponAnims, plays its light trails, sparks and sounds, and sends the E skill. CharacterAnims calls
-- Combat.pose after its movement pose. The local player's clicks play at once (the same combo rule the server runs);
-- other players' clips start from their `Attack` attribute. The server owns every hit: Combat.Hit brings the sparks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local CombatHud = require(script.Parent.CombatHud)
local Feel = require(script.Parent.Parent.Feel)
local Kit = require(script.Parent.Parent.FireballFx.Kit)

local Combat = {}

local player = Players.LocalPlayer
local T = Kit.T

local GOLD = Color3.fromRGB(255, 211, 128)
local IVORY = Color3.fromRGB(255, 247, 230)
local HITSTOP_GAP = 0.08 -- seconds: at most one freeze this often
local NECK_COUNTER = 0.7 -- share of the body turn the head undoes, so the eyes stay on the target
local HIT_PLAYERS = false

-- Sound roles (Kit SOUNDS) per weapon family.
local SFX: { [string]: { swing: string, heavy: string, hit: string } } = {
	blade = { swing = "blade_swing", heavy = "blade_heavy", hit = "blade_hit" },
	staff = { swing = "blade_swing", heavy = "blade_heavy", hit = "blade_hit" },
	book = { swing = "page", heavy = "page", hit = "blade_hit" },
	fist = { swing = "punch_swing", heavy = "blade_heavy", hit = "punch" },
}
local FAMILY: { [string]: string } =
	{ Sword = "blade", Spear = "blade", Greatsword = "blade", Staff = "staff", Book = "book", Fists = "fist" }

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

type Trails = { glow: Trail, core: Trail }
type CharState = {
	tool: Tool?,
	name: string?,
	clip: WeaponAnims.Clip?,
	t: number,
	freeze: number, -- os.clock() until which the clip clock stands still (hit-stop)
	attack: string?, -- last `Attack` attribute seen
	trails: Trails?,
	trailOn: boolean,
}
local states: { [Model]: CharState } = setmetatable({}, { __mode = "k" }) :: any

local combo = Weapons.newState()
local lastFreeze = -math.huge
local skillReady: { [string]: number } = {}
local dashing: { dir: Vector3, speed: number, from: number, to: number }? = nil

local function tierScale(): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string]
	return if tier == nil then 1 elseif tier.motes >= 1 then 1 elseif tier.motes > 0 then 0.6 else 0.35
end

local function stateOf(char: Model): CharState
	local s = states[char]
	if not s then
		s = { t = 0, freeze = 0, trailOn = false }
		states[char] = s
	end
	return s
end

-- Two native trails per blade: a soft gold glow from guard to tip and a thin ivory core near the tip.
local function makeTrails(tool: Tool): Trails?
	local handle = tool:FindFirstChild("Handle")
	local base = handle and handle:FindFirstChild("Base")
	local tipIn = handle and handle:FindFirstChild("TipIn")
	local tip = handle and handle:FindFirstChild("Tip")
	if
		not (
			handle
			and base
			and tipIn
			and tip
			and base:IsA("Attachment")
			and tipIn:IsA("Attachment")
			and tip:IsA("Attachment")
		)
	then
		return nil
	end
	local function trail(a0: Attachment, color: Color3, alpha: number, life: number): Trail
		local t = Instance.new("Trail")
		t.Name = "CombatTrail"
		t.Attachment0, t.Attachment1 = a0, tip
		t.Color = ColorSequence.new(color)
		t.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, alpha),
			NumberSequenceKeypoint.new(0.4, (alpha + 1) / 2),
			NumberSequenceKeypoint.new(1, 1),
		})
		t.WidthScale = NumberSequence.new(1, 0.15) -- tapers into a thin crescent tail
		t.Lifetime = life
		t.LightEmission = 1
		t.LightInfluence = 0
		t.FaceCamera = true
		t.MinLength = 0.05
		t.Enabled = false
		t.Parent = handle
		return t
	end
	return { glow = trail(base, GOLD, 0.7, 0.1), core = trail(tipIn, IVORY, 0.25, 0.07) }
end

local function setTrails(s: CharState, on: boolean)
	if s.trails and on ~= s.trailOn then
		s.trails.glow.Enabled = on
		s.trails.core.Enabled = on
	end
	s.trailOn = on
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function startClip(char: Model, name: string, step: number)
	local set = WeaponAnims.SETS[name]
	if not set then
		return
	end
	local s = stateOf(char)
	s.clip = if step == 0 then set.skill else set.combo[step]
	s.t = 0
	s.freeze = 0
	local root = rootOf(char)
	local data = Weapons.DATA[name]
	local sfx = SFX[FAMILY[name] or "blade"]
	if root and data then
		local heavy = step == 0 or step == data.hits
		Kit.play("cloth", root)
		Kit.play(if heavy then sfx.heavy else sfx.swing, root, { volume = if char == player.Character then 1 else 0.7 })
	end
end

-- Sparks, sound and (for the local attacker) hit-stop and shake where `target` was struck.
local function hitFx(attacker: Model, target: Model, name: string, step: number)
	local data = Weapons.DATA[name]
	local aRoot, tRoot = rootOf(attacker), rootOf(target)
	if not (data and aRoot) then
		return
	end
	local center = if tRoot then tRoot.Position else target:GetPivot().Position
	local toward = aRoot.Position - center
	toward = Vector3.new(toward.X, 0, toward.Z)
	local away = if toward.Magnitude > 1e-3 then -toward.Unit else aRoot.CFrame.LookVector
	local at = center - away * 0.9 + Vector3.new(0, 0.4, 0)
	local heavy = step == 0 or step == data.hits
	local scale = tierScale()
	Kit.burst(
		SPARKS,
		CFrame.lookAt(at, at + away) * CFrame.Angles(-math.pi / 2, 0, 0),
		GOLD,
		1,
		math.max(1, math.round((if heavy then 20 else 8) * scale))
	)
	Kit.burst(STAR, CFrame.new(at), IVORY, if heavy then 1.3 else 0.8, 1)
	local sfx = SFX[FAMILY[name] or "blade"]
	Kit.play(if heavy then "heavy_hit" else sfx.hit, at)
	if heavy then
		Kit.play("chime", at)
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
	if attacker == player.Character then
		local stop = if step == 0 then data.skill.hitstop else data.hitstop[step] or 0
		local now = os.clock()
		if stop > 0 and now - lastFreeze >= HITSTOP_GAP then
			lastFreeze = now
			stateOf(attacker).freeze = now + stop
			Feel.hitstop(stop, { target })
		end
		local shake = if step == 0 then data.skill.shake else data.shake[step] or 0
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

-- Called by CharacterAnims for every character, after its movement pose, before the climb or swim pose.
function Combat.pose(char: Model, rig: Rig, info: Info)
	local s = states[char]
	local tool = char:FindFirstChildOfClass("Tool")
	local name = if tool then tool:GetAttribute("Weapon") else nil
	local set = if type(name) == "string" then WeaponAnims.SETS[name] else nil
	if not (tool and set and type(name) == "string") then
		if s then
			setTrails(s, false)
			s.tool, s.clip = nil, nil
		end
		return
	end
	s = stateOf(char)
	if s.tool ~= tool then
		s.tool, s.name, s.clip, s.trailOn = tool, name, nil, false
		s.trails = makeTrails(tool)
		local handle = tool:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.Massless = true -- the grip turns locally each frame; keep it out of the body's balance
		end
	end
	-- Other players: a new `Attack` value starts its clip here (the local player starts its own at the click).
	local attack = char:GetAttribute("Attack")
	if type(attack) == "string" and attack ~= s.attack then
		s.attack = attack
		local weapon, stepText = string.match(attack, "^(%a+)|(%d+)|")
		if char ~= player.Character and weapon == name and stepText then
			startClip(char, name, tonumber(stepText) :: number)
		end
	end
	local clip = s.clip
	local clipW = 0
	local row = WeaponAnims.holdRow(set.hold, info.move, info.phase)
	if clip then
		if os.clock() >= s.freeze then
			s.t += info.dt
		end
		local len = WeaponAnims.length(clip)
		if s.t >= len then
			s.clip = nil
			setTrails(s, false)
		else
			clipW = WeaponAnims.clipWeight(clip, s.t)
			row = WeaponAnims.lerpRow(row, WeaponAnims.sample(clip.keys, s.t), clipW)
			local window = clip.trail
			setTrails(s, window ~= nil and s.t >= window[1] and s.t <= window[2])
		end
	end
	local w = (1 - info.special) * (1 - info.flip)
	if w <= 0 then
		setTrails(s, false)
		return
	end
	-- Right arm and the wrist (the grip weld turns; R6 has no wrist joint).
	local armPose = WeaponAnims.arm(1, row[1], row[2], row[3])
	blend(rig.RightShoulder, armPose, w)
	local arm = char:FindFirstChild("Right Arm")
	local grip = arm and arm:FindFirstChild("RightGrip")
	if grip and grip:IsA("Weld") then
		grip.C0 = WeaponAnims.grip(row[4])
	end
	-- Left arm: on the shaft for two-handed weapons, else the clip's counter-swing over the stride.
	if set.hold.twoHand then
		local hand = WeaponAnims.hand(1, armPose)
		local target = hand + WeaponAnims.blade(armPose, row[4]) * set.hold.twoHand
		blend(rig.LeftShoulder, WeaponAnims.leftReach(target), w)
	else
		local leftW = if set.hold.leftFree then clipW else 1
		blend(rig.LeftShoulder, WeaponAnims.arm(-1, row[5], row[6], row[7]), w * leftW)
	end
	-- Body turn about the hips; the legs and most of the head stay where they were.
	local still = 1 - info.move
	local stance = row[11] * still * w
	local body = WeaponAnims.body(row[8] * w, row[9] * w, row[10] * w)
	local torso = CFrame.new(0, -WeaponAnims.stanceDrop(stance), 0) * body
	rig.root6.Transform = rig.root6.Transform * toTransform(rig.root6.C1, torso)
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
end

-- Local player: clicks, the E skill, the HUD ---------------------------------------------------------------------------

local function flatLook(): Vector3
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

local function face(root: BasePart, dir: Vector3)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
end

local function heldWeapon(): (Tool?, string?)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local name = tool and tool:GetAttribute("Weapon")
	if tool and type(name) == "string" and Weapons.DATA[name] then
		return tool, name
	end
	return nil, nil
end

-- Local-only hit check at the hit time: sparks and hit-stop at once. The server decides the damage on its own.
local function predictHit(char: Model, name: string, step: number)
	local data = Weapons.DATA[name]
	local root = rootOf(char)
	if not (data and root) or data.ranged then
		return -- ranged hits wait for the server (Combat.Hit)
	end
	local size, z = Weapons.box(data, step)
	for _, target in Weapons.inBox(char, root.CFrame * CFrame.new(0, 0, -z), size, HIT_PLAYERS) do
		hitFx(char, target, name, step)
	end
end

local function onActivated(tool: Tool)
	local char = player.Character
	local _, name = heldWeapon()
	local root = char and rootOf(char)
	if not (char and root and name) or tool.Parent ~= char then
		return
	end
	local data = Weapons.DATA[name]
	local step = Weapons.next(combo, data, os.clock(), 0)
	if not step then
		return
	end
	face(root, flatLook())
	startClip(char, name, step)
	task.delay(data.hitAt[step], function()
		if tool.Parent == char then
			predictHit(char, name, step)
		end
	end)
end

local function refreshSlot()
	local _, name = heldWeapon()
	if name then
		CombatHud.setSlot("Ability1", { name = Weapons.DATA[name].skill.name })
		local left = (skillReady[name] or 0) - os.clock()
		CombatHud.setCooldown("Ability1", math.max(left, 0))
	elseif player:GetAttribute("WindSlash") == true then
		CombatHud.setSlot("Ability1", { name = "Wind Slash" }) -- what CombatHud shows without a weapon
		CombatHud.setCooldown("Ability1", 0)
	else
		CombatHud.setSlot("Ability1", { name = "", locked = true })
		CombatHud.setCooldown("Ability1", 0)
	end
end

local function useSkill()
	local char = player.Character
	local tool, name = heldWeapon()
	local root = char and rootOf(char)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and tool and name and root and humanoid and humanoid.Health > 0) then
		return
	end
	local skill = Weapons.DATA[name].skill
	local now = os.clock()
	if now < (skillReady[name] or 0) then
		return
	end
	skillReady[name] = now + skill.cooldown
	CombatHud.setCooldown("Ability1", skill.cooldown)
	local camera = workspace.CurrentCamera
	local aim = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	local dir = flatLook()
	face(root, dir)
	Net.fireServer("Combat.Skill", aim)
	startClip(char, name, 0)
	if skill.kind == "dash" then
		local start = now + skill.windup
		dashing = { dir = dir, speed = (skill.distance or 10) / skill.active, from = start, to = start + skill.active }
		task.delay(skill.windup, function()
			Kit.play("whoosh_heavy", root, { volume = 0.5 })
		end)
	end
end

-- The skill dash moves the body itself, the same way Movement's dash does (velocity set every frame).
local function stepDash()
	local dash = dashing
	if not dash then
		return
	end
	local now = os.clock()
	local char = player.Character
	local root = char and rootOf(char)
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

local function makeSkillInput()
	local context = Instance.new("InputContext")
	context.Name = "Combat"
	local act = Instance.new("InputAction")
	act.Name = "Skill"
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in { Enum.KeyCode.E, Enum.KeyCode.ButtonX } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(useSkill)
	context.Parent = ReplicatedStorage -- same home as Movement's context
end

local function watchCharacter(char: Model)
	combo = Weapons.newState()
	local function hook(child: Instance)
		if child:IsA("Tool") and type(child:GetAttribute("Weapon")) == "string" then
			child.Activated:Connect(function()
				onActivated(child)
			end)
		end
	end
	char.ChildAdded:Connect(function(child)
		hook(child)
		if child:IsA("Tool") then
			refreshSlot()
		end
	end)
	char.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(refreshSlot)
		end
	end)
	for _, child in char:GetChildren() do
		hook(child)
	end
	refreshSlot()
end

function Combat.start()
	makeSkillInput()
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	game:GetService("RunService").PreSimulation:Connect(stepDash)
	Net.onClient("Combat.Hit", function(attacker: Instance, target: Instance, name: string, step: number)
		if not (attacker and target and attacker:IsA("Model") and target:IsA("Model")) then
			return
		end
		local data = Weapons.DATA[name]
		-- the local player's own melee clicks already showed their sparks at the hit time
		local predicted = attacker == player.Character and step > 0 and data ~= nil and data.ranged == nil
		if data and not predicted then
			hitFx(attacker, target, name, step)
		end
	end)
end

return Combat
