--!strict
-- Numbers and pure maths for the world event and personal loot (docs/MVP-SPEC.md "World event", "Personal loot"):
-- when a beacon is lit, which bosses each site may call and how likely each is, and what it pays (who is paid, and which
-- part of it: BossCredit). Checked by WorldEventConfig.spec.
-- It requires other modules only inside the functions that need them: the map tools load a copy of it that has no
-- parent (tools/world Kit.shared).
local C = {}

-- Schedule, in seconds. No fixed minute: each server draws its own waits.
C.FIRST = { min = 180, max = 480 } -- from the server's start to its first rally
C.GAP = { min = 600, max = 1200 } -- from the end of one event to the next rally
C.REST = 180 -- from the end of one event to a rally that a hunter's sighting starts (Journal, "The hunt")
C.GATHER = 60 -- the rally: from the lit beacon to the boss
C.LIMIT = 420 -- the boss leaves undefeated after this long
C.RETRY = 30 -- until it looks again, when new players stand at every site

-- Taking part.
C.ARENA_RADIUS = 110 -- flat studs round the site centre: the arena, kept open ground
C.LEASH = 10 -- studs past the arena edge the boss still chases, so the line gives no free hits; its reach is
-- ARENA_RADIUS + LEASH, and the site's waystone stands further out than that plus its swipe (WorldLayout.spec)
C.STEP_UP = 8.5 -- studs the boss climbs in one stride (a site's floors and slabs); anything taller is a wall
C.ARENA_HEIGHT = 40 -- studs above or below the site's ground (or the boss) a player may be and still count
C.NEW_CLEAR = 200 -- studs from the arena's edge within which a player new to the story keeps a rally away

-- The beacon's own fire (WorldEvent/Fire): the boss smothers it, and whoever lights it again staggers the boss and has
-- helped (BossCredit). `first` counts from the boss's arrival, `again` from each relighting; `hold` is the seconds a
-- player holds the prompt, `range` its reach in studs, `slack` what the server allows on top for lag.
C.FIRE = { first = 25, again = 45, hold = 2.5, range = 14, slack = 6 }
-- What each beacon site calls its fire.
C.FIRES = {
	SunkenNave = "Apse fire",
	FrontierWatch = "Signal fire",
	BarrowCamp = "Barrow fire",
	CinderScar = "Altar fire",
} :: { [string]: string }

-- The eclipse (WorldEvent/Eclipse). Server-wide: one in every `every` seconds of the world's clock, up to `spread` after
-- they begin, for `length`; wardens pay `gold` times as much gold while it lasts. The last phase of a big fight darkens
-- the sky too, for `fight` at most.
C.ECLIPSE = { every = 5400, spread = 1800, length = 300, fight = 180, gold = 1.5 }

-- Rewards: everyone who earned one (BossCredit) gets their part of GOLD, the boss's own item and one LOOT roll.
C.GOLD = 400
C.TIER_GOLD = { [0] = 1, [1] = 1, [2] = 1.25, [3] = 1.6 } :: { [number]: number }

-- The mini-bosses (Bosses.MINI ids) each beacon site may call. Its arena must leave no perch any of them cannot hit
-- (tools/world WorldSites checks each part it builds).
C.BOSSES = {
	SunkenNave = { "Thornmaw", "Mirefang" },
	FrontierWatch = { "Mirefang", "Ashen Warden" },
	BarrowCamp = { "Mirefang", "Thornmaw" },
	CinderScar = { "Ashen Warden", "Thornmaw" },
} :: { [string]: { string } }
-- How hard a site and boss are together is the site's tier plus the boss's danger. Readers of rank 1 are ready for
-- `from`, those of `rank` and above for `to`, and each step off what the players here are ready for cuts a pair's
-- weight to MISFIT of it.
C.READY = { from = 4, to = 5, rank = 5 }
C.MISFIT = 0.25

-- What the server's book points at (Chronicle.omens) draws the next event and the golem's next start there: a spot is
-- 1 + its omens times as likely, with no more than this many counted.
C.OMENS = 3

-- One existing item for each player who is paid, by weight (no new items, no save change).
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

export type Pick = { site: string, boss: string, weight: number }

-- When the server-wide eclipse that runs at `t` (unix seconds), or else the next one, begins and ends. Every server gets
-- the same answer.
function C.eclipse(t: number): (number, number)
	local slot = t // C.ECLIPSE.every
	while true do
		-- a hash of the slot, 0 to 1: neighbouring slots begin nothing alike
		local x = slot * 2654435761 % 2 ^ 32
		x = bit32.bxor(x, bit32.rshift(x, 15)) * 48271 % 2 ^ 32
		x = bit32.bxor(x, bit32.rshift(x, 13)) / 2 ^ 32
		local from = slot * C.ECLIPSE.every + math.floor(x * C.ECLIPSE.spread)
		if t < from + C.ECLIPSE.length then
			return from, from + C.ECLIPSE.length
		end
		slot += 1
	end
end

-- True where a boss may stand up by itself: neither in a safe zone nor in a village.
function C.openAt(at: Vector3): boolean
	local Villages = require(script.Parent.Villages)
	local WorldLayout = require(script.Parent.WorldLayout)
	local Zones = require(script.Parent.ZoneDiscovery)
	local zone = Zones.zoneAt(WorldLayout.ZONES, at)
	return not (zone and (zone.safe or Villages[`village{zone.id}`]))
end

-- How likely each of `spots` is drawn, 1 to 1 + OMENS: each place the server's book points at (`omens`, by id) draws the
-- spot closest to it.
function C.drawn(spots: { Vector2 }, omens: { [string]: number }): { number }
	local Chronicle = require(script.Parent.Chronicle)
	local drawn = table.create(#spots, 0)
	for id, omen in omens do
		local place = Chronicle.place(id)
		if place and #spots > 0 then
			local nearest = 1
			for i, spot in spots do
				if (spot - place.at).Magnitude < (spots[nearest] - place.at).Magnitude then
					nearest = i
				end
			end
			drawn[nearest] += omen
		end
	end
	for i, omen in drawn do
		drawn[i] = 1 + math.min(omen, C.OMENS)
	end
	return drawn
end

-- What may come next, each site with each of its bosses: not at one that is `shut`, nor at the site of the event before
-- (`last`) while another is open. `rank` is the ReaderRank in the middle of the players here (1 + the chapters they finished): a fresh server
-- mostly meets the easier pairs, one of old readers the harder ones, and every pair stays possible. `omens` are the
-- places the server's book points at, by id (C.drawn).
function C.picks(rank: number, last: string?, shut: { [string]: boolean }, omens: { [string]: number }?): { Pick }
	local Bosses = require(script.Parent.Bosses)
	local WorldLayout = require(script.Parent.WorldLayout)
	local ready = math.map(math.clamp(rank, 1, C.READY.rank), 1, C.READY.rank, C.READY.from, C.READY.to)
	local open, spots = {}, {}
	for _, site in WorldLayout.WILD_SITES do
		if C.BOSSES[site.id] and site.id ~= last and not shut[site.id] then
			table.insert(open, site)
			table.insert(spots, site.at)
		end
	end
	if #open == 0 then
		return if last then C.picks(rank, nil, shut, omens) else {}
	end
	local drawn = C.drawn(spots, omens or {})
	local picks = {}
	for i, site in open do
		for _, boss in C.BOSSES[site.id] do
			local hard = site.tier + Bosses.MINI[boss].danger
			table.insert(picks, { site = site.id, boss = boss, weight = drawn[i] * C.MISFIT ^ math.abs(hard - ready) })
		end
	end
	return picks
end

-- The entry of `list` a roll `r` in [0, 1) lands on. Every entry has a `weight`.
function C.draw<T>(list: { T }, r: number): T
	local weighted = list :: { any }
	local total = 0
	for _, e in weighted do
		total += e.weight
	end
	local at = math.clamp(r, 0, 0.999999) * total
	for _, e in weighted do
		at -= e.weight
		if at < 0 then
			return e
		end
	end
	return list[#list]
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

-- The gold for a player who earned `part` of the full reward (BossCredit.parts), at a site of `tier`.
function C.reward(part: number, tier: number): number
	return math.round(C.GOLD * part * (C.TIER_GOLD[tier] or 1))
end

-- The item for a roll `r` in [0, 1).
function C.roll(r: number): string
	return C.draw(C.LOOT, r).item
end

return C
