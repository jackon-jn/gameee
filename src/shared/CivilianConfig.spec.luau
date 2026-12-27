--!strict
-- Headless spec for the hub's people (`lune run test`).
local CivilianConfig = require(script.Parent.CivilianConfig)
local Frontier = require(script.Parent.Frontier)
local HubLayout = require(script.Parent.HubLayout)
local Villages = require(script.Parent.Villages)

return function()
	-- the walk is one connected net and every corner has a way on
	local seen: { [string]: boolean } = { P0 = true }
	local queue = { "P0" }
	while #queue > 0 do
		for _, id in CivilianConfig.neighbours(table.remove(queue) :: string) do
			assert(CivilianConfig.NODES[id], `unknown corner {id}`)
			if not seen[id] then
				seen[id] = true
				table.insert(queue, id)
			end
		end
	end
	for id, at in CivilianConfig.NODES do
		assert(seen[id], `corner {id} cannot be reached`)
		assert(math.max(math.abs(at.X), math.abs(at.Z)) < HubLayout.HALF, `corner {id} is outside the hub`)
	end
	for _, link in CivilianConfig.LINKS do
		local a, b = CivilianConfig.NODES[link[1]], CivilianConfig.NODES[link[2]]
		assert(math.abs(a.Y - b.Y) < (a - b).Magnitude * 0.4, `{link[1]}-{link[2]} is too steep`)
	end

	-- the townspeople's day: every door and every place a plan sends them is a corner that can be walked to
	assert(#CivilianConfig.HOMES == 5, "a door for every house named")
	local hours = CivilianConfig.HOURS
	for i = 1, CivilianConfig.COUNT do
		local places: { CivilianConfig.Place } = { "Home", "Door", "Work", "Meet", "Stall" }
		for _, place in places do
			local goal = CivilianConfig.anchor(place :: any, i)
			assert(CivilianConfig.NODES[goal], `{place} {i}: no corner {goal}`)
			local at, legs = "S6", 0
			while at ~= goal do
				local nextAt = CivilianConfig.step(at, goal)
				assert(table.find(CivilianConfig.neighbours(at), nextAt), `{nextAt} is not beside {at}`)
				at, legs = nextAt, legs + 1
				assert(legs < 30, `the way to {goal} goes round`)
			end
		end
	end
	for _, home in CivilianConfig.HOMES do
		assert(#CivilianConfig.neighbours(home) == 1, `{home} is a door, not a way through`)
	end
	assert(CivilianConfig.plan(23, hours, 1, false) == "Home", "the capital sleeps at night")
	assert(CivilianConfig.plan(10, hours, 1, false) == "Work", "and works by day")

	-- posts stand in the hub; lost travellers wait outside it, in open regions
	for i, post in CivilianConfig.POSTS do
		assert(math.max(math.abs(post.at.X), math.abs(post.at.Z)) < HubLayout.HALF, `post {i}`)
		assert(math.abs(post.face.Magnitude - 1) < 1e-4, `post {i}: face`)
	end
	for i, at in CivilianConfig.LOST do
		assert(math.max(math.abs(at.X), math.abs(at.Z)) > HubLayout.HALF + 50, `lost traveller {i} is already home`)
		assert(Frontier.isOpen(Frontier.regionAt(at.X, at.Z), Frontier.CURRENT_WEEK), `lost traveller {i}: locked`)
	end
	assert(#CivilianConfig.PEOPLE >= CivilianConfig.COUNT, "everyone looks different")
	assert(CivilianConfig.ARREST_RANGE < CivilianConfig.SIGHT, "sight")
	assert(CivilianConfig.SIGHT < CivilianConfig.GIVE_UP, "a guard can reach what it sees")
	for kind, lines in CivilianConfig.LINES do
		assert(#lines > 0, `{kind}: nothing to say`)
	end

	-- the walk
	local a, b = Vector3.new(0, 0, 0), Vector3.new(10, 0, 0)
	local half, walking = CivilianConfig.positionAt(a, b, 100, 5, 101)
	assert((half - Vector3.new(5, 0, 0)).Magnitude < 1e-4 and walking, "half way")
	local done, still = CivilianConfig.positionAt(a, b, 100, 5, 500)
	assert((done - b).Magnitude < 1e-4 and not still, "arrives and stays")
	local before = CivilianConfig.positionAt(a, b, 100, 5, 99)
	assert((before - a).Magnitude < 1e-4, "a clock a little behind does not walk backwards")
	assert(CivilianConfig.positionAt(a, a, 0, 0, 5) == a, "standing")

	-- a glance at a player: facing 0 looks along -Z, and a positive yaw turns to -X
	local glance = CivilianConfig.glance
	assert(math.abs(glance(0, a, Vector3.new(-5, 0, -5)) - math.pi / 4) < 1e-4, "turns to someone in front")
	assert(math.abs(glance(0, a, Vector3.new(5, 0, 0)) + math.rad(60)) < 1e-4, "no farther than its limit")
	assert(glance(0, a, Vector3.new(0, 0, 5)) == 0, "not to someone behind")
	assert(glance(1, a, Vector3.new(0, 0, -15)) == 1, "nor to someone far off")
	assert(math.abs(glance(math.pi - 0.1, a, Vector3.new(0.5, 0, 5)) - math.pi) < 0.1, "across the half turn")

	-- a village day
	local plan = CivilianConfig.plan
	local day = { wake = 5, work = 7, sleep = 21 }
	assert(plan(4, day, 1, false) == "Home" and plan(21, day, 1, false) == "Home", "asleep")
	assert(plan(6, day, 1, false) == "Door", "up")
	assert(plan(9, day, 1, false) == "Work" and plan(15, day, 1, false) == "Work", "working")
	assert(plan(12, day, 1, false) == "Meet", "midday")
	assert(plan(18, day, 2, false) == "Meet" and plan(18, day, 1, false) == "Stall", "evening")
	assert(plan(9, day, 1, true) == "Home" and plan(18, day, 1, true) == "Stall", "rain")
	local late = { wake = 8, work = 10, sleep = 2 }
	assert(plan(1, late, 1, false) == "Stall" and plan(3, late, 1, false) == "Home", "past midnight")

	-- every village has a name for each of its six
	for id, village in Villages do
		local names = CivilianConfig.NAMES[village.race]
		assert(names and #names == 6, `{id}: six names`)
		assert(CivilianConfig.inVillage(Vector3.new(village.centre.X, 0, village.centre.Y)), `{id}: inside`)
	end
	assert(not CivilianConfig.inVillage(Vector3.zero), "the hub is no village")

	local sheltered = CivilianConfig.sheltered
	assert(sheltered(nil, false) and not sheltered(true, false), "the opening scene shelters")
	assert(not sheltered(nil, true), "not someone who has struck")
end
