--!strict
-- How each people of the villages behaves (docs/MVP-SPEC.md "Civilians and guards"). Pure data; the race names are the
-- ones Shared.Villages uses. A person's own trait picks one of their people's ways, so a crowd never moves as one.
export type Reaction = "Freeze" | "Back" | "Home" | "Shout" -- stand and look, step away, run home, call a guard

local Races = {}

local HUMANS = "humans"

-- One entry per trait: the more often a way stands here, the more of that people take it.
local WAYS: { [string]: { Reaction } } = {
	[HUMANS] = { "Shout", "Shout", "Back", "Freeze" },
	["elves and fairies"] = { "Home", "Home", "Freeze", "Back" },
	dwarves = { "Freeze", "Freeze", "Shout", "Back" },
	beastfolk = { "Back", "Back", "Home", "Freeze" },
}
Races.WAYS = WAYS

local NOTICE, APART = 0.3, 0.12 -- seconds before anyone moves, and between two traits

-- What the person with this trait (any whole number) does on seeing a blow, and after how long. Unknown race: human.
function Races.react(race: string, trait: number): (Reaction, number)
	local ways = WAYS[race] or WAYS[HUMANS]
	return ways[trait % #ways + 1], NOTICE + trait % 5 * APART
end

return Races
