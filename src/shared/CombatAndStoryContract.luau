--!strict
-- The locked contract: every remote (name, direction, payload), every saved top-level key and the narrative hook ids.
-- Pure data. CombatAndStoryContract.spec checks it against Chronicle/Chapters, and `lune run tools/check_contract`
-- fails when src/ adds, removes or renames a remote or save key without a matching change here.
local Contract = {}

export type Direction = "toServer" | "toClient" | "toAll"
export type Remote = { name: string, direction: Direction, payload: { string } }
export type SaveKey = { key: string, owner: string, fields: { [string]: string } }

-- Payload types are listed in argument order; a trailing "?" marks an optional argument.
Contract.REMOTES = {
	{ name = "Abilities.Aim", direction = "toServer", payload = { "Vector3" } }, -- aim point while a key is held
	{ name = "Abilities.Cast", direction = "toServer", payload = { "number", "string", "Vector3" } }, -- slot 1-4, "down" | "up" | "throw" | "lob" | "away", aim point
	{ name = "Abilities.Equip", direction = "toServer", payload = { "table" } }, -- four ability names
	{ name = "Abilities.Fx", direction = "toAll", payload = { "Instance", "string", "string", "number", "table" } }, -- caster, ability, look, id, data
	{ name = "Abilities.Loadout", direction = "toClient", payload = { "table" } }, -- the four names in use
	{ name = "Abilities.Slot", direction = "toClient", payload = { "number", "string", "any" } }, -- slot, "cooldown" | "again" | "count" | "poor" | "stop", value
	{ name = "Bloodline.Refused", direction = "toClient", payload = { "number" } }, -- gold a reroll costs
	{ name = "Bloodline.Revealed", direction = "toClient", payload = { "string", "boolean" } }, -- id, isNew
	{ name = "Bloodline.Roll", direction = "toServer", payload = {} }, -- the free first roll, from the title screen
	{ name = "CharacterAnims.Crawl", direction = "toServer", payload = { "boolean" } }, -- crawling on/off, from a crouch
	{ name = "CharacterAnims.Crouch", direction = "toServer", payload = { "boolean" } }, -- crouching on/off
	{ name = "CharacterAnims.Look", direction = "toServer", payload = { "number", "number" } }, -- head yaw, pitch (degrees)
	{ name = "CharacterAnims.Parkour", direction = "toServer", payload = { "string" } }, -- move kind, "" when none
	{ name = "Chronicle.Line", direction = "toClient", payload = { "string", "string?" } }, -- line id, argument
	{ name = "Combat.Block", direction = "toServer", payload = { "boolean" } }, -- bare-hand block on/off
	{ name = "Combat.Cast", direction = "toAll", payload = { "Instance", "string", "Vector3", "Vector3" } }, -- caster, "Burst" | "Bolt" | "Link", from/at, direction/to
	{ name = "Combat.Hit", direction = "toAll", payload = { "Instance", "Instance", "string", "number" } }, -- attacker, target, weapon, step (0 = burst, -1 = a passive's extra hit)
	{ name = "Combat.Punch", direction = "toServer", payload = {} }, -- an empty-handed click
	{ name = "Consumables.Use", direction = "toServer", payload = { "string" } }, -- item id
	{ name = "Consumables.Used", direction = "toClient", payload = { "string", "number" } }, -- item id, cooldown seconds
	{ name = "Exploration.Shards", direction = "toClient", payload = { "number", "Vector3?" } }, -- count, ink stain
	{ name = "FogPaths.Blessed", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "Forge.Begin", direction = "toClient", payload = { "Instance", "table" } }, -- anvil, {base,tempered,keeps,resetIn}
	{ name = "Forge.Cancel", direction = "toClient", payload = { "Instance" } },
	{ name = "Forge.Hit", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {value,rarity,heat,hotFor,risk,riskAfter,warded}
	{ name = "Forge.Offer", direction = "toServer", payload = { "string" } }, -- boost id
	{ name = "Forge.Offered", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "Forge.Result", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {name,userId,rarity,base,mutation}
	{ name = "Forge.Shatter", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {name,rarity,base}
	{ name = "Forge.Stop", direction = "toServer", payload = {} },
	{ name = "Forge.Strike", direction = "toServer", payload = {} },
	{ name = "Frontier.Blocked", direction = "toClient", payload = { "string" } }, -- region id
	{ name = "Funnel.IntroDone", direction = "toServer", payload = {} }, -- the title screen and cinematic are over
	{ name = "Inventory.Sync", direction = "toClient", payload = { "table" } }, -- items
	{ name = "Journal.Accept", direction = "toServer", payload = { "string" } }, -- side request id
	{ name = "Journal.Board", direction = "toClient", payload = {} }, -- open the journal on the board view
	{ name = "Journal.Claim", direction = "toServer", payload = { "string", "number" } }, -- "daily" | "weekly", index
	{ name = "Journal.Data", direction = "toClient", payload = { "table" } }, -- snapshot {now,nextDay,nextWeek,tracked,nearBoard,daily,weekly,side,stats,collections}
	{ name = "Journal.Done", direction = "toClient", payload = { "string" } }, -- quest title
	{ name = "Journal.HandIn", direction = "toServer", payload = { "string" } }, -- side request id
	{ name = "Journal.Open", direction = "toServer", payload = {} },
	{ name = "Journal.Track", direction = "toServer", payload = { "string" } }, -- "main" | "daily:<i>" | "weekly:<i>" | "side:<id>"
	{ name = "Lava.Bounce", direction = "toClient", payload = { "number" } }, -- speed
	{ name = "MapPins.Add", direction = "toServer", payload = { "number", "number", "number" } }, -- x, z, colour
	{ name = "MapPins.Remove", direction = "toServer", payload = { "number" } }, -- pin index
	{ name = "MemoryBook.Added", direction = "toClient", payload = { "string", "number", "string" } }, -- id, at, note
	{ name = "MemoryBook.Data", direction = "toClient", payload = { "table" } }, -- rows of {id, at, note}
	{ name = "MemoryBook.Open", direction = "toServer", payload = {} },
	{ name = "Playground.Bell", direction = "toAll", payload = { "Instance", "string" } }, -- bell, display name
	{ name = "PlayerIsland.Archipelago", direction = "toServer", payload = {} },
	{ name = "PlayerIsland.Menu", direction = "toClient", payload = { "table" } },
	{
		name = "PlayerIsland.Place",
		direction = "toServer",
		payload = { "string", "number", "number", "number", "number" },
	}, -- piece id, x, z, level, rot
	{ name = "PlayerIsland.Remove", direction = "toServer", payload = { "number", "number", "number", "string" } }, -- x, z, level, slot
	{ name = "PlayerIsland.Result", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "PlayerIsland.Shop", direction = "toServer", payload = { "number" } }, -- owner user id
	{
		name = "PlayerIsland.ShopBuy",
		direction = "toServer",
		payload = { "number", "number", "number", "string", "number" },
	}, -- owner, index, amount, item, price
	{ name = "PlayerIsland.ShopList", direction = "toServer", payload = { "string", "number", "number" } }, -- item, price, amount
	{ name = "PlayerIsland.ShopUnlist", direction = "toServer", payload = { "number" } }, -- index
	{ name = "PlayerIsland.ShopView", direction = "toClient", payload = { "number", "table" } }, -- owner, rows of {item, price, amount}
	{ name = "PlayerIsland.Visit", direction = "toServer", payload = { "number" } }, -- user id
	{ name = "Referral.Paid", direction = "toClient", payload = { "string", "number" } }, -- "Invited" | "Inviter", gold
	{ name = "RoamingBoss.Stomp", direction = "toAll", payload = { "Vector3", "number" } }, -- centre, radius
	{ name = "Secrets.Hint", direction = "toClient", payload = { "string" } },
	{ name = "Secrets.Rune", direction = "toClient", payload = { "number", "number", "number" } }, -- index, found, total
	{ name = "Starfall.Fall", direction = "toAll", payload = { "Vector3", "number", "string" } }, -- position, lands at, label
	{ name = "Starfall.Taken", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "StoryQuest.Done", direction = "toClient", payload = { "number", "number" } }, -- step, gold
	{ name = "Surf.Set", direction = "toServer", payload = { "boolean", "string?" } }, -- on/off, "Page" or "Sword" (cosmetic Surfing attribute)
	{ name = "Surf.Crash", direction = "toServer", payload = { "number" } }, -- sword rider hit a wall at this speed: damage + ragdoll
	{ name = "Townsfolk.HandIn", direction = "toServer", payload = { "string" } }, -- person id
	{ name = "Townsfolk.Take", direction = "toServer", payload = { "string" } }, -- person id
	{ name = "Townsfolk.Talk", direction = "toClient", payload = { "string", "string", "number" } }, -- person id, step, progress
	{ name = "TrainingYard.Dodged", direction = "toClient", payload = { "string" } },
	{ name = "Waystones.Burst", direction = "toAll", payload = { "Vector3", "string" } }, -- position, "Depart" | "Arrive"
	{ name = "Settings.Set", direction = "toServer", payload = { "string", "number" } }, -- key, value (PlayerSettings.RANGES)
	{ name = "Waystones.Go", direction = "toClient", payload = { "string", "Vector3", "Vector3", "number" } }, -- target, from, to, startAt
	{ name = "Waystones.Open", direction = "toClient", payload = { "string", "table", "table", "table" } }, -- stone, list, events, friends
	{ name = "Waystones.Refused", direction = "toClient", payload = { "string" } },
	{ name = "Waystones.Travel", direction = "toServer", payload = { "string", "boolean?" } }, -- stone id, fromMap
	{ name = "Waystones.Unlocked", direction = "toClient", payload = { "string" } }, -- label
	{ name = "World.Lightning", direction = "toAll", payload = { "Vector3" } },
	{ name = "ZoneDiscovery.Entered", direction = "toClient", payload = { "string", "boolean" } }, -- id, first
	{ name = "WeaponLab.Pick", direction = "toServer", payload = { "string" } }, -- weapon style id, "" puts it away (temporary test tool)
} :: { Remote }

-- One top-level key per system, written only by its owner. PlayerData itself owns "PlayerData".
Contract.SAVE = {
	{ key = "PlayerData", owner = "PlayerData", fields = { version = "number" } },
	{ key = "Abilities", owner = "Abilities", fields = { loadout = "{ string }" } }, -- the four abilities on Q E R F
	{ key = "Bloodline", owner = "Bloodline", fields = { id = "string", at = "number" } },
	{ key = "Exploration", owner = "Exploration", fields = { shards = "number" } },
	{ key = "Intro", owner = "Funnel", fields = { seen = "boolean" } },
	{ key = "Inventory", owner = "Inventory", fields = { Gold = "number", Items = "table" } },
	-- MapFog saves a plain string (0/1 per cell, Shared.MapFog), which tools/check_contract cannot read yet.
	{
		key = "Journal",
		owner = "Journal",
		fields = {
			day = "number",
			daily = "{ {id: string, n: number, claimed: boolean} }",
			week = "number",
			weekly = "{ {id: string, n: number, claimed: boolean} }",
			side = "{ [id]: {n: number, state: string} }",
			tracked = "string",
			met = "{ day, week, side, ever }: species sets",
			stats = "{ walked, forged, travels, golems, playtime, questGold }",
		},
	},
	{ key = "MapPins", owner = "MapPins", fields = { List = "{ {x: number, z: number, c: number} }" } },
	{ key = "MemoryBook", owner = "MemoryBook", fields = { entries = "{ {id: string, at: number, note: string} }" } },
	{ key = "PlayerIsland", owner = "PlayerIsland", fields = { pieces = "table", shop = "table" } },
	{ key = "Referral", owner = "Referral", fields = { by = "number", credited = "{ [string]: true }" } },
	{ key = "SeaTreasure", owner = "SeaTreasure", fields = { opened = "{ [chestId]: true }" } },
	{ key = "Settings", owner = "Settings", fields = { MinimapSize = "number" } }, -- one number per PlayerSettings.RANGES key
	{ key = "StoryQuest", owner = "StoryQuest", fields = { step = "number", unlocks = "table" } },
	{ key = "Waystones", owner = "Waystones", fields = { Unlocked = "{ [stoneId]: true }" } },
	{ key = "ZoneDiscovery", owner = "ZoneDiscovery", fields = { found = "{ string }" } },
} :: { SaveKey }

-- Narrative hooks: Chronicle.Line ids (the Chronicler's prose/fable lines) and the Memory Book entry prefixes that
-- count toward the chapters (Chapters.LIST). Chapter progress is derived from entries, never saved.
Contract.HOOKS = {
	chronicleLines = {
		"chapter",
		"firstSteps",
		"golemFell",
		"golemSeen",
		"inkDropped",
		"inkLost",
		"inkRecovered",
		"meadowEdge",
		"meadowgate",
		"seal",
		"wardenFell",
		"way",
		"zone",
	},
	chapterPrefixes = { "story:", "way:", "zone:", "boss:", "mini:", "seal:" },
}

return Contract
