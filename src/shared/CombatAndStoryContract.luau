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
	{ name = "BossPhases.Telegraph", direction = "toAll", payload = { "Vector3", "number", "number" } }, -- position, radius, delay
	{ name = "Appearance.Set", direction = "toServer", payload = { "table" } }, -- the whole look: Looks.KINDS to ids, replaced by Looks.clean on the server
	{ name = "Bloodline.Lock", direction = "toServer", payload = { "boolean" } }, -- locked: no roll can replace it
	{ name = "Bloodline.Refused", direction = "toClient", payload = { "string" } }, -- why: "gold" or "locked"
	{ name = "Bloodline.Revealed", direction = "toClient", payload = { "string", "boolean" } }, -- id, isNew
	{ name = "Bloodline.Roll", direction = "toServer", payload = { "string", "boolean" } }, -- bloodline id it replaces ("" = none), may charge gold
	{ name = "BodyGear.Found", direction = "toClient", payload = { "string" } }, -- Items id a fallen enemy left
	{ name = "BodyGear.Result", direction = "toClient", payload = { "string" } }, -- "worn", "off" or "full"
	{ name = "BodyGear.Wear", direction = "toServer", payload = { "string", "string" } }, -- slot, Items id ("" = take it off)
	{ name = "CharacterAnims.Crawl", direction = "toServer", payload = { "boolean" } }, -- crawling on/off, from a crouch
	{ name = "CharacterAnims.Crouch", direction = "toServer", payload = { "boolean" } }, -- crouching on/off
	{ name = "CharacterAnims.Look", direction = "toServer", payload = { "number", "number" } }, -- head yaw, pitch (degrees)
	{ name = "CharacterAnims.Parkour", direction = "toServer", payload = { "string" } }, -- move kind, "" when none
	{ name = "Chronicle.Line", direction = "toClient", payload = { "string", "string?" } }, -- line id, argument
	{ name = "Civilians.Ask", direction = "toServer", payload = { "string", "string" } }, -- person id, "Follow" | "Carry" | "Stay"
	{ name = "Civilians.News", direction = "toClient", payload = { "string", "number" } }, -- "Warned" | "Wanted" | "Arrested" | "Paid" | "Rescued" | "Bought" | "Short" | "Full" | "NoSale", gold
	{ name = "Civilians.PayFine", direction = "toServer", payload = {} },
	{ name = "Combat.Aim", direction = "toServer", payload = { "Vector3" } }, -- which way the next shot goes (unit)
	{ name = "Combat.Block", direction = "toServer", payload = { "boolean" } }, -- bare-hand block on/off
	{ name = "Combat.Hit", direction = "toAll", payload = { "Instance", "Instance", "string", "number" } }, -- attacker, target, weapon, step (0 = burst, -1 = a passive's extra hit)
	{ name = "Combat.Punch", direction = "toServer", payload = {} }, -- an empty-handed click
	{ name = "Combat.Shot", direction = "toAll", payload = { "Instance", "string", "number", "Vector3", "boolean" } }, -- thrower, weapon, step, way (unit), full power
	{ name = "Combat.Storm", direction = "toAll", payload = { "Instance", "string", "Vector3" } }, -- attacker, weapon, middle: a full blade's storm (WeaponPowers)
	{ name = "Consumables.Use", direction = "toServer", payload = { "string" } }, -- item id
	{ name = "Consumables.Used", direction = "toClient", payload = { "string", "number" } }, -- item id, cooldown seconds
	{ name = "Crafting.Made", direction = "toClient", payload = { "string", "string" } }, -- recipe id, "made", "materials", "full", "hub" or "ground"
	{ name = "Crafting.Make", direction = "toServer", payload = { "string" } }, -- Shared.Crafting recipe id
	{ name = "DevTools.Clock", direction = "toServer", payload = { "number" } }, -- hour 0..24; developers only
	{ name = "DevTools.Reply", direction = "toClient", payload = { "string", "boolean", "string" } }, -- admin command, done, message
	{ name = "DevTools.Run", direction = "toServer", payload = { "string", "table" } }, -- admin command, arguments (docs/spec/PHASE1.md); admins only
	{ name = "DevTools.Weapon", direction = "toServer", payload = { "string" } }, -- WeaponStyles id ("" = put away); developers only
	{ name = "Exploration.Shards", direction = "toClient", payload = { "number", "Vector3?" } }, -- count, ink stain
	{ name = "Fishing.Cancel", direction = "toServer", payload = {} }, -- reels an empty line in
	{ name = "Fishing.Cast", direction = "toServer", payload = { "Vector3" } }, -- where (server uses x and z; how far it goes is the rating)
	{ name = "Fishing.Cook", direction = "toServer", payload = { "string" } }, -- FishingConfig recipe id
	{ name = "Fishing.Cooked", direction = "toClient", payload = { "string" } }, -- item id
	{ name = "Fishing.Creel", direction = "toClient", payload = { "table" } }, -- {fish={{u,id,g}}, best={id=grams}}
	{ name = "Fishing.Done", direction = "toServer", payload = { "table" } }, -- ticks at which the reel button changed
	{ name = "Fishing.Hook", direction = "toServer", payload = {} },
	{ name = "Fishing.Landed", direction = "toClient", payload = { "table", "boolean", "boolean" } }, -- {u,id,g}, new species, new best
	{ name = "Fishing.Sell", direction = "toServer", payload = { "number" } }, -- a fish's u; 0 = all below Legendary
	{ name = "Fishing.Sold", direction = "toClient", payload = { "number", "number" } }, -- fish, gold
	{ name = "Fishing.Shake", direction = "toServer", payload = {} }, -- brings the floating line's bite sooner
	{ name = "Fishing.State", direction = "toClient", payload = { "string", "table?" } }, -- phase, detail (MVP-SPEC "Fishing")
	{ name = "FogPaths.Blessed", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "Forge.Begin", direction = "toClient", payload = { "Instance", "table" } }, -- anvil, {base,tempered,keeps,resetIn,tool?}
	{ name = "Forge.Cancel", direction = "toClient", payload = { "Instance" } },
	{ name = "Forge.Hit", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {value,rarity,heat,hotFor,risk,riskAfter,warded}
	{ name = "Forge.Offer", direction = "toServer", payload = { "string" } }, -- boost id
	{ name = "Forge.Offered", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "Forge.Result", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {name,userId,rarity,base,mutation}
	{ name = "Forge.Shatter", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {name,rarity,base}
	{ name = "Forge.Stop", direction = "toServer", payload = {} },
	{ name = "Forge.Strike", direction = "toServer", payload = {} },
	{ name = "Forge.Tooled", direction = "toAll", payload = { "Instance", "table" } }, -- anvil, {name,userId,tool,tier}
	{ name = "Gathering.Got", direction = "toClient", payload = { "string", "number", "string" } }, -- item id, amount, "" | "new" | "full" | "rest" (then the amount is the minutes to wait)
	{ name = "Frontier.Blocked", direction = "toClient", payload = { "string" } }, -- region id
	{ name = "Funnel.IntroDone", direction = "toServer", payload = {} }, -- the tome menu is over
	{ name = "HeldPaper.Show", direction = "toServer", payload = { "string" } }, -- "WorldMap" | "MemoryBook" | "" (put away)
	{ name = "Herbs.Examine", direction = "toServer", payload = { "string" } }, -- item id of an unidentified herb
	{ name = "Herbs.Known", direction = "toClient", payload = { "string", "string" } }, -- species id, "lantern" | "taste"
	{ name = "Hotbar.Set", direction = "toServer", payload = { "number", "string" } }, -- slot 1..6, QuickSlots value
	{ name = "Inventory.Drop", direction = "toServer", payload = { "string" } }, -- item id; one piece
	{ name = "Inventory.Lock", direction = "toServer", payload = { "string", "boolean" } }, -- item id the player owns, on/off
	{ name = "Inventory.Sync", direction = "toClient", payload = { "table", "table" } }, -- items, locked ids
	{ name = "Journal.Accept", direction = "toServer", payload = { "string" } }, -- side request id
	{ name = "Journal.Board", direction = "toClient", payload = {} }, -- open the journal on the board view
	{ name = "Journal.Claim", direction = "toServer", payload = { "string", "number" } }, -- "daily" | "weekly", index
	{ name = "Journal.Data", direction = "toClient", payload = { "table" } }, -- snapshot {now,nextDay,nextWeek,tracked,nearBoard,daily,weekly,side,stats,collections}
	{ name = "Journal.Done", direction = "toClient", payload = { "string" } }, -- quest title
	{ name = "Journal.HandIn", direction = "toServer", payload = { "string" } }, -- side request id
	{ name = "Journal.Open", direction = "toServer", payload = {} },
	{ name = "Journal.Track", direction = "toServer", payload = { "string" } }, -- "main" | "daily:<i>" | "weekly:<i>" | "side:<id>"
	{ name = "Lantern.Set", direction = "toServer", payload = { "boolean" } }, -- on
	{ name = "Lava.Bounce", direction = "toClient", payload = { "number" } }, -- speed
	{ name = "LimbGear.Found", direction = "toClient", payload = { "string" } }, -- Items id a broken enemy limb left
	{ name = "LimbGear.Repair", direction = "toServer", payload = { "string" } }, -- limb whose piece to repair for gold
	{ name = "LimbGear.Result", direction = "toClient", payload = { "string" } }, -- "worn", "off", "repaired", "gold", "hub" or "full"
	{ name = "LimbGear.Wear", direction = "toServer", payload = { "string", "string" } }, -- limb, Items id ("" = take it off)
	{ name = "Limbs.Comeback", direction = "toClient", payload = {} }, -- a boss fell while your leg was broken
	{ name = "Limbs.Helped", direction = "toClient", payload = { "string", "string", "boolean" } }, -- limb, the other player's display name, true = you helped them
	{ name = "Limbs.Shop", direction = "toClient", payload = { "string" } }, -- "bought", "gold" or "full"
	{ name = "Limbs.Sync", direction = "toClient", payload = { "string", "string", "string" } }, -- limb, status, source ("" = none)
	{ name = "Limbs.Treat", direction = "toServer", payload = { "string" } }, -- limb to splint or bandage
	{ name = "Loot.Show", direction = "toClient", payload = { "string", "Vector3", "string", "string" } }, -- id, where, label, rarity (owner only)
	{ name = "Loot.Take", direction = "toServer", payload = { "string" } }, -- id of one of the caller's own drops
	{ name = "Loot.Taken", direction = "toClient", payload = { "string", "boolean" } }, -- id, paid (false: bag or wallet full)
	{ name = "MapPins.Add", direction = "toServer", payload = { "number", "number", "number" } }, -- x, z, colour
	{
		name = "MapPins.Edit",
		direction = "toServer",
		payload = { "number", "number", "number?", "number?", "string?" },
	}, -- x, z, then what changes: colour, icon, note
	{ name = "MapPins.Remove", direction = "toServer", payload = { "number", "number" } }, -- x, z
	{ name = "MemoryBook.Added", direction = "toClient", payload = { "string", "number", "string" } }, -- id, at, note
	{ name = "MemoryBook.Data", direction = "toClient", payload = { "table" } }, -- rows of {id, at, note}
	{ name = "MemoryBook.Open", direction = "toServer", payload = {} },
	{ name = "Mining.Struck", direction = "toAll", payload = { "Instance", "Vector3", "string", "number" } }, -- node, point, "hit" | "critical" | "hard", striker's UserId
	{ name = "Mining.Swing", direction = "toServer", payload = {} },
	{ name = "Mount.Buy", direction = "toServer", payload = { "string" } }, -- mount id, for gold at the stable
	{ name = "Mount.Call", direction = "toServer", payload = {} }, -- calls the mount, or sends away one that waits close by
	{ name = "Mount.Choose", direction = "toServer", payload = { "string", "string" } }, -- mount id and skin, at the stable
	{ name = "Mount.Rear", direction = "toServer", payload = {} }, -- up on its hind legs (MountRear attribute)
	{ name = "Mount.Ride", direction = "toServer", payload = { "boolean" } }, -- on or off (Riding attribute)
	{ name = "Mount.Stable", direction = "toClient", payload = { "table", "string", "boolean" } }, -- the save's Mounts, an answer, whether to open
	{ name = "Playground.Bell", direction = "toAll", payload = { "Instance", "string" } }, -- bell, display name
	{ name = "Playground.Vine", direction = "toServer", payload = { "Instance?" } }, -- the Anchor caught, nil on letting go (cosmetic OnVine attribute)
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
	{ name = "Rockfall.Warn", direction = "toClient", payload = { "Vector3", "number", "number" } }, -- floor, roof's height over it, lands at (server time)
	{ name = "Secrets.Hint", direction = "toClient", payload = { "string" } },
	{ name = "Secrets.Rune", direction = "toClient", payload = { "number", "number", "number" } }, -- index, found, total
	{ name = "SkillTree.Reset", direction = "toServer", payload = {} },
	{ name = "SkillTree.Take", direction = "toServer", payload = { "string" } }, -- node id
	{ name = "SparringBot.Set", direction = "toServer", payload = { "string", "string", "boolean" } }, -- weapon id, ability name ("" none), normal damage
	{ name = "Starfall.Fall", direction = "toAll", payload = { "Vector3", "number", "string" } }, -- position, lands at, label
	{ name = "Starfall.Taken", direction = "toClient", payload = { "boolean", "string" } },
	{ name = "StoryQuest.Done", direction = "toClient", payload = { "number", "number" } }, -- step, gold
	{ name = "Surf.Set", direction = "toServer", payload = { "boolean", "string?" } }, -- on/off, "Page" or "Sword" (cosmetic Surfing attribute)
	{ name = "Surf.Crash", direction = "toServer", payload = { "number" } }, -- sword rider hit a wall at this speed: damage + ragdoll
	{ name = "Swim.Dash", direction = "toServer", payload = {} }, -- spin dash in the water; only its look is passed on
	{ name = "Swim.Dashed", direction = "toAll", payload = { "Instance" } }, -- player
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
	{
		key = "Appearance",
		owner = "Appearance",
		fields = {
			skin = "string",
			eyes = "string",
			mouth = "string",
			mark = "string",
			hair = "string",
			hairColor = "string",
			shirt = "string",
			shirtColor = "string",
			trousers = "string",
			trousersColor = "string",
			accessory = "string",
			accent = "string",
			first = "string",
			last = "string",
		},
	},
	{
		key = "Bloodline",
		owner = "Bloodline",
		fields = { id = "string", at = "number", spins = "number", locked = "boolean" },
	},
	{ key = "Exploration", owner = "Exploration", fields = { shards = "number", story = "number" } },
	{
		key = "Gathering",
		owner = "Gathering",
		fields = { Pickaxe = "number", Axe = "number", Found = "{ [itemId]: true }" },
	},
	{ key = "Herbs", owner = "Herbs", fields = { Known = "{ [speciesId]: true }" } },
	{
		key = "Fishing",
		owner = "Fishing",
		fields = {
			fish = "{ {u: number, id: string, g: number} }", -- own number, species, grams
			nextId = "number",
			landed = "number",
			best = "{ [string]: number }", -- species id -> grams
		},
	},
	{ key = "BodyGear", owner = "BodyGear", fields = { Worn = "{ [slot]: string }" } }, -- slot to Items id
	{ key = "Hotbar", owner = "Hotbar", fields = { slots = "{ string }" } }, -- six QuickSlots values
	{ key = "Intro", owner = "Funnel", fields = { seen = "boolean" } },
	{
		key = "Inventory",
		owner = "Inventory",
		fields = { Gold = "number", Items = "table", Locked = "{ [itemId]: true }" },
	},
	{
		key = "LimbGear",
		owner = "LimbGear",
		fields = {
			Worn = "{ [limb]: {id: string, left: number} }",
			Used = "{ [item id]: { number } }", -- durability of each piece in the bag that is not full
		},
	},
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
			stats = "{ walked, forged, travels, golems, playtime, questGold, mended }",
			hunt = "{ site: string?, boss: string?, n: number, part: number, called: boolean, day: number, paid: number, last: number }",
		},
	},
	{
		key = "MapPins",
		owner = "MapPins",
		fields = { List = "{ {x: number, z: number, c: number, i: number?, n: string?} }" },
	},
	{ key = "MemoryBook", owner = "MemoryBook", fields = { entries = "{ {id: string, at: number, note: string} }" } },
	{
		key = "Mounts",
		owner = "Mount",
		fields = { owned = "{ [mountId]: true }", selected = "string", skins = "{ [mountId]: string }" },
	},
	{ key = "PlayerIsland", owner = "PlayerIsland", fields = { pieces = "table", shop = "table" } },
	{ key = "Referral", owner = "Referral", fields = { by = "number", credited = "{ [string]: true }" } },
	{ key = "Reputation", owner = "Reputation", fields = { score = "number", bounty = "number", debt = "number" } },
	{ key = "SeaTreasure", owner = "SeaTreasure", fields = { opened = "{ [chestId]: true }" } },
	{
		key = "Settings",
		owner = "Settings",
		-- one number per PlayerSettings.RANGES key
		fields = {
			MinimapSize = "number",
			MasterVolume = "number",
			SfxVolume = "number",
			UiVolume = "number",
			AmbienceVolume = "number",
			MusicVolume = "number",
			QualityPc = "number",
			QualityPhone = "number",
		},
	},
	{ key = "SkillTree", owner = "SkillTree", fields = { taken = "{ string }", freeUsed = "boolean" } }, -- node ids
	{ key = "StoryQuest", owner = "StoryQuest", fields = { step = "number", unlocks = "table" } },
	{ key = "Waystones", owner = "Waystones", fields = { Unlocked = "{ [stoneId]: true }" } },
	{ key = "ZoneDiscovery", owner = "ZoneDiscovery", fields = { found = "{ string }" } },
} :: { SaveKey }

-- Narrative hooks: Chronicle.Line ids (the Chronicler's prose/fable lines) and the Memory Book entry prefixes that
-- count toward the chapters (Chapters.LIST). Chapter progress is derived from entries, never saved.
Contract.HOOKS = {
	chronicleLines = {
		"bossPhase",
		"chapter",
		"dawnBreaks",
		"delve",
		"firstSteps",
		"golemFell",
		"golemSeen",
		"inkDropped",
		"inkLost",
		"inkRecovered",
		"meadowEdge",
		"meadowgate",
		"nightFalls",
		"seal",
		"told",
		"trapFell",
		"wardenFell",
		"way",
		"zone",
	},
	chapterPrefixes = { "story:", "way:", "zone:", "boss:", "mini:", "seal:" },
}

return Contract
