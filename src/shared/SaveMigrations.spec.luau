--!strict
-- Headless spec for the save migrations (`lune run test`).
local Looks = require(script.Parent.Looks)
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
	assert(SaveMigrations.VERSION == 7, "six steps so far: saves are written as version 7")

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
	assert(SaveMigrations.versionOf(SaveMigrations.migrate({})) == SaveMigrations.VERSION, "an empty save migrates")
	local odd = SaveMigrations.migrate({
		ZoneDiscovery = "junk",
		Waystones = { Unlocked = 5 },
		MemoryBook = { entries = { 7, { id = 3 } } :: { any } },
		PlayerData = "junk",
		Bloodline = { id = 7 },
	})
	assert(
		odd.ZoneDiscovery == "junk" and odd.PlayerData.version == SaveMigrations.VERSION,
		"malformed keys are left for their system"
	)

	-- Step 3 -> 4: face and outfit become eyes/mouth/mark and the six outfit picks; skin and hair stay.
	local faces = {
		Calm = "Calm Level None",
		Smile = "Bright Smile None",
		Freckles = "Bright Smile Freckles",
		Skeptic = "Keen Smirk None",
		Uneasy = "Weary Frown None",
		Wry = "Sly Smirk None",
		Sly = "Sly Smile None",
		Stitched = "Weary Level Stitches",
	}
	for face, want in faces do
		local save = {
			PlayerData = { version = 3 },
			Appearance = { skin = "Ebony", face = face, hair = "Bun", outfit = "Smith" },
		}
		local look = SaveMigrations.migrate(save).Appearance
		assert(`{look.eyes} {look.mouth} {look.mark}` == want, `face {face}`)
		assert(Looks.valid(look), `face {face} becomes real picks`)
		assert(look.face == nil and look.outfit == nil and look.skin == "Ebony" and look.hair == "Bun", "old fields go")
		assert(save.Appearance.face == face, "the loaded save is untouched")
	end
	local outfits = {
		Scribe = "Tunic Royal Plain Charcoal None Gold",
		Wayfarer = "Tunic Tan Plain Umber Sash Leather",
		Warden = "Tunic Forest Plain Charcoal Sash Bronze",
		Smith = "Tunic Brick Plain Charcoal None Copper",
	}
	for outfit, want in outfits do
		local look = SaveMigrations.migrate({ Appearance = { face = "Calm", outfit = outfit } }).Appearance
		local got = { look.shirt, look.shirtColor, look.trousers, look.trousersColor, look.accessory, look.accent }
		assert(table.concat(got, " ") == want, `outfit {outfit}`)
		assert(Looks.valid(look), `outfit {outfit} becomes real picks`)
		assert(look.hairColor == "Natural" and look.first == "" and look.last == "", "new picks take the default")
	end
	local lost = SaveMigrations.migrate({ Inventory = { Gold = 7 }, Appearance = { face = "Gone", outfit = "Gone" } })
	assert(Looks.valid(lost.Appearance) and lost.Inventory.Gold == 7, "unknown ids take the default; other keys stay")
	assert(lost.Appearance.skin == Looks.DEFAULT.skin and lost.Appearance.eyes == "Calm", "defaults fill the rest")
	assert(SaveMigrations.migrate({}).Appearance == nil, "no Appearance key stays missing")
	assert(SaveMigrations.migrate({ Appearance = "junk" }).Appearance == "junk", "a malformed key is left alone")
	local current =
		{ skin = "Ash", eyes = "Fierce", mouth = "Grin", mark = "WarPaint", first = "Wren", last = "Runewell" }
	local mixed = table.clone(current) :: { [string]: string }
	mixed.face = "Smile"
	local kept = SaveMigrations.migrate({ PlayerData = { version = 3 }, Appearance = mixed }).Appearance
	for key, value in current do
		assert(kept[key] == value, "an already new shape keeps its picks")
	end
	assert(kept.shirt == "Tunic", "and gets defaults for what it lacks")

	-- 4 -> 5 only raises the version: the saved story step stays, and starts the new steps when it is 5.
	local story = SaveMigrations.migrate({ PlayerData = { version = 4 }, StoryQuest = { step = 5 } })
	assert(story.StoryQuest.step == 5 and story.PlayerData.version == SaveMigrations.VERSION, "the story step is kept")

	-- 5 -> 6 only raises the version too: what a player owes and has locked stays as saved.
	local owed = SaveMigrations.migrate({ PlayerData = { version = 5 }, Reputation = { score = -60, debt = 25 } })
	assert(
		owed.PlayerData.version == SaveMigrations.VERSION
			and owed.Reputation.debt == 25
			and owed.Reputation.score == -60,
		"the debt is kept"
	)

	-- 6 -> 7 adds the skill tree, empty, and touches no other key of an old save.
	local six = {
		PlayerData = { version = 6 },
		Inventory = { Gold = 340, Items = { Wood = 12 } },
		MemoryBook = { entries = { { id = "zone:Hub", at = 5, note = "Aevrathos Spawn" } } },
		Unknown = { kept = true },
	}
	local grown = SaveMigrations.migrate(six)
	assert(#grown.SkillTree.taken == 0 and grown.SkillTree.freeUsed == false, "an old save starts with an empty tree")
	assert(grown.PlayerData.version == 7, "and is version 7 now")
	assert(grown.Inventory.Gold == 340 and grown.Inventory.Items.Wood == 12, "the gold and the items stay")
	assert(#grown.MemoryBook.entries == 1 and grown.MemoryBook.entries[1].note == "Aevrathos Spawn", "the book stays")
	assert(grown.Unknown.kept == true, "a key no step knows stays")
	local keys = 0
	for _ in grown do
		keys += 1
	end
	assert(keys == 5, "one new key and no other")
	assert((six :: any).SkillTree == nil and six.PlayerData.version == 6, "the loaded save itself is not changed")

	-- A tree that is there already is repaired, and only the tree.
	local function tree(taken: any): { string }
		local save =
			{ PlayerData = { version = 6 }, SkillTree = { taken = taken, freeUsed = true }, Herbs = { Known = {} } }
		local fixed = SaveMigrations.migrate(save)
		assert(fixed.SkillTree.freeUsed == true and fixed.Herbs.Known, "the used free reset and the other keys stay")
		return fixed.SkillTree.taken
	end
	assert(table.concat(tree({ "mana_1", "ghost", "mana_3" }), ",") == "mana_1,mana_3", "unknown ids are dropped")
	assert(table.concat(tree({ "parry_1", "parry_6" }), ",") == "parry_1", "so is a node no line leads to")
	local many = {}
	for _, branch in { "parry", "dodge", "ailment" } do
		for n = 1, 6 do
			table.insert(many, `{branch}_{n}`)
		end
	end
	assert(#tree(many) == 12, "and everything past the twelfth")
	assert(#tree("broken") == 0, "a malformed list is an empty one")
	local whole = SaveMigrations.migrate({ PlayerData = { version = 6 }, SkillTree = 3 } :: any)
	assert(#whole.SkillTree.taken == 0, "and so is a malformed key")

	-- A new profile (the template carries the current version) is not migrated.
	local fresh = { PlayerData = { version = SaveMigrations.VERSION }, ZoneDiscovery = { found = { "VolcanicManor" } } }
	assert(SaveMigrations.migrate(fresh) == fresh, "a new profile is returned as it is")
	assert(fresh.ZoneDiscovery.found[1] == "VolcanicManor", "and no step ran on it")

	-- A save this server cannot read is refused, not guessed at.
	for _, version in { SaveMigrations.VERSION + 1, 0, 1.5, 0 / 0 } do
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
