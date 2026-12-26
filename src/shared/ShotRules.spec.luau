--!strict
-- Headless spec for the shot and place-card rules, and for the words every place needs (`lune run test`).
local Chronicle = require(script.Parent.Chronicle)
local HubLayout = require(script.Parent.HubLayout)
local OpenWorld = require(script.Parent.OpenWorld)
local ShotRules = require(script.Parent.ShotRules)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	-- the HUD comes back only when the last holder lets go
	local holders: { [string]: true } = {}
	assert(ShotRules.hold(holders, "Arrival", true) and ShotRules.hold(holders, "Waystone", true), "two holders")
	assert(ShotRules.hold(holders, "Waystone", true), "taking twice is one hold")
	assert(ShotRules.hold(holders, "Waystone", false), "the arrival still holds")
	assert(not ShotRules.hold(holders, "Arrival", false), "the last one lets go")
	assert(not ShotRules.hold(holders, "Arrival", false), "letting go twice does no harm")

	-- a boss enters once, awake, in range but not on top of a player, and never into a fight
	local range, near, calm = 250, ShotRules.ENTRANCE_NEAR, ShotRules.CALM
	assert(ShotRules.entrance(false, true, 200, range, math.huge), "walking up to a boss")
	assert(ShotRules.entrance(false, true, range, range, calm), "at the edge of both limits")
	assert(not ShotRules.entrance(true, true, 200, range, math.huge), "seen before")
	assert(not ShotRules.entrance(false, false, 200, range, math.huge), "asleep")
	assert(not ShotRules.entrance(false, true, near, range, math.huge), "too close")
	assert(not ShotRules.entrance(false, true, range + 1, range, math.huge), "too far")
	assert(not ShotRules.entrance(false, true, 200, range, calm - 0.1), "in a fight")

	-- cards: full once, quiet later, never twice within CARD_AGAIN for one place
	local again = ShotRules.CARD_AGAIN
	assert(ShotRules.card(true, nil) == "full" and ShotRules.card(false, nil) == "quiet", "first and later entries")
	assert(ShotRules.card(true, again - 1) == nil and ShotRules.card(false, again - 1) == nil, "too soon")
	assert(ShotRules.card(false, again) == "quiet", "after three minutes")

	-- the smaller box names the spot
	local function at(x: number, y: number, z: number): string?
		local place = ShotRules.placeAt(WorldLayout.ZONES, WorldLayout.PLACES, Vector3.new(x, y, z))
		return place and place.id
	end
	local tower = HubLayout.BOOK_TOWER.c
	local fall = WorldLayout.POI.greatWaterfall
	assert(at(-985, 74, 0) == "GoldenVale", "the arrival hill")
	assert(at(-1267, 40, 333) == "Millbrook", "a village stays a village inside its vale")
	assert(at(0, 5, 0) == "Hub" and at(tower.X, 20, tower.Y) == "BookTower", "the plaza and its tower")
	assert(at(fall.X, 77, fall.Y) == "GreatWaterfall", "the fall inside the castle grounds")
	assert(at(2800, 200, 0) == "SunscarPlateau" and at(-600, 400, -3300) == "SnowHeights", "wild places")
	assert(at(-600, 200, -3300) == "Wilds", "below the snow line")
	assert(at(0, 3000, 0) == nil, "the empty sky has no name")
	for id, delve in OpenWorld.DELVES do
		assert(at(delve.x, -897, delve.z) == id, `the hall {id} under its door`)
	end

	-- every place a player can walk into has a name and one short sentence, and no sentence is left over
	local known: { [string]: boolean } = {}
	for _, rows in { WorldLayout.ZONES, WorldLayout.PLACES } do
		for _, row in rows do
			assert(not known[row.id], `one row for {row.id}`)
			known[row.id] = true
			local arrival = Chronicle.ARRIVALS[row.id]
			assert(#row.name > 0 and arrival, `{row.id} has a name and an arrival`)
			local line = Chronicle.text("arrive_" .. row.id) :: string
			assert(#line > 0 and #line <= 120, `{row.id}: one sentence of at most 120 characters`)
			assert(#(arrival.title or row.name) <= 24 and #(arrival.sub or "") <= 24, `{row.id} fits its card`)
		end
	end
	for id in Chronicle.ARRIVALS do
		assert(known[id], `{id} is a place`)
	end
end
