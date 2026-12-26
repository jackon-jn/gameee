--!strict
-- How much each weather, place and movement effect draws, on the best PC and on a phone, in one place. Pure: the spec
-- adds the phone's numbers up with everything else that runs round the player and holds them under CAPS. `scale` is
-- always WeatherConfig.particleScale: 1 on the best PC, TOUCH_SCALE on any phone and on the lowest tier.
local WeatherConfig = require(script.Parent.WeatherConfig)

local EffectBudget = {}

export type Pair = { pc: number, phone: number }

-- What may run at once round one player. perSecond: sustained particles; large: puffs over 10 studs.
EffectBudget.CAPS = {
	perSecond = { pc = 400, phone = 120 },
	emitters = { pc = 30, phone = 12 },
	alive = { pc = 1500, phone = 400 },
	large = { pc = 40, phone = 12 },
	beams = { pc = 48, phone = 20 },
}

-- Particles per second, and the longest a particle lives in seconds.
EffectBudget.RATES = {
	Gale = { pc = 6, phone = 2 }, -- a blizzard's long wind lines
	Embers = { pc = 10, phone = 4 }, -- over the volcano and in the underworld
	SkyDust = { pc = 8, phone = 3 }, -- gold dust on the sky isles
	RedMist = { pc = 0.7, phone = 0.35 }, -- the underworld's floor: 7 puffs alive on a PC
	Vent = { pc = 3, phone = 1.5 }, -- bubbles, per vent
} :: { [string]: Pair }
EffectBudget.LIFE = { Gale = 0.5, Embers = 4, SkyDust = 7, RedMist = 10, Vent = 5 } :: { [string]: number }

-- Soft light shafts at once (client LightShaft draws each with two beams).
EffectBudget.BEAMS = {
	Eclipse = { pc = 7, phone = 3 }, -- the black sun's rays
	Water = { pc = 6, phone = 3 }, -- daylight in the sea
} :: { [string]: Pair }

-- The sword's surf, at full scale (it is multiplied by `scale` itself).
EffectBudget.SURF = {
	wind = 70, -- lines per second in all, at full speed
	blades = 0.21, -- grass per second per stud/s, per side
	turnBoost = 0.5, -- extra grass at a full turn
	dust = 0.5, -- per second per stud/s
}

EffectBudget.VENTS = 3 -- bubble vents at one wreck, reef or ruin
EffectBudget.VENT_RANGE = 60 -- studs from the eye to a vent; past it the vents are off
EffectBudget.WATER_FULL, EffectBudget.WATER_GONE = 25, 60 -- studs deep: daylight shafts full above, gone below

-- 0 on a phone, 1 on the best PC.
local function richness(scale: number): number
	local least = WeatherConfig.TOUCH_SCALE
	return math.clamp((scale - least) / (1 - least), 0, 1)
end

local function pick(pair: Pair, scale: number): number
	return pair.phone + (pair.pc - pair.phone) * richness(scale)
end

function EffectBudget.rate(name: string, scale: number): number
	return pick(EffectBudget.RATES[name], scale)
end

function EffectBudget.beams(name: string, scale: number): number
	return math.round(pick(EffectBudget.BEAMS[name], scale))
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

-- 0..1 of the daylight shafts left at this depth in studs, by day (night is Ambience's).
function EffectBudget.daylight(depth: number): number
	local full, gone = EffectBudget.WATER_FULL, EffectBudget.WATER_GONE
	return math.clamp((gone - depth) / (gone - full), 0, 1)
end

return EffectBudget
