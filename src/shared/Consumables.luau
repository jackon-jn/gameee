--!strict
-- Potion and food effects (docs/MVP-SPEC.md "Consumables"). Pure data: the server `Consumables` system applies them.
-- heal = instant HP (spread over healOver seconds when set); speed = WalkSpeed multiplier for `seconds`.
export type Effect = { heal: number?, healOver: number?, speed: number?, seconds: number? }

local Consumables = {}

-- One cooldown in seconds, shared by every item, per player.
Consumables.COOLDOWN = 5

local FOOD: Effect = { heal = 25, healOver = 10 }

Consumables.EFFECTS = {
	HealingDraught = { heal = 40 },
	SwiftTonic = { speed = 1.25, seconds = 20 },
	EmberElixir = { heal = 60, healOver = 15 },
	StarlightPhial = { heal = 100, speed = 1.15, seconds = 30 },
	HerbStew = FOOD,
	RoastMeat = FOOD,
	GrilledFish = FOOD,
	HoneyBread = FOOD,
} :: { [string]: Effect }

-- Hotbar and Bag order: potions first, then food.
Consumables.ORDER = {
	"HealingDraught",
	"SwiftTonic",
	"EmberElixir",
	"StarlightPhial",
	"HerbStew",
	"RoastMeat",
	"GrilledFish",
	"HoneyBread",
}

return Consumables
