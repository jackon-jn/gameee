--!strict
-- How much each weather, place and movement effect draws, on the best PC and on a phone, in one place. Pure: the spec
-- adds these numbers up with what else runs round the player and holds them under CAPS. `scale` is always
-- WeatherConfig.particleScale: 1 on the best PC, TOUCH_SCALE on any phone and on the lowest tier.
local MountConfig = require(script.Parent.MountConfig)
local VisualDirection = require(script.Parent.VisualDirection)
local VolumetricConfig = require(script.Parent.VolumetricConfig)
local WeatherConfig = require(script.Parent.WeatherConfig)

local EffectBudget = {}

export type Pair = { pc: number, phone: number }
-- One emitter that stands in the world: the rate it was built with, its largest puff in studs, and the share of that
-- rate it runs at now, 0 when it is off.
export type Standing = { rate: number, size: number, share: number }
export type Fire = { away: number, emitters: { Standing } } -- all the emitters of one fire, forge or lift

-- What may run at once round one player. perSecond: sustained particles; large: puffs over 10 studs.
EffectBudget.CAPS = {
	perSecond = { pc = 400, phone = 120 },
	emitters = { pc = 30, phone = 12 },
	alive = { pc = 1500, phone = 400 },
	large = { pc = 40, phone = 12 },
	beams = { pc = 48, phone = 20 },
}

-- A PC surfing at sea stays over CAPS.perSecond, alone and `beside` a second rider: the board's foam and the sun on the
-- water were there before, and fewer, larger foam discs read as coins (seen in Studio). So these two may not grow.
EffectBudget.SEA_PC = {
	storm = { alone = 575, beside = 710 },
	clear = { alone = 615, beside = 750 },
}

-- Particles per second, and the longest a particle lives in seconds.
EffectBudget.RATES = {
	Gale = { pc = 6, phone = 2 }, -- a blizzard's long wind lines
	Embers = { pc = 10, phone = 4 }, -- over the volcano and in the underworld
	SkyDust = { pc = 8, phone = 3 }, -- gold dust on the sky isles
	RedMist = { pc = 0.7, phone = 0.35 }, -- the underworld's floor: 7 puffs alive on a PC
	ValleyMist = { pc = 1.5, phone = 0.3 }, -- per box in a ravine; a phone runs only the nearest box
	Vent = { pc = 3, phone = 1.5 }, -- bubbles, per vent
	Swimmer = { pc = 7, phone = 7 }, -- bubbles, per swimmer under water
	SeaGlints = { pc = 260, phone = 40 }, -- sun on the open sea, by day in dry weather
	-- gold dust at the waystone beside you; none on a phone, which is at its 12 emitters when surfing past in a storm
	StoneMotes = { pc = 4, phone = 0 },
	Petals = { pc = 24, phone = 8 }, -- under the World Tree, on foot in dry weather
} :: { [string]: Pair }
EffectBudget.LIFE = {
	Gale = 0.5,
	Embers = 4,
	SkyDust = 7,
	RedMist = 10,
	ValleyMist = 16,
	Vent = 5,
	Swimmer = 2.2,
	SeaGlints = 0.6,
	StoneMotes = 3,
	Petals = 8,
} :: { [string]: number }

-- Soft light shafts at once (client LightShaft draws each with two beams).
EffectBudget.BEAMS = {
	Eclipse = { pc = 7, phone = 3 }, -- the black sun's rays
	Water = { pc = 6, phone = 3 }, -- daylight in the sea
	Waystones = { pc = 6, phone = 3 }, -- over the nearest stones not found yet; fewer when beams run short (below)
	SkyCircle = { pc = 3, phone = 2 }, -- over the nearest boss's ground (one beam each)
	SealRings = { pc = 6, phone = 5 }, -- round the chained crystal (RuneRing; one beam each), the smallest go first
	Aurora = { pc = 3, phone = 1 }, -- the curtains of the northern light (one beam each)
} :: { [string]: Pair }

