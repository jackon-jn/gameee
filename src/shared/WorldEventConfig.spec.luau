--!strict
-- Headless spec for WorldEventConfig (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local C = require(script.Parent.WorldEventConfig)
local Items = require(script.Parent.Items)
local Realms = require(script.Parent.Realms)
local SeaLayout = require(script.Parent.SeaLayout)
local WorldClock = require(script.Parent.WorldClock)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	-- one event fits inside one cycle, and the phases run Idle, Gathering, Active, Idle
	assert(C.START + C.GATHER + C.LIMIT < WorldClock.CYCLE, "the event ends inside its cycle")
	assert(C.phase(0) == "Idle" and C.phase(C.START - 1) == "Idle", "idle before the beacon")
	assert(C.phase(C.START) == "Gathering" and C.phase(C.START + C.GATHER - 1) == "Gathering", "gathering")
	assert(C.phase(C.START + C.GATHER) == "Active", "the boss comes after the gathering")
	assert(C.phase(C.START + C.GATHER + C.LIMIT) == "Idle", "idle after the limit")

	-- every beacon site calls a real mini-boss, and the sites take turns
	local beacons: { string } = {}
	for _, site in WorldLayout.WILD_SITES do
		if site.beacon then
			table.insert(beacons, site.id)
			assert(Bosses.MINI[C.BOSS[site.id]], `beacon {site.id} calls a Bosses.MINI boss`)
		end
	end
	for id in C.BOSS do
		assert(table.find(beacons, id), `C.BOSS names beacon site {id}`)
	end
	assert(C.siteFor(0, beacons) ~= C.siteFor(1, beacons), "the next cycle moves to another site")
	assert(C.siteFor(#beacons, beacons) == C.siteFor(0, beacons), "the sites take turns")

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

	-- the reward: everyone who takes part gets at least FLOOR of it, the top contributor all of it, more at higher tiers
	assert(C.reward(0, 1) == math.round(C.GOLD * C.FLOOR), "a light contributor gets the floor")
	assert(C.reward(1, 1) == C.GOLD, "the top contributor gets the full gold")
	assert(C.reward(5, 1) == C.GOLD and C.reward(-1, 1) == C.reward(0, 1), "the share is clamped")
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

	assert(C.TAKE_RANGE > 4 and C.TTL > 30 and C.MAX_OPEN >= 2, "loot can be walked to and taken")
	assert(C.MIN_DAMAGE_SHARE > 0 and C.MIN_DAMAGE_SHARE < 0.5 and C.MIN_PRESENCE > 0, "contributors")
	assert(C.SCALE_PER >= 0 and C.SCALE_CAP >= 1, "health scaling")
end
