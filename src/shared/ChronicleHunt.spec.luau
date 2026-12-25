--!strict
-- Headless spec for the hunt (`lune run test`): every beacon site can be hunted, its signs lead there over open ground,
-- the words fit their rows, and a save of any age or shape loads.
local C = require(script.Parent.WorldEventConfig)
local Bosses = require(script.Parent.Bosses)
local Hunt = require(script.Parent.ChronicleHunt)
local Rules = require(script.Parent.Journal)
local WorldLayout = require(script.Parent.WorldLayout)

local ROW = 92 -- characters of a journal row's one line (the longest of Journal.SIDE)
local NOW = 1_800_000_000

local function flat(v: Vector3): Vector2
	return Vector2.new(v.X, v.Z)
end

-- The zone or site a sign would stand in, nil on open ground (the meadow, the wilds and the realms are open ground).
local function inside(at: Vector2): string?
	for _, zone in WorldLayout.ZONES do
		local lo, hi = flat(zone.min), flat(zone.max)
		local ground = zone.min.Y < 0 and zone.max.Y > 0
		local open = zone.id == "Wilds" or zone.id == "DawnMeadow" or string.sub(zone.id, 1, 5) == "Realm"
		if ground and not open and at.X > lo.X and at.X < hi.X and at.Y > lo.Y and at.Y < hi.Y then
			return zone.id
		end
	end
	for _, site in WorldLayout.WILD_SITES do
		if math.max(math.abs(at.X - site.at.X), math.abs(at.Y - site.at.Y)) < site.half then
			return site.id
		end
	end
	return nil
end

return function()
	for _, site in WorldLayout.WILD_SITES do
		assert(
			(site.beacon == true) == (Hunt.SITES[site.id] ~= nil),
			`{site.id}: every beacon site is hunted, no other`
		)
		local hunted = Hunt.SITES[site.id]
		if hunted then
			assert(#hunted.signs == Hunt.SIGNS, `{site.id}: {Hunt.SIGNS} signs`)
			local from = Vector2.zero
			for i, sign in hunted.signs do
				local stand = `{site.id} sign {i}`
				assert(not inside(sign.at), `{stand} stands in {inside(sign.at)}`)
				local step, left = (sign.at - from).Magnitude, (site.at - sign.at).Magnitude
				assert(left < (site.at - from).Magnitude, `{stand} does not lead there`)
				assert(step > 300 and step < 1100, `{stand} is {step // 1} studs from the one before it`)
				assert(left > Hunt.SIGHT + 100, `{stand} is too close to the site`)
				assert(#sign.hint <= ROW, `{stand}: hint too long`)
				from = sign.at
			end
			for _, boss in C.BOSSES[site.id] do
				assert(Bosses.MINI[boss], `{boss} is no beast`)
				assert(Hunt.known(site.id, boss), `{site.id}: {boss} has no words`)
				local notice = { site = site.id, boss = boss }
				local words = Hunt.text(notice, 0)
				assert(#words <= ROW, `{#words} characters: {words}`)
				assert(not string.find(words, site.name, 1, true), `the notice names its site: {words}`)
				assert(Hunt.text(notice, 2) == hunted.signs[2].hint, "from the second sign on, the way it shows")
				local done = Hunt.text(notice, Hunt.GOAL)
				assert(#done <= ROW and string.find(done, "board", 1, true), `after the kill, where the pay is: {done}`)
			end
		end
	end

	-- A gallop (55 studs a second, one look a second) can't pass through a sign unseen.
	assert(Hunt.SIGN_RANGE * 2 > 55, "a rider can miss a sign")
	assert(Hunt.WAIT >= C.GAP.min, "one player calls no more rallies than the world does")

	assert(Hunt.pay(1) == Hunt.GOLD and Hunt.pay(0.6) == Hunt.GOLD * 0.6, "pay follows the part")
	assert(Hunt.pay(0) == 0 and Hunt.pay(7) == Hunt.GOLD, "pay stays inside its range")

	-- Saves: none, an old Journal without a hunt, a running one, yesterday's, and broken ones.
	local today = Rules.dayKey(NOW)
	local none: { any } = {
		false,
		{},
		{ site = "Nowhere", boss = "Thornmaw", n = 3 },
		{ site = 5, boss = {} },
		-- A beast of another site, and a kill that could never be paid.
		{ site = "BarrowCamp", boss = "Ashen Warden", n = 2 },
		{ site = "BarrowCamp", boss = "Mirefang", n = 4 },
		{ site = "BarrowCamp", boss = "Mirefang", n = 4, part = 0 / 0, called = true },
		{ site = "BarrowCamp", boss = "Mirefang", n = 4, part = 0.001 },
	}
	for _, saved in none do
		local hunt = Hunt.repair(saved, NOW)
		assert(hunt.site == nil and hunt.boss == nil and hunt.n == 0 and hunt.paid == 0, "no hunt")
		assert(not hunt.called and hunt.day == today and hunt.last == 0, "nothing used")
	end
	local running = Hunt.repair(nil, NOW)
	running.site, running.boss, running.n, running.part = "BarrowCamp", "Mirefang", 4, 0.6
	running.called, running.paid, running.last = true, 5, NOW - 30
	local before = table.clone(running :: any)
	assert(Hunt.repair(running, NOW + 1) == running, "the saved record itself, not a copy that nobody saves")
	for key, value in before do
		assert((running :: any)[key] == value, `{key} is lost on loading`)
	end
	local later = Hunt.repair(running, NOW + 86400)
	assert(later.paid == 0 and later.n == 4 and later.site == "BarrowCamp", "a new day pays again and keeps the hunt")
	local nan = 0 / 0
	local broken = Hunt.repair({
		site = "BarrowCamp",
		boss = "Mirefang",
		n = nan,
		part = nan,
		called = "yes",
		day = today,
		paid = -3,
		last = NOW + 9999,
	}, NOW)
	assert(broken.n == 0 and broken.part == 0 and not broken.called, "broken progress starts over")
	assert(broken.paid == 0 and broken.last == 0, "broken counters start over")
	assert(Hunt.repair({ day = today, paid = 1e9 }, NOW).paid == 0, "a count past the cap is broken")
	assert(
		Hunt.repair({ site = "BarrowCamp", boss = "Mirefang", n = 99 }, NOW).n == 0,
		"progress past the goal is broken"
	)
end
