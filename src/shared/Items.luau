--!strict
-- Every item a player can hold (docs/MVP-SPEC.md "Inventory"). `sell` is what the NPC merchant pays in gold; 0 means
-- the merchant will not buy it. `rarity` is a Forge.RARITIES id; it and `desc` are for show (the Bag's card).
-- Checked by Items.spec.luau.
export type Item = { name: string, kind: string, sell: number, rarity: string, desc: string }

local Items: { [string]: Item } = {
	-- Gathered (nodes in the world).
	Moonpetal = {
		name = "Moonpetal",
		kind = "Material",
		sell = 4,
		rarity = "Uncommon",
		desc = "A pale flower that only opens for the moon.",
	},
	Emberroot = {
		name = "Emberroot",
		kind = "Material",
		sell = 5,
		rarity = "Common",
		desc = "Warm to the touch, even pulled from cold ground.",
	},
	Glowcap = {
		name = "Glowcap",
		kind = "Material",
		sell = 6,
		rarity = "Uncommon",
		desc = "A cave mushroom that keeps its light once picked.",
	},
	IronOre = {
		name = "Iron Ore",
		kind = "Material",
		sell = 5,
		rarity = "Common",
		desc = "Heavy red stone. The smiths never have enough.",
	},
	Amethyst = {
		name = "Amethyst Shard",
		kind = "Material",
		sell = 12,
		rarity = "Rare",
		desc = "A violet shard with a clean edge.",
	},
	Starglass = {
		name = "Starglass",
		kind = "Material",
		sell = 20,
		rarity = "Epic",
		desc = "Glass left behind where a star came down.",
	},
	WildHerb = {
		name = "Wild Herb",
		kind = "Material",
		sell = 3,
		rarity = "Common",
		desc = "Bitter leaves that grow along every path.",
	},
	RawMeat = {
		name = "Raw Meat",
		kind = "Material",
		sell = 4,
		rarity = "Common",
		desc = "Best cooked before anyone eats it.",
	},
	Fish = {
		name = "River Fish",
		kind = "Material",
		sell = 4,
		rarity = "Common",
		desc = "Fresh out of the river and still cold.",
	},
	Wheat = {
		name = "Wheat",
		kind = "Material",
		sell = 2,
		rarity = "Common",
		desc = "A sheaf from the village fields.",
	},
	-- Brewed at the Alchemy Cauldron.
	HealingDraught = {
		name = "Healing Draught",
		kind = "Potion",
		sell = 18,
		rarity = "Common",
		desc = "Closes small wounds in one swallow.",
	},
	SwiftTonic = {
		name = "Swift Tonic",
		kind = "Potion",
		sell = 22,
		rarity = "Uncommon",
		desc = "Your feet stop waiting for the rest of you.",
	},
	EmberElixir = {
		name = "Ember Elixir",
		kind = "Potion",
		sell = 30,
		rarity = "Rare",
		desc = "A slow heat that mends from the inside.",
	},
	StarlightPhial = {
		name = "Starlight Phial",
		kind = "Potion",
		sell = 45,
		rarity = "Epic",
		desc = "Bottled night sky. It tastes like cold air.",
	},
	-- Cooked at the tavern hearth.
	HerbStew = {
		name = "Herb Stew",
		kind = "Food",
		sell = 14,
		rarity = "Common",
		desc = "A plain bowl, and there is always more.",
	},
	RoastMeat = {
		name = "Hearth Roast",
		kind = "Food",
		sell = 16,
		rarity = "Common",
		desc = "Crisp outside, from the tavern hearth.",
	},
	GrilledFish = {
		name = "Grilled Fish",
		kind = "Food",
		sell = 15,
		rarity = "Common",
		desc = "River fish with a little salt and smoke.",
	},
	HoneyBread = {
		name = "Honey Bread",
		kind = "Food",
		sell = 12,
		rarity = "Common",
		desc = "Still soft, and sticky on the fingers.",
	},
	FisherBroth = {
		name = "Fisher's Broth",
		kind = "Food",
		sell = 16,
		rarity = "Common",
		desc = "A clear soup that keeps the legs quick.",
	},
	AnglerFeast = {
		name = "Angler's Feast",
		kind = "Food",
		sell = 16,
		rarity = "Uncommon",
		desc = "A whole platter. Rare fish seem to like whoever eats it.",
	},
	-- Limb gear (Shared.LimbGear): broken off enemies, worn in the Bag.
	LeatherBracer = {
		name = "Leather Bracer",
		kind = "Armour",
		sell = 0,
		rarity = "Common",
		desc = "Boiled hide, laced tight around the forearm.",
	},
	LeatherGreave = {
		name = "Leather Greave",
		kind = "Armour",
		sell = 0,
		rarity = "Common",
		desc = "Boiled hide, strapped over the shin.",
	},
	IronBracer = {
		name = "Iron Bracer",
		kind = "Armour",
		sell = 0,
		rarity = "Rare",
		desc = "Cut from a warden's claw arm. It still smells of rain.",
	},
	IronGreave = {
		name = "Iron Greave",
		kind = "Armour",
		sell = 0,
		rarity = "Rare",
		desc = "Cut from a warden's leg. Heavy, and worth it.",
	},
	StoneBracer = {
		name = "Stone Bracer",
		kind = "Armour",
		sell = 0,
		rarity = "Epic",
		desc = "A ring of golem rock, lighter than it should be.",
	},
	StoneGreave = {
		name = "Stone Greave",
		kind = "Armour",
		sell = 0,
		rarity = "Epic",
		desc = "Golem rock that remembers how to stand.",
	},
	-- First aid for limb injuries (Shared.Limbs): boss drops and the apothecary's kit. Never bought back.
	Splint = {
		name = "Splint",
		kind = "Remedy",
		sell = 0,
		rarity = "Uncommon",
		desc = "Two straight boards and a strap. Holds a broken limb.",
	},
	Bandage = {
		name = "Bandage",
		kind = "Remedy",
		sell = 0,
		rarity = "Common",
		desc = "Clean linen for a sprained limb.",
	},
	-- Forged at the anvil (docs/MVP-SPEC.md, Forge). The merchant never buys blades: players trade them at stalls.
	BladeCommon = {
		name = "Common Blade",
		kind = "Blade",
		sell = 0,
		rarity = "Common",
		desc = "Plain work with an honest edge.",
	},
	BladeUncommon = {
		name = "Uncommon Blade",
		kind = "Blade",
		sell = 0,
		rarity = "Uncommon",
		desc = "Struck well enough to be worth keeping.",
	},
	BladeRare = {
		name = "Rare Blade",
		kind = "Blade",
		sell = 0,
		rarity = "Rare",
		desc = "The steel rings when it is drawn.",
	},
	BladeEpic = {
		name = "Epic Blade",
		kind = "Blade",
		sell = 0,
		rarity = "Epic",
		desc = "Few smiths strike one of these twice.",
	},
	BladeLegendary = {
		name = "Legendary Blade",
		kind = "Blade",
		sell = 0,
		rarity = "Legendary",
		desc = "The anvil went quiet when it was done.",
	},
	-- Dropped by bosses (after Combat lands).
	GolemCore = {
		name = "Golem Core",
		kind = "Trophy",
		sell = 250,
		rarity = "Legendary",
		desc = "The stone heart of a golem. It still turns.",
	},
	WardenSigil = {
		name = "Warden Sigil",
		kind = "Trophy",
		sell = 120,
		rarity = "Epic",
		desc = "The seal a warden carried to the end.",
	},
}

return Items
