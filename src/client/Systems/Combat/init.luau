--!strict
-- Weapon combat, client half (specs: docs/anims/<weapon>.md): poses every character holding a weapon Tool from
-- Shared.WeaponAnims, plays its light trails, sparks and sounds, and sends the E skill. CharacterAnims calls
-- Combat.pose after its movement pose. The local player's clicks play at once (the same combo rule the server runs);
-- other players' clips start from their `Attack` attribute. The server owns every hit: Combat.Hit brings the sparks.
-- With no Tool in hand a click punches (Combat.Punch tells the server). Bare hands (FistStyle) pose the whole body
-- through Combat.fistPose instead. While right click is held every weapon blocks in its own way (Shared.WeaponBlocks).
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local MoveAnims = require(ReplicatedStorage.Shared.MoveAnims)
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponBlocks = require(ReplicatedStorage.Shared.WeaponBlocks)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local CombatHud = require(script.Parent.CombatHud)
local Feel = require(script.Parent.Parent.Feel)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local WeaponFx = require(script.Parent.Parent.WeaponFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local FirstPerson = require(script.FirstPerson)
local FistStyle = require(script.FistStyle)
local Look = require(script.Look)
local Voice = require(script.Voice)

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

type Trails = { Trail }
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
	look: Look.Look?, -- the model in its hands (recipe-tree weapons)
	trails: Trails?,
	leftTrails: Trails?,
	trailOn: number, -- 1 right hand, -1 left hand, 0 off
	rest: CFrame?, -- the tome's float point in Torso space, eased each frame
	used: number, -- os.clock() of the last fighting: a while later the weapon is put away
	out: number, -- 1 = arms hold the weapon, 0 = arms follow the stride
	onBack: boolean, -- where the weapon hangs
	shown: number, -- 0..1, how solid it is
	slide: number, -- studs a long shaft slides forward through the hands so its end stays out of the body
	left: number, -- studs along the shaft from the right hand to the left
	step: number?, -- which clip of the combo plays (nil: the skill, or none)
	clipW: number, -- 0..1, how much of the pose is that clip
	turn: CFrame, -- how WeaponGuard turned the weapon in the hand last frame, and the left one
	turnLeft: CFrame,
	drag: number, -- 0..1: the blade trails on the ground
	trailWay: Vector3, -- and points this way (world)
	ground: { at: Vector3, normal: Vector3 }?, -- the floor under the blade's end, eased
	way: Vector2, -- how far the weapon on the back gives way to the head and legs
	wayLeft: Vector2,
	scraped: number, -- os.clock() of the last scrape heard
	dragged: number, -- os.clock() of the last dust a dragged blade threw up
	block: number, -- 0..1, how far the guard is up
	jolt: number, -- 1 when a blow just landed on it, falling to 0
	whirl: number, -- radians a weapon spinning in its guard has turned
	pulse: number, -- os.clock() of the guard's next effect
}
local states: { [Model]: CharState } = setmetatable({}, { __mode = "k" }) :: any

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by key, like the server
local blockHeld, blocking = false, false -- the block key is down; the local player blocks
local stunnedUntil, brokenUntil = 0, 0 -- os.clock() until which being struck stops attacks, a broken guard also blocks
local lastFreeze = -math.huge
local skillReady: { [string]: number } = {}
local dashing: { dir: Vector3, speed: number, from: number, to: number }? = nil

local function comboOf(key: Instance): Weapons.State
	local state = combos[key]
	if not state then
		state = Weapons.newState()
		combos[key] = state
	end
	return state
end

-- The last hit of a combo and the E skill are heavy; bare hands have no finisher.
local function isHeavy(data: Weapons.Weapon, step: number): boolean
	return step == 0 or (step == data.hits and not data.bare)
end

local function tierScale(): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string]
	return if tier == nil then 1 elseif tier.motes >= 1 then 1 elseif tier.motes > 0 then 0.6 else 0.35
end

