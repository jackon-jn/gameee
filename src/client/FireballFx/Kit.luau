--!strict
-- Building blocks for the fireball's look and sound, trimmed from the old game's Fx toolkit (Pool, Shapes, Debris,
-- Space, Sfx, Textures). Particles, shapes, ground rocks and marks are local parts under workspace.CurrentCamera.Fx,
-- created when needed and cleaned up when their life is over. Local and cosmetic only.

local CollectionService = game:GetService("CollectionService")
local DebrisService = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local Books = require(script.Parent.Parent.AbilityFx.Books)

local Kit = {}

-- Assets (the same ids as the old game) ---------------------------------------------------------------------------------

local function asset(id: number): string
	return `rbxassetid://{id}`
end

-- white-on-transparent textures: colour comes from the emitter. Group-owned cel flipbooks are marked (group).
local T = {
	flameLoop = asset(120009833177187), -- (group) flame_loop.png, 8x8 flipbook
	smokeToon = asset(71717179825273), -- (group) smoke_toon.png, 8x8 flipbook
	fireBurst = asset(115918463288486), -- (group) fire_burst.png, 8x8 flipbook
	emberStreak = asset(78137628214357), -- ember_streak.png: spark streak
	impactStar = asset(121094234995450), -- impact_star.png: anime impact spikes
	shockRing = asset(116604875426361), -- shock_ring.png: thin broken ring
	scorch = asset(123456005118471), -- scorch.png: dark scorch splat (decal)
	crack = asset(93394838966505), -- ground_crack.png: radial ground cracks (decal)
	ray = asset(79892533546000), -- a soft strip of light with a slow braid, for the leash and trails
	flameStrip = asset(97677801208131), -- flame_strip.png: a tiling band of flame, for rings and jets
	smoke = asset(140176376084070), -- smoke_05.png: cloud puff
	dot = asset(126019832229202), -- circle_05.png: soft dot
	boom = asset(17040521870), -- realistic explosion by aehser, 8x8 flipbook (docs/CREDITS.md)
}
Kit.T = T

local GRID: { [string]: Enum.ParticleFlipbookLayout } = {
	[T.flameLoop] = Enum.ParticleFlipbookLayout.Grid8x8,
	[T.smokeToon] = Enum.ParticleFlipbookLayout.Grid8x8,
	[T.fireBurst] = Enum.ParticleFlipbookLayout.Grid8x8,
	[T.boom] = Enum.ParticleFlipbookLayout.Grid8x8,
}

