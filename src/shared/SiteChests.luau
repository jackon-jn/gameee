--!strict
-- The chests of the special places (tools/world/MapBuilder/SpecialSites): gold once per player, paid by the server's
-- SeaTreasure like a sea chest. The way is part of the pay: a chest beside a road gives least.
export type Chest = { id: string, gold: number }

return {
	{ id = "ShrineChest", gold = 60 },
	{ id = "CartChest", gold = 60 }, -- the Crystal Mine Gate's yard
	{ id = "TempleChest", gold = 80 },
	{ id = "LandingChest", gold = 100 }, -- the end of the Ember Landing's jetty
	{ id = "AshChest", gold = 120 }, -- on the volcano ring
	{ id = "TombChest", gold = 120 }, -- inside the Sealed Catacombs, near the Golem's walk
} :: { Chest }
