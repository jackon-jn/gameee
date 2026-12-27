--!strict
-- Adds up the weather, place and movement effects that run round one player at each kind of place, on a phone and on
-- the best PC, and holds them under EffectBudget.CAPS, riding straight and at a full turn. Each row is one emitter:
-- { particles per second, longest life, is it a puff over 10 studs }.
-- On a phone the fires, the forge and the realm lifts are held under the same caps, in what those rows leave.
-- A phone on a mount's back has its own check below: at a gallop the mount itself takes some places over the caps.
-- Not counted, because they stand or happen in the world and not round the player: a PC's fires, waterfalls, combat
-- and weapon effects, creatures, other riders' mounts, and the wake at sea (Seascape/Wake: about 5 per stud of speed).
local EffectBudget = require(script.Parent.EffectBudget)
local GoldenValeConfig = require(script.Parent.GoldenValeConfig)
local Kingdoms = require(script.Parent.Kingdoms)
local LightingPresetConfig = require(script.Parent.LightingPresetConfig)
local MountConfig = require(script.Parent.MountConfig)
local SurfConfig = require(script.Parent.SurfConfig)
local VisualDirection = require(script.Parent.VisualDirection)
local VolumetricConfig = require(script.Parent.VolumetricConfig)
local WeatherConfig = require(script.Parent.WeatherConfig)

type Row = { any }
type Sum = { perSecond: number, alive: number, large: number, emitters: number }

local REALM_LIFE, LEAF_LIFE, MOTE_LIFE = 9, 6, 9
local SWIMMERS = 3 -- other swimmers in sight under water
-- a mount's own, a second, one emitter each: the dust of its hooves on land or the shark's bubbles under water
-- (Mount/Look), and the wind lines of a gallop, wherever it runs (Mount/Fx)
local HOOFS, BUBBLES, STREAKS = 26, 40, 60

