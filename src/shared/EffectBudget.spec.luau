--!strict
-- Adds up everything that runs round one player at each kind of place and holds it under EffectBudget.CAPS. Each row is
-- { particles per second, longest life, is it a puff over 10 studs }.
local EffectBudget = require(script.Parent.EffectBudget)
local GoldenValeConfig = require(script.Parent.GoldenValeConfig)
local Kingdoms = require(script.Parent.Kingdoms)
local SurfConfig = require(script.Parent.SurfConfig)
local VisualDirection = require(script.Parent.VisualDirection)
local WeatherConfig = require(script.Parent.WeatherConfig)

type Row = { any }
type Sum = { perSecond: number, alive: number, large: number, emitters: number }

local BLADES_BEFORE = 0.3 -- grass per second per stud/s and side until 2026-12-27; no place may pass its old total
local REALM_LIFE = 9

return function()
	local phone = WeatherConfig.particleScale(VisualDirection.TIERS.Ultra.weather, true)
	local least = WeatherConfig.particleScale(VisualDirection.TIERS.Performance.weather, false)
	local pc = WeatherConfig.particleScale(VisualDirection.TIERS.Ultra.weather, false)

	for name, pair in EffectBudget.RATES do
		assert(EffectBudget.rate(name, phone) == pair.phone, `{name}: a touch device gets the phone's rate`)
		assert(EffectBudget.rate(name, least) == pair.phone, `{name}: so does the lowest tier`)
		assert(EffectBudget.rate(name, pc) == pair.pc, `{name}: the best PC gets all of it`)
		assert(EffectBudget.LIFE[name], `{name} has a life`)
	end
	for name, pair in EffectBudget.BEAMS do
		assert(EffectBudget.beams(name, phone) == pair.phone and EffectBudget.beams(name, pc) == pair.pc, name)
	end
	-- the worst moment for beams: the eclipse, daylight in the sea (never both seen, summed on a PC anyway), the world
	-- event's beacon (a shaft and a ring: 3) and the three landmarks a fresh waystone reveals (3 each)
	local beacons, eclipse, water = 3 + 3 * 3, EffectBudget.BEAMS.Eclipse, EffectBudget.BEAMS.Water
	assert(2 * math.max(eclipse.phone, water.phone) + beacons <= EffectBudget.CAPS.beams.phone, "beams on a phone")
	assert(2 * (eclipse.pc + water.pc) + beacons <= EffectBudget.CAPS.beams.pc, "beams on a PC")
	assert(
		EffectBudget.under(10, 4, phone) == 6 and EffectBudget.under(10, 4, pc) == 10,
		"a phone pays for the new layer"
	)
	assert(EffectBudget.under(1, 4, phone) == 0, "never below nothing")
	assert(EffectBudget.daylight(0) == 1 and EffectBudget.daylight(EffectBudget.WATER_GONE) == 0, "daylight by depth")

	local function own(name: string, scale: number): Row
		return { EffectBudget.rate(name, scale), EffectBudget.LIFE[name], name == "RedMist" }
	end
	local function weather(rain: number, storm: number, snow: number, scale: number): { Row }
		local r = WeatherConfig.rates(rain, storm, snow, scale)
		local gale = if storm * snow > 0 then own("Gale", scale) else { 0, 0 }
		return {
			{ r.drops, 0.65 },
			{ EffectBudget.under(r.flakes, gale[1], scale), 4 },
			{ r.splashes, 0.4 },
			{ r.mist, 4, true },
			gale,
		}
	end
	local function surf(scale: number, blades: number, turn: number): { Row }
		local speed, s = SurfConfig.SWORD.MAX_SPEED, EffectBudget.SURF
		return {
			{ s.wind * scale / 2, 0.5 },
			{ s.wind * scale / 2, 0.5 },
			{ speed * blades * (1 + s.turnBoost * turn) * scale, 1.4 },
			{ speed * blades * (1 + s.turnBoost * turn) * scale, 1.4 },
			{ speed * s.dust * scale, 1 },
		}
	end
	local function sum(...: { Row }): Sum
		local total: Sum = { perSecond = 0, alive = 0, large = 0, emitters = 0 }
		for _, rows in { ... } do
			for _, row in rows do
				if row[1] > 0 then
					total.perSecond += row[1]
					total.alive += row[1] * row[2]
					total.large += if row[3] then row[1] * row[2] else 0
					total.emitters += 1
				end
			end
		end
		return total
	end

	local ash = Kingdoms.BY_ID.RealmDraconic.fx.rate
	local realmMost = 0 -- of the other realms: the volcano has its own rows
	for id, kingdom in Kingdoms.BY_ID do
		if id ~= "RealmDraconic" then
			realmMost = math.max(realmMost, kingdom.fx.rate)
		end
	end
	local leaves = { { GoldenValeConfig.LEAVES.runRate, 6 } } -- dry weather only
	-- Every place with a sword surf at top speed, straight on. The second list is what the same place had before.
	local function places(scale: number, blades: number, turn: number): ({ [string]: Sum }, { [string]: Sum })
		local ride, old = surf(scale, blades, turn), surf(scale, BLADES_BEFORE, turn)
		local realm = { { realmMost * scale, REALM_LIFE } }
		local embers = own("Embers", scale)
		local function volcano(wet: number): { Row }
			local ashRate, emberRate = EffectBudget.volcano(ash * scale, 1, wet, scale)
			return { { ashRate, REALM_LIFE }, { emberRate, embers[2] } }
		end
		local vents = {}
		for _ = 1, EffectBudget.VENTS do
			table.insert(vents, own("Vent", scale))
		end
		local r = WeatherConfig.rates(0, 1, 1, scale)
		return {
			storm = sum(weather(0, 1, 0, scale), ride, realm),
			blizzard = sum(weather(0, 1, 1, scale), ride, realm),
			volcano = sum(volcano(0), ride, leaves),
			volcanoStorm = sum(volcano(1), weather(0, 1, 0, scale), ride),
			underworld = sum({ embers, own("RedMist", scale) }, ride),
			isles = sum({ own("SkyDust", scale) }, ride, leaves),
			sea = sum(vents), -- nobody surfs under water
		}, {
			storm = sum(weather(0, 1, 0, scale), old, realm),
			blizzard = sum({ { r.flakes + r.mist, 4 } }, old, realm),
			volcano = sum({ { ash * scale, REALM_LIFE } }, old, leaves),
			volcanoStorm = sum({ { ash * scale, REALM_LIFE } }, weather(0, 1, 0, scale), old),
		}
	end

	local caps = EffectBudget.CAPS
	local now = places(phone, EffectBudget.SURF.blades, 0)
	for place, total in now do
		assert(total.perSecond <= caps.perSecond.phone, `{place}: {total.perSecond} particles a second on a phone`)
		assert(total.alive <= caps.alive.phone, `{place}: {total.alive} particles alive on a phone`)
		assert(total.large <= caps.large.phone, `{place}: {total.large} large puffs on a phone`)
		assert(total.emitters <= caps.emitters.phone, `{place}: {total.emitters} emitters on a phone`)
	end
	for _, scale in { phone, pc } do
		for turn = 0, 1 do
			local new, old = places(scale, EffectBudget.SURF.blades, turn)
			for place, before in old do
				assert(new[place].perSecond <= before.perSecond, `{place} draws more than it did at scale {scale}`)
			end
		end
	end
	-- The totals the report quotes: a change of any number above has to come here on purpose.
	local function near(place: string, expected: number)
		assert(math.abs(now[place].perSecond - expected) < 0.1, `{place}: {now[place].perSecond}, not {expected}`)
	end
	near("storm", 118.5)
	near("blizzard", 82.4)
	near("volcano", 69.5)
	near("volcanoStorm", 118.5)
	near("underworld", 48.7)
	near("isles", 61.3)
	near("sea", 4.5)
end