-- The surf, per second for each stud a second of speed, except the first and the last.
EffectBudget.SURF = {
	wind = { pc = 40, phone = 20 }, -- lines per second in all, at full speed (the rider's own screen only)
	blades = { pc = 0.14, phone = 0.042 }, -- sword: grass, per side
	dust = { pc = 0.2, phone = 0.1 }, -- sword
	spray = { pc = 0.5, phone = 0.14 }, -- page: droplets at the bow, per side
	sparkle = { pc = 0.4, phone = 0.1 }, -- page: bright drops thrown off behind
	-- page: foam on the water behind. Few discs read as coins (seen in Studio), and a phone has no room for many: its
	-- wake is the board's two white trails
	foam = { pc = 3.2, phone = 0 },
	others = { pc = 0.5, phone = 0 }, -- share of all that for the other riders in view together; trails always show
} :: { [string]: Pair }
EffectBudget.WARP = { pc = 24, phone = 10 } -- streaks thrown up at once where someone warps away or finds a stone
EffectBudget.TURN_BOOST = 0.5 -- extra grass at a full turn

EffectBudget.MOTES = { pc = 1, phone = 0.6 } -- share of a look's own dust motes
EffectBudget.SPLASHES = { pc = 10, phone = 3 } -- emitters the rain's splash rings take turns on: one 0.1 s step uses them

-- The most that everything else draws on a phone, in a storm and in any other weather: on foot, surfing at top speed
-- (Ride) and on a mount at a trot. The fires, the forge and the realm lifts share what is left of CAPS (EffectBudget.fires).
-- shortcut: the storm keeps 4.5 a second for the hub's anvil glow; 75 is enough once it carries StandingFx in the place.
EffectBudget.TAKEN = {
	storm = { perSecond = 79, emitters = 7 },
	calm = { perSecond = 62, emitters = 7 },
	stormRide = { perSecond = 117, emitters = 12 }, -- fills a phone by itself: a fire keeps only its light
	calmRide = { perSecond = 104, emitters = 11 },
	stormTrot = { perSecond = 105, emitters = 8 }, -- on foot, and the 26 a second of the hooves' dust (Mount/Look)
	calmTrot = { perSecond = 88, emitters = 8 },
	-- a mount near its gallop throws up 86 a second itself (Mount/Fx, Mount/Look): with any rain that passes the cap
	gallop = { perSecond = 120, emitters = 12 },
} :: { [string]: { perSecond: number, emitters: number } }
EffectBudget.STILL = 3 -- studs a second: a rider slower than this throws nothing up
EffectBudget.KEEP = 0.8 -- a standing emitter that is on counts as this much of its distance, so none swaps back and forth
EffectBudget.BESIDE = 15 -- studs: every fire nearer than this counts as this near

EffectBudget.VENTS = 3 -- bubble vents at one wreck, reef or ruin
EffectBudget.VENT_RANGE = 60 -- studs from the eye to a vent; past it the vents are off
EffectBudget.WATER_FULL, EffectBudget.WATER_GONE = 25, 60 -- studs deep: daylight shafts full above, gone below

-- 0 on a phone, 1 on the best PC.
local function richness(scale: number): number
	local least = WeatherConfig.TOUCH_SCALE
	return math.clamp((scale - least) / (1 - least), 0, 1)
end

function EffectBudget.pick(pair: Pair, scale: number): number
	return pair.phone + (pair.pc - pair.phone) * richness(scale)
end
local pick = EffectBudget.pick

function EffectBudget.rate(name: string, scale: number): number
	return pick(EffectBudget.RATES[name], scale)
end

function EffectBudget.beams(name: string, scale: number): number
	return math.round(pick(EffectBudget.BEAMS[name], scale))
end

function EffectBudget.surf(name: string, scale: number): number
	return pick(EffectBudget.SURF[name], scale)
end

-- How many of the world's `GodRay` beams may show beside the `busy` ones that LightShaft draws now; the layered fog,
-- which is off on a phone, keeps its own places.
function EffectBudget.godRays(busy: number, scale: number): number
	local fog = { pc = VolumetricConfig.SIDES * #VolumetricConfig.RINGS, phone = 0 }
	return math.max(0, math.floor(pick(EffectBudget.CAPS.beams, scale) - pick(fog, scale) - busy))
end

-- What the waystones may show beside the `busy` other beams of LightShaft: the ring of the stone the player is `beside`
-- (one beam), and how many shafts over far ones.
function EffectBudget.waystones(beside: boolean, busy: number, scale: number): (boolean, number)
	local room = EffectBudget.godRays(busy, scale)
	local ring = beside and room > 0
	return ring, math.min(EffectBudget.beams("Waystones", scale), (room - (if ring then 1 else 0)) // 2)
end

-- What the first layer still emits once `extra` joins it. On a phone the new layer is paid for by the old one, so the
-- two together are as many as the old one was alone; a PC has the room for both.
function EffectBudget.under(first: number, extra: number, scale: number): number
	return math.max(0, first - extra * (1 - richness(scale)))
end

-- Ash and embers per second over the volcano. `heat`: 0..1 of being there; `wet`: 0..1 of rain, which beats half the ash
-- down and puts the embers out.
function EffectBudget.volcano(ash: number, heat: number, wet: number, scale: number): (number, number)
	local embers = EffectBudget.rate("Embers", scale) * heat * (1 - wet)
	return EffectBudget.under(ash * heat * (1 - wet / 2), embers, scale), embers
end

-- The row of TAKEN that holds now. `sinceStorm`: seconds since it last stormed (its rain still fades for a while);
-- `gallop`: the top speed of the mount ridden, nil without one.
function EffectBudget.taken(sinceStorm: number, surfing: boolean, gallop: number?, speed: number): string
	if gallop and speed >= gallop * MountConfig.STREAK_FROM then
		return "gallop"
	end
	local weather = if sinceStorm < WeatherConfig.BLEND_SECONDS then "storm" else "calm"
	if speed <= EffectBudget.STILL then
		return weather
	end
	return if gallop then weather .. "Trot" elseif surfing then weather .. "Ride" else weather
end

-- Sets the share of every standing emitter on a phone; a PC runs them all as built. As many as there is room for stay
-- on, and all slow down together until they fit. Nearest first, but the second emitter of a fire counts as 4 times
-- as far and the third as 9 times: the flames around come before the smoke and sparks of the nearest fire.
-- `row`: from EffectBudget.taken.
function EffectBudget.fires(fires: { Fire }, row: string)
	local taken = EffectBudget.TAKEN[row]
	local perSecond = EffectBudget.CAPS.perSecond.phone - taken.perSecond
	local emitters = EffectBudget.CAPS.emitters.phone - taken.emitters

	local queue: { { one: Standing, key: number } } = {}
	for _, fire in fires do
		table.sort(fire.emitters, function(a, b)
			return a.rate * a.size > b.rate * b.size
		end)
		for rank, one in fire.emitters do
			local keep = if one.share > 0 then EffectBudget.KEEP else 1
			one.share = 0
			if fire.away * keep <= VisualDirection.CULL_DISTANCE then
				table.insert(queue, { one = one, key = math.max(fire.away, EffectBudget.BESIDE) * keep * rank ^ 2 })
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.key < b.key
	end)
	local sum = 0
	for i = 1, math.min(emitters, #queue) do
		sum += queue[i].one.rate
	end
	for i = 1, math.min(emitters, #queue) do
		queue[i].one.share = math.min(1, perSecond / sum)
	end
end

-- 0..1 of the daylight shafts left at this depth in studs, by day (night is Ambience's).
function EffectBudget.daylight(depth: number): number
	local full, gone = EffectBudget.WATER_FULL, EffectBudget.WATER_GONE
	return math.clamp((gone - depth) / (gone - full), 0, 1)
end

return EffectBudget
