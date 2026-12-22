--!strict
-- Headless spec for the save migrations (`lune run test`).
local SaveMigrations = require(script.Parent.SaveMigrations)
local WorldLayout = require(script.Parent.WorldLayout)

local function ids(list: { any }): { [string]: boolean }
	local set = {}
	for _, item in list do
		set[item.id] = true
	end
	return set
end

return function()
	assert(SaveMigrations.VERSION == 3, "two steps so far: saves are written as version 3")

	-- The rename this step follows is the one WorldLayout has now.
	local zones, stones = ids(WorldLayout.ZONES), ids(WorldLayout.WAYSTONES)
	assert(zones.Cinderhold and stones.Cinderhold, "Cinderhold is a zone and a waystone")
	assert(not zones.VolcanicManor and not stones.VolcanicManor, "the old id is gone from the map")

	-- A save from before versions existed, with the old id in all three places.
	local old: { [string]: any } = {
		ZoneDiscovery = { found = { "Hub", "VolcanicManor", "Castle" } },
		Waystones = { Unlocked = { Hub = true, VolcanicManor = true } },
		MemoryBook = {
			entries = {
				{ id = "zone:Hub", at = 1, note = "Aevrathos Spawn" },
				{ id = "zone:VolcanicManor", at = 2, note = "Volcanic Manor" },
				{ id = "way:VolcanicManor", at = 3, note = "Volcanic Manor" },
			},
		},
		Inventory = { Gold = 250, Items = { IronOre = 3 } },
	}
	local new = SaveMigrations.migrate(old)
	assert(new ~= old and SaveMigrations.versionOf(new) == SaveMigrations.VERSION, "a migrated copy at the version")
	assert(table.concat(new.ZoneDiscovery.found, ",") == "Hub,Cinderhold,Castle", "zone renamed in place")
	assert(new.Waystones.Unlocked.Cinderhold == true and new.Waystones.Unlocked.VolcanicManor == nil, "stone renamed")
	assert(new.Waystones.Unlocked.Hub == true, "other stones kept")
	local second, third = new.MemoryBook.entries[2], new.MemoryBook.entries[3]
	assert(second.id == "zone:Cinderhold" and second.note == "Cinderhold Manor" and second.at == 2, "zone page renamed")
	assert(third.id == "way:Cinderhold" and third.note == "Cinderhold Manor" and third.at == 3, "stone page renamed")
	assert(new.Inventory.Gold == 250 and new.Inventory.Items.IronOre == 3, "other keys carried over")

	-- The loaded save itself is never changed.
	assert(old.PlayerData == nil and old.ZoneDiscovery.found[2] == "VolcanicManor", "input untouched")
	assert(old.Waystones.Unlocked.VolcanicManor == true, "input stone untouched")
	assert(old.MemoryBook.entries[2].id == "zone:VolcanicManor", "input page untouched")

	-- A current save is returned as it is; migrating twice changes nothing more.
	assert(SaveMigrations.migrate(new) == new, "a current save is not copied")

	-- Both ids saved: one entry is kept, not two.
	local both = SaveMigrations.migrate({
		ZoneDiscovery = { found = { "VolcanicManor", "Cinderhold", "VolcanicManor" } },
		Waystones = { Unlocked = { VolcanicManor = true, Cinderhold = true } },
		MemoryBook = {
			entries = {
				{ id = "zone:Cinderhold", at = 5, note = "Cinderhold Manor" },
				{ id = "zone:VolcanicManor", at = 2, note = "Volcanic Manor" },
			},
		},
	})
	assert(table.concat(both.ZoneDiscovery.found, ",") == "Cinderhold", "no duplicate zone")
	assert(both.Waystones.Unlocked.Cinderhold == true and both.Waystones.Unlocked.VolcanicManor == nil, "one stone")
	assert(#both.MemoryBook.entries == 1 and both.MemoryBook.entries[1].at == 5, "no duplicate page")

	-- A bloodline from before the lock is locked when a new roll of it would be; a common one is not.
	local function lockOf(id: any, version: number): any
		local save = { PlayerData = { version = version }, Bloodline = { id = id, at = 1 } }
		return (SaveMigrations.migrate(save).Bloodline :: any).locked
	end
	assert(lockOf("Stormborn", 2) and lockOf("Duskwalker", 2) and lockOf("Sunforged", 1), "Epic and up get the lock")
	assert(not lockOf("Emberblood", 2) and not lockOf("Frostveil", 2) and not lockOf("", 2), "the others stay open")
	assert(not lockOf("Stormborn", 3), "a lock the player took off later stays off")

	-- Missing and malformed keys do not stop a load.
	assert(SaveMigrations.versionOf(SaveMigrations.migrate({})) == 3, "an empty save migrates")
	local odd = SaveMigrations.migrate({
		ZoneDiscovery = "junk",
		Waystones = { Unlocked = 5 },
		MemoryBook = { entries = { 7, { id = 3 } } :: { any } },
		PlayerData = "junk",
		Bloodline = { id = 7 },
	})
	assert(odd.ZoneDiscovery == "junk" and odd.PlayerData.version == 3, "malformed keys are left for their system")

	-- A new profile (the template carries the current version) is not migrated.
	local fresh = { PlayerData = { version = SaveMigrations.VERSION }, ZoneDiscovery = { found = { "VolcanicManor" } } }
	assert(SaveMigrations.migrate(fresh) == fresh, "a new profile is returned as it is")
	assert(fresh.ZoneDiscovery.found[1] == "VolcanicManor", "and no step ran on it")

	-- A save this server cannot read is refused, not guessed at.
	for _, version in { 4, 0, 1.5, 0 / 0 } do
		assert(not pcall(SaveMigrations.migrate, { PlayerData = { version = version } }), `version {version} refused`)
	end

	-- Steps run in order, each once, starting at the saved version.
	local function mark(name: string)
		return function(data: any)
			data.trail = (data.trail or "") .. name
		end
	end
	local steps = { mark("a"), mark("b"), mark("c") }
	assert(SaveMigrations.run({}, steps).trail == "abc", "version 1 runs every step")
	local later = SaveMigrations.run({ PlayerData = { version = 3 } }, steps)
	assert(later.trail == "c" and later.PlayerData.version == 4, "version 3 runs only step 3")

	-- A step that fails leaves the loaded save as it was.
	local input: { [string]: any } = { ZoneDiscovery = { found = { "Hub" } } }
	local ok = pcall(SaveMigrations.run, input, {
		function(data: any)
			table.insert(data.ZoneDiscovery.found, "half")
			error("boom")
		end,
	})
	assert(not ok and #input.ZoneDiscovery.found == 1 and input.PlayerData == nil, "a failed step changes nothing")
end
