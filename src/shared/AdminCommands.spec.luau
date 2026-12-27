--!strict
-- Headless spec for AdminCommands (`lune run test`): good arguments pass, and every kind of bad one is refused for
-- every command.
local AdminCommands = require(script.Parent.AdminCommands)
local Items = require(script.Parent.Items)

local GOOD: { { any } } = {
	{ "fly", { on = true } },
	{ "noclip", { on = false } },
	{ "speed", { mult = 2.5 } },
	{ "goto", { x = 0, y = 50, z = 6000 } },
	{ "goto", { place = "SkyRealm" } },
	{ "goto", { player = 1 } },
	{ "goto", { player = -1 } },
	{ "weapon", { id = "" } },
	{ "give", { item = "Moonpetal", n = 999 } },
	{ "take", { item = "Moonpetal", n = 1 } },
	{ "gear", { id = "BladeCommon" } },
	{ "gold", { n = -1e6 } },
	{ "gold", { n = 1 } },
	{ "stat", { stat = "Health", value = 0 } },
	{ "stat", { stat = "Mana", value = 100 } },
	{ "stat", { stat = "Alignment", value = -100 } },
	{ "hour", { hour = 24 } },
	{ "weather", { id = "Storm" } },
	{ "eclipse", { on = true } },
	{ "boss", { id = "random", action = "spawn" } },
	{ "boss", { id = "StoneGolem", action = "reset" } },
	{ "event", { site = "CinderScar", action = "start" } },
}

local BAD: { { any } } = {
	{ "speed", { mult = 0.5 } },
	{ "speed", { mult = 10.1 } },
	{ "goto", { x = 0, y = 50 } },
	{ "goto", { x = 5000, y = 50, z = 0 } },
	{ "goto", { place = "Nowhere" } },
	{ "goto", { place = "SkyRealm", player = 1 } },
	{ "goto", { player = 1.5 } },
	{ "weapon", { id = "NoSuchWeapon" } },
	{ "give", { item = "Moonpetal", n = 0 } },
	{ "give", { item = "Moonpetal", n = 1000 } },
	{ "give", { item = "Moonpetal", n = 1.5 } },
	{ "give", { item = "Moonpetal", n = -5 } },
	{ "gear", { id = "Moonpetal" } },
	{ "gold", { n = 0 } },
	{ "gold", { n = 1e6 + 1 } },
	{ "gold", { n = 0.5 } },
	{ "stat", { stat = "Mana", value = 101 } },
	{ "stat", { stat = "Alignment", value = 501 } },
	{ "stat", { stat = "Alignment", value = 3.7 } },
	{ "stat", { stat = "Level", value = 1 } },
	{ "hour", { hour = 24.1 } },
	{ "weather", { id = "Hail" } },
	{ "boss", { id = "StoneGolem", action = "kill" } },
	{ "event", { site = "WyvernRoost", action = "start" } }, -- not a beacon site
	{ "nothing", {} },
}

local WRONG: { any } =
	{ 0 / 0, math.huge, -math.huge, 1e300, "", "text", string.rep("a", 10_000), true, {}, newproxy() }

return function()
	for i, case in GOOD do
		local command, args = case[1], case[2]
		assert(AdminCommands.known(command), `{command} is known`)
		assert(AdminCommands.valid(command, args), `good case {i} ({command}) passes`)

		local extra: { [any]: any } = table.clone(args)
		extra.extra = 1
		assert(not AdminCommands.valid(command, extra), `{command} refuses an extra key`)
		local listed: { [any]: any } = table.clone(args)
		listed[1] = 1
		assert(not AdminCommands.valid(command, listed), `{command} refuses a numbered key`)
		assert(not AdminCommands.valid(command, setmetatable(table.clone(args), {})), `{command} refuses a metatable`)
		assert(not AdminCommands.valid(command, {}), `{command} refuses no arguments`)
		assert(not AdminCommands.valid(command, "text"), `{command} refuses a string as the table`)
		assert(not AdminCommands.valid(command, nil), `{command} refuses nil`)

		for key, value in args do
			local cyclic: { [any]: any } = table.clone(args)
			cyclic[key] = cyclic
			assert(not AdminCommands.valid(command, cyclic), `{command} refuses itself as {key}`)
			for _, wrong in WRONG do
				if type(wrong) == type(value) and (type(value) == "boolean" or wrong == "") then
					continue -- the one other value of its type that may be right
				end
				local changed: { [any]: any } = table.clone(args)
				changed[key] = wrong
				assert(not AdminCommands.valid(command, changed), `{command} refuses {typeof(wrong)} as {key}`)
			end
		end
	end
	for i, case in BAD do
		assert(not AdminCommands.valid(case[1], case[2]), `bad case {i} ({case[1]}) is refused`)
	end
	for _, wrong in WRONG do
		assert(not AdminCommands.known(wrong), `{typeof(wrong)} is no command`)
	end

	local seen: { [string]: boolean } = {}
	for _, place in AdminCommands.PLACES do
		assert(not seen[place.id], `place {place.id} is listed once`)
		seen[place.id] = true
		assert(AdminCommands.valid("goto", { place = place.id }), `place {place.id} is accepted`)
	end
	assert(seen.Hub and seen.Millbrook and seen.Underworld and seen.CinderScar, "waystones, villages and realms")
	for id in AdminCommands.GEAR do
		assert(Items[id], `gear {id} is an item`)
	end
end
