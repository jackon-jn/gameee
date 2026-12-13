--!strict
-- Mutations that weather and night add to forge results (and later to monster drops). Pure data + roll.
local Mutations = {}

export type Mutation = { id: string, condition: string, chance: number, color: Color3 }

-- Rarest condition first: the first one that hits wins.
Mutations.LIST = {
	{ id = "Starforged", condition = "Starfall", chance = 0.35, color = Color3.fromRGB(196, 160, 255) },
	{ id = "Storm-touched", condition = "Storm", chance = 0.20, color = Color3.fromRGB(120, 190, 255) },
	{ id = "Tide-kissed", condition = "Rain", chance = 0.15, color = Color3.fromRGB(90, 205, 200) },
	{ id = "Veiled", condition = "Fog", chance = 0.15, color = Color3.fromRGB(205, 205, 220) },
	{ id = "Moonlit", condition = "Night", chance = 0.10, color = Color3.fromRGB(170, 190, 255) },
} :: { Mutation }

-- `roll` returns a uniform number in [0, 1); `conditions` are WorldClock.conditions() ids.
function Mutations.roll(roll: () -> number, conditions: { string }): string?
	local active: { [string]: boolean } = {}
	for _, id in conditions do
		active[id] = true
	end
	for _, mutation in Mutations.LIST do
		if active[mutation.condition] and roll() < mutation.chance then
			return mutation.id
		end
	end
	return nil
end

function Mutations.get(id: string): Mutation?
	for _, mutation in Mutations.LIST do
		if mutation.id == id then
			return mutation
		end
	end
	return nil
end

return Mutations
