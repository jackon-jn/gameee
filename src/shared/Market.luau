--!strict
-- Market stalls and their catalogues (docs/MVP-SPEC.md, Market). Display only until gold exists.
local Market = {}

export type Item = { name: string, text: string, price: number }
export type Stall = { title: string, keeper: string, line: string, items: { Item } }

-- Curio has no items: its page lists Mutations.LIST instead.
Market.STALLS = {
	Weaponsmith = {
		title = "Weaponsmith",
		keeper = "Brannoc, the old smith",
		line = "Steel remembers every blow.",
		items = {
			{ name = "Iron Blade", text = "Plain, honest steel. Good for a first fight.", price = 120 },
			{ name = "Hunter's Spear", text = "Long reach for the meadow beasts.", price = 180 },
			{ name = "Quarry Warhammer", text = "Slow, heavy, breaks guards.", price = 260 },
		},
	},
	Alchemist = {
		title = "Alchemist",
		keeper = "Ysolde of the Ink Well",
		line = "Ink and herbs, brewed by candlelight.",
		items = {
			{ name = "Healing Draught", text = "Restores health over a few seconds.", price = 25 },
			{ name = "Stamina Tonic", text = "Dodge and swing for longer.", price = 30 },
			{ name = "Ember Oil", text = "Coats a weapon in fire for one fight.", price = 60 },
		},
	},
	Curio = {
		title = "Curio Collector",
		keeper = "Mirelle, who buys strange things",
		line = "The sky leaves marks. I read them.",
		items = {},
	},
	Provisioner = {
		title = "Provisioner",
		keeper = "Tam and his mule",
		line = "Long roads, light packs, full bellies.",
		items = {
			{ name = "Travel Rations", text = "Food for the road beyond the bridge.", price = 10 },
			{ name = "Lantern Oil", text = "Light for the caves.", price = 15 },
			{ name = "Rope Coil", text = "For cliffs the map forgot.", price = 20 },
		},
	},
} :: { [string]: Stall }

return Market
