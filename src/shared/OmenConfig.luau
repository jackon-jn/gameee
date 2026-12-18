--!strict
-- The Omen of the day: each UTC day one roaming beast pays more, or the stars fall more often (docs/MVP-SPEC.md, Omen).
local OmenConfig = {}

export type Omen = {
	id: string,
	title: string,
	body: string,
	boss: string?, -- a Bosses.MINI key whose payout is scaled today
}

OmenConfig.OMENS = {
	{ id = "Thornmaw", title = "Omen: The Thornmaw stirs", body = "Thornmaw pays double today", boss = "Thornmaw" },
	{ id = "Stars", title = "Omen: A night of falling stars", body = "Starfall comes twice as often today" },
	{
		id = "AshenWarden",
		title = "Omen: The Ashen Warden wakes",
		body = "The Ashen Warden pays double today",
		boss = "Ashen Warden",
	},
	{ id = "Mirefang", title = "Omen: Mirefang hunts", body = "Mirefang pays double today", boss = "Mirefang" },
} :: { Omen }

OmenConfig.DAY = 86400
OmenConfig.GOLD_SCALE = 2 -- the featured mini-boss's gold
OmenConfig.ITEM_SCALE = 2 -- and its item count
OmenConfig.STAR_GAP_SCALE = 0.5 -- the Stars omen halves the rare-weather gaps

-- The omen of the UTC day `unixTime` falls in; the same on every server.
function OmenConfig.today(unixTime: number): Omen
	local day = math.floor(unixTime / OmenConfig.DAY)
	return OmenConfig.OMENS[day % #OmenConfig.OMENS + 1]
end

-- Seconds from `unixTime` until the next omen begins (the next UTC midnight).
function OmenConfig.untilNext(unixTime: number): number
	return OmenConfig.DAY - unixTime % OmenConfig.DAY
end

function OmenConfig.byId(id: string): Omen?
	for _, omen in OmenConfig.OMENS do
		if omen.id == id then
			return omen
		end
	end
	return nil
end

return OmenConfig
