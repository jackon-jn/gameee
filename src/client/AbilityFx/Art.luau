--!strict
-- Pictures for ability effects: plain asset ids (particles, beams, trails) and code-painted ones for flat parts.
-- STAND-INS: every id here. None is our own painted set: that set is made by art/abilities/paint.py and waits for an
-- upload; when it is uploaded, put the new ids under the same keys. Closest in look already: IMAGE.glow, ringBroken,
-- impactBurst, ember, cloud; BOOK.fire, burst, smoke; MARK.crack, scorch; STRIP.ray.
-- Art.draw(decal, "circleFire") gives a flat part the real drawing (keys: Art.PAINTED). The engine shows an
-- EditableImage on Decal, Texture, MeshPart and SurfaceAppearance only, never on ParticleEmitter, Beam or Trail.
local ArtPaint = require(script.Parent.ArtPaint)

local Art = {}

local function id(n: number): string
	return `rbxassetid://{n}`
end

local GLOW, RING, STAR = id(126019832229202), id(116604875426361), id(121094234995450)
local STREAK, PUFF, RAY = id(78137628214357), id(140176376084070), id(79892533546000)
local CRACK, SPLAT = id(93394838966505), id(123456005118471)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local DISC = "rbxasset://textures/whiteCircle.png"

export type Book = { image: string, layout: Enum.ParticleFlipbookLayout }

-- One picture: particles, or a Decal.
Art.IMAGE = {
	glow = GLOW,
	glint = SPARKLE,
	impactBurst = STAR,
	impactInk = STAR,
	speedLines = STAR,
	ringSoft = RING,
	ringThin = RING,
	ringDouble = RING,
	ringBroken = RING,
	stabStreak = STREAK,
	slashClean = STREAK,
	slashFlame = STREAK,
	slashWind = STREAK,
	slashFull = RING,
	brush = STREAK,
	cloud = PUFF,
	spark = STREAK,
	ember = STREAK,
	star = SPARKLE,
	snow = SPARKLE,
	drop = DISC,
	bubble = DISC,
	petal = DISC,
	leaf = DISC,
	feather = STREAK,
	shard = STREAK,
	butterfly = SPARKLE,
	note = SPARKLE,
	page = DISC,
	pulse = RING,
	coin = DISC,
	cog = RING,
	eye = GLOW,
	moon = GLOW,
	ghost = PUFF,
	knot = GLOW,
} :: { [string]: string }

-- Animated particles: set Texture, FlipbookLayout, and FlipbookMode OneShot.
local GRID = Enum.ParticleFlipbookLayout.Grid8x8
local FLAME, SMOKE, BURST = id(120009833177187), id(71717179825273), id(115918463288486)
Art.BOOK = {
	fire = { image = FLAME, layout = GRID },
	wisp = { image = FLAME, layout = GRID },
	smoke = { image = SMOKE, layout = GRID },
	dust = { image = SMOKE, layout = GRID },
	burst = { image = BURST, layout = GRID },
} :: { [string]: Book }

-- Beams and trails, picture length along the beam. A beam has no width curve: to close it to a point at both ends use
-- two beams that meet (Width 0 to w, then w to 0), or a Trail with WidthScale 0, 1, 0.
Art.STRIP = {
	flame = RAY,
	lightning = RAY,
	water = RAY,
	wind = RAY,
	rope = RAY,
	thread = RAY,
	ink = RAY,
	energy = RAY,
	chain = RAY,
	vine = RAY,
	sound = RAY,
	ray = RAY,
	ribbon = RAY,
	stars = RAY,
	smoke = RAY,
} :: { [string]: string }

-- Magic circle of each type.
Art.CIRCLE = {} :: { [string]: string }
for _, name in { "fire", "water", "ice", "lightning", "wind", "earth", "nature", "light", "time", "space", "shadow" } do
	Art.CIRCLE[name] = RING
end
for _, name in { "blood", "sound", "illusion", "spirit", "stars", "ink", "threads", "mirrors", "metal", "poison" } do
	Art.CIRCLE[name] = RING
end

-- Ground marks.
Art.MARK = {
	crack = CRACK,
	scorch = GLOW,
	frost = CRACK,
	ripple = RING,
	ink = SPLAT,
	shadow = GLOW,
	flowers = SPLAT,
	stars = RING,
	runes = RING,
	poison = SPLAT,
} :: { [string]: string }

-- Empty: no effect mesh is made yet, since none can be uploaded.
Art.MESH = {} :: { [string]: string }

-- Names Art.paint and Art.draw know.
Art.PAINTED = ArtPaint.NAMES

-- The plain asset id for a painted name such as "circleFire", "markCrack" or "slashClean".
function Art.standIn(name: string): string
	local kind, rest = name:match("^(%l+)(%u.*)$")
	local key = if rest then rest:sub(1, 1):lower() .. rest:sub(2) else ""
	local list = if kind == "circle" then Art.CIRCLE elseif kind == "mark" then Art.MARK else Art.IMAGE
	return list[key] or Art.IMAGE[name] or GLOW
end

-- The painted picture, or nil when the engine refuses or no picture is free. Yields the first time. Shared: never
-- draw on it or destroy it. It may be painted over ArtPaint.KEEP seconds after the last call for it.
Art.paint = ArtPaint.get

-- Shows `name` on a Decal, Texture or MeshPart: the painting when there is one, else the stand-in. Does not yield.
function Art.draw(target: Decal | MeshPart, name: string)
	local face = target :: any -- both kinds have TextureContent
	local ready = ArtPaint.ready(name)
	if ready then
		face.TextureContent = Content.fromObject(ready)
		return
	end
	face.TextureContent = Content.fromUri(Art.standIn(name))
	task.spawn(function()
		local image = ArtPaint.get(name)
		if image and target.Parent then
			face.TextureContent = Content.fromObject(image)
		end
	end)
end

return Art
