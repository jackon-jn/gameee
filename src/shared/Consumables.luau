--!strict
-- Potion and food effects (docs/MVP-SPEC.md "Consumables"). Pure data: the server `Consumables` system applies them.
-- heal = instant HP (spread over healOver seconds when set); speed = WalkSpeed multiplier for `seconds`;
-- luck = how much likelier Rare and better fish are for `seconds` (docs/MVP-SPEC.md "Fishing").
-- cure = ends poison; taste = an unidentified herb, which heals or poisons: only the server knows which (Shared.HerbData).
export type Effect = {
	heal: number?,
	healOver: number?,
	speed: number?,
	luck: number?,
	seconds: number?,
	cure: boolean?,
	taste: boolean?,
}

local Consumables = {}

-- One cooldown in seconds, shared by every item, per player.
Consumables.COOLDOWN = 5

local FOOD: Effect = { heal = 25, healOver = 10 }
local UNKNOWN: Effect = { taste = true }

Consumables.EFFECTS = {
	HealingDraught = { heal = 40, cure = true },
	SwiftTonic = { speed = 1.25, seconds = 20 },
	EmberElixir = { heal = 60, healOver = 15 },
	StarlightPhial = { heal = 100, speed = 1.15, seconds = 30 },
	HerbStew = FOOD,
	RoastMeat = FOOD,
	GrilledFish = FOOD,
	HoneyBread = FOOD,
	FisherBroth = { heal = 40, healOver = 10, speed = 1.15, seconds = 60 },
	AnglerFeast = { heal = 60, healOver = 10, luck = 1.5, seconds = 600 },
	RawWildHerb = UNKNOWN,
	RawWidowleaf = UNKNOWN,
	RawMoonpetal = UNKNOWN,
	RawPalebane = UNKNOWN,
	RawEmberroot = UNKNOWN,
	RawCinderthorn = UNKNOWN,
	RawGlowcap = UNKNOWN,
	RawRotcap = UNKNOWN,
} :: { [string]: Effect }

-- Hotbar and Bag order: potions first, then food. An unidentified herb is left out, so no quick slot fills itself with one.
Consumables.ORDER = {
	"HealingDraught",
	"SwiftTonic",
	"EmberElixir",
	"StarlightPhial",
	"HerbStew",
	"RoastMeat",
	"GrilledFish",
	"HoneyBread",
	"FisherBroth",
	"AnglerFeast",
}

return Consumables
