--!strict
-- Headless spec for the shot, place-card and narrator-queue rules, and for the words every place and boss needs
-- (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local Chronicle = require(script.Parent.Chronicle)
local ChronicleAge = require(script.Parent.ChronicleAge)
local HubLayout = require(script.Parent.HubLayout)
local OpenWorld = require(script.Parent.OpenWorld)
local ShotRules = require(script.Parent.ShotRules)
local WorldLayout = require(script.Parent.WorldLayout)
local ZoneDiscovery = require(script.Parent.ZoneDiscovery)

return function()
	-- the HUD comes back only when the last holder lets go
	local holders: { [string]: true } = {}
	assert(ShotRules.hold(holders, "Arrival", true) and ShotRules.hold(holders, "Waystone", true), "two holders")
	assert(ShotRules.hold(holders, "Waystone", true), "taking twice is one hold")
	assert(ShotRules.shared(holders, "Arrival") and ShotRules.shared(holders, "Waystone"), "each sees the other")
	assert(ShotRules.hold(holders, "Waystone", false), "the arrival still holds")
	assert(not ShotRules.shared(holders, "Arrival"), "alone with the camera")
	assert(not ShotRules.hold(holders, "Arrival", false), "the last one lets go")
	assert(not ShotRules.hold(holders, "Arrival", false), "letting go twice does no harm")

	-- a boss that could strike during the film makes no entrance: its longest blow and two seconds of its chase
	local golem = Bosses.GOLEM
	local near, reach = ShotRules.BOSSES.StoneGolem.near, ShotRules.BOSSES.StoneGolem.reach
	assert(reach == 57 and near == 93, `the golem's longest blow lands at 57 studs, not {reach}`)
	assert(reach >= golem.attackRange and reach >= golem.stompRadius, "no blow of the golem is longer")
	assert(near >= reach + 2 * golem.chaseSpeed, "it cannot arrive during the film")
	for id, mini in Bosses.MINI do
		local row = ShotRules.BOSSES[id]
		assert(row.near >= mini.swipeRange + 2 * mini.speed, `{id} cannot arrive during the film`)
	end
	local lines: { [string]: true } = {}
	for id, row in ShotRules.BOSSES do
		assert(row.near < ShotRules.ENTRANCE_RANGE, `{id} can make an entrance`)
		local text, style = Chronicle.text(Chronicle.SEEN[id])
		assert(text and style == "prose" and not lines[text], `{id} has a footnote of its own`)
		lines[text] = true
	end
	for id in Chronicle.SEEN do
		assert(ShotRules.BOSSES[id], `{id} is a boss with an entrance`)
	end

	-- the entrance: in range, not too near, and never into a fight
	local range, calm = ShotRules.ENTRANCE_RANGE, ShotRules.CALM
	local stone, film = ShotRules.BOSSES.StoneGolem, ShotRules.FILM
	assert(ShotRules.entrance(stone, 110, 110, math.huge, 0) == film, "walking up to a boss")
	assert(ShotRules.entrance(stone, range, near, calm, 0) == film, "at the edge of every limit")
	assert(ShotRules.entrance(stone, range + 1, near, math.huge, 0) == nil, "too far: later, when it is near")
	assert(ShotRules.entrance(stone, 110, 110, calm - 0.1, 0) == nil, "in a fight: later")
	assert(ShotRules.entrance(stone, near, near - 1, math.huge, 0) == 0, "too near: met without a film")
	assert(ShotRules.entrance(stone, near, near - 1, 0, 0) == 0, "met in a fight")
	assert(ShotRules.entrance(stone, range + 1, 5, math.huge, 0) == nil, "far overhead is not near")

	-- a mini-boss that somebody wakes alone: its rise is long enough for a film, which is over before it stands
	local function woken(id: string, slept: number, risen: number, sinceBlow: number): number?
		-- the server looks every SLEEP_POLL seconds: somebody at 30 studs a second is this far inside the range by then
		local at = Bosses.MINI[id].emergeRange - 30 * Bosses.SLEEP_POLL
		local row = ShotRules.BOSSES[id]
		assert(at < row.near and at > row.reach, `{id}: inside its near limit, outside its reach`)
		return ShotRules.entrance(row, at, at, sinceBlow, ShotRules.riseLeft(row, slept, risen))
	end
	for _, id in { "Mirefang", "Thornmaw", "Ashen Warden" } do
		local rise = Bosses.MINI[id].emergeTime
		for _, risen in { 0, 0.15, ShotRules.RISE_SEEN } do
			local seconds = woken(id, 60, risen, math.huge)
			assert(seconds and seconds >= 1, `{id} makes its entrance {risen} s into its rise, bars in and out`)
			assert(risen + seconds <= rise + 1e-9, `{id}: the film is over when it stands`)
		end
		assert(woken(id, 60, ShotRules.RISE_SEEN + 0.01, math.huge) == 0, `{id} seen late: met without a film`)
		assert(woken(id, ShotRules.RISE_SLEPT - 0.1, 0, math.huge) == 0, `{id} just sank: an old swipe may still land`)
		assert(woken(id, 60, 0, calm - 0.1) == nil, `{id} rises into a fight: not now`)
		assert(Bosses.MINI[id].swipeWindup < ShotRules.RISE_SLEPT, `{id}: an old swipe has landed by then`)
	end
	local mire = ShotRules.BOSSES.Mirefang
	assert(ShotRules.entrance(mire, 60, mire.reach - 1, math.huge, 1.4) == 0, "within its reach there is never a film")
	assert(
		ShotRules.entrance(mire, 100, 100, math.huge, 1.4) == 1.4,
		"far off, a film begun in the rise ends with it too"
	)
	assert(ShotRules.entrance(mire, 100, 100, math.huge, 0) == film, "far off and risen: the whole film")
	assert(ShotRules.riseLeft(stone, 60, 0) == 0, "the golem never sleeps")

	-- how it is staged: the film, only bars and a footnote with another player near, or nothing yet
	local function other(distance: number, isPlayer: boolean, alive: boolean?, bossId: string?): ShotRules.Other
		return { distance = distance, alive = alive ~= false, player = isPlayer, bossId = bossId }
	end
	assert(ShotRules.staging({}) == "full", "alone: the film")
	assert(ShotRules.staging({ other(59, true) }) == "soft", "a player at 59 could strike")
	-- 60 covers melee and most casts, not the long shots (90 to 230 studs): there a blow ends the film
	assert(ShotRules.staging({ other(61, true) }) == "full", "a player at 61 leaves the film alone")
	assert(ShotRules.staging({ other(5, true, false) }) == "full", "so does a dead one")
	assert(ShotRules.staging({ other(59, false) }) == "none", "another enemy near: later")
	assert(ShotRules.staging({ other(61, false), other(5, false, false) }) == "full", "a far or a sleeping one")
	assert(ShotRules.staging({ other(5, true), other(59, false) }) == "none", "a player and an enemy near: later")
	assert(ShotRules.staging({ other(59, false), other(5, true) }) == "none", "in either order")
	assert(ShotRules.staging({ other(near - 1, false, true, "StoneGolem") }) == "none", "a golem strikes from farther")
	assert(ShotRules.staging({ other(near, false, true, "StoneGolem") }) == "full", "but not from its own limit")
	assert(ShotRules.staging({ other(59, false, true, "Thornmaw") }) == "none", "no boss counts for less than an enemy")

	-- where its camera stands: never in the boss's body, and always somewhere for a boss met at its limit
	assert(ShotRules.cameraAway(golem.height, near) == golem.height * 1.2, "a golem from 1.2 of its heights")
	assert(ShotRules.cameraAway(20, 100) == 45, "a smaller boss from 45 studs")
	assert(ShotRules.cameraAway(20, 28) == 20 and ShotRules.cameraAway(20, 27) == nil, "never nearer than it is tall")
	assert(ShotRules.cameraAway(golem.height, 0) == nil, "straight above it there is no place to stand")
	for id, mini in Bosses.MINI do
		assert(ShotRules.cameraAway(mini.height, ShotRules.BOSSES[id].near), `{id} can be filmed from its limit`)
	end

	-- cards: full once, quiet later, never twice within CARD_AGAIN for one place
	local again = ShotRules.CARD_AGAIN
	assert(ShotRules.card(true, nil) == "full" and ShotRules.card(false, nil) == "quiet", "first and later entries")
	assert(ShotRules.card(true, again - 1) == nil and ShotRules.card(false, again - 1) == nil, "too soon")
	assert(ShotRules.card(false, again) == "quiet", "after three minutes")

	-- the Chronicler's queue: which line is next
	local function moment(changes: { [string]: any }?): ShotRules.Moment
		local now: any = { intro = false, covered = false, shot = false, card = false, sinceHurt = math.huge }
		for key, value in changes or {} :: { [string]: any } do
			now[key] = value
		end
		return now
	end
	local function queue(...: string): { any }
		local list = {}
		for _, id in { ... } do
			table.insert(list, { id = id })
		end
		return list
	end
	local spot, foot = "arrive_Hub", "golemSeen"
	assert(ShotRules.pick(queue("meadowgate", spot, foot), moment()) == 3, "a boss's footnote goes first")
	assert(ShotRules.pick(queue("nightFalls", spot, "told"), moment()) == 2, "then the first of place and told")
	assert(ShotRules.pick(queue(spot, foot), moment({ intro = true })) == nil, "nothing over the title screen")
	assert(ShotRules.pick(queue(spot), moment({ sinceHurt = calm - 1 })) == nil, "a place waits out the fight")
	assert(ShotRules.pick(queue(spot, "bossPhase"), moment({ sinceHurt = 0 })) == 2, "a boss's phase does not")
	assert(ShotRules.pick(queue(spot), moment({ covered = true })) == nil, "nothing behind a window")
	assert(ShotRules.pick(queue(spot, foot), moment({ shot = true })) == 2, "only its own line in a shot")
	assert(ShotRules.pick(queue("nightFalls"), moment({ card = true })) == nil, "no strip under a card")

	-- ... which one has to go and comes again
	assert(not ShotRules.cut(spot, queue("told"), moment()), "a waiting line cuts nothing")
	assert(ShotRules.cut(spot, {}, moment({ covered = true })), "a window opened over it")
	assert(ShotRules.cut(spot, {}, moment({ shot = true })), "a shot began")
	assert(ShotRules.cut("chapter", {}, moment({ covered = true })), "a talk opened over a strip ...")
	assert(not ShotRules.late("chapter", math.huge, 0), "... which comes again however long the talk was")
	assert(not ShotRules.cut(foot, {}, moment({ shot = true })), "a footnote belongs to the shot")
	assert(ShotRules.cut(spot, queue(foot), moment()) and ShotRules.cut(foot, queue("bossPhase"), moment()), "cut")
	assert(not ShotRules.cut("bossPhase", queue(foot), moment({ covered = true })), "nothing cuts a boss's phase")

	-- ... and which one is lost: a footnote is gone after eight seconds with its fade, or with the first wound
	local life = ShotRules.FOOTNOTE_LIFE
	assert(life <= 7, "seven seconds and one of fading")
	for _, id in { foot, "wardenSeen", "eventSeen" } do
		assert(not ShotRules.spent(id, life, math.huge) and ShotRules.spent(id, life + 0.1, math.huge), "its time")
		assert(ShotRules.spent(id, 0, 0) and ShotRules.late(id, 0, 0), "hurt")
	end
	assert(not ShotRules.spent(spot, math.huge, 0), "a line that is being written stays")
	local told = ChronicleAge.TOLD_LIFE
	assert(not ShotRules.late(spot, told, 0) and ShotRules.late(spot, told + 1, 0), "a place left long ago")
	assert(not ShotRules.late("firstSteps", told, 0) and ShotRules.late("firstSteps", told + 1, 0), "the arrival")
	assert(not ShotRules.late("meadowgate", math.huge, 0), "what somebody earned is never late")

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
	assert(at(fall.X, 77, fall.Y) == "GreatWaterfall", "the fall at the citadel's water gate")
	assert(at(2035, 20, -2562) == "GreatWaterfall" and at(1981, 30, -2570) == "GreatWaterfall", "its pool and the bank")
	assert(at(fall.X + 23, 210, fall.Y + 55) == "Castle", "60 studs inside the gate is the citadel")
	assert(at(3800, 980, -801) == "SkyArchipelago" and at(3800, 5, -801) ~= "SkyArchipelago", "up there, not under it")
	assert(at(-900, 250, -3265) == "SnowCamp" and at(-3830, 60, -1450) == "EmberLanding", "the camp and the landing")
	assert(at(-2894, 60, 2926) == "HarbourReach" and at(-404, 80, 2898) == "TwinEnclave", "the coast's landmarks")
	assert(at(2800, 200, 0) == "SunscarPlateau" and at(-600, 400, -3300) == "SnowHeights", "wild places")
	assert(at(-600, 200, -3300) == "Wilds", "below the snow line")
	assert(at(0, 3000, 0) == nil, "the empty sky has no name")
	for id, delve in OpenWorld.DELVES do
		assert(at(delve.x, -897, delve.z) == id, `the hall {id} under its door`)
	end

	-- the first box that holds a point names it, so a later place's middle must not lie inside an earlier one
	for i, place in WorldLayout.PLACES do
		local middle = (place.min + place.max) / 2
		local first = ZoneDiscovery.zoneAt(WorldLayout.PLACES, middle)
		assert(first and first.id == place.id, `{first and first.id} hides {place.id}`)
		for k = i + 1, #WorldLayout.PLACES do
			local later = WorldLayout.PLACES[k]
			local gap = Vector2.new(place.min.X - later.min.X, place.min.Z - later.min.Z)
			assert(
				gap ~= Vector2.zero or place.max.Y <= later.min.Y or later.max.Y <= place.min.Y,
				"one box, two names"
			)
		end
	end

	-- every place a player can walk into has a name and one short sentence, and no sentence is left over
	local known: { [string]: boolean } = {}
	local leaning = 0 -- lines about people who are not there
	for _, rows in { WorldLayout.ZONES, WorldLayout.PLACES } do
		for _, row in rows do
			assert(not known[row.id], `one row for {row.id}`)
			known[row.id] = true
			local arrival = Chronicle.ARRIVALS[row.id]
			assert(#row.name > 0 and arrival, `{row.id} has a name and an arrival`)
			local line = Chronicle.text("arrive_" .. row.id) :: string
			assert(#line > 0 and #line <= 72, `{row.id}: at most 72 characters`)
			assert(not string.find(line, "!", 1, true), `{row.id} does not shout`)
			local low = string.lower(line)
			for _, crutch in { "nobody", "no one", "someone", "anyone" } do
				if string.find(low, crutch, 1, true) then
					leaning += 1
					break
				end
			end
			assert(#(arrival.title or row.name) <= 24 and #(arrival.sub or "") <= 24, `{row.id} fits its card`)
		end
	end
	assert(leaning <= 4, `{leaning} of the lines lean on nobody or someone: say what can be seen or heard there`)
	for id in Chronicle.ARRIVALS do
		assert(known[id], `{id} is a place`)
	end
end
