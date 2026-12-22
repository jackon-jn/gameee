--!strict
-- Every item a player can hold (docs/MVP-SPEC.md "Inventory"). `sell` is what the NPC merchant pays in gold; 0 means
-- the merchant will not buy it. Checked by Items.spec.luau.
export type Item = { name: string, kind: string, sell: number }

local Items: { [string]: Item } = {
	-- Gathered (nodes in the world).
	Moonpetal = { name = "Moonpetal", kind = "Material", sell = 4 },
	Emberroot = { name = "Emberroot", kind = "Material", sell = 5 },
	Glowcap = { name = "Glowcap", kind = "Material", sell = 6 },
	IronOre = { name = "Iron Ore", kind = "Material", sell = 5 },
	Amethyst = { name = "Amethyst Shard", kind = "Material", sell = 12 },
	Starglass = { name = "Starglass", kind = "Material", sell = 20 },
	WildHerb = { name = "Wild Herb", kind = "Material", sell = 3 },
	RawMeat = { name = "Raw Meat", kind = "Material", sell = 4 },
	Fish = { name = "River Fish", kind = "Material", sell = 4 },
	Wheat = { name = "Wheat", kind = "Material", sell = 2 },
	-- Brewed at the Alchemy Cauldron.
	HealingDraught = { name = "Healing Draught", kind = "Potion", sell = 18 },
	SwiftTonic = { name = "Swift Tonic", kind = "Potion", sell = 22 },
	EmberElixir = { name = "Ember Elixir", kind = "Potion", sell = 30 },
	StarlightPhial = { name = "Starlight Phial", kind = "Potion", sell = 45 },
	-- Cooked at the tavern hearth.
	HerbStew = { name = "Herb Stew", kind = "Food", sell = 14 },
	RoastMeat = { name = "Hearth Roast", kind = "Food", sell = 16 },
	GrilledFish = { name = "Grilled Fish", kind = "Food", sell = 15 },
	HoneyBread = { name = "Honey Bread", kind = "Food", sell = 12 },
	FisherBroth = { name = "Fisher's Broth", kind = "Food", sell = 16 },
	AnglerFeast = { name = "Angler's Feast", kind = "Food", sell = 16 },
	-- First aid for limb injuries (Shared.Limbs): boss drops and the apothecary's kit. Never bought back.
	Splint = { name = "Splint", kind = "Remedy", sell = 0 },
	Bandage = { name = "Bandage", kind = "Remedy", sell = 0 },
	-- Forged at the anvil (docs/MVP-SPEC.md, Forge). The merchant never buys blades: players trade them at stalls.
	BladeCommon = { name = "Common Blade", kind = "Blade", sell = 0 },
	BladeUncommon = { name = "Uncommon Blade", kind = "Blade", sell = 0 },
	BladeRare = { name = "Rare Blade", kind = "Blade", sell = 0 },
	BladeEpic = { name = "Epic Blade", kind = "Blade", sell = 0 },
	BladeLegendary = { name = "Legendary Blade", kind = "Blade", sell = 0 },
	-- Dropped by bosses (after Combat lands).
	GolemCore = { name = "Golem Core", kind = "Trophy", sell = 250 },
	WardenSigil = { name = "Warden Sigil", kind = "Trophy", sell = 120 },
}

return Items
