--!strict
-- Open-world pass tunables (docs/MVP-SPEC.md, "Open-world pass"): the Return button, the waystone guide trail, the
-- pocket-hall chests, the night notices and the sealed Cyber tease. Pure data and pure rules; the systems read them.
local OpenWorld = {}

-- Return (client WayHome): a button and the H key send Waystones.Travel(nearest attuned surface stone, fromMap).
-- The server's own rules (cooldown, combat lock, attuned) still decide; the button only shows where it helps.
OpenWorld.RETURN = {
	deepY = -200, -- below this a player is in a cave, a pocket hall or a trap pit: the button shows
	farFromStone = 700, -- studs from every attuned surface stone: the button shows too
	key = "H", -- Enum.KeyCode name; Z, B, T, M, G, R, X, F, V, O are taken
}

-- Guide trail (client WayGuide): near an attuned stone, motes run toward the nearest stone not yet attuned in an
-- open region. The minimap rings the same stone.
OpenWorld.GUIDE = {
	range = 90, -- studs from an attuned stone where the trail shows (spawn is ~73 from the Hub stone)
	motes = 6, -- motes in the trail at once
	length = 100, -- studs the trail runs toward the target
	period = 2.4, -- seconds a mote takes along the trail
}

-- Pocket-hall chests (server Delves): one per hall, opened once per player, recorded as "delve:<LandmarkId>".
OpenWorld.DELVE = {
	gold = 150,
	useRange = 12, -- studs from the chest, checked on the server
	cooldown = 2, -- seconds between two tries of one player
}

-- Where each hall's door is on the surface (x, z), for the map pin. Ids are the halls' LandmarkId attributes
-- (tools/world/MapBuilder/WorldPortals.luau); AbyssalDeep is a sealed InstancePlace and has no chest.
OpenWorld.DELVES = {
	RootHollow = { title = "The Root Hollow", x = 2344, z = 2015 },
	NoctisCrypt = { title = "The Crypt of Vigils", x = -3000, z = 424 },
	SunVault = { title = "The Sun Vault", x = 2025, z = -1615 },
	DragonForge = { title = "The Dragon Forge", x = -2201, z = -2208 },
} :: { [string]: { title: string, x: number, z: number } }

-- Night notices (client TimeHints): Chronicle line ids shown when the clock crosses into night and into day.
OpenWorld.NOTICES = {
	night = "nightFalls",
	dawn = "dawnBreaks",
	stirRange = 400, -- studs from the night boss's lair where its howl is heard at nightfall
}

-- The sealed Cyber tease (world map pin and the far silhouette): a portal mark at the east seal.
OpenWorld.CYBER_TEASE = {
	x = 2066, -- on the rift portal (tools/world/cyber_tease.luau PORTAL)
	z = -162,
	title = "The Glitch Frontier",
	note = "Sealed. The rift opens in Week 2.",
}

-- Nearest stone in `stones` (x, z) to (x, z) whose id passes `keep`; nil when none passes.
function OpenWorld.nearest(
	stones: { { id: string, x: number, z: number } },
	x: number,
	z: number,
	keep: (string) -> boolean
): (string?, number)
	local bestId: string? = nil
	local best = math.huge
	for _, stone in stones do
		if keep(stone.id) then
			local d = math.sqrt((stone.x - x) ^ 2 + (stone.z - z) ^ 2)
			if d < best then
				bestId, best = stone.id, d
			end
		end
	end
	return bestId, best
end

-- True when the Return button should show for a root at (x, y, z), `toStone` studs from the nearest attuned stone.
function OpenWorld.showReturn(y: number, toStone: number): boolean
	return y < OpenWorld.RETURN.deepY or toStone > OpenWorld.RETURN.farFromStone
end

return OpenWorld
