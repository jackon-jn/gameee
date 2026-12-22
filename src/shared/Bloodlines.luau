--!strict
-- The six bloodlines: rarity, roll weight, passive and roll price (docs/spec/SYSTEMS.md "Bloodline"). The server rolls
-- with `pick`; the menu shows `odds`, computed from the same weights, so the shown chance is always the real one.
export type Bloodline = {
	id: string,
	name: string,
	rarity: string, -- a key of RARITIES
	weight: number, -- the weights add up to 100, so on a first roll a weight is the chance in percent
	color: Color3,
	lore: string,
	passive: string, -- the passive's name
	health: number, -- added to max health (server Bloodline)
	speed: number, -- share added to the run speed (server HubSafeZone)
}
export type Rarity = { rank: number, color: Color3 }

local Bloodlines = {}

Bloodlines.REROLL_COST = 300 -- gold for a roll once the free spins are used (about one mini-boss)
Bloodlines.START_SPINS = 1 -- free rolls a save starts with
Bloodlines.GUARD_RANK = 3 -- a roll of this rank or better locks itself, so only an unlock can lose it

-- Colours read as ink on paper (4.5:1 or better on Theme.PAPER).
Bloodlines.RARITIES = {
	Common = { rank = 1, color = Color3.fromRGB(94, 82, 70) },
	Rare = { rank = 2, color = Color3.fromRGB(38, 88, 140) },
	Epic = { rank = 3, color = Color3.fromRGB(112, 56, 150) },
	Legendary = { rank = 4, color = Color3.fromRGB(142, 84, 8) },
	Mythic = { rank = 5, color = Color3.fromRGB(168, 28, 36) },
} :: { [string]: Rarity }

Bloodlines.LIST = {
	{
		id = "Emberblood",
		name = "Emberblood",
		rarity = "Common",
		weight = 24,
		color = Color3.fromRGB(224, 106, 60),
		lore = "Your pulse keeps a forge-fire that never quite goes out.",
		passive = "Kindled Heart",
		health = 5,
		speed = 0,
	},
	{
		id = "Greenwarden",
		name = "Greenwarden",
		rarity = "Common",
		weight = 24,
		color = Color3.fromRGB(110, 190, 100),
		lore = "Roots remember every one of your family, and answer to them.",
		passive = "Trailfoot",
		health = 0,
		speed = 0.02,
	},
	{
		id = "Frostveil",
		name = "Frostveil",
		rarity = "Rare",
		weight = 28,
		color = Color3.fromRGB(140, 200, 240),
		lore = "Winter walked your line first, and left its calm behind.",
		passive = "Winter's Calm",
		health = 10,
		speed = 0,
	},
	{
		id = "Stormborn",
		name = "Stormborn",
		rarity = "Epic",
		weight = 14,
		color = Color3.fromRGB(176, 140, 255),
		lore = "Thunder named your ancestors before they named themselves.",
		passive = "Thunderstep",
		health = 0,
		speed = 0.05,
	},
	{
		id = "Duskwalker",
		name = "Duskwalker",
		rarity = "Legendary",
		weight = 8,
		color = Color3.fromRGB(190, 96, 160),
		lore = "You see best in the hour the world forgets itself.",
		passive = "Between Hours",
		health = 10,
		speed = 0.05,
	},
	{
		id = "Sunforged",
		name = "Sunforged",
		rarity = "Mythic",
		weight = 2,
		color = Color3.fromRGB(232, 190, 80),
		lore = "A spark of the first morning sleeps in your blood.",
		passive = "First Morning",
		health = 15,
		speed = 0.06,
	},
} :: { Bloodline }

function Bloodlines.get(id: any): Bloodline?
	for _, entry in Bloodlines.LIST do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- The passive's effect in words, from the numbers the server applies: "+10 max health, +5% speed".
function Bloodlines.effect(entry: Bloodline): string
	local parts = {}
	if entry.health > 0 then
		table.insert(parts, `+{entry.health} max health`)
	end
	if entry.speed > 0 then
		table.insert(parts, `+{math.round(entry.speed * 100)}% speed`)
	end
	return table.concat(parts, ", ")
end

local function total(avoid: string?): number
	local sum = 0
	for _, entry in Bloodlines.LIST do
		sum += if entry.id == avoid then 0 else entry.weight
	end
	return sum
end

-- Chance (0..1) that the next roll of a player who has `avoid` lands on `rarity`.
function Bloodlines.odds(rarity: string, avoid: string?): number
	local sum = 0
	for _, entry in Bloodlines.LIST do
		sum += if entry.id ~= avoid and entry.rarity == rarity then entry.weight else 0
	end
	return sum / total(avoid)
end

-- Picks a bloodline id by weight with `roll` in [0, 1); never `avoid` (the current one) so a reroll always changes it.
function Bloodlines.pick(roll: number, avoid: string?): string
	local left = roll * total(avoid)
	local last = ""
	for _, entry in Bloodlines.LIST do
		if entry.id ~= avoid then
			last = entry.id
			left -= entry.weight
			if left < 0 then
				break
			end
		end
	end
	return last
end

return Bloodlines
