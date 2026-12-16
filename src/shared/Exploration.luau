--!strict
-- Memory Shards and ink-stains (docs/MVP-SPEC.md, "Chronicle"): shards are a Week 1 score, granted once per new Memory
-- Book entry by its kind. On death a share of them spills into an ink-stain the owner can touch to take back.
local Exploration = {}

-- Shards for a new Memory Book entry of each kind; kinds not listed give none.
Exploration.SHARDS = {
	zone = 5,
	way = 3,
	error = 4,
	story = 2,
	seal = 6,
	mini = 15,
	boss = 25,
} :: { [string]: number }

Exploration.INK_SHARE = 0.25 -- of carried shards, spilled on death
Exploration.INK_RANGE = 8 -- studs from the stain that takes it back
Exploration.INK_TICK = 0.25 -- seconds between the server's touch checks
Exploration.BOARD_SIZE = 10 -- rows on a leaderboard tablet
Exploration.BOARD_REFRESH = 120 -- seconds between global board reads
Exploration.SAVE_SCORE_EVERY = 60 -- seconds between OrderedDataStore writes of a changed score

-- Shards for a new entry id ("kind:detail").
function Exploration.forEntry(id: string): number
	local kind = string.match(id, "^(%a+):")
	return if kind then Exploration.SHARDS[kind] or 0 else 0
end

-- How many shards a death spills from `carried`.
function Exploration.spill(carried: number): number
	return math.floor(math.max(carried, 0) * Exploration.INK_SHARE)
end

return Exploration
