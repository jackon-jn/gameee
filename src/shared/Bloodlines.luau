--!strict
-- The six bloodlines a player can roll at the Bloodline Shrine (docs/spec/SYSTEMS.md "Bloodline"). No combat stats yet.
export type Bloodline = { id: string, name: string, color: Color3, lore: string }

local Bloodlines = {}

Bloodlines.REROLL_COOLDOWN = 600 -- seconds (os.time) between two rolls; the first roll is free

Bloodlines.LIST = {
	{
		id = "Emberblood",
		name = "Emberblood",
		color = Color3.fromRGB(224, 106, 60),
		lore = "Your pulse keeps a forge-fire that never quite goes out.",
	},
	{
		id = "Frostveil",
		name = "Frostveil",
		color = Color3.fromRGB(140, 200, 240),
		lore = "Winter walked your line first, and left its calm behind.",
	},
	{
		id = "Stormborn",
		name = "Stormborn",
		color = Color3.fromRGB(176, 140, 255),
		lore = "Thunder named your ancestors before they named themselves.",
	},
	{
		id = "Greenwarden",
		name = "Greenwarden",
		color = Color3.fromRGB(110, 190, 100),
		lore = "Roots remember every one of your family, and answer to them.",
	},
	{
		id = "Duskwalker",
		name = "Duskwalker",
		color = Color3.fromRGB(190, 96, 160),
		lore = "You see best in the hour the world forgets itself.",
	},
	{
		id = "Sunforged",
		name = "Sunforged",
		color = Color3.fromRGB(232, 190, 80),
		lore = "A spark of the first morning sleeps in your blood.",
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

-- Picks a bloodline id with `roll` in [0, 1); never `avoid` (the current one) so a reroll always changes it.
function Bloodlines.pick(roll: number, avoid: string?): string
	local pool: { string } = {}
	for _, entry in Bloodlines.LIST do
		if entry.id ~= avoid then
			table.insert(pool, entry.id)
		end
	end
	return pool[math.clamp(math.floor(roll * #pool) + 1, 1, #pool)]
end

-- Seconds left before a reroll is allowed (0 when allowed). `rolledAt` is the os.time of the last roll, 0 for none.
function Bloodlines.cooldownLeft(rolledAt: number, now: number): number
	if rolledAt <= 0 then
		return 0
	end
	return math.max(0, rolledAt + Bloodlines.REROLL_COOLDOWN - now)
end

return Bloodlines
