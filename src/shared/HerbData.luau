--!strict
-- Herbs and their poison twins: the clues, the tips, what poison does and where they grow (docs/MVP-SPEC.md
-- "Gathering"). Pure: the server decides with it and the client draws with it.
local Frontier = require(script.Parent.Frontier)
local PlateauLayout = require(script.Parent.PlateauLayout)

local HerbData = {}

local V2 = Vector2.new

HerbData.TAG = "HerbPlant" -- the Model the server makes for each plant
HerbData.POISON_SHARE = 0.35 -- of plants that grow as the poison twin
HerbData.REGROW = 240 -- seconds
HerbData.REACH = 10 -- studs: the prompt's distance; the server allows SLACK more
HerbData.SLACK = 4
HerbData.HOLD = 0.4 -- seconds the prompt is held
HerbData.READ_RANGE = 16 -- studs from a lit lantern at which veins, spores and sound show
-- `share` is of maximum health. Roblox's own healing gives 1% a second back, so the player ends about 35% down.
HerbData.POISON = { share = 0.5, seconds = 15, slow = 0.8 } -- `slow` multiplies WalkSpeed; never below 1 health
HerbData.RAW_HEAL = 10 -- what a harmless unidentified herb heals when eaten

export type Species = {
	id: string, -- also the Items id of the named herb; the unidentified one is `raw(id)`
	twin: string,
	poison: boolean, -- also what a later weapon coating may be made of
	tip: string, -- Collections, once known
}
HerbData.SPECIES = {
	WildHerb = {
		id = "WildHerb",
		twin = "Widowleaf",
		poison = false,
		tip = "Smooth leaves in pairs on a plain stem. By lantern light its spores drift up.",
	},
	Widowleaf = {
		id = "Widowleaf",
		twin = "WildHerb",
		poison = true,
		tip = "Poison: notched leaves and a spotted stem. By lantern light its spores sink.",
	},
	Moonpetal = {
		id = "Moonpetal",
		twin = "Palebane",
		poison = false,
		tip = "Five petals, open and held up. By lantern light its spores drift up.",
	},
	Palebane = {
		id = "Palebane",
		twin = "Moonpetal",
		poison = true,
		tip = "Poison: four petals that hang down like a bell. By lantern light its spores sink.",
	},
	Emberroot = {
		id = "Emberroot",
		twin = "Cinderthorn",
		poison = false,
		tip = "A round, bare root. By lantern light its spores drift up.",
	},
	Cinderthorn = {
		id = "Cinderthorn",
		twin = "Emberroot",
		poison = true,
		tip = "Poison: a root with small thorns. By lantern light its spores sink.",
	},
	Glowcap = {
		id = "Glowcap",
		twin = "Rotcap",
		poison = false,
		tip = "A domed cap. By lantern light its spores drift up.",
	},
	Rotcap = {
		id = "Rotcap",
		twin = "Glowcap",
		poison = true,
		tip = "Poison: a cap that sinks in the middle. By lantern light its spores sink.",
	},
} :: { [string]: Species }

-- Collections order: each herb, then its twin.
HerbData.ORDER = {
	"WildHerb",
	"Widowleaf",
	"Moonpetal",
	"Palebane",
	"Emberroot",
	"Cinderthorn",
	"Glowcap",
	"Rotcap",
}

-- `herb` is the harmless one of the pair; `at` is (x, z). Each plant takes a random gentle, dry spot within `radius`,
-- found below `from`, so these are only rough places.
-- `site` names the WorldLayout pad of a special place the patch lies in.
export type Patch = { herb: string, at: Vector2, radius: number, count: number, from: number, site: string? }
local SKY = 600
HerbData.PATCHES = {
	{ herb = "WildHerb", at = V2(640, 560), radius = 70, count = 5, from = SKY }, -- the first meadow below the spawn terrace
	{ herb = "WildHerb", at = V2(0, 760), radius = 80, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(-1080, 480), radius = 90, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(660, 1260), radius = 90, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(-430, -1830), radius = 90, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(1620, 470), radius = 90, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(-790, -540), radius = 80, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(960, -460), radius = 80, count = 5, from = SKY },
	{ herb = "WildHerb", at = V2(-1093, -306), radius = 14, count = 5, from = SKY, site = "Catacombs" },
	-- Noctis, off the end of the Pilgrim Road
	{ herb = "Moonpetal", at = V2(-2250, 560), radius = 90, count = 5, from = SKY },
	{ herb = "Moonpetal", at = V2(-2350, 60), radius = 90, count = 5, from = SKY },
	{ herb = "Moonpetal", at = V2(-2600, 900), radius = 100, count = 5, from = SKY },
	{ herb = "Moonpetal", at = V2(-3000, -350), radius = 100, count = 5, from = SKY },
	-- the ash country round Cinderhold
	{ herb = "Emberroot", at = V2(-1560, -1420), radius = 80, count = 5, from = SKY },
	{ herb = "Emberroot", at = V2(-1500, -1900), radius = 90, count = 5, from = SKY },
	{ herb = "Emberroot", at = V2(-2050, -1500), radius = 90, count = 5, from = SKY },
	{ herb = "Emberroot", at = V2(-2750, -1900), radius = 100, count = 5, from = SKY },
	-- Amethyst Hollow, the Crimson Mire and the Starlight Abyss
	{ herb = "Glowcap", at = V2(1467, 1200), radius = 170, count = 4, from = -520 },
	{ herb = "Glowcap", at = V2(-1733, -1200), radius = 170, count = 4, from = -520 },
	{ herb = "Glowcap", at = V2(-450, 1900), radius = 300, count = 6, from = -440 },
	-- the two deeper levels of Whisperdeep Cave and of the Sablevein Mine
	{ herb = "Glowcap", at = V2(-120, -895), radius = 22, count = 2, from = -32 },
	{ herb = "Glowcap", at = V2(-165, -790), radius = 26, count = 3, from = -86 },
	{ herb = "Glowcap", at = V2(345, 1835), radius = 18, count = 2, from = 60 },
	{ herb = "Glowcap", at = V2(190, 1850), radius = 24, count = 2, from = 8 },
} :: { Patch }
for _, spot in PlateauLayout.HERBS do
	if Frontier.isOpen(Frontier.regionAt(spot.at.X, spot.at.Y), Frontier.CURRENT_WEEK) then
		local patch = { herb = "WildHerb", at = spot.at, radius = spot.radius, count = spot.count, from = SKY }
		table.insert(HerbData.PATCHES, patch)
	end
end

local bySpeciesOfRaw: { [string]: string } = {}
for id in HerbData.SPECIES do
	bySpeciesOfRaw["Raw" .. id] = id
end

-- The Items id of a species nobody has named for the player yet.
function HerbData.raw(species: string): string
	return "Raw" .. species
end

-- The species behind an unidentified herb's item id, nil for any other item.
function HerbData.speciesOf(rawItem: string): string?
	return bySpeciesOfRaw[rawItem]
end

-- What grows this time; `roll` is uniform in [0, 1).
function HerbData.grow(herb: string, roll: number): string
	return if roll < HerbData.POISON_SHARE then HerbData.SPECIES[herb].twin else herb
end

return HerbData
