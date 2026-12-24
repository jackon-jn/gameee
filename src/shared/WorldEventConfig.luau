--!strict
-- Numbers and pure maths for the world event and personal loot (docs/MVP-SPEC.md "World event", "Personal loot"):
-- when in each day/night cycle a beacon is lit, which beacon site it is, the boss each site calls, and how the reward
-- is shared among contributors. Checked by WorldEventConfig.spec.
local C = {}

-- Schedule, in seconds into each WorldClock cycle (one event per cycle, at a different beacon site each time).
C.START = 300 -- the beacon is lit
C.GATHER = 150 -- from the beacon to the boss: time to walk or ride there from the nearest stone
C.LIMIT = 420 -- the boss leaves undefeated after this long

-- Taking part.
C.ARENA_RADIUS = 110 -- flat studs round the site centre: the arena, kept open ground
C.LEASH = 10 -- studs past the arena edge the boss still chases, so the line gives no free hits; its reach is
-- ARENA_RADIUS + LEASH, and the site's waystone stands further out than that plus its swipe (WorldLayout.spec)
C.STEP_UP = 8.5 -- studs the boss climbs in one stride (a site's floors and slabs); anything taller is a wall
C.ARENA_HEIGHT = 40 -- studs above or below the site's ground (or the boss) a player may be and still count
C.MIN_PRESENCE = 20 -- seconds in the arena (gathering counts) that make a player a contributor; a fight shorter
-- than twice this needs half its length
C.MIN_DAMAGE_SHARE = 0.03 -- or this share of the boss's health, credited by Combat (WorldEvent.credit)
C.SCALE_PER = 0.3 -- boss health added, as a share of its base, for each contributor after the first (the health
-- share left stays the same)
C.SCALE_CAP = 6 -- contributors past this add no more health

-- Rewards: every contributor gets FLOOR of the full gold, the boss's own item and one LOOT roll; the rest of the gold
-- follows their damage against the top contributor's (all get the floor while Combat credits no damage).
C.GOLD = 400
C.FLOOR = 0.6
C.TIER_GOLD = { [0] = 1, [1] = 1, [2] = 1.25, [3] = 1.6 } :: { [number]: number }

-- The mini-boss (Bosses.MINI id) each beacon site calls.
C.BOSS = {
	SunkenNave = "Thornmaw",
	FrontierWatch = "Mirefang",
	BarrowCamp = "Mirefang",
	CinderScar = "Ashen Warden",
} :: { [string]: string }

-- One existing item per contributor, by weight (no new items, no save change).
C.LOOT = {
	{ item = "WardenSigil", weight = 30 },
	{ item = "Starglass", weight = 25 },
	{ item = "Amethyst", weight = 25 },
	{ item = "StarlightPhial", weight = 20 },
} :: { { item: string, weight: number } }

-- Personal loot.
C.TAKE_RANGE = 12 -- studs from a drop at which its owner takes it
C.TTL = 150 -- seconds a drop's pillar stays; an unpaid drop (bag full) is kept and tried again
C.MAX_OPEN = 12 -- shown drops a player may have; past it a paid drop shows no pillar
C.SHOW_BEFORE_TAKE = 1 -- seconds a drop stands before its owner's client takes it, so the pillar is seen

export type Phase = "Idle" | "Gathering" | "Active"

-- The phase at `t` seconds into a cycle.
function C.phase(t: number): Phase
	if t >= C.START and t < C.START + C.GATHER then
		return "Gathering"
	elseif t >= C.START + C.GATHER and t < C.START + C.GATHER + C.LIMIT then
		return "Active"
	end
	return "Idle"
end

-- The beacon site for `cycle`, a count of whole cycles of server time (the same on every server): each in turn.
function C.siteFor(cycle: number, sites: { string }): string
	return sites[cycle % #sites + 1]
end

-- The one-time chest at each wild site without a beacon (server SeaTreasure): CHEST_GOLD by the site's tier, plus
-- one LOOT roll, once per player.
C.CHEST_GOLD = 80

function C.chestGold(tier: number): number
	return math.round(C.CHEST_GOLD * (C.TIER_GOLD[tier] or 1))
end

-- The ChestId of a wild site's chest.
function C.chestId(siteId: string): string
	return siteId .. "Chest"
end

-- The gold for a contributor whose contribution is `share` (0 to 1) of the top contributor's, at a site of `tier`.
function C.reward(share: number, tier: number): number
	local s = math.clamp(share, 0, 1)
	return math.round(C.GOLD * (C.FLOOR + (1 - C.FLOOR) * s) * (C.TIER_GOLD[tier] or 1))
end

-- The item for a roll `r` in [0, 1).
function C.roll(r: number): string
	local total = 0
	for _, e in C.LOOT do
		total += e.weight
	end
	local at = math.clamp(r, 0, 0.999999) * total
	for _, e in C.LOOT do
		at -= e.weight
		if at < 0 then
			return e.item
		end
	end
	return C.LOOT[#C.LOOT].item
end

return C
