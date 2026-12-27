--!strict
-- Headless spec for WorldEventConfig (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local C = require(script.Parent.WorldEventConfig)
local Items = require(script.Parent.Items)
local PartBreaks = require(script.Parent.PartBreaks)
local Realms = require(script.Parent.Realms)
local SeaLayout = require(script.Parent.SeaLayout)
local Villages = require(script.Parent.Villages)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	assert(C.GATHER == 60, "the rally is called a minute ahead")
	assert(C.FIRST.min < C.FIRST.max and C.GAP.min < C.GAP.max, "no fixed minute")
	assert(C.REST >= 120 and C.REST < C.GAP.min, "a hunt may come sooner than the next rally, never right after one")

	-- every beacon site may call more than one real mini-boss, and none lies at a safe zone, a village or the hub
	local pairsOf = 0
	for _, site in WorldLayout.WILD_SITES do
		local bosses = C.BOSSES[site.id]
		assert((bosses ~= nil) == (site.beacon == true), `{site.id}: a beacon site has its bosses, others none`)
		assert((C.FIRES[site.id] ~= nil) == (site.beacon == true), `{site.id}: a beacon site names its fire`)
		if not bosses then
			continue
		end
		assert(#bosses >= 2, `{site.id} does not always call the same boss`)
		pairsOf += #bosses
		for _, id in bosses do
			assert(Bosses.MINI[id], `{site.id} calls a Bosses.MINI boss, not {id}`)
		end
		local clear = C.ARENA_RADIUS + C.NEW_CLEAR
		for _, zone in WorldLayout.ZONES do
			if zone.layer ~= "Overworld" or not (zone.safe or Villages["village" .. zone.id]) then
				continue
			end
			local x = math.clamp(site.at.X, zone.min.X, zone.max.X)
			local z = math.clamp(site.at.Y, zone.min.Z, zone.max.Z)
			assert((site.at - Vector2.new(x, z)).Magnitude > clear, `{site.id} is well away from {zone.id}`)
		end
	end
	for id in C.BOSSES do
		local known = false
		for _, site in WorldLayout.WILD_SITES do
			known = known or site.id == id
		end
		assert(known, `C.BOSSES names a wild site, not {id}`)
	end

	-- the fire goes out more than once in a fight, and lighting it never holds the boss down
	assert(C.FIRE.first + C.FIRE.again < C.LIMIT / 2, "the fire goes out again in time")
	assert(PartBreaks.STUN_TIME < 0.1 * (C.FIRE.hold + C.FIRE.again), "the boss stands most of the fight")

	-- the choice: all pairs possible, never the site before or one that is shut, harder pairs for older readers
	local function hard(p: C.Pick): number
		local tier = 0
		for _, site in WorldLayout.WILD_SITES do
			tier = if site.id == p.site then site.tier else tier
		end
		return tier + Bosses.MINI[p.boss].danger
	end
	local function odds(rank: number): number -- how hard the pair drawn is, on average
		local sum, total = 0, 0
		for _, p in C.picks(rank, nil, {}) do
			assert(p.weight > 0, "every pair stays possible")
			sum += p.weight * hard(p)
			total += p.weight
		end
		return sum / total
	end
	assert(#C.picks(1, nil, {}) == pairsOf, "a fresh server can draw any pair")
	assert(odds(5) > odds(3) and odds(3) > odds(1), "older readers meet harder pairs")
	for _, p in C.picks(3, "BarrowCamp", { CinderScar = true }) do
		assert(p.site ~= "BarrowCamp" and p.site ~= "CinderScar", "not the last site, not a shut one")
	end
	local shut = {}
	for id in C.BOSSES do
		shut[id] = true
	end
	assert(#C.picks(3, nil, shut) == 0 and #C.picks(3, "BarrowCamp", shut) == 0, "nothing to draw while all are shut")
	shut.BarrowCamp = nil :: any
	local again = C.picks(3, "BarrowCamp", shut)
	assert(#again > 0 and again[1].site == "BarrowCamp", "the last site comes again when it is the only open one")

	-- the server's book draws the event to the places it points at: up to 1 + OMENS times as likely, and no site is lost
	local function weights(last: string?, omens: { [string]: number }?): { [string]: number }
		local bySite: { [string]: number } = {}
		for _, p in C.picks(3, last, {}, omens) do
			bySite[p.site] = (bySite[p.site] or 0) + p.weight
		end
		return bySite
	end
	local plain = weights(nil, nil)
	local led = weights(nil, { CinderScar = 2 })
	assert(math.abs(led.CinderScar - 3 * plain.CinderScar) < 1e-9, "an omen of 2 makes a site three times as likely")
	assert(led.BarrowCamp == plain.BarrowCamp and led.SunkenNave == plain.SunkenNave, "and moves no other site")
	led = weights(nil, { CinderScar = 50 })
	assert(math.abs(led.CinderScar - (1 + C.OMENS) * plain.CinderScar) < 1e-9, "many omens stop at OMENS")
	led = weights(nil, { AshenOssuary = 1 })
	assert(led.CinderScar > plain.CinderScar, "a place without a beacon draws the site next to it")
	led = weights("CinderScar", { CinderScar = 1 })
	assert(led.CinderScar == nil and led.SunkenNave > plain.SunkenNave, "a closed one the next open site")
	led = weights(nil, { nowhere = 3 })
	for site, weight in plain do
		assert(led[site] == weight, "an id that is no place draws nothing")
	end

	assert(not C.openAt(Vector3.zero), "nothing stands up in the hub")
	assert(not C.openAt(Vector3.new(933, 0, 933)), "nor in Riverbend, which the golem walks through")
	for _, site in WorldLayout.WILD_SITES do
		assert(not C.BOSSES[site.id] or C.openAt(Vector3.new(site.at.X, 0, site.at.Y)), `{site.id} is in open country`)
	end
	local open = 0
	for _, p in WorldLayout.GOLEM.circuit do
		open += if C.openAt(Vector3.new(p.X, 0, p.Y)) then 1 else 0
	end
	assert(open >= 5, `the golem keeps points to stand up at: {open}`)

	-- the same weights draw the golem's next start (RoamingBoss): the point closest to each place the book points at
	local circuit = WorldLayout.GOLEM.circuit
	for i, weight in C.drawn(circuit, {}) do
		assert(weight == 1, `without an omen every point is as likely: {i}`)
	end
	local scar: Vector2
	for _, wild in WorldLayout.WILD_SITES do
		scar = if wild.id == "CinderScar" then wild.at else scar
	end
	local pulled = C.drawn(circuit, { CinderScar = 2, nowhere = 3 })
	local three = table.find(pulled, 3) :: number
	assert(#pulled == #circuit and three, "an omen of 2 makes a point three times as likely")
	for i, p in circuit do
		assert(i == three or pulled[i] == 1, `and leaves the others as likely as before: {i}`)
		assert((p - scar).Magnitude >= (circuit[three] - scar).Magnitude, `the closest one is drawn, not {i}`)
	end
	assert(C.drawn(circuit, { CinderScar = 50 })[three] == 1 + C.OMENS, "many omens stop at OMENS here too")
	assert(#C.drawn({}, { CinderScar = 2 }) == 0, "no open point, nothing drawn")
	local drawn: { [string]: boolean } = {}
	for i = 0, 999 do
		local p = C.draw(C.picks(1, nil, {}), i / 1000)
		drawn[p.site .. p.boss] = true
	end
	for _, p in C.picks(1, nil, {}) do
		assert(drawn[p.site .. p.boss], `the draw can land on {p.boss} at {p.site}`)
	end

	-- each site without a beacon has a chest worth a sea chest or so, with an id no other chest uses
	local ids: { [string]: boolean } = {}
	for _, chest in SeaLayout.CHESTS do
		ids[chest.id] = true
	end
	for _, chest in Realms.CHESTS do
		ids[chest.id] = true
	end
	for _, site in WorldLayout.WILD_SITES do
		if not site.beacon then
			local id = C.chestId(site.id)
			assert(not ids[id], `chest id {id} is unique`)
			ids[id] = true
			local gold = C.chestGold(site.tier)
			assert(gold >= 60 and gold <= 150, `{id} pays {gold} gold, like the sea and realm chests`)
		end
	end

	-- the reward: the top fighter gets all of it, others their part, more at higher tiers
	assert(C.reward(1, 1) == C.GOLD and C.reward(0.6, 1) == math.round(C.GOLD * 0.6), "gold follows the part")
	assert(C.reward(1, 3) > C.reward(1, 2) and C.reward(1, 2) > C.reward(1, 1), "higher tiers pay more")

	-- loot: existing items only, every weight positive, every roll lands on one
	local hits: { [string]: boolean } = {}
	for _, e in C.LOOT do
		assert(Items[e.item], `loot item {e.item} exists`)
		assert(e.weight > 0, `loot weight for {e.item}`)
	end
	for i = 0, 999 do
		hits[C.roll(i / 1000)] = true
	end
	for _, e in C.LOOT do
		assert(hits[e.item], `the roll can land on {e.item}`)
	end
	assert(C.roll(1) == C.LOOT[#C.LOOT].item and C.roll(0) == C.LOOT[1].item, "the roll's ends")

	-- the eclipse: 1 to 2 hours from one start to the next, never at a steady beat, the same whenever a server asks
	local from, to = C.eclipse(1_790_000_000)
	local shortest, longest = math.huge, 0
	for _ = 1, 500 do
		assert(to - from == C.ECLIPSE.length, "an eclipse lasts its length")
		assert(C.eclipse(from) == from and C.eclipse(to - 1) == from, "asked while it runs: the same one")
		assert(C.eclipse(from - 1) == from, "asked just before it: that one")
		local nextFrom, nextTo = C.eclipse(to)
		local gap = nextFrom - from
		assert(gap >= 3600 and gap <= 7200, `{gap} s from one eclipse to the next`)
		shortest, longest = math.min(shortest, gap), math.max(longest, gap)
		from, to = nextFrom, nextTo
	end
	assert(longest - shortest > 1800, "the gaps differ")
	assert(C.ECLIPSE.length < C.GAP.min, "no rally falls due inside the eclipse it gave way to")
	assert(C.ECLIPSE.fight < C.LIMIT and C.ECLIPSE.gold > 1 and C.ECLIPSE.gold <= 2, "the dark is short, the pay fair")

	assert(C.TAKE_RANGE > 4 and C.TTL > 30 and C.MAX_OPEN >= 2, "loot can be walked to and taken")
end
