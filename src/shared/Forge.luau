--!strict
-- Forge numbers (rarities, timing, pity) and the pure roll both sides use (docs/MVP-SPEC.md, Forge).
local Forge = {}

export type Grade = "Perfect" | "Good" | "Miss"
export type Rarity = { id: string, rank: number, weight: number, color: Color3 }

Forge.RARITIES = {
	{ id = "Common", rank = 1, weight = 56, color = Color3.fromRGB(205, 200, 190) },
	{ id = "Uncommon", rank = 2, weight = 26, color = Color3.fromRGB(120, 205, 110) },
	{ id = "Rare", rank = 3, weight = 12, color = Color3.fromRGB(90, 150, 255) },
	{ id = "Epic", rank = 4, weight = 5, color = Color3.fromRGB(190, 110, 255) },
	{ id = "Legendary", rank = 5, weight = 1, color = Color3.fromRGB(255, 190, 60) },
} :: { Rarity }

Forge.BASES = { "Blade", "Greatsword", "Axe", "Spear", "Warhammer" }
Forge.PERFECT = 0.10 -- seconds either side of a beat
Forge.GOOD = 0.25
Forge.RESULT_DELAY = 0.7 -- seconds after the last beat
Forge.COOLDOWN = 2 -- seconds between one player's forges
Forge.MAX_DISTANCE = 14 -- studs from the anvil when the result is due
Forge.PROMPT_DISTANCE = 10
Forge.PERFECT_BONUS = 0.40 -- each Perfect multiplies Rare-and-up weights by +40%
Forge.GOOD_BONUS = 0.10
Forge.BONUS_RANK = 3 -- the bonus applies from this rank up (Rare)
Forge.PITY = 10 -- the 10th forge in a row without ANNOUNCE_RANK is at least ANNOUNCE_RANK
Forge.ANNOUNCE_RANK = 4 -- Epic and better are announced to the whole server
Forge.DISPLAY_SECONDS = 6

-- Three strike times in seconds after the start: the first in [1.2, 1.6], then two gaps in [0.6, 1.0].
-- `roll` returns 0..1 like Random:NextNumber.
function Forge.beats(roll: () -> number): { number }
	local first = 1.2 + 0.4 * roll()
	local second = first + 0.6 + 0.4 * roll()
	return { first, second, second + 0.6 + 0.4 * roll() }
end

function Forge.grade(delta: number): Grade
	local off = math.abs(delta)
	if off <= Forge.PERFECT then
		return "Perfect"
	elseif off <= Forge.GOOD then
		return "Good"
	end
	return "Miss"
end

function Forge.rarity(id: string): Rarity?
	for _, rarity in Forge.RARITIES do
		if rarity.id == id then
			return rarity
		end
	end
	return nil
end

export type Entry = { rarity: string, mutation: string?, at: number }

-- True when forge `a` ranks above `b` (Finest this server): higher rarity rank, then a mutation, then earlier.
function Forge.better(a: Entry, b: Entry): boolean
	local rarityA = Forge.rarity(a.rarity)
	local rarityB = Forge.rarity(b.rarity)
	local rankA = if rarityA then rarityA.rank else 0
	local rankB = if rarityB then rarityB.rank else 0
	if rankA ~= rankB then
		return rankA > rankB
	end
	local mutatedA = a.mutation ~= nil
	if mutatedA ~= (b.mutation ~= nil) then
		return mutatedA
	end
	return a.at < b.at
end

-- Picks a rarity and a base. `roll` returns a uniform number in [0, 1); `pity` is how many forges in a
-- row before this one gave less than ANNOUNCE_RANK.
function Forge.roll(roll: () -> number, perfects: number, goods: number, pity: number): (Rarity, string)
	local bonus = 1 + Forge.PERFECT_BONUS * math.clamp(perfects, 0, 3) + Forge.GOOD_BONUS * math.clamp(goods, 0, 3)
	local minRank = if pity >= Forge.PITY - 1 then Forge.ANNOUNCE_RANK else 1
	local pool: { { rarity: Rarity, weight: number } } = {}
	local total = 0
	for _, rarity in Forge.RARITIES do
		if rarity.rank >= minRank then
			local weight = rarity.weight * (if rarity.rank >= Forge.BONUS_RANK then bonus else 1)
			table.insert(pool, { rarity = rarity, weight = weight })
			total += weight
		end
	end
	local pick = roll() * total
	local chosen = pool[#pool].rarity
	for _, entry in pool do
		if pick < entry.weight then
			chosen = entry.rarity
			break
		end
		pick -= entry.weight
	end
	local bases = Forge.BASES
	return chosen, bases[math.clamp(math.floor(roll() * #bases) + 1, 1, #bases)]
end

return Forge