local function stateOf(char: Model): CharState
	local s = states[char]
	if not s then
		s = {
			t = 0,
			freeze = 0,
			trailOn = 0,
			used = os.clock(),
			out = 1,
			onBack = false,
			shown = 1,
			slide = 0,
			left = 0,
			clipW = 0,
			turn = CFrame.new(),
			turnLeft = CFrame.new(),
			drag = 0,
			trailWay = Vector3.zAxis,
			dragged = 0,
			way = Vector2.zero,
			wayLeft = Vector2.zero,
			scraped = 0,
			block = 0,
			jolt = 0,
			whirl = 0,
			pulse = 0,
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

-- Two native trails per blade (Handle attachments Base, TipIn, Tip): a soft gold glow from guard to tip and a thin
-- ivory core near the tip. Fists get a short pair on each fist instead (made on the arms).
local function makeTrails(key: Instance, char: Model, name: string): Trails?
	if name == "Fists" then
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
	local handle = key:FindFirstChild("Handle") or key:FindFirstChild("LeftHandle")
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
	return trailPair(handle, base, tipIn, tip, 1)
end

-- The recipe-tree look (Shared.WeaponStyles id) of what a character fights with, or nil for a plain weapon.
local function styleOf(char: Model): string?
	local key = Weapons.held(char)
	local id = key and key:GetAttribute("Style")
	return if type(id) == "string" and WeaponStyles.DATA[id] then id else nil
end

-- `side`: 1 the right hand's trails, -1 the left's, 0 none.
local function setTrails(s: CharState, side: number)
	local id = s.key and s.key:GetAttribute("Style")
	if type(id) == "string" and WeaponFx.ready(id) then
		side = 0 -- its slashes are painted instead
	end
	if side == s.trailOn then
		return
	end
	s.trailOn = side
	for _, t in s.trails or NO_TRAILS do
		t.Enabled = side == 1
	end
	for _, t in s.leftTrails or NO_TRAILS do
		t.Enabled = side == -1
	end
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Skill and page visuals (every client draws them; the server already decided the hits) ------------------------------

local DUST: Kit.Spec = {
	texture = T.smoke,
	size = { 1.6, 4.5 },
	life = { 0.5, 0.9 },
	speed = { 8, 16 },
	spread = 85,
	drag = 4,
	emission = 0,
	brightness = 1,
	tint = Color3.fromRGB(214, 200, 176),
	alpha = { 0.55, 1 },
}
local DRAG_DUST: Kit.Spec = {
	texture = T.smoke,
	size = { 0.5, 1.6 },
	life = { 0.3, 0.6 },
	speed = { 2, 6 },
	spread = 35,
	drag = 3,
	emission = 0,
	brightness = 1,
	tint = Color3.fromRGB(214, 200, 176),
	alpha = { 0.65, 1 },
}
local MOTES: Kit.Spec = {
	texture = T.dot,
	size = { 0.25, 0 },
	life = { 0.3, 0.6 },
	speed = { 3, 9 },
	spread = 180,
	drag = 3,
	emission = 1,
	brightness = 3,
	tint = GOLD,
}

local function softBurst(at: Vector3, size: number, chime: boolean)
	local scale = tierScale()
	Kit.shape("ball", {
		cframe = CFrame.new(at),
		from = Vector3.one * size * 0.3,
		to = Vector3.one * size,
		color = IVORY,
		life = 0.3,
		alpha = { 0.45, 1 },
	})
	Kit.burst(MOTES, CFrame.new(at), GOLD, 1, math.max(1, math.round(10 * scale)))
	Kit.burst(STAR, CFrame.new(at), IVORY, size / 6, 1)
	Kit.flash(at, GOLD, size * 2)
	if chime then
		Kit.play("chime", at, { volume = 0.8 })
	end
end

-- A page: a small ivory sheet with a gold trail that flutters along a low arc to `to`, then twinkles out.
local function flyPage(from: Vector3, to: Vector3, speed: number, tint: Color3?)
	local sheet = Kit.part("Page")
	sheet.Size = Vector3.new(0.7, 0.05, 0.9)
	sheet.Color = IVORY
	sheet.Material = Enum.Material.SmoothPlastic
	sheet.Transparency = 0
	local glow = tint or GOLD
	local trail = Kit.trail(from, glow, 0.45, 0.18)
	local time = math.max((to - from).Magnitude / speed, 0.05)
	local spin = (math.random() - 0.5) * 8
	local born = os.clock()
	local connection
	connection = game:GetService("RunService").RenderStepped:Connect(function()
		local t = math.min((os.clock() - born) / time, 1)
		local at = from:Lerp(to, t) + Vector3.new(0, math.sin(math.pi * t) * 0.8, 0)
		local look = if (to - from).Magnitude > 1e-3 then (to - from).Unit else Vector3.new(0, 0, -1)
		sheet.CFrame = CFrame.lookAt(at, at + look) * CFrame.Angles(math.sin(t * 9) * 0.5, 0, spin * t)
		trail.Position = at
		if t >= 1 then
			connection:Disconnect()
			sheet:Destroy()
			Kit.dropTrail(trail)
			Kit.burst(MOTES, CFrame.new(to), glow, 0.7, math.max(1, math.round(5 * tierScale())))
			if not tint then
				Kit.play("sparkle", to, { volume = 0.5 })
			end
		end
	end)
end

-- An arrow of light in the weapon's colours.
local function flyArrow(id: string, from: Vector3, to: Vector3, speed: number, heavy: boolean)
	local style = WeaponStyles.DATA[id]
	local way = to - from
	if way.Magnitude < 1e-3 then
		return
	end
	local shaft = Kit.part("Arrow")
	shaft.Size = if heavy then Vector3.new(0.3, 0.3, 5) else Vector3.new(0.14, 0.14, 3.2)
	shaft.Color = IVORY:Lerp(style.glow, 0.35)
	shaft.Material = Enum.Material.Neon -- light, so Neon is allowed
	shaft.Transparency = 0
	local trail = Kit.trail(from, style.glow, if heavy then 2.4 else 1.1, if heavy then 0.35 else 0.2)
	local born, time = os.clock(), way.Magnitude / speed
	local connection: RBXScriptConnection
	connection = game:GetService("RunService").RenderStepped:Connect(function()
		local t = math.min((os.clock() - born) / time, 1)
		local at = from + way * t
		shaft.CFrame = CFrame.lookAt(at, at + way)
		trail.Position = at
		if t >= 1 then
			connection:Disconnect()
			shaft:Destroy()
			Kit.dropTrail(trail)
			Kit.burst(
				MOTES,
				CFrame.new(to),
				style.glow,
				if heavy then 2 else 1,
				math.max(1, math.round(6 * tierScale()))
			)
		end
	end)
end

-- A mage's bolt: a ball of light in the weapon's colours that swings out to one side and curves in on its target.
local BOLT_CORE: Kit.Spec = {
	texture = T.dot,
	size = { 1.5, 0.5 },
	life = { 0.1, 0.16 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 5,
	tint = IVORY,
	alpha = { 0, 1 },
}
local function flyBolt(id: string, from: Vector3, to: Vector3, speed: number, size: number, bend: Vector3)
	local style = WeaponStyles.DATA[id]
	local scale = tierScale()
	local trail = Kit.trail(from, style.glow, 1.2 * size, 0.26)
	local core = Kit.stream(BOLT_CORE, CFrame.new(from), style.glow, size, 60)
	local dust = Kit.stream(MOTES, CFrame.new(from), style.glow, 0.8 * size, 30 * scale)
	local time = math.max((to - from).Magnitude / speed, 0.08)
	local born = os.clock()
	local connection: RBXScriptConnection
	connection = game:GetService("RunService").RenderStepped:Connect(function()
		local t = math.min((os.clock() - born) / time, 1)
		local at = from:Lerp(to, t) + bend * (4 * t * (1 - t))
		trail.Position, core.attachment.WorldPosition, dust.attachment.WorldPosition = at, at, at
		if t >= 1 then
			connection:Disconnect()
			Kit.dropTrail(trail)
			Kit.finish(core)
			Kit.finish(dust)
			Kit.burst(MOTES, CFrame.new(to), style.glow, 1.6 * size, math.max(1, math.round(12 * scale)))
			Kit.burst(STAR, CFrame.new(to), style.glow, 0.8 * size, 1)
			Kit.flash(to, style.glow, 8 * size)
		end
	end)
end

-- What a ranged click sends (a book its pages, a staff its bolts, a bow its arrows),
-- toward the closest target in the cone (the server aims the same way). `n` = which stroke of the clip.
local function bookPages(char: Model, name: string, step: number, n: number)
	local data = Weapons.DATA[name]
	local ranged = data and data.ranged
	local root = rootOf(char)
	if not (ranged and root) then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local look = stateOf(char).look
	if look and look.left then
		handle = look.left -- a bow
	end
	local from = if handle and handle:IsA("BasePart") then handle.Position else root.Position + Vector3.new(0, 1.5, 0)
	local ahead = root.CFrame.LookVector
	local target = Weapons.aimed(char, root.Position, ahead, ranged.range, ranged.cone, HIT_PLAYERS)
	local to = if target then target:GetPivot().Position else root.Position + ahead * ranged.range
	if look and look.left then
		flyArrow(name, from, to, ranged.speed, step == data.hits)
		return
	end
	local style = WeaponStyles.DATA[name]
	if style then
		local right, last = root.CFrame.RightVector, step == data.hits
		local side = if (step + n) % 2 == 0 then 1 else -1
		if style.kind == "Staff" then
			local tip = handle and handle:FindFirstChild("Tip")
			if tip and tip:IsA("Attachment") then
				from = tip.WorldPosition
			end
			if not last then
				flyBolt(name, from, to, ranged.speed, 1, right * side * 3.5 + Vector3.new(0, 1, 0))
				return
			end
			for i = 1, 5 do -- a crown of lights that opens and closes on the target
				local angle = math.pi * (i - 1) / 4
				local bend = right * math.cos(angle) * 9 + Vector3.new(0, math.sin(angle) * 9, 0)
				flyBolt(name, from, to, ranged.speed, if i == 3 then 1.5 else 0.9, bend)
			end
		else
			local count = if last then 5 else 2
			flyBolt(name, from, to, ranged.speed, if last then 1.5 else 0.7, Vector3.new(0, 1.5, 0))
			for i = 1, count do
				local spread = (i - (count + 1) / 2) * 2.4
				flyPage(from + right * spread, to + right * spread * 0.4, ranged.speed, style.glow)
			end
		end
		return
	end
	local fan: { number } = if step == data.hits then { -12, 0, 12 } else { 0 }
	for _, degrees in fan do
		local turned = CFrame.new(from) * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(-from)
		flyPage(from, turned * to, ranged.speed)
	end
end

type Orb = { core: Part, glow: Part, trail: Part, at: Vector3, dir: Vector3, speed: number, born: number }
local orbs: { [Model]: Orb } = setmetatable({}, { __mode = "k" }) :: any
local ORB_LIFE = 3 -- seconds: an orb whose OrbEnd never came is removed anyway

local function dropOrb(caster: Model)
	local orb = orbs[caster]
	if orb then
		orbs[caster] = nil
		orb.core:Destroy()
		orb.glow:Destroy()
		Kit.dropTrail(orb.trail)
	end
end

local function launchOrb(caster: Model, from: Vector3, dir: Vector3)
	dropOrb(caster)
	local skill = Weapons.DATA.Staff.skill
	local core = Kit.part("Orb")
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.one * 1.1
	core.Material = Enum.Material.Neon -- a light, so Neon is allowed
	core.Color = IVORY
	core.Transparency = 0.05
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 1.4
	light.Range = 10
	light.Parent = core
	local glow = Kit.part("OrbGlow")
	glow.Shape = Enum.PartType.Ball
	glow.Size = Vector3.one * 2
	glow.Material = Enum.Material.Neon
	glow.Color = GOLD
	glow.Transparency = 0.8
	orbs[caster] = {
		core = core,
		glow = glow,
		trail = Kit.trail(from, GOLD, 0.9, 0.3),
		at = from,
		dir = dir.Unit,
		speed = skill.speed or 40,
		born = os.clock(),
	}
	Kit.play("charge_up", from, { volume = 0.4, pitch = 1.3 })
end

local function stepOrbs(dt: number)
	for caster, orb in orbs do
		if os.clock() - orb.born > ORB_LIFE then
			dropOrb(caster)
			continue
		end
		orb.at += orb.dir * orb.speed * dt
		local pulse = 1 + math.sin((os.clock() - orb.born) * 14) * 0.08
		orb.core.CFrame = CFrame.new(orb.at)
		orb.glow.CFrame = CFrame.new(orb.at)
		orb.glow.Size = Vector3.one * 2 * pulse
		orb.trail.Position = orb.at
	end
end

local function orbEnd(caster: Model, at: Vector3)
	dropOrb(caster)
	local radius = Weapons.DATA.Staff.skill.radius or 6
	softBurst(at, radius * 1.2, true)
	Kit.shape("ring", {
		cframe = CFrame.new(Kit.ground(at) + Vector3.new(0, 0.15, 0)),
		from = Vector3.new(1, 0.2, 1),
		to = Vector3.new(radius * 2.2, 0.1, radius * 2.2),
		color = GOLD,
		life = 0.4,
		alpha = { 0.35, 1 },
	})
	if caster == player.Character then
		Feel.shake(Weapons.DATA.Staff.skill.shake, at, 60)
	end
end

local function slam(caster: Model, center: Vector3)
	local skill = Weapons.DATA.Greatsword.skill
	local radius = skill.radius or 10
	local floor = Kit.floor(center + Vector3.new(0, 1, 0))
	local ground = if floor then floor.position else Kit.ground(center)
	Kit.shape("ring", {
		cframe = CFrame.new(ground + Vector3.new(0, 0.15, 0)),
		from = Vector3.new(2, 0.3, 2),
		to = Vector3.new(radius * 2.2, 0.1, radius * 2.2),
		color = GOLD,
		life = 0.45,
		alpha = { 0.3, 1 },
	})
	Kit.shape("dome", {
		cframe = CFrame.new(ground),
		from = Vector3.new(2, 0.6, 2),
		to = Vector3.new(radius * 1.3, 2.5, radius * 1.3),
		color = IVORY,
		life = 0.35,
		alpha = { 0.6, 1 },
		base = true,
	})
	if floor then
		Kit.mark(floor, T.crack, radius * 0.9, 4, nil, 0.35)
	end
	Kit.burst(DUST, CFrame.new(ground), DUST.tint :: Color3, 1, math.max(2, math.round(14 * tierScale())))
	Kit.burst(MOTES, CFrame.new(ground + Vector3.new(0, 0.5, 0)), GOLD, 1.4, math.max(1, math.round(12 * tierScale())))
	Kit.play("rock_debris", ground, { volume = 0.5 })
	Kit.play("heavy_hit", ground, { volume = 0.7, pitch = 0.85 })
	if caster == player.Character or Kit.nearMe(ground, 40) then
		Feel.shake(skill.shake, ground, 50)
	end
end

local function onCast(caster: Instance, kind: string, a: Vector3, b: Vector3)
	if not (caster and caster:IsA("Model")) then
		return
	end
	if kind == "Orb" then
		launchOrb(caster, a, b)
	elseif kind == "OrbEnd" then
		orbEnd(caster, a)
	elseif kind == "Page" then
		flyPage(a, b, Weapons.DATA.Book.skill.speed or 60)
	elseif kind == "Slam" then
		slam(caster, a)
	else
		local _, held = Weapons.held(caster)
		if held and WeaponStyles.DATA[held] then
			Voice.power(held, kind, a)
			WeaponFx.power(caster, held, kind, a, b, tierScale())
			if kind == "Burst" and caster == player.Character then
				Feel.shake(0.25 + 0.12 * WeaponStyles.band(WeaponStyles.DATA[held].tier), a, 60)
			end
		end
	end
end

local function startClip(char: Model, name: string, step: number)
	local set = WeaponAnims.SETS[name]
	local data = Weapons.DATA[name]
	local bare = data ~= nil and data.bare == true
	if not (set or bare) then
		return
	end
	local s = stateOf(char)
	if bare then
		FistStyle.play(char, if step == 0 then "lunge" else `punch{step}`)
	elseif set then
		s.from = if s.clip then s.last else nil -- cut short: the new clip starts from there
		s.clip = if step == 0 then set.skill else set.combo[step]
		s.step = if step == 0 then nil else step
		s.t = 0
		s.used = os.clock()
	end
	s.freeze = 0
	local id = styleOf(char)
	if id and data then
		WeaponFx.swing(char, id, step, isHeavy(data, step), if bare then nil else s.clip, tierScale())
	end
	local root = rootOf(char)
	local sfx = SFX[FAMILY[name] or "blade"]
	if root and data and id and s.clip then
		Voice.swing(id, root, s.clip, isHeavy(data, step), if char == player.Character then 1 else 0.7)
	elseif root and data then
		Kit.play("cloth", root)
		local cue = if isHeavy(data, step) then sfx.heavy else sfx.swing
		local volume = if char == player.Character then 1 else 0.7
		if bare and step == 0 then
			task.delay(data.skill.windup - 0.1, Kit.play, cue, root, { volume = volume }) -- the lunge swings late
		else
			Kit.play(cue, root, { volume = volume })
		end
	end
	if data and data.ranged and step > 0 then
		for n, at in Weapons.strokes(data, step) do
			task.delay(at, function()
				if char.Parent then
					bookPages(char, name, step, n)
				end
			end)
		end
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
	local heavy = isHeavy(data, step)
	local scale = tierScale()
	local id = styleOf(attacker)
	local painted = id ~= nil and WeaponFx.ready(id)
	if id and painted then
		WeaponFx.hit(attacker, id, at, heavy, scale)
	end
	if id then
		Voice.hit(id, at, heavy)
	end
	if not painted then
		Kit.burst(
			SPARKS,
			CFrame.lookAt(at, at + away) * CFrame.Angles(-math.pi / 2, 0, 0),
			GOLD,
			1,
			math.max(1, math.round((if heavy then 20 else 8) * scale))
		)
		Kit.burst(STAR, CFrame.new(at), IVORY, if heavy then 1.3 else 0.8, 1)
	end
	if not id then
		local sfx = SFX[FAMILY[name] or "blade"]
		Kit.play(if heavy then "heavy_hit" else sfx.hit, at)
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
	if attacker == player.Character then
		local stop = if step == 0 and data.skill then data.skill.hitstop else data.hitstop[step] or 0
		local now = os.clock()
		if stop > 0 and now - lastFreeze >= HITSTOP_GAP then
			lastFreeze = now
			stateOf(attacker).freeze = now + stop
			Feel.hitstop(stop, { target })
		end
		local shake = if step == 0 and data.skill then data.skill.shake else data.shake[step] or 0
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

-- The tome floats by the right shoulder with a slow bob and drifts in front of the chest while a clip plays.
-- The grip weld hangs off the right arm, so undo the arm's pose to place it in Torso space.
local TOME_REST = Vector3.new(1.7, 0.5, -0.5)
local TOME_CAST = Vector3.new(0.8, 0.6, -1.7)
local function floatTome(s: CharState, tool: Tool, grip: Weld, shoulder: Motor6D, clipW: number, dt: number)
	local bob = math.sin(os.clock() * 2.2) * 0.12
	local spot = TOME_REST:Lerp(TOME_CAST, clipW) + Vector3.new(0, bob, 0)
	local goal = CFrame.new(spot) * CFrame.Angles(math.rad(-25 + 35 * clipW), math.rad(-20 * (1 - clipW)), 0)
	local rest = if s.rest then s.rest:Lerp(goal, 1 - math.exp(-14 * dt)) else goal
	s.rest = rest
	grip.C0 = inTorso(shoulder):Inverse() * rest * tool.Grip
end

-- Putting a weapon away: some seconds after the last blow the arms drop back into the stride and the weapon dissolves
-- out of the hand, forms again on the back in a line of sparkles, hangs there a while and fades. A click has it back in
-- the hand at once. Only looks: the server knows nothing of it.
-- `handsBusy` (climbing, swimming, crawling) puts it away at once.
local STAND_WAIT, WALK_WAIT = 3.2, 1.1 -- seconds armed after the last clip, standing or moving
local DRAG_WAIT = 6 -- a blade that drags stays in the hand for a good run
local BACK_TIME = 5 -- seconds it hangs on the back before it fades
local function stow(s: CharState, set: WeaponAnims.Set, moving: boolean, handsBusy: boolean, dt: number)
	if s.clip then
		s.used = os.clock()
	end
	local worn = set.wrist ~= nil -- gauntlets stay on; only the guard drops
	local since = os.clock() - s.used
	local away = handsBusy
		or since
			> (if set.hold.drag and s.shown >= 1
				then DRAG_WAIT
				elseif moving or s.out < 1 or s.shown < 1 then WALK_WAIT
				else STAND_WAIT)
	local lower = away and (worn or s.onBack) -- the arms drop once the weapon has left the hand, so it never sweeps the body
	s.out = math.clamp(s.out + (if lower then -dt / 0.4 else dt / 0.07), 0, 1)
	if worn then
		return
	end
	if away ~= s.onBack and (s.shown <= 0 or not away) then
		s.onBack = away
		s.shown = 0
		Look.sparkle(s.look, if away then 26 else 18)
		if s.look and s.key then
			local id = s.key:GetAttribute("Style") :: string
			Voice.stow(id, s.look.root, away)
			if not away then
				WeaponFx.draw(id, s.look.root, tierScale())
			end
		end
	end
	local gone = s.onBack and since > (if set.hold.drag then DRAG_WAIT else STAND_WAIT) + BACK_TIME
	local goal = if away and (not s.onBack or gone) then 0 else 1
	if gone and s.shown >= 1 then
		Look.sparkle(s.look, 30)
	end
	local speed = if gone then 1.2 elseif s.onBack then 3 elseif away then 5 else 12
	s.shown = if goal == 1 then math.min(s.shown + dt * speed, 1) else math.max(s.shown - dt * speed, 0)
end

local LEFT_AHEAD = 1 -- studs in front of the body's middle where the left hand can hold a shaft

-- Where a weapon hangs in Torso space (+Y of the handle is the blade): hilts over the right shoulder, long shafts head
-- up, a pair crossed at the small of the back.
local HEAD_UP: { [string]: number } = { Spear = 0.3, Staff = 0.3, Scythe = 1.4, Warhammer = 1.8, Axe = 1.6 }
-- `half` is half of the weapon's thickness: it rests on the back, neither in it nor floating behind it.
-- `butt` is how much of it lies behind the grip: long ones hang high enough to stay off the ground. `broad` is half the
-- blade's width: a broad one hangs higher, above the legs that swing back.
local function mountOf(kind: string, reach: number, side: number, half: number, butt: number, broad: number): CFrame
	local out = 0.54 + half
	local flat = Vector3.new(0, 0, 1) -- the broad side lies on the back
	local function hang(at: Vector3, blade: Vector3): CFrame
		local up = blade.Unit
		return CFrame.fromMatrix(at, up:Cross(flat), up, flat)
	end
	if kind == "Daggers" then
		return hang(Vector3.new(0.95 * side, -0.35, out + half * (1 + side)), Vector3.new(-side, -0.45, 0))
	elseif kind == "Bow" then
		return hang(Vector3.new(0, 0.1, out), Vector3.new(-0.7, -0.7, 0))
	end
	local along = HEAD_UP[kind]
	local steep = math.acos(math.clamp(3.3 / math.max(reach, 0.1), 0.45, 0.82))
	local blade = Vector3.new(-math.sin(steep), -math.cos(steep), 0)
	if along then
		blade = Vector3.new(math.sin(0.6), math.cos(0.6), 0)
	end
	local down = if along then math.min(along, 3.3 - butt) else math.max(reach * 0.42, reach - 3.6)
	local lift = if along then 0 else math.clamp(broad - 0.8, 0, 1.1)
	return hang(Vector3.new(0, 0.15 + lift, out) - blade * down, blade)
end

-- What a weapon and its hands must stay out of, but for the arms (Torso space).
local function blocksOf(rig: Rig): { WeaponGuard.Block }
	local blocks = WeaponGuard.body()
	blocks[2].cf = inTorso(rig.neck)
	table.insert(blocks, WeaponGuard.leg(inTorso(rig.LeftHip)))
	table.insert(blocks, WeaponGuard.leg(inTorso(rig.RightHip)))
	return blocks
end

-- A weapon on the back gives way to the head and to legs that swing back: it moves off the back or its lower end tips
-- out and settles again, both too slowly to be seen as a jolt (a blade that followed each stride at once flapped).
-- `way` is how far (studs) and how much (degrees), kept from frame to frame.
local TOP = CFrame.new(0, 1, 0.5)
local WAY_RATE = Vector2.new(3, 110) -- studs and degrees a second
local WAY_MOST = 34 -- degrees
local function giveWay(way: Vector2, at: CFrame, id: string, blocks: { WeaponGuard.Block }, half: number, dt: number)
	local points = WeaponGuard.points(id)
	if not points then
		return at, way
	end
	local upper = { blocks[1], blocks[2] }
	local ease = math.exp(-0.7 * dt)
	local off, tip = way.X * ease, way.Y * ease
	local function placed(): CFrame
		return CFrame.new(0, 0, off) * TOP * CFrame.Angles(math.rad(-tip), 0, 0) * TOP:Inverse() * at
	end
	for _ = 1, 40 do
		local cf = placed()
		if not WeaponGuard.clear(cf, points, upper, nil, half) then
			off += 0.04
		elseif tip < WAY_MOST and not WeaponGuard.clear(cf, points, blocks, nil, half) then
			tip += 2
		else
			break
		end
	end
	off, tip = math.min(off, way.X + WAY_RATE.X * dt), math.min(tip, way.Y + WAY_RATE.Y * dt)
	return placed(), Vector2.new(off, tip)
end

-- Hangs a weapon that is off the hand: the grip welds hang off the arms, so undo the arms' poses first.
local TOME_BACK = CFrame.new(1.5, 0.1, 1.1) * CFrame.Angles(math.rad(-10), math.rad(150), 0)
local function hang(s: CharState, tool: Tool, set: WeaponAnims.Set, rig: Rig, grip: Weld?, dt: number)
	local id = tool:GetAttribute("Style")
	local style = if type(id) == "string" then WeaponStyles.DATA[id] else nil
	local kind = if style then style.kind else tostring(tool:GetAttribute("Weapon"))
	local reach = set.length or 4
	local half = if type(id) == "string" then WeaponModels.half(id) or 0.2 else 0.2
	local name, blocks = if type(id) == "string" then id else kind, blocksOf(rig)
	if grip then
		local at = mountOf(kind, reach, 1, half, WeaponGuard.butt(name), WeaponGuard.broad(name))
		if set.hold.float then
			at = TOME_BACK + Vector3.new(0, math.sin(os.clock() * 2.2) * 0.12, 0)
		else
			at, s.way = giveWay(s.way, at, name, blocks, half, dt)
		end
		grip.C0 = inTorso(rig.RightShoulder):Inverse() * at * tool.Grip
	end
	local left = s.look and s.look.left
	local weld = left and left:FindFirstChildOfClass("Weld")
	if weld then
		local at
		at, s.wayLeft = giveWay(
			s.wayLeft,
			mountOf(kind, reach, -1, half, WeaponGuard.butt(name), WeaponGuard.broad(name)),
			name,
			blocks,
			half,
			dt
		)
		weld.C0 = inTorso(rig.LeftShoulder):Inverse() * at
	end
end

-- How far a character's arms are free of the weapon it carries (CharacterAnims gives them the stride then).
function Combat.free(char: Model): number
	local s = states[char]
	return if s and s.clip == nil then 1 - s.out else 0
end

-- The state of a character fighting with `key` (Weapons.held), weapon `name`: a new one gets its trails, and a new `Attack` value starts its clip
-- for other players (the local player starts its own at the click).
local function track(char: Model, key: Instance, name: string): CharState
	local s = stateOf(char)
	if s.key ~= key then
		if s.trails then
			for _, t in s.trails do
				t:Destroy()
			end
		end
		for _, t in s.leftTrails or NO_TRAILS do
			t:Destroy()
		end
		Look.drop(s.look)
		s.key, s.name, s.clip, s.trailOn = key, name, nil, 0
		s.trails = makeTrails(key, char, name)
		s.look, s.leftTrails, s.last = nil, nil, nil
		local style = key:GetAttribute("Style")
		if key:IsA("Tool") and type(style) == "string" and WeaponAnims.SETS[name] then
			local look = Look.wear(char, key, style, tierScale(), function()
				local summon = WeaponAnims.SETS[name].summon
				if summon and s.key == key and s.clip == nil then
					s.clip, s.step, s.from, s.t, s.used = summon, nil, nil, 0, os.clock()
				end
			end)
			s.look = look
			s.leftTrails = if look and look.left then makeTrails(look.folder, char, name) else nil
		end
		s.rest = nil
		s.used, s.out, s.onBack, s.shown = os.clock(), 1, false, 1
		s.turn, s.turnLeft, s.ground = CFrame.new(), CFrame.new(), nil
		s.drag, s.trailWay = 0, Vector3.zAxis
		s.slide, s.left = 0, if WeaponAnims.SETS[name] then WeaponAnims.SETS[name].hold.twoHand or 0 else 0
		local handle = key:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.Massless = true -- the grip turns locally each frame; keep it out of the body's balance
		end
		s.guard, s.block, s.jolt = char:GetAttribute("Guard"), 0, 0
		if FistStyle.on(char) then
			FistStyle.clear(char)
		end
	end
	local id = key:GetAttribute("Style")
	if type(id) == "string" then
		WeaponFx.prepare(id)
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
		local id = s.key and s.key:GetAttribute("Style")
		WeaponFx.block.hit(if type(id) == "string" then id else s.name, root, kind, tierScale(), mine)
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

local JOLT: WeaponAnims.Row = { -9, 5, 0, 0, -9, 5, 0, -9, 0, 0, 8, 0, 0, 0 } -- a blow drives the guard back
local WHIRL_SPEED = 17 -- radians a second

-- Raises or lowers the guard and lays its pose over `row`.
local function guardPose(
	s: CharState,
	char: Model,
	set: WeaponAnims.Set,
	row: WeaponAnims.Row,
	dt: number
): WeaponAnims.Row
	onGuard(char, s)
	local pose, up = set.block, guarding(char)
	if not pose then
		return row
	end
	local was = s.block
	s.block = math.clamp(was + (if up then dt / 0.1 else -dt / 0.16), 0, 1)
	s.jolt = math.max(s.jolt - dt / 0.22, 0)
	if up then
		s.used = os.clock()
	end
	if s.block <= 0 then
		return row
	end
	local root, id = rootOf(char), s.key and s.key:GetAttribute("Style")
	local weapon = if type(id) == "string" then id else s.name
	if up and was <= 0 and root and weapon then
		s.pulse = os.clock() + 0.12
		WeaponFx.block.raise(weapon, root, tierScale())
	end
	s.whirl += WHIRL_SPEED * (1 + s.jolt) * dt
	local k = s.block * s.block * (3 - 2 * s.block)
	row = WeaponAnims.over(row, table.clone(pose), k)
	for i, by in JOLT do
		row[i] += by * s.jolt * k
	end
	return row
end

-- Bare hands: lays the punches, block and hurt clips over CharacterAnims' whole-body pose. Any other weapon: `pose` as is.
function Combat.fistPose(char: Model, pose: MoveAnims.Pose, weight: number, dt: number): MoveAnims.Pose
	if not FistStyle.on(char) then
		return pose
	end
	local s = track(char, char, Weapons.DEFAULT)
	onGuard(char, s)
	local out, trail = FistStyle.pose(char, pose, guarding(char), os.clock() < s.freeze, weight, dt)
	setTrails(s, if trail then 1 else 0)
	return out
end

-- How the weapon is held in its guard ("whirl", "plant", "brace"), when it is more than a pose.
local function guardStyle(s: CharState): string?
	local block = if s.block > 0 and s.name then WeaponBlocks.of(s.name) else nil
	return if block then block.style else nil
end

-- Spinning in front of its owner, in one hand; in first person that would hide everything, so there it is held across.
local function whirls(s: CharState): boolean
	return guardStyle(s) == "whirl" and not (s == states[player.Character :: Model] and ViewAngle.first())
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
			setTrails(s, 0)
			Look.drop(s.look)
			s.key, s.clip, s.look = nil, nil, nil
		end
		return
	end
	s = track(char, tool, name)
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
			setTrails(s, 0)
		else
			clipW = WeaponAnims.clipWeight(clip, s.t)
			local now = WeaponAnims.sample(clip.keys, s.t)
			local windup = clip.windup or 0
			if s.from and s.t < windup then
				clipW = 1
				now = WeaponAnims.takeOver(s.from, now, s.t / windup)
			end
			row = WeaponAnims.over(row, now, clipW)
			local side = 0
			for _, stroke in SlashPath.strokes(clip) do
				if s.t >= stroke.from and s.t <= stroke.to then
					side = stroke.side
				end
			end
			setTrails(s, side)
		end
	end
	row = guardPose(s, char, set, row, info.dt)
	clipW = math.max(clipW, s.block) -- a guard is a full pose, like a clip
	s.last, s.clipW = row, clipW
	stow(s, set, info.move > 0.3, info.special > 0.5, info.dt)
	local w = (1 - info.special) * (1 - info.flip) * s.out
	if w <= 0 then
		setTrails(s, 0)
		return
	end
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
	-- The arms. A hand never reaches into the body; the left one of a two-handed weapon follows the shaft (Combat.place).
	local blocks = blocksOf(rig)
	local function arm(side: number, pitch: number, out: number, roll: number): CFrame
		local pose = WeaponAnims.arm(side, pitch, out, roll)
		return WeaponGuard.arm(Vector3.new(side, 0.5, 0), WeaponAnims.hand(side, pose), blocks) * pose
	end
	blend(rig.RightShoulder, arm(1, row[1], row[2], row[3]), w)
	local leftW = if set.hold.twoHand then (if whirls(s) then s.block else 0) elseif set.hold.leftFree then clipW else 1
	if leftW > 0 then
		blend(rig.LeftShoulder, arm(-1, row[5], row[6], row[7]), w * leftW)
	end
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

local TRAIL_ROLL = math.rad(20) -- a dragged blade leans a little off its edge
local TURN_RATE = 9 -- radians a second

-- A heavy blade held low scrapes along behind its runner: dust, sparks and steel on stone.
local function drag(s: CharState, tip: Vector3, way: Vector3)
	local ground, now = s.ground, os.clock()
	if not ground or way.Magnitude < 6 or (tip - ground.at):Dot(ground.normal) > 0.35 or now - s.dragged < 0.07 then
		return
	end
	s.dragged = now
	local at = CFrame.lookAt(ground.at, ground.at - way) * CFrame.Angles(math.rad(-60), 0, 0)
	local amount = tierScale()
	if now - s.scraped > 0.34 then
		s.scraped = now
		Kit.play("blade_drag", ground.at)
	end
	Kit.burst(DRAG_DUST, at, IVORY, 1, 1)
	Kit.burst(SPARKS, at, GOLD, 0.6, math.max(1, math.round(3 * amount)))
end

-- Puts the weapon in the hand or on the back, after CharacterAnims has posed the arms for good. In the hand it turns as
-- much as it must to stay out of its owner and the floor (Shared.WeaponGuard).
function Combat.place(char: Model, rig: Rig, info: Info)
	local s = states[char]
	local tool = s and s.key
	local name = s and s.name
	local set = if name then WeaponAnims.SETS[name] else nil
	local root = rootOf(char)
	local row = s and s.last
	if not (tool and tool:IsA("Tool") and name and set and root and row) or FistStyle.on(char) then
		return
	end
	local near = char == player.Character and ViewAngle.first()
	Look.fade(tool, s.look, s.shown, near)
	local held = char:FindFirstChild("Right Arm")
	local found = held and held:FindFirstChild("RightGrip")
	local grip = if found and found:IsA("Weld") then found else nil
	if s.onBack then
		hang(s, tool, set, rig, grip, info.dt)
		return
	end
	local torso = root.CFrame * inTorso(rig.root6)
	local w = (1 - info.special) * (1 - info.flip) * s.out
	local style = tool:GetAttribute("Style")
	local id = if type(style) == "string" then style else name
	local points = WeaponGuard.points(id)
	local blocks = blocksOf(rig)
	local rightArm, leftArm = inTorso(rig.RightShoulder), inTorso(rig.LeftShoulder)
	local feet = root.Position.Y - 3
	-- a blade that drags runs along the ground behind its owner and lags a little in the turns
	local trails = set.hold.drag == true and points ~= nil and s.clip == nil and s.block <= 0 and info.move > 0.15
	s.drag += ((if trails then 1 else 0) - s.drag) * (1 - math.exp(-(if trails then 6 else 24) * info.dt))
	local function trail(at: CFrame, rest: CFrame): CFrame
		local right, back = root.CFrame.RightVector, -root.CFrame.LookVector
		local way = s.trailWay:Lerp(back + right * 0.2, 1 - math.exp(-9 * info.dt))
		way = back * math.max(way:Dot(back), 0.5) + right * math.clamp(way:Dot(right), 0.08, 0.8) -- never across the legs
		s.trailWay = way.Unit
		local reach = set.length or 4
		local floor = floorUnder(s, torso, feet, torso * at.Position + s.trailWay * reach, info.dt)
		if not (floor and points) then
			return at.Rotation
		end
		local laid, low =
			WeaponGuard.trail(at.Position, torso:VectorToObjectSpace(s.trailWay), points, floor, TRAIL_ROLL)
		if s.drag > 0.8 then
			drag(s, torso * low, root.AssemblyLinearVelocity)
		end
		return rest:Lerp(laid.Rotation, s.drag)
	end
	-- the weapon in one hand, in Torso space
	local function hold(side: number, at: CFrame, slide: number, was: CFrame): (CFrame, CFrame)
		local turn = CFrame.new()
		if points then
			local plan = WeaponGuard.planned(id, side, info.move, if s.clip then s.step else nil, s.t, s.clipW)
			local rest = CFrame.new():Lerp(plan, w * (1 - s.block)) * at.Rotation
			if side == 1 and s.drag > 0.02 then
				local laid = trail(at, rest)
				return CFrame.new(at.Position) * laid * CFrame.new(0, slide, 0), laid * rest:Inverse()
			end
			local tip = torso * (at.Position + rest.UpVector * (set.length or 4))
			local floor = floorUnder(s, torso, feet, tip, info.dt)
			turn = WeaponGuard.turn(CFrame.new(at.Position) * rest, points, blocks, floor, was, info.dt, slide)
			if s.clip == nil then -- between blows a weapon never snaps from one place to another
				local _, by = (was:Inverse() * turn):ToAxisAngle()
				turn = was:Lerp(turn, math.min(TURN_RATE * info.dt / math.max(math.abs(by), 1e-3), 1))
			end
			at = CFrame.new(at.Position) * turn * rest * CFrame.new(0, slide, 0)
		end
		return at, turn
	end
	local ease = 1 - math.exp(-22 * info.dt)
	table.insert(blocks, WeaponGuard.sleeve(rightArm))
	if not set.hold.twoHand and not set.leftWrist then
		table.insert(blocks, WeaponGuard.sleeve(leftArm))
	end
	if grip and set.hold.float then
		floatTome(s, tool, grip, rig.RightShoulder, s.clipW, info.dt)
	elseif grip then
		local at = rightArm * WeaponAnims.grip(set.wrist or row[4])
		local hand, how, whirl = at.Position, guardStyle(s), whirls(s)
		local top, butt = WeaponGuard.top(id) or 4, WeaponGuard.butt(id)
		local slide = WeaponGuard.slide(id, set, hand, at.UpVector)
		if whirl then
			slide = (butt - top) / 2 -- it turns about its middle
		elseif how == "plant" and at.UpVector.Y < -0.5 then
			local up = at.UpVector
			local reach = (hand.Y + 3 - WeaponGuard.broad(id) * math.sqrt(1 - up.Y * up.Y)) / -up.Y -- along it to the floor
			slide = math.clamp(reach - top - 0.05, 0.6 - top, 0)
		end
		s.slide += (slide - s.slide) * ease
		if whirl and s.block >= 0.6 then
			-- a wheel leaning away at the foot, so it clears the legs and the ground
			local wheel = CFrame.new(hand + Vector3.new(0, 0.25, -0.1))
				* CFrame.Angles(math.rad(20), 0, 0)
				* CFrame.Angles(0, 0, s.whirl)
			at, s.turn = wheel * CFrame.new(0, s.slide, 0), CFrame.new()
			if os.clock() >= s.pulse then
				s.pulse = WeaponFx.block.hold(id, root, torso * wheel, tierScale())
			end
		else
			at, s.turn = hold(1, at, s.slide, s.turn)
		end
		grip.C0 = rightArm:Inverse() * at
		if set.hold.twoHand then
			local along = set.hold.twoHand
			if at.UpVector.Z < -0.15 then -- behind the right hand would be inside the body: take the shaft further ahead
				along = math.clamp((LEFT_AHEAD + hand.Z) / -at.UpVector.Z, along, math.max(along, 1.6))
			end
			if how == "brace" then
				along += (1.7 - along) * s.block
			end
			s.left += (along - s.left) * ease
			local onShaft = if whirl then 1 - s.block else 1 - s.drag
			blend(rig.LeftShoulder, WeaponAnims.leftReach(hand + at.UpVector * s.left), w * onShaft)
		end
	end
	local left = s.look and s.look.left
	local weld = left and left:FindFirstChildOfClass("Weld")
	if weld then
		blocks[#blocks] = WeaponGuard.sleeve(leftArm)
		local at
		at, s.turnLeft = hold(-1, leftArm * WeaponAnims.grip(set.leftWrist or 0), 0, s.turnLeft)
		weld.C0 = leftArm:Inverse() * at
	end
	if s.block > 0.6 and not near and os.clock() >= s.pulse and guardStyle(s) ~= "whirl" then
		s.pulse = WeaponFx.block.hold(id, root, root.CFrame, tierScale())
	end
	if near then
		FirstPerson.keep(root.CFrame:Inverse() * torso, rig, tool, set, s.clipW, grip, weld)
	end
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

local function heldWeapon(): (Instance?, string?)
	local char = player.Character
	if char then
		return Weapons.held(char)
	end
	return nil, nil
end

-- Blocking or just struck: no attack starts (the server checks the same).
local function heldBack(): boolean
	return blocking or os.clock() < stunnedUntil
end

-- A prompt on screen that uses this key gets the press.
local prompts: { [ProximityPrompt]: true } = {}
local function promptHas(code: Enum.KeyCode): boolean
	for prompt in prompts do
		if prompt.Enabled and prompt.KeyboardKeyCode == code and prompt:IsDescendantOf(workspace) then
			return true
		end
	end
	return false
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
			and Weapons.busy(comboOf(key), data, now) <= 0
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
	if not (data and root) or data.ranged then
		return -- ranged hits wait for the server (Combat.Hit)
	end
	local size, z = Weapons.box(data, step)
	for _, target in Weapons.inBox(char, root.CFrame * CFrame.new(0, 0, -z), size, HIT_PLAYERS) do
		hitFx(char, target, name, step)
	end
end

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
	local hit = workspace:Spherecast(root.Position, 1, flatLook() * (far + gap), params)
	return if hit then math.max(hit.Distance - gap, 0) else far
end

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
	local step = Weapons.next(comboOf(key), data, os.clock(), 0)
	if not step then
		return
	end
	face(root, flatLook())
	if key == char then
		Net.fireServer("Combat.Punch") -- a Tool's click reaches the server by itself
	end
	startClip(char, name, step)
	for _, at in Weapons.strokes(data, step) do
		task.delay(at, function()
			if player.Character == char and heldWeapon() == key then
				predictHit(char, name, step)
			end
		end)
	end
	-- the blow carries the body along while the blade moves
	local clip = WeaponAnims.SETS[name] and WeaponAnims.SETS[name].combo[step]
	local carry = if clip then clip.step or 0 else 0
	if carry > 0 then
		carry = math.min(carry, roomAhead(char, carry, (WeaponAnims.SETS[name].length or 4) * 0.7))
	end
	if clip and carry ~= 0 then
		local strokes = Weapons.strokes(data, step)
		local from = (clip.windup or 0) * 0.6
		local to = math.max(strokes[#strokes], from + 0.12)
		local now = os.clock()
		dashing = { dir = flatLook(), speed = carry / (to - from), from = now + from, to = now + to }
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

local function refreshSlot()
	local _, name = heldWeapon()
	local power = if name then WeaponPowers.DATA[name] else nil
	if name and power then -- no skill to press: the slot counts the hits to the weapon's power
		local tool = heldWeapon()
		local charge = tool and tool:GetAttribute("Charge")
		CombatHud.setSlot("Ability1", { name = `{charge or 0}/{power.burst.every}`, locked = true })
		CombatHud.setCooldown("Ability1", 0)
	elseif name then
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
	local key, name = heldWeapon()
	local root = char and rootOf(char)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and key and name and root and humanoid and humanoid.Health > 0) then
		return
	end
	local data = Weapons.DATA[name]
	local skill = data.skill
	if not skill then
		return -- recipe-tree weapons have none (WeaponPowers)
	end
	local now = os.clock()
	if now < (skillReady[name] or 0) or heldBack() or promptHas(Enum.KeyCode.E) then
		return
	end
	if data.bare then
		if not handsFree(humanoid) then
			return
		end
		local combo = comboOf(key)
		if Weapons.busy(combo, data, now) > 0 then
			return
		end
		Weapons.lock(combo, data, now)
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
	action("Skill", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }).Pressed:Connect(useSkill)
	local block = action("Block", { Enum.KeyCode.ButtonL2 })
	block.Pressed:Connect(function()
		blockHeld = true
	end)
	block.Released:Connect(function()
		blockHeld = false
	end)
	-- The gamepad trigger is an action, so a panel that sinks it keeps it; mouse and touch need the "was it on the
	-- interface" flag, which only UserInputService gives.
	action("Punch", { Enum.KeyCode.ButtonR2 }).Pressed:Connect(punch)
	UserInputService.InputBegan:Connect(function(input, onInterface)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not onInterface then
			punch()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 and not onInterface then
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
	ProximityPromptService.PromptShown:Connect(function(prompt)
		prompts[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		prompts[prompt] = nil
	end)
end

local function watchCharacter(char: Model)
	blocking, stunnedUntil, brokenUntil = false, 0, 0
	local function hook(child: Instance)
		if child:IsA("Tool") and type(child:GetAttribute("Weapon")) == "string" then
			child.Activated:Connect(function()
				attack(child)
			end)
			child:GetAttributeChangedSignal("Charge"):Connect(refreshSlot)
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
	FirstPerson.start()
	makeInput()
	-- CombatHud rewrites the E button when this changes (the save loads after spawn), so name our skill again after it.
	player:GetAttributeChangedSignal("WindSlash"):Connect(function()
		task.defer(refreshSlot)
	end)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	local RunService = game:GetService("RunService")
	RunService.PreSimulation:Connect(stepDash)
	RunService.RenderStepped:Connect(stepOrbs)
	RunService.PreSimulation:Connect(stepBlock)
	Net.onClient("Combat.Cast", onCast)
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