-- VFX meshes (uploaded to the old game's creator) and each mesh's size in studs at Scale 1
local MESH: { [string]: string } = {
	ring = asset(79451983848268),
	cone = asset(91834167737060),
	dome = asset(73025858241142),
	whirl = asset(5705014362), -- a flat disc of torn curved strips
	twist = asset(4041733635), -- a funnel of thin turns, wide at the top
}
local NATIVE: { [string]: Vector3 } = {
	ring = Vector3.new(1.01, 0.254, 1.01),
	cone = Vector3.new(0.918, 0.874, 1.012),
	dome = Vector3.new(1.063, 0.597, 0.978),
	whirl = Vector3.new(2.322, 0.364, 2.361),
	twist = Vector3.one,
}
local PRIMITIVE: { [string]: Enum.MeshType } = { ball = Enum.MeshType.Sphere }

-- Sound by role: { id, volume, pitchMin, pitchMax, length (s), skip (quiet lead-in, s) }. Free Creator Store audio;
-- the two flame_loop ids are community uploads.
type Variant = { number }
local SOUNDS: { [string]: { Variant } } = {
	-- weapon combat (Systems/Combat): kept quiet on purpose, the clicks repeat often
	blade_swing = {
		{ 134671877618939, 0.3, 0.94, 1.06, 0.558, 0 },
		{ 135315310485417, 0.3, 0.94, 1.06, 0.653, 0 },
	},
	-- the soul sword (WeaponFx, Combat/Voice): anime swings and energy, not steel. Public Roblox sounds, chosen by
	-- measurement (docs/anims/soulsword.md); volume evens out how loud each recording is.
	soul_swing = { -- a short dark slash, loudest 0.1 s in
		{ 133436290358534, 0.27, 0.94, 1, 0.8, 0.08 },
		{ 138014509774522, 0.27, 0.94, 1, 0.8, 0.05 },
		{ 138556725992332, 0.27, 0.94, 1, 0.8, 0.03 },
	},
	soul_swing_heavy = { -- power that swells for 0.28 s and is let go
		{ 78598828697350, 0.2, 0.95, 1, 0.55, 0.15 },
		{ 121823203989463, 0.25, 0.95, 1, 0.55, 0.15 },
		{ 81594066943119, 0.25, 0.95, 1, 0.52, 0.2 },
	},
	soul_wail = { -- the souls in the blade, a whisper behind a cut
		{ 85693109073392, 0.5, 0.94, 1, 1.2, 0.5 },
		{ 131328133975275, 0.55, 0.94, 1, 1.2, 0.45 },
		{ 136511326176842, 0.57, 0.94, 1, 1.2, 0.4 },
	},
	soul_hit = { -- the blade goes in: a burst of old energy
		{ 645750958, 0.32, 0.94, 1.02, 0.6, 0.08 },
		{ 645747150, 0.29, 0.94, 1.02, 0.56, 0.12 },
		{ 92188315735827, 0.42, 0.9, 0.97, 0.75, 0.03 },
	},
	soul_body = { -- the low punch of every hit
		{ 122807854096852, 0.21, 0.94, 1.02, 0.55, 0.05 },
		{ 130317448284348, 0.23, 0.94, 1.02, 0.8, 0.36 },
	},
	soul_thump = { -- the weight under a heavy blow
		{ 304448425, 0.18, 0.86, 0.92, 1.1, 0.14 },
		{ 506251159, 0.19, 0.86, 0.92, 0.4, 0.3 },
	},
	soul_boom = { { 304448425, 0.21, 0.7, 0.76, 1.4, 0.12 } },
	soul_slam = { { 135248511195539, 0.36, 0.94, 1, 1.25, 0.12 } }, -- a soul driven back into its body
	soul_breath = { -- a soul torn out
		{ 114989963690677, 0.19, 0.92, 1, 1.3, 0.25 },
		{ 106851677311535, 0.38, 0.92, 1, 1.25, 0.12 },
	},
	soul_rip = { -- the pull that grows until the slam, 1.2 s in
		{ 75004553935201, 0.3, 1, 1, 1.6, 0.3 }, -- never past 1.9 s: a voice speaks from 2.0 s on
	},
	soul_summon = { { 84776922377730, 0.45, 0.96, 1, 1.6, 0.05 } },
	-- the sand staff: air, loose sand and stone; nothing rings
	sand_hiss = { -- a handful of sand thrown by the wind
		{ 9118772469, 0.8, 0.95, 1.05, 1.9, 0.68 },
		{ 9118771837, 1.5, 0.95, 1.05, 1.3, 0.46 },
		{ 9118771856, 1.2, 0.95, 1.05, 1.5, 0.58 },
	},
	sand_hit = { -- it bursts against something
		{ 91206566932628, 1.4, 0.9, 1, 0.8, 0 },
		{ 9118771859, 1.4, 1, 1.1, 1.2, 0.46 },
	},
	sand_gust = { { 119573908217733, 0.6, 0.9, 0.96, 1.7, 0 } },
	sand_whoosh = { { 131736093835665, 0.22, 0.92, 1, 0.95, 0 } }, -- loudest 0.24 s in
	sand_rise = { { 138478996666049, 0.45, 0.96, 1, 1.3, 0 } }, -- swells for 0.6 s
	sand_wind = { { 123812440037767, 0.4, 0.8, 0.84, 5, 0 } }, -- a loop
	sand_rumble = { { 9125893431, 1, 0.9, 0.96, 2.7, 0.5 } }, -- what comes down again afterwards
	sand_strike = { { 101966110139059, 0.45, 0.88, 0.94, 1.4, 0.1 } },
	sand_glass = { { 77897897178502, 1.05, 0.88, 0.92, 3.4, 0.04 } }, -- the hourglass of its block breaks
	soul_block = {
		{ 92188315735827, 0.5, 0.8, 0.86, 0.75, 0.03 },
		{ 645750958, 0.35, 0.78, 0.84, 0.6, 0.08 },
	},
	blade_drag = { { 9116606052, 0.12, 0.8, 0.95, 0.45, 1 }, { 9116606052, 0.12, 0.8, 0.95, 0.45, 4 } },
	blade_heavy = { { 6241709963, 0.35, 0.9, 1.0, 0.589, 0 } },
	blade_hit = {
		{ 138293953015099, 0.4, 0.94, 1.06, 0.833, 0 },
		{ 90072340210870, 0.4, 0.94, 1.06, 0.888, 0 },
	},
	heavy_hit = {
		{ 127083126906441, 0.5, 0.9, 1.0, 1.176, 0 },
		{ 96944301354568, 0.5, 0.9, 1.0, 0.993, 0 },
	},
	chime = {
		{ 9116394545, 0.15, 0.96, 1.08, 1.431, 0 },
		{ 9116395089, 0.15, 0.96, 1.08, 2.462, 0 },
	},
	cloth = {
		{ 9113819689, 0.15, 0.92, 1.08, 0.594, 0 },
		{ 9113820124, 0.15, 0.92, 1.08, 0.613, 0 },
	},
	page = {
		{ 7457080717, 0.25, 0.92, 1.1, 0.864, 0 },
		{ 133458134586635, 0.2, 0.92, 1.1, 2.196, 0 },
		{ 119906201068103, 0.2, 0.92, 1.1, 1.981, 0 },
	},
	punch = {
		{ 109316755832781, 0.4, 0.94, 1.08, 0.642, 0 },
		{ 98642142686121, 0.4, 0.94, 1.08, 0.443, 0 },
	},
	punch_swing = { { 132176641904643, 0.25, 0.94, 1.08, 0.528, 0 } },
	block_hit = { { 9117969878, 0.45, 1.15, 1.3, 0.579, 0.01 } },
	-- drawn weapons (Systems/Combat/Voice)
	sword_swish = {
		{ 9119749145, 0.22, 0.95, 1.08, 0.96, 0.02 },
		{ 9126014020, 0.3, 0.95, 1.08, 0.62, 0.05 },
		{ 9126013382, 0.3, 0.95, 1.08, 0.47, 0.06 },
	},
	thin_swish = {
		{ 9119698273, 0.45, 0.95, 1.1, 0.76, 0.14 },
		{ 9119697668, 0.25, 0.95, 1.1, 1.0, 0.52 },
		{ 9119697796, 0.25, 0.95, 1.1, 1.1, 0.64 },
	},
	steel_ring = {
		{ 9116224467, 0.24, 1.7, 1.85, 1.32, 0 },
		{ 9116224463, 0.32, 1.7, 1.85, 1.48, 0 },
		{ 9116223567, 0.3, 1.7, 1.85, 1.24, 0 },
	},
	steel_hit = {
		{ 9119746592, 0.2, 1.05, 1.2, 1.19, 0.05 },
		{ 9119747120, 0.32, 1.05, 1.2, 0.68, 0 },
	},
	draw = {
		{ 9116190478, 0.5, 1, 1.12, 0.33, 0 },
		{ 9116191739, 0.9, 1, 1.12, 0.62, 0.1 },
		{ 9119742466, 0.9, 1, 1.12, 0.68, 0.18 },
	},
	melt_away = { { 9116418035, 0.35, 1.3, 1.4, 2.6, 0.9 } },
	cast = {
		{ 9125648149, 0.36, 0.95, 1.08, 0.72, 0.1 },
		{ 9125648137, 0.3, 0.95, 1.08, 0.81, 0.17 },
	},
	cast_hit = {
		{ 9125640290, 0.65, 1, 1.12, 1.03, 0.04 },
		{ 9116406610, 0.6, 1, 1.12, 1.16, 0.02 },
	},
	glow = {
		{ 9116394545, 2, 1, 1.12, 1.43, 0 },
		{ 9116395089, 2, 1, 1.12, 2.46, 0 },
	},
	arrow_out = {
		{ 9113166561, 0.7, 1, 1.12, 1.6, 0.86 },
		{ 9113166206, 0.9, 1, 1.12, 1.6, 0.86 },
	},
	shine_pass = {
		{ 9125646705, 0.7, 0.96, 1.05, 1.89, 1.2 },
		{ 9125646724, 1, 0.96, 1.05, 2.9, 1.8 },
	},
	zap = {
		{ 9116277954, 0.4, 0.95, 1.1, 1.97, 0 },
		{ 9116279561, 0.4, 0.95, 1.1, 1.97, 0 },
		{ 9116276961, 0.4, 0.95, 1.1, 1.11, 0 },
	},
	fire_sheet = { { 9114438764, 0.6, 0.95, 1.05, 4.43, 0 } },
	surf = { { 9119679789, 0.5, 0.95, 1.08, 3.2, 0 }, { 9119681553, 0.5, 0.95, 1.08, 2.88, 0 } },
	splash = { { 9120605532, 0.4, 0.95, 1.1, 2.57, 0 } },
	gong = { { 9116696053, 0.5, 0.97, 1.03, 2.52, 0 } },
	arrow_hit = {
		{ 9113161719, 0.5, 0.95, 1.08, 1.19, 0 },
		{ 9113161406, 0.5, 0.95, 1.08, 1.2, 0 },
		{ 9113161553, 0.5, 0.95, 1.08, 1.03, 0 },
	},
	sparkle = { { 9119447936, 0.15, 0.95, 1.05, 5.28, 0 } },
	whoosh_light = {
		{ 9120742716, 0.3, 0.92, 1.1, 0.538, 0.01 },
		{ 9126013644, 0.5, 0.92, 1.1, 0.46, 0.03 },
		{ 9126283272, 0.8, 0.92, 1.1, 0.577, 0.17 },
	},
	whoosh_heavy = {
		{ 9120728815, 0.7, 0.9, 1.05, 0.666, 0.01 },
		{ 9120729007, 0.83, 0.9, 1.05, 0.65, 0.01 },
		{ 9120728883, 0.68, 0.9, 1.05, 0.877, 0.03 },
	},
	hit_heavy = {
		{ 9117969687, 0.85, 0.88, 1.02, 0.618, 0 },
		{ 9117969878, 0.75, 0.88, 1.02, 0.579, 0.01 },
		{ 9117971636, 1.36, 0.88, 1.02, 1.685, 0.18 },
	},
	bass_boom = {
		{ 1837830084, 0.6, 0.9, 1, 4, 0 },
		{ 9113552058, 1.05, 0.9, 1, 3.704, 0.42 },
		{ 9125402735, 1, 0.9, 1, 2.882, 0 },
	},
	fire_ignite = {
		{ 9117988736, 0.86, 0.94, 1.08, 0.648, 0.1 },
		{ 9117987817, 0.7, 0.94, 1.08, 0.807, 0.1 },
		{ 9117987278, 0.52, 0.94, 1.08, 1.163, 0.37 },
	},
	fireball_launch = {
		{ 9114428740, 1.12, 0.95, 1.08, 3.989, 0.42 },
		{ 9125445726, 0.7, 0.95, 1.08, 3.72, 0.41 },
		{ 9117983605, 0.48, 0.95, 1.08, 1.483, 0.3 },
	},
	fire_explosion_small = {
		{ 9119236749, 0.85, 0.92, 1.06, 2.246, 0.01 },
		{ 9119236757, 1.25, 0.92, 1.06, 2.657, 0 },
		{ 9125616715, 0.51, 0.92, 1.06, 1.212, 0.1 },
	},
	fire_explosion_big = {
		{ 9117876706, 1.21, 0.9, 1.02, 4.859, 0.12 },
		{ 9117876319, 1, 0.9, 1.02, 5.134, 0.28 },
		{ 9117876774, 0.89, 0.9, 1.02, 4.768, 0.61 },
	},
	fire_whoosh = {
		{ 9114446852, 0.65, 0.92, 1.08, 0.832, 0.05 },
		{ 9114446183, 1.12, 0.92, 1.08, 0.725, 0.23 },
		{ 9114446802, 0.7, 0.92, 1.08, 1.15, 0.12 },
	},
	flame_loop = { { 9082326368, 0.92, 0.97, 1.03, 6, 0 }, { 111280053910468, 0.71, 0.97, 1.03, 7.385, 0 } },
	rock_debris = {
		{ 9125884196, 0.58, 0.92, 1.08, 1.492, 0.42 },
		{ 9125884515, 0.6, 0.92, 1.08, 2.164, 0.6 },
		{ 9125869141, 0.82, 0.92, 1.08, 1.506, 0 },
	},
	ground_crack = {
		{ 9119050283, 0.71, 0.9, 1.05, 1.376, 0.13 },
		{ 9119050772, 1.22, 0.9, 1.05, 1.168, 0.08 },
		{ 9119050286, 0.8, 0.9, 1.05, 1.196, 0.04 },
	},
	charge_up = {
		{ 9125980435, 1.12, 0.96, 1.04, 1.355, 0.17 },
		{ 9125973984, 0.52, 0.96, 1.04, 1.429, 0.09 },
		{ 9125980459, 0.7, 0.96, 1.04, 1.771, 0.13 },
	},
}

Kit.SOUNDS = SOUNDS -- AbilityFx adds its roles

-- Parts under the camera ----------------------------------------------------------------------------------------------

local folder: Folder? = nil
local host: Part? = nil

local function hidden(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	return part
end

-- The folder dies with the camera it sits under, so make a new one when the camera changed.
function Kit.folder(): Folder
	local current = folder
	if current and current.Parent == workspace.CurrentCamera then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "Fx"
	created.Parent = workspace.CurrentCamera
	folder = created
	host = nil
	return created
end

-- An invisible anchored part; the caller destroys it.
function Kit.part(name: string): Part
	local part = hidden(name)
	part.Parent = Kit.folder()
	return part
end

local function getHost(): Part
	local parent = Kit.folder()
	local current = host
	if current and current.Parent == parent then
		return current
	end
	local created = hidden("Host")
	created.Parent = parent
	host = created
	return created
end

-- Emitters --------------------------------------------------------------------------------------------------------------

export type Spec = {
	texture: string,
	book: { string }?, -- { name, ink } of a drawn sheet (AbilityFx/Books); `texture` is the fallback
	size: { number }, -- studs at scale 1, over the particle's life
	life: { number }, -- min, max seconds
	speed: { number }, -- min, max studs per second
	rate: number?,
	spread: number?,
	accel: Vector3?,
	drag: number?,
	rot: { number }?,
	rotSpeed: { number }?,
	emission: number?, -- LightEmission
	brightness: number?,
	tint: Color3?, -- replaces the colour a caller passes
	shades: { number }?, -- colour over life: + lighter, - darker
	alpha: { number }?, -- transparency over life
	orient: Enum.ParticleOrientation?,
	stretch: number?, -- thin and long along its way (a spark), 0 is round
	flipbook: boolean?, -- false = a looping flipbook; default plays once over the life
	zOffset: number?,
	grid: Enum.ParticleFlipbookLayout?, -- for a flipbook that is not in GRID
	locked: boolean?, -- the particles move with what they come from
}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()

local function sequence(values: { number }, scale: number): NumberSequence
	local points = table.create(#values)
	for index, value in values do
		points[index] = NumberSequenceKeypoint.new((index - 1) / math.max(#values - 1, 1), value * scale)
	end
	return if #points == 1 then NumberSequence.new(values[1] * scale) else NumberSequence.new(points)
end

local function colors(spec: Spec, color: Color3): ColorSequence
	local base = spec.tint or color
	local shades: { number } = spec.shades or { 0.6, 0, -0.3 }
	local points = table.create(#shades)
	for index, shade in shades do
		local mixed = if shade >= 0 then base:Lerp(WHITE, shade) else base:Lerp(BLACK, -shade)
		points[index] = ColorSequenceKeypoint.new((index - 1) / math.max(#shades - 1, 1), mixed)
	end
	return if #points == 1 then ColorSequence.new(points[1].Value) else ColorSequence.new(points)
end

-- An emitter that is off and has no parent: for one that is worn (the caller sets `Rate`, `Enabled` and `Parent`).
function Kit.emitter(spec: Spec, color: Color3, scale: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = spec.texture
	emitter.Rate = spec.rate or 20
	emitter.Lifetime = NumberRange.new(spec.life[1], spec.life[2])
	emitter.Transparency = sequence(spec.alpha or { 0, 0.2, 1 }, 1)
	local spread = spec.spread or 180
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = spec.accel or Vector3.zero
	emitter.Drag = spec.drag or 0
	if spec.rot then
		emitter.Rotation = NumberRange.new(spec.rot[1], spec.rot[2])
	end
	if spec.rotSpeed then
		emitter.RotSpeed = NumberRange.new(spec.rotSpeed[1], spec.rotSpeed[2])
	end
	emitter.LightEmission = spec.emission or 0.6
	emitter.LightInfluence = 0
	emitter.Brightness = spec.brightness or 1.5
	emitter.ZOffset = (spec.zOffset or 0) * math.max(scale, 1)
	emitter.Orientation = spec.orient or Enum.ParticleOrientation.FacingCamera
	emitter.LockedToPart = spec.locked == true
	if spec.stretch then
		emitter.Squash = NumberSequence.new(spec.stretch)
	end
	local grid = spec.grid or GRID[spec.texture]
	if grid then
		-- a flipbook sheet: once over each particle's life, or looping at 24 fps from a random frame
		emitter.FlipbookLayout = grid
		emitter.FlipbookMode = if spec.flipbook == false
			then Enum.ParticleFlipbookMode.Loop
			else Enum.ParticleFlipbookMode.OneShot
		emitter.FlipbookFramerate = NumberRange.new(24)
		emitter.FlipbookStartRandom = spec.flipbook == false
	end
	emitter.Color = colors(spec, color)
	local book = if spec.book then Books.get(spec.book[1], spec.book[2]) else nil
	if book then -- drawn in its own colours: no tint and no added light
		emitter.TextureContent = Content.fromObject(book.image)
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		emitter.FlipbookMode = if book.loop then Enum.ParticleFlipbookMode.Loop else Enum.ParticleFlipbookMode.OneShot
		emitter.FlipbookFramerate = NumberRange.new(18)
		emitter.FlipbookStartRandom = book.loop
		emitter.Color = ColorSequence.new(WHITE)
		emitter.LightEmission, emitter.Brightness = 0, 1.2
	end
	emitter.Size = sequence(spec.size, scale)
	emitter.Speed = NumberRange.new(spec.speed[1] * scale, spec.speed[2] * scale)
	return emitter
end

export type Unit = { attachment: Attachment, emitter: ParticleEmitter, rate: number, carry: number }

local streams: { Unit } = {}

local function newUnit(spec: Spec, frame: CFrame, color: Color3, scale: number): Unit
	local attachment = Instance.new("Attachment")
	local emitter = Kit.emitter(spec, color, scale)
	emitter.Parent = attachment
	attachment.Parent = getHost()
	attachment.WorldCFrame = frame
	return { attachment = attachment, emitter = emitter, rate = 0, carry = 0 }
end

-- One burst of `amount` particles at `frame` (they leave along its up axis).
function Kit.burst(spec: Spec, frame: CFrame, color: Color3, scale: number, amount: number)
	local unit = newUnit(spec, frame, color, scale)
	unit.emitter:Emit(amount)
	DebrisService:AddItem(unit.attachment, spec.life[2] + 0.1)
end

-- A burst whose particles fly along `frame`'s up axis at `slow` to `fast` studs per second (a line of lights).
function Kit.shoot(spec: Spec, frame: CFrame, color: Color3, amount: number, slow: number, fast: number)
	local unit = newUnit(spec, frame, color, 1)
	unit.emitter.Speed = NumberRange.new(slow, fast)
	unit.emitter:Emit(amount)
	DebrisService:AddItem(unit.attachment, spec.life[2] + 0.1)
end

-- A continuous stream, fed by hand each frame (an emitter's own Rate is thinned at low graphics quality). The caller
-- moves unit.attachment and ends it with Kit.finish.
function Kit.stream(spec: Spec, frame: CFrame, color: Color3, scale: number, rate: number): Unit
	local unit = newUnit(spec, frame, color, scale)
	unit.rate = rate
	unit.carry = 1 -- the first particle appears at once
	table.insert(streams, unit)
	return unit
end

function Kit.finish(unit: Unit)
	local index = table.find(streams, unit)
	if index then
		table.remove(streams, index)
	end
	DebrisService:AddItem(unit.attachment, unit.emitter.Lifetime.Max + 0.1)
end

-- A moving point that leaves a soft streak behind it: move `part`, end it with Kit.dropTrail.
function Kit.trail(position: Vector3, color: Color3, width: number, life: number): Part
	local part = Kit.part("Trail")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, width / 2, 0), Vector3.new(0, -width / 2, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.FaceCamera = true
	trail.Texture = T.ray
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.LightEmission = 0.6
	trail.LightInfluence = 0
	trail.Brightness = 2
	trail.Lifetime = life
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0.35)
	trail.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color)
	a0.Parent, a1.Parent, trail.Parent = part, part, part
	part.Position = position
	return part
end

function Kit.dropTrail(part: Part)
	local trail = part:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = false
		DebrisService:AddItem(part, trail.Lifetime)
	else
		part:Destroy()
	end
end

-- A short flash of light.
function Kit.flash(position: Vector3, color: Color3, range: number)
	local attachment = Instance.new("Attachment")
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Color = color
	light.Range = math.clamp(range, 8, 24)
	light.Brightness = 3
	light.Parent = attachment
	attachment.Parent = getHost()
	attachment.WorldPosition = position
	TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 0 }):Play()
	DebrisService:AddItem(attachment, 0.3)
end

-- Shapes: solid meshes that carry a silhouette (rings, domes, cones, balls) -----------------------------------------------

export type ShapeOptions = {
	cframe: CFrame,
	from: Vector3, -- size in studs at the start
	to: Vector3, -- size at the end of its life
	color: Color3,
	life: number,
	alpha: { number }?, -- transparency at start, (middle,) end; default 0, 1
	material: Enum.Material?, -- default Neon
	spin: number?, -- degrees per second about its up axis
	drift: Vector3?, -- studs per second
	ride: BasePart?, -- moves with this part: `cframe` is then measured from its middle, never turned by it
	base: boolean?, -- grows up from `cframe` (a dome on the ground) instead of round it
}
type Shape = { part: Part, kind: string, options: ShapeOptions, age: number }

local MAX_SHAPES = 60
local NEAR_FADE = 3 -- a shape fades out within this many studs of the camera eye, so it never fills the screen
local shapes: { Shape } = {}

local function alphaAt(points: { number }, t: number): number
	if #points == 1 then
		return points[1]
	end
	local span = t * (#points - 1)
	local index = math.clamp(math.floor(span) + 1, 1, #points - 1)
	return points[index] + (points[index + 1] - points[index]) * (span - (index - 1))
end

local function applyShape(shape: Shape)
	local options = shape.options
	local t = math.clamp(shape.age / options.life, 0, 1)
	local settle = 1 - (1 - t) ^ 3
	local scale = options.from:Lerp(options.to, settle)
	local mesh = shape.part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
	mesh.Scale = scale / (NATIVE[shape.kind] or Vector3.one)
	local cframe = options.cframe
	if options.ride then
		cframe += options.ride.Position
	end
	if options.base then
		cframe *= CFrame.new(0, scale.Y / 2, 0)
	end
	if options.drift then
		cframe += options.drift * shape.age
	end
	if options.spin then
		cframe *= CFrame.Angles(0, math.rad(options.spin) * shape.age, 0)
	end
	shape.part.CFrame = cframe
	local alpha = alphaAt(options.alpha or { 0, 1 }, t)
	local camera = workspace.CurrentCamera
	if camera then
		local eye = cframe:PointToObjectSpace(camera.CFrame.Position)
		local outside = Vector3.new(
			math.max(math.abs(eye.X) - scale.X / 2, 0),
			math.max(math.abs(eye.Y) - scale.Y / 2, 0),
			math.max(math.abs(eye.Z) - scale.Z / 2, 0)
		)
		alpha += (1 - alpha) * (1 - math.clamp(outside.Magnitude / NEAR_FADE, 0, 1))
	end
	shape.part.Transparency = alpha
end

-- Shows one shape for `options.life` seconds ("ring", "cone", "dome", "whirl", "twist" or "ball").
function Kit.shape(kind: string, options: ShapeOptions)
	if #shapes >= MAX_SHAPES then
		return
	end
	local part = Kit.part("Shape")
	part.Size = Vector3.one
	part.Color = options.color
	part.Material = options.material or Enum.Material.Neon
	local mesh = Instance.new("SpecialMesh")
	if MESH[kind] then
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = MESH[kind]
	else
		mesh.MeshType = PRIMITIVE[kind]
	end
	mesh.Parent = part
	local shape: Shape = { part = part, kind = kind, options = options, age = 0 }
	applyShape(shape)
	table.insert(shapes, shape)
end

-- Where things stand in the world ------------------------------------------------------------------------------------------

export type Floor = { position: Vector3, normal: Vector3, color: Color3, material: Enum.Material }

local TARGET_TAGS = { "FireballTarget", "Enemy", "TrainingDummy" }
local GROUND_LIFT = 0.15
local DEFAULT_ROCK = Color3.fromRGB(120, 108, 96)
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
local filterAt = 0

-- The first solid thing on the way; bodies and effects are ignored.
function Kit.ray(from: Vector3, move: Vector3): RaycastResult?
	local now = os.clock()
	if now - filterAt > 0.5 then
		filterAt = now
		local ignore: { Instance } = { workspace.CurrentCamera }
		for _, tag in TARGET_TAGS do
			table.move(CollectionService:GetTagged(tag), 1, #CollectionService:GetTagged(tag), #ignore + 1, ignore)
		end
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(ignore, player.Character)
			end
		end
		floorParams.FilterDescendantsInstances = ignore
	end
	return workspace:Raycast(from, move, floorParams)
end

-- A ray straight down from just above `position`.
local function castDown(position: Vector3, depth: number): RaycastResult?
	return Kit.ray(position + Vector3.new(0, 1, 0), Vector3.new(0, -depth, 0))
end

-- A CFrame at `position` whose up axis is `direction` (emitters send their particles along up).
function Kit.facing(position: Vector3, direction: Vector3): CFrame
	local hint = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAlong(position, direction, hint) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- The floor under a point, just lifted, so rings lie on the ground and not on a head.
function Kit.ground(position: Vector3, depth: number?): Vector3
	local result = castDown(position, depth or 14)
	return (if result then result.Position else position) + Vector3.new(0, GROUND_LIFT, 0)
end

-- The floor under a point and what it is made of (rocks thrown from it take its colour), or nil over a void.
function Kit.floor(position: Vector3): Floor?
	local hit = castDown(position + Vector3.new(0, 2, 0), 18)
	if hit == nil then
		return nil
	end
	local color = DEFAULT_ROCK
	local instance = hit.Instance
	if instance:IsA("Terrain") then
		local ok, terrainColor = pcall(instance.GetMaterialColor, instance, hit.Material)
		color = if ok then terrainColor else DEFAULT_ROCK
	elseif instance:IsA("BasePart") then
		color = instance.Color
	end
	local material = if hit.Material == Enum.Material.Air or hit.Material == Enum.Material.Water
		then Enum.Material.Slate
		else hit.Material
	return { position = hit.Position, normal = hit.Normal, color = color, material = material }
end

-- The end of a body's arm (side 1 right, -1 left), R15 or R6. nil if the body has lost that arm or never had one.
function Kit.arm(body: Model, side: number): Vector3?
	local hand = body:FindFirstChild(if side == -1 then "LeftHand" else "RightHand")
	if hand and hand:IsA("BasePart") and hand.Transparency < 1 then
		return hand.Position
	end
	local arm = body:FindFirstChild(if side == -1 then "Left Arm" else "Right Arm")
	if arm and arm:IsA("BasePart") and arm.Transparency < 1 then
		return (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil
end

-- The caster's right hand (side -1: left; or both hands' middle). A person whose hand is gone still casts: the point is
-- then in the air where the hand would be held. A body that never had arms gives its root.
function Kit.hand(caster: Model, twoHanded: boolean, side: number?): Vector3?
	local root = caster.PrimaryPart
	local person = caster:FindFirstChild("Torso") or caster:FindFirstChild("UpperTorso")
	local function at(which: number): Vector3?
		local tip = Kit.arm(caster, which)
		if tip == nil and root and person then
			return root.CFrame:PointToWorldSpace(Vector3.new(1.5 * which, 0.4, -1.6))
		end
		return tip
	end
	local right, left = at(1), at(-1)
	if twoHanded and right and left then
		return (right + left) / 2
	end
	return (if side == -1 then left else right) or right or (if root then root.Position else nil)
end

-- True if the local player's character is within `range` studs of `position`.
function Kit.nearMe(position: Vector3, range: number): boolean
	local character = Players.LocalPlayer.Character
	local root = if character then character.PrimaryPart else nil
	return root ~= nil and (root.Position - position).Magnitude <= range
end

-- Ground damage: rocks that punch up out of the floor, rocks flung through the air, flat marks -----------------------------

type Rock = {
	part: Part,
	age: number,
	life: number, -- including the sink at the end
	from: CFrame, -- rim rocks: buried pose; flung rocks: current pose
	to: CFrame, -- rim rocks: raised pose
	velocity: Vector3?, -- flung rocks only
	spin: Vector3,
	size: Vector3,
}
type Mark = { part: Part, decal: Decal, age: number, life: number, alpha: number }

local MAX_ROCKS = 72
local MAX_MARKS = 10
local GRAVITY = 70
local RISE = 0.12 -- seconds a rim rock takes to punch up
local SINK = 1.2 -- seconds a rock takes to sink away
local MARK_FADE = 1
local rocks: { Rock } = {}
local marks: { Mark } = {}

-- Torn ground reads as rock, never as a plastic toy brick.
local PLASTIC = { [Enum.Material.Plastic] = true, [Enum.Material.SmoothPlastic] = true }
local function newRock(floor: Floor, size: Vector3): Part?
	if #rocks >= MAX_ROCKS then
		return nil
	end
	local part = Kit.part("Rock")
	part.Size = size
	-- never as black as a dark road, or a crater reads as a hole
	part.Color = floor.color:Lerp(Color3.fromRGB(150, 118, 96), 0.3):Lerp(Color3.new(), math.random() * 0.25)
	part.Material = if PLASTIC[floor.material] then Enum.Material.Slate else floor.material
	part.Transparency = 0
	return part
end

-- A ring of `amount` rocks (or flat `slabs`) punched up round the floor point, held `linger` seconds, then sunk.
function Kit.crater(floor: Floor, radius: number, amount: number, linger: number, slabs: boolean)
	local turn = math.random() * math.pi * 2
	for index = 1, amount do
		local angle = turn + index / amount * math.pi * 2 + (math.random() - 0.5) * 0.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local size, tilt, reach, buried, lift
		if slabs then
			local wide = math.min(radius * (0.35 + math.random() * 0.2), 3.4)
			size = Vector3.new(wide, 0.8 + radius * 0.06, wide * (0.6 + math.random() * 0.4))
			tilt = CFrame.Angles(math.rad(35 + math.random() * 30), 0, math.rad((math.random() - 0.5) * 20))
			reach, buried, lift = 0.6 + math.random() * 0.35, wide * 0.6, wide * 0.1
		else
			local big = radius * (0.18 + math.random() * 0.14)
			size = Vector3.new(big * (0.8 + math.random() * 0.5), big * (1 + math.random() * 0.6), big)
			tilt = CFrame.Angles(-math.rad(25 + math.random() * 30), 0, 0)
			reach, buried, lift = 0.75 + math.random() * 0.3, size.Y, size.Y * 0.2
		end
		local part = newRock(floor, size)
		if part == nil then
			return
		end
		local raised = CFrame.lookAlong(floor.position + out * radius * reach, out) * tilt
		local camera = workspace.CurrentCamera
		local view = if camera then camera.CFrame.Position - floor.position else Vector3.zero
		view = Vector3.new(view.X, 0, view.Z)
		if view.Magnitude > 0.1 and view.Magnitude < 32 and out:Dot(view.Unit) > 0.25 then
			part:Destroy() -- it would stand in front of the camera
			continue
		end
		table.insert(rocks, {
			part = part,
			age = 0,
			life = linger + SINK,
			from = raised - Vector3.new(0, buried, 0),
			to = raised + Vector3.new(0, lift, 0),
			spin = Vector3.zero,
			size = size,
		})
	end
end

-- Rocks thrown up and out from the floor point at up to `speed` studs per second; they fall, then shrink away.
function Kit.fling(floor: Floor, amount: number, speed: number, scale: number)
	for _ = 1, amount do
		local big = scale * (0.4 + math.random() * 0.6)
		local size = Vector3.new(big, big * (0.7 + math.random() * 0.5), big)
		local part = newRock(floor, size)
		if part == nil then
			return
		end
		local angle = math.random() * math.pi * 2
		local velocity = Vector3.new(math.cos(angle), 0, math.sin(angle)) * speed * (0.3 + math.random() * 0.5)
			+ Vector3.new(0, speed * (0.7 + math.random() * 0.5), 0)
		local start = CFrame.new(floor.position + Vector3.new(0, big, 0))
			* CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		table.insert(rocks, {
			part = part,
			age = 0,
			life = 0.9 + math.random() * 0.4 + SINK,
			from = start,
			to = start,
			velocity = velocity,
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18,
			size = size,
		})
	end
end

-- A flat mark on the floor (scorch, cracks) `size` studs across, held `life` seconds, then faded out.
function Kit.mark(floor: Floor, texture: string, size: number, life: number, color: Color3?, alpha: number?)
	while #marks >= MAX_MARKS do
		local oldest = table.remove(marks, 1) :: Mark
		oldest.part:Destroy()
	end
	local part = Kit.part("Mark")
	part.Size = Vector3.new(size, 0.05, size)
	-- lying on the floor, turned at random so repeated marks do not line up
	part.CFrame = Kit.facing(floor.position + floor.normal * 0.06, floor.normal)
		* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = texture
	decal.Color3 = color or WHITE
	decal.Transparency = alpha or 0
	decal.Parent = part
	table.insert(marks, { part = part, decal = decal, age = 0, life = life, alpha = alpha or 0 })
end

local function stepRock(rock: Rock, dt: number): boolean
	rock.age += dt
	local part = rock.part
	if rock.age >= rock.life or part.Parent == nil then
		return false
	end
	local sinking = math.clamp((rock.age - (rock.life - SINK)) / SINK, 0, 1)
	local velocity = rock.velocity
	if velocity then
		velocity -= Vector3.new(0, GRAVITY * dt, 0)
		rock.velocity = velocity
		local spin = rock.spin * dt
		rock.from = (rock.from + velocity * dt) * CFrame.Angles(spin.X, spin.Y, spin.Z)
		part.CFrame = rock.from
		part.Size = rock.size * (1 - sinking)
	else
		local rise = math.clamp(rock.age / RISE, 0, 1)
		local pose = rock.from:Lerp(rock.to, 1 - (1 - rise) ^ 3)
		part.CFrame = pose - Vector3.new(0, rock.size.Y * 1.2 * sinking, 0)
	end
	return true
end

-- Sound ---------------------------------------------------------------------------------------------------------------------

local ROLL_MIN = 12 -- studs at full volume
local ROLL_MAX = 120 -- studs where a sound is gone
local lastVariant: { [string]: number } = {}

-- Every effect sound runs through one limiter: layers that are fine alone clip together when they land beside the listener.
local mix: SoundGroup? = nil
local function getMix(): SoundGroup
	if mix then
		return mix
	end
	local group = Instance.new("SoundGroup")
	group.Name = "Effects"
	group.Volume = 0.9
	local limiter = Instance.new("CompressorSoundEffect")
	limiter.Threshold = -3 -- lower flattens the big blows down to the small ones
	limiter.Ratio = 12
	limiter.Attack = 0.001
	limiter.Release = 0.12
	limiter.GainMakeup = 0
	limiter.Parent = group
	group.Parent = game:GetService("SoundService")
	mix = group
	return group
end

export type SoundOptions = { volume: number?, pitch: number? }
export type Handle = { stop: (self: Handle, fade: number?) -> () }
local NO_HANDLE: Handle = { stop = function() end }

local function startSound(role: string, at: Vector3 | BasePart, looped: boolean, options: SoundOptions?): Sound?
	local variants = SOUNDS[role]
	if variants == nil or variants[1][1] == 0 then -- 0: made, but not uploaded yet
		return nil
	end
	-- never the same variant twice in a row
	local index = math.random(#variants)
	if index == lastVariant[role] then
		index = index % #variants + 1
	end
	lastVariant[role] = index
	local variant = variants[index]
	local sound = Instance.new("Sound")
	sound.Name = role
	sound.SoundGroup = getMix()
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = ROLL_MIN
	sound.RollOffMaxDistance = ROLL_MAX
	local pitch = (variant[3] + math.random() * (variant[4] - variant[3]))
		* (if options and options.pitch then options.pitch else 1)
	sound.SoundId = asset(variant[1])
	local gain = AudioMix.BUSES.Sfx * AudioMix.BUSES.Master
	sound.Volume = variant[2] * (if options and options.volume then options.volume else 1) * gain
	sound.PlaybackSpeed = pitch
	sound.Looped = looped
	sound.TimePosition = variant[6]
	if looped and variant[6] > 0 then -- one of many sounds in a file: only its own stretch goes round
		sound.PlaybackRegionsEnabled = true
		sound.LoopRegion = NumberRange.new(variant[6], variant[5])
	end
	local holder: Instance
	if typeof(at) == "Instance" then
		holder = at
		sound.Parent = at
	else
		local attachment = Instance.new("Attachment")
		attachment.Parent = getHost()
		attachment.WorldPosition = at
		holder = attachment
		sound.Parent = attachment
		if not looped then
			DebrisService:AddItem(attachment, (variant[5] - variant[6]) / pitch + 0.2)
		end
	end
	if not looped then
		DebrisService:AddItem(sound, (variant[5] - variant[6]) / pitch + 0.2)
	end
	sound:Play()
	return if holder then sound else nil
end

-- A 3D one-shot at a point, or riding a part. Sound never breaks an effect: a failure is silence.
function Kit.play(role: string, at: Vector3 | BasePart, options: SoundOptions?): Sound?
	local ok, sound = pcall(startSound, role, at, false, options)
	return if ok then sound else nil
end

-- A 3D loop riding a part; handle:stop(fade) fades it out.
function Kit.loop(role: string, at: BasePart, options: SoundOptions?): Handle
	local ok, sound = pcall(startSound, role, at, true, options)
	if not ok or sound == nil then
		return NO_HANDLE
	end
	local loopSound: Sound = sound
	local stopped = false
	return {
		stop = function(_self: Handle, fade: number?)
			if stopped then
				return
			end
			stopped = true
			local seconds = fade or 0.25
			TweenService:Create(loopSound, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
			DebrisService:AddItem(loopSound, seconds + 0.05)
		end,
	}
end

-- The frame loop ---------------------------------------------------------------------------------------------------------------

local function step(dt: number)
	-- after a frame hitch a stream catches up by at most 0.1 s, not with one big burst in one spot
	local streamDt = math.min(dt, 0.1)
	for _, unit in streams do
		unit.carry += unit.rate * streamDt
		local amount = math.floor(unit.carry)
		if amount > 0 then
			unit.carry -= amount
			unit.emitter:Emit(amount)
		end
	end
	for index = #shapes, 1, -1 do
		local shape = shapes[index]
		shape.age += dt
		if shape.age >= shape.options.life or shape.part.Parent == nil then
			table.remove(shapes, index)
			shape.part:Destroy()
		else
			applyShape(shape)
		end
	end
	for index = #rocks, 1, -1 do
		local rock = rocks[index]
		if not stepRock(rock, dt) then
			table.remove(rocks, index)
			rock.part:Destroy()
		end
	end
	for index = #marks, 1, -1 do
		local mark = marks[index]
		mark.age += dt
		if mark.age >= mark.life or mark.part.Parent == nil then
			table.remove(marks, index)
			mark.part:Destroy()
		else
			local fade = math.clamp((mark.age - (mark.life - MARK_FADE)) / MARK_FADE, 0, 1)
			mark.decal.Transparency = mark.alpha + (1 - mark.alpha) * fade
		end
	end
end

-- Draws the trail's picture once, as good as invisible, before the eye: until it has been drawn the first trail is a
-- solid slab (PreloadAsync alone does not help).
local function warm()
	local part = Kit.part("Warm")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-0.5, 0, 0), Vector3.new(0.5, 0, 0)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera, beam.Texture = true, T.ray
	beam.Transparency = NumberSequence.new(0.98)
	a0.Parent, a1.Parent, beam.Parent = part, part, part
	local drawing = RunService.PreRender:Connect(function()
		part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
	end)
	task.delay(10, function()
		drawing:Disconnect()
		part:Destroy()
	end)
end

function Kit.start()
	RunService.RenderStepped:Connect(step)
	warm()
end

return Kit