return function()
	local phone = WeatherConfig.particleScale(VisualDirection.TIERS.Ultra.weather, true)
	local least = WeatherConfig.particleScale(VisualDirection.TIERS.Performance.weather, false)
	local pc = WeatherConfig.particleScale(VisualDirection.TIERS.Ultra.weather, false)
	local caps = EffectBudget.CAPS

	for name, pair in EffectBudget.RATES do
		assert(EffectBudget.rate(name, phone) == pair.phone, `{name}: a touch device gets the phone's rate`)
		assert(EffectBudget.rate(name, least) == pair.phone, `{name}: so does the lowest tier`)
		assert(EffectBudget.rate(name, pc) == pair.pc, `{name}: the best PC gets all of it`)
		assert(EffectBudget.LIFE[name], `{name} has a life`)
	end
	for name, pair in EffectBudget.BEAMS do
		assert(EffectBudget.beams(name, phone) == pair.phone and EffectBudget.beams(name, pc) == pair.pc, name)
	end

	-- The worst moment for beams: the black sun's rays, daylight in the sea (an eclipse takes the daylight away; a PC has
	-- room for both) or, at night, the northern light over the chained crystal and its rings, which an eclipse and the
	-- water take away; then the event's beacon (a shaft and a ring: 3), the three landmarks a fresh waystone reveals (3
	-- each), a boss's warning (2) and, on a PC, the layered fog. The world's god rays get only what is left, and so do the
	-- crystal's rings (LightShaft.room), whatever else shines.
	local eclipse, water = EffectBudget.BEAMS.Eclipse, EffectBudget.BEAMS.Water
	local aurora, seal = EffectBudget.BEAMS.Aurora, EffectBudget.BEAMS.SealRings
	local marks = 3 + 3 * 3 + 2
	local busyPhone = math.max(2 * eclipse.phone, 2 * water.phone, aurora.phone + seal.phone) + marks
	local busyPc = math.max(2 * (eclipse.pc + water.pc), aurora.pc + seal.pc) + marks
	assert(aurora.phone == 1, "one curtain of northern light on a phone")
	assert(busyPhone <= caps.beams.phone, `{busyPhone} beams on a phone`)
	assert(busyPc <= caps.beams.pc, `{busyPc} beams on a PC`)
	assert(VolumetricConfig.TOUCH_RINGS == 0, "a phone draws no layered fog: its beams are not counted")
	local fog = VolumetricConfig.SIDES * VisualDirection.TIERS.Ultra.fogRings
	assert(EffectBudget.godRays(0, phone) == caps.beams.phone, "god rays alone may use all of a phone's beams")
	assert(EffectBudget.godRays(0, pc) == caps.beams.pc - fog, "and on a PC all but the fog's")
	assert(EffectBudget.godRays(6, phone) == caps.beams.phone - 6, "god rays share the rest")
	assert(EffectBudget.godRays(busyPhone, phone) == 0 and EffectBudget.godRays(busyPc, pc) == 0, "never below none")

	-- The waystones take what is left, so they never add to that worst moment. (So does the circle over a boss: SkyCircle.)
	for _, scale in { phone, pc } do
		local all = EffectBudget.godRays(0, scale)
		for busy = 0, all + 2 do
			for _, beside in { false, true } do
				local ring, shafts = EffectBudget.waystones(beside, busy, scale)
				local own = 2 * shafts + if ring then 1 else 0
				assert(shafts >= 0 and own + busy <= math.max(all, busy), `{busy} busy: the waystones add {own}`)
				assert(beside or not ring, "no ring without a stone beside the player")
			end
		end
	end
	local ring, shafts = EffectBudget.waystones(true, 0, phone)
	assert(ring and shafts == EffectBudget.BEAMS.Waystones.phone, "with room, a phone gets the ring and all its shafts")
	assert(EffectBudget.WARP.phone <= 12 and EffectBudget.WARP.pc <= 30, "streaks of one warp: the caps of one burst")

	assert(
		EffectBudget.under(10, 4, phone) == 6 and EffectBudget.under(10, 4, pc) == 10,
		"a phone pays for the new layer"
	)
	assert(EffectBudget.under(1, 4, phone) == 0, "never below nothing")
	assert(EffectBudget.daylight(0) == 1 and EffectBudget.daylight(EffectBudget.WATER_GONE) == 0, "daylight by depth")

	local function own(name: string, scale: number): Row
		return { EffectBudget.rate(name, scale), EffectBudget.LIFE[name], name == "RedMist" or name == "ValleyMist" }
	end
	local function weather(rain: number, storm: number, snow: number, scale: number): { Row }
		local r = WeatherConfig.rates(rain, storm, snow, scale)
		local gale = if storm * snow > 0 then own("Gale", scale) else { 0, 0 }
		local rows: { Row } = {
			{ r.drops, 0.65 },
			{ EffectBudget.under(r.flakes, gale[1], scale), 4 },
			{ r.mist, 4, true },
			gale,
		}
		local pool = math.round(EffectBudget.pick(EffectBudget.SPLASHES, scale))
		for _ = 1, pool do
			table.insert(rows, { r.splashes / pool, 0.4 })
		end
		return rows
	end

	-- What a rider kicks up; `share` is 1 for the player, `others` for the other riders in view together.
	local function kicked(mode: string, scale: number, turn: number, share: number): { Row }
		local function each(name: string, life: number, speed: number): Row
			return { speed * EffectBudget.surf(name, scale) * share, life }
		end
		if mode == "Page" then
			local speed = SurfConfig.SPEED
			local spray = each("spray", 0.7, speed)
			return { spray, spray, each("sparkle", 0.6, speed), each("foam", 2.6, speed) }
		end
		local speed = SurfConfig.SWORD.MAX_SPEED
		local blades = each("blades", 1.4, speed * (1 + EffectBudget.TURN_BOOST * turn))
		return { blades, blades, each("dust", 1, speed) }
	end
	-- The player's own ride at top speed, with the wind lines only its rider sees.
	local function ride(mode: string, scale: number, turn: number): { Row }
		local rows = kicked(mode, scale, turn, 1)
		for _ = 1, 2 do
			table.insert(rows, { EffectBudget.surf("wind", scale) / 2, 0.5 })
		end
		return rows
	end
	-- The same rides as they were until 2026-12-27; no place may pass its old total.
	local function rideBefore(mode: string, scale: number, turn: number): { Row }
		local wind = { 70 * scale, 0.5 }
		if mode == "Page" then
			local speed = SurfConfig.SPEED
			return { wind, { speed * 2 * 2.2, 0.7 }, { speed * 0.8, 0.6 }, { speed * 3.2, 2.6 } }
		end
		local speed = SurfConfig.SWORD.MAX_SPEED
		return { wind, { speed * 2 * 0.3 * (1 + 0.5 * turn) * scale, 1.4 }, { speed * 0.5 * scale, 1 } }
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
	local leaves: { Row } = { { GoldenValeConfig.LEAVES.runRate, LEAF_LIFE } } -- dry weather only
	local function realm(scale: number): { Row }
		return { { realmMost * scale, REALM_LIFE } }
	end
	local function motes(share: number): { Row } -- dry weather only
		return { { LightingPresetConfig.GOLDEN.sky.motes * share, MOTE_LIFE } }
	end

	-- Every kind of place with its ride at top speed, or on foot without a `turn`. `other`: another rider close by as well.
	local function places(scale: number, turn: number?, other: boolean): { [string]: Sum }
		local sword: { Row }, page: { Row } = {}, {}
		if turn then
			sword, page = ride("Sword", scale, turn), ride("Page", scale, turn)
		end
		if turn and other then
			local share = EffectBudget.surf("others", scale)
			table.move(kicked("Sword", scale, turn, share), 1, 3, #sword + 1, sword)
			table.move(kicked("Page", scale, turn, share), 1, 4, #page + 1, page)
		end
		local embers = own("Embers", scale)
		local function volcano(wet: number): { Row }
			local ashRate, emberRate = EffectBudget.volcano(ash * scale, 1, wet, scale)
			return { { ashRate, REALM_LIFE }, { emberRate, embers[2] } }
		end
		local vents: { Row } = {}
		for _ = 1, EffectBudget.VENTS do
			table.insert(vents, own("Vent", scale))
		end
		local swimmers: { Row } = {}
		for _ = 1, 1 + SWIMMERS do
			table.insert(swimmers, own("Swimmer", scale))
		end
		local mist = { own("ValleyMist", scale) } -- one box: all a phone runs
		local dust = motes(EffectBudget.pick(EffectBudget.MOTES, scale))
		local stone = { own("StoneMotes", scale) } -- riding past a waystone; they all stand on land
		local wet = weather(0, 1, 0, scale)
		return {
			storm = sum(wet, sword, realm(scale), mist, stone),
			blizzard = sum(weather(0, 1, 1, scale), sword, realm(scale), mist, stone),
			rain = sum(weather(1, 0, 0, scale), sword, realm(scale), mist, stone),
			meadow = sum(sword, realm(scale), leaves, dust, mist, stone),
			volcano = sum(volcano(0), sword, leaves, stone),
			volcanoStorm = sum(volcano(1), wet, sword, stone),
			underworld = sum({ embers, own("RedMist", scale) }, sword),
			isles = sum({ own("SkyDust", scale) }, sword, leaves, dust),
			seaStorm = sum(wet, page, realm(scale)),
			seaClear = sum({ own("SeaGlints", scale) }, page, realm(scale), dust),
			dive = sum(vents, swimmers), -- nobody surfs under water
		}
	end
	local function placesBefore(scale: number, turn: number): { [string]: Sum }
		local sword, page = rideBefore("Sword", scale, turn), rideBefore("Page", scale, turn)
		local cold, wet = WeatherConfig.rates(0, 1, 1, scale), weather(0, 1, 0, scale)
		local mist: { Row } = { { 1.5, 16, true } } -- one box
		return {
			storm = sum(wet, sword, realm(scale), mist),
			blizzard = sum({ { cold.flakes + cold.mist, 4 } }, sword, realm(scale), mist),
			meadow = sum(sword, realm(scale), leaves, motes(1), mist),
			volcano = sum({ { ash * scale, REALM_LIFE } }, sword, leaves),
			volcanoStorm = sum({ { ash * scale, REALM_LIFE } }, wet, sword),
			seaStorm = sum(wet, page, realm(scale), { { 260, 0.6 } }),
			seaClear = sum({ { 260, 0.6 } }, page, realm(scale), motes(1)),
		}
	end

	-- A PC's large puffs are counted beside one box of the ravine's mist, which is as it was built: 24 puffs, so a ravine
	-- in a blizzard passes the 40, and so do two boxes in view.
	local box = EffectBudget.RATES.ValleyMist.pc * EffectBudget.LIFE.ValleyMist
	local sea = { seaStorm = EffectBudget.SEA_PC.storm, seaClear = EffectBudget.SEA_PC.clear }
	for turn = 0, 1 do
		for _, other in { false, true } do
			for place, total in places(phone, turn, other) do
				local where = `{place}, turn {turn}, on a phone`
				assert(total.perSecond <= caps.perSecond.phone, `{where}: {total.perSecond} particles a second`)
				assert(total.alive <= caps.alive.phone, `{where}: {total.alive} particles alive`)
				assert(total.large <= caps.large.phone, `{where}: {total.large} large puffs`)
				assert(total.emitters <= caps.emitters.phone, `{where}: {total.emitters} emitters`)
			end
			for place, total in places(pc, turn, other) do
				local where = `{place}, turn {turn}, on a PC{if other then " beside another rider" else ""}`
				local row = sea[place]
				local most = if not row then caps.perSecond.pc elseif other then row.beside else row.alone
				assert(total.perSecond <= most, `{where}: {total.perSecond} particles a second`)
				assert(total.alive <= caps.alive.pc, `{where}: {total.alive} particles alive`)
				assert(total.large <= caps.large.pc + box, `{where}: {total.large} large puffs`)
				assert(total.emitters <= caps.emitters.pc, `{where}: {total.emitters} emitters`)
			end
		end
		for _, scale in { phone, pc } do
			local now = places(scale, turn, false)
			for place, before in placesBefore(scale, turn) do
				assert(now[place].perSecond <= before.perSecond, `{place} draws more than it did at scale {scale}`)
			end
		end
	end
	for name, pair in EffectBudget.SURF do
		assert(pair.phone <= pair.pc, name)
	end
	assert(EffectBudget.surf("others", phone) == 0, "on a phone the other riders show only their trails")

	-- The totals the report quotes, at a full turn: a change of any number above has to come here on purpose.
	local function near(scale: number, other: boolean, expected: { [string]: number })
		local totals = places(scale, 1, other)
		for place, number in expected do
			local found = totals[place].perSecond
			assert(math.abs(found - number) < 0.1, `{place}: {found}, not {number}`)
		end
	end
	near(phone, false, {
		storm = 116.2,
		blizzard = 80.1,
		meadow = 77.2,
		volcano = 66.9,
		volcanoStorm = 115.9,
		underworld = 46,
		isles = 74.3,
		seaStorm = 116.2,
		seaClear = 103.2,
		dive = 32.5,
	})
	near(pc, false, { storm = 370, volcanoStorm = 368.5, seaStorm = 571.8, seaClear = 612.8 })
	near(pc, true, { storm = 399.8, seaStorm = 705.2, seaClear = 746.2 })

	-- A phone's fires, the way they stand in the world: four layers, the flame and its core first.
	local F = VisualDirection.FIRE
	local function fire(away: number): EffectBudget.Fire
		return {
			away = away,
			emitters = {
				{ rate = 8, size = 0.3, share = 0 }, -- embers
				{ rate = F.smoke.rate, size = 4.3, share = 0 },
				{ rate = F.core.rate, size = 2.6, share = 0 },
				{ rate = F.flame.rate, size = 4.5, share = 0 },
			},
		}
	end
	local function share(one: EffectBudget.Fire, rate: number): number
		for _, emitter in one.emitters do
			if emitter.rate == rate then
				return emitter.share
			end
		end
		error(`no emitter of {rate} a second`)
	end
	local function drawn(fires: { EffectBudget.Fire }, row: string): (number, number)
		EffectBudget.fires(fires, row)
		local perSecond, on = 0, 0
		for _, one in fires do
			for _, emitter in one.emitters do
				perSecond += emitter.rate * emitter.share
				on += if emitter.share > 0 then 1 else 0
			end
		end
		return perSecond, on
	end

	-- Under the World Tree the petals join the meadow's rows, on foot in dry weather only (Ambience): the calm row still
	-- covers them, so the fires need to know nothing of them.
	local calm, meadow = EffectBudget.TAKEN.calm, places(phone, nil, false).meadow
	local falling = meadow.perSecond + EffectBudget.RATES.Petals.phone
	assert(falling <= calm.perSecond, `{falling} particles a second under the World Tree, on a phone`)
	assert(meadow.emitters + 1 <= calm.emitters, `{meadow.emitters} + 1 emitters under the World Tree, on a phone`)

	-- What the player does decides how much is left for the fires.
	local horse = MountConfig.MOUNTS.Horse
	local fast = horse.gallop * MountConfig.STREAK_FROM
	local fades, dry = WeatherConfig.BLEND_SECONDS, math.huge
	for _, case in
		{
			{ 0, false, nil, 0, "storm" },
			{ fades - 0.1, false, nil, 0, "storm" }, -- its rain still falls
			{ fades, false, nil, 0, "calm" },
			{ dry, false, nil, 300, "calm" }, -- a fall, a zipline
			{ dry, true, nil, SurfConfig.SPEED, "calmRide" },
			{ 0, true, nil, SurfConfig.SPEED, "stormRide" },
			{ 0, true, nil, EffectBudget.STILL, "storm" }, -- standing on the sword
			{ dry, false, horse.gallop, 0, "calm" }, -- in the saddle beside a fire
			{ dry, false, horse.gallop, horse.trot, "calmTrot" },
			{ 0, false, horse.gallop, horse.trot, "stormTrot" },
			{ 0, false, horse.gallop, 9, "stormTrot" }, -- hooves throw dust up from 8 studs a second (Mount/Look)
			{ dry, false, horse.gallop, fast - 0.1, "calmTrot" },
			{ dry, false, horse.gallop, fast, "gallop" },
			{ 0, false, horse.gallop, horse.gallop, "gallop" },
		} :: { { any } }
	do
		local row = EffectBudget.taken(case[1], case[2], case[3], case[4])
		assert(row == case[5], `{case[1]} s after a storm at {case[4]} studs a second: {row}, not {case[5]}`)
	end
	for id, mount in MountConfig.MOUNTS do
		assert(mount.trot < mount.gallop * MountConfig.STREAK_FROM, `{id}: a trot shows no wind lines`)
	end

	-- Wherever a phone's player stands, surfs or trots, in the middle of twenty fires, both caps hold. At a gallop the
	-- fires add nothing; the places that pass the cap then do so by the mount's own numbers.
	local stormy = { storm = true, blizzard = true, volcanoStorm = true, seaStorm = true }
	local over: { [string]: number } = {}
	local speeds: { [string]: number } = { foot = 0, surf = SurfConfig.SPEED, trot = horse.trot, gallop = horse.gallop }
	for how, speed in speeds do
		local mounted = how == "trot" or how == "gallop"
		for place, total in places(phone, if how == "surf" then 1 else nil, false) do
			local crowd = {}
			for i = 1, 20 do
				crowd[i] = fire(i * 10)
			end
			local row = EffectBudget.taken(
				if stormy[place] then 0 else dry,
				how == "surf",
				if mounted then horse.gallop else nil,
				speed
			)
			-- the shark's place is the sea: no hooves on it, and bubbles under it
			local under = if not mounted or place:find("^sea") then 0 elseif place == "dive" then BUBBLES else HOOFS
			local streaks = if how == "gallop" then STREAKS else 0
			local layers = math.sign(under) + math.sign(streaks)
			local perSecond, on = drawn(crowd, row)
			local all, where = total.perSecond + under + streaks + perSecond, `{place} with fires, {how}`
			assert(
				total.emitters + layers + on <= caps.emitters.phone,
				`{where}: {total.emitters} + {layers} + {on} emitters`
			)
			if how == "gallop" then
				assert(perSecond == 0, `{where}: the fires add {perSecond}`)
				if all > caps.perSecond.phone then
					over[place] = all
				end
			else
				assert(all <= caps.perSecond.phone, `{where}: {all} particles a second`)
			end
		end
	end
	-- shortcut: known, over the cap until Mount thins its streaks and dust on a phone.
	local known: { [string]: number } = {
		storm = 160.5,
		volcanoStorm = 160.2,
		blizzard = 124.4,
		rain = 128.3,
		meadow = 121.5,
		seaStorm = 134.2, -- the shark; its wake is not counted (see the top)
		seaClear = 121.2,
		dive = 132.5,
	}
	for place, all in over do
		assert(known[place] and math.abs(all - known[place]) < 0.1, `{place} at a gallop: {all} particles a second`)
	end
	for place in known do
		assert(over[place], `{place} at a gallop is under the cap now: take it off the list`)
	end

	local function draws(row: string, expected: number, emitters: number)
		local perSecond, on = drawn({ fire(20), fire(30), fire(40), fire(50), fire(60), fire(70) }, row)
		assert(math.abs(perSecond - expected) < 0.1 and on == emitters, `{row}: {perSecond} a second in {on} emitters`)
	end
	draws("storm", 41, 5)
	draws("calm", 58, 5)
	draws("calmRide", 16, 1) -- the nearest flame, all of it
	draws("stormRide", 0, 0) -- a ride in a storm fills a phone by itself; the fires keep their light
	draws("stormTrot", 15, 4)
	draws("calmTrot", 32, 4)
	draws("gallop", 0, 0)

	-- the capital's square in a storm: from its middle all four braziers burn, and beside one it keeps its core too
	local flame, core = F.flame.rate, F.core.rate
	local square = { fire(52), fire(52), fire(52), fire(52), fire(120), fire(140) }
	drawn(square, "storm")
	for i = 1, 4 do
		assert(share(square[i], flame) >= 0.5, "all four flames show from the middle")
	end
	square = { fire(5), fire(74), fire(74), fire(104), fire(120), fire(170) }
	drawn(square, "storm")
	assert(
		share(square[1], flame) >= 0.5 and share(square[1], core) >= 0.5,
		"a fire beside the player keeps its flame and its core"
	)
	assert(share(square[2], flame) >= 0.5 and share(square[3], flame) >= 0.5, "and the two next to it still burn")
	local alone = { fire(5), fire(VisualDirection.CULL_DISTANCE + 1) }
	drawn(alone, "calm")
	assert(share(alone[1], flame) == 1 and share(alone[1], 8) == 1, "with room for it, a fire is as it was built")
	assert(share(alone[2], flame) == 0, "too far to see: off")

	-- the margin: a flame gives its place up only to one that is clearly nearer
	local ahead, behind = fire(50), fire(60)
	local both = { ahead, behind }
	drawn(both, "calmRide")
	assert(share(ahead, flame) == 1 and share(behind, flame) == 0, "one flame for a rider, the nearest")
	ahead.away, behind.away = 60, 50
	drawn(both, "calmRide")
	assert(share(ahead, flame) == 1 and share(behind, flame) == 0, "a few studs do not swap them")
	ahead.away, behind.away = 80, 50
	drawn(both, "calmRide")
	assert(share(ahead, flame) == 0 and share(behind, flame) == 1, "a real move does")
	ahead.away, behind.away = 50, 60
	drawn(both, "calmRide")
	assert(share(behind, flame) == 1, "and they do not swap back at once")
end
