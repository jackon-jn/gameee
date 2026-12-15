--!strict
-- Headless spec for Forge (`lune run test`).
local Forge = require(script.Parent.Forge)

local function fixed(value: number): () -> number
	return function()
		return value
	end
end

return function()
	assert(Forge.grade(0) == "Perfect" and Forge.grade(-0.1) == "Perfect", "within 0.10 s is Perfect")
	assert(Forge.grade(0.2) == "Good" and Forge.grade(-0.25) == "Good", "within 0.25 s is Good")
	assert(Forge.grade(0.26) == "Miss", "past 0.25 s is a Miss")

	local low, base = Forge.roll(fixed(0), 0, 0, 0)
	assert(low.id == "Common" and base == "Blade", "a zero roll is Common and the first base")
	local top = Forge.roll(fixed(0.9999), 0, 0, 0)
	assert(top.id == "Legendary", "a top roll is Legendary")
	local pity = Forge.roll(fixed(0), 0, 0, Forge.PITY - 1)
	assert(pity.rank >= Forge.ANNOUNCE_RANK, "the 10th forge without Epic is at least Epic")
	assert(Forge.roll(fixed(0), 0, 0, Forge.PITY - 2).id == "Common", "the 9th forge has no pity")

	-- Perfect strikes move a roll that is just past Uncommon into Rare.
	local edge = (56 + 26 + 0.5) / 100
	assert(Forge.roll(fixed(edge), 0, 0, 0).id == "Rare", "without bonus this roll is Rare")
	local boosted = (56 + 26 - 0.5) / (56 + 26 + (12 + 5 + 1) * 2.2)
	assert(Forge.roll(fixed(boosted), 3, 0, 0).id == "Uncommon", "with bonus the pool total grows")
	local boostedRare = (56 + 26 + 1) / (56 + 26 + (12 + 5 + 1) * 2.2)
	assert(Forge.roll(fixed(boostedRare), 3, 0, 0).id == "Rare", "bonus weights apply to Rare and up")

	for _, value in { 0, 1 } do
		local beats = Forge.beats(fixed(value))
		assert(#beats == 3, "three beats")
		assert(beats[1] >= 1.2 and beats[1] <= 1.6, "first beat in [1.2, 1.6]")
		for i = 2, 3 do
			local gap = beats[i] - beats[i - 1]
			assert(gap >= 0.6 - 1e-9 and gap <= 1.0 + 1e-9, "gaps in [0.6, 1.0], increasing")
		end
	end

	local epic = { rarity = "Epic", at = 5 }
	assert(Forge.better({ rarity = "Legendary", at = 9 }, epic), "higher rank wins")
	assert(not Forge.better(epic, { rarity = "Legendary", at = 9 }), "lower rank loses")
	assert(Forge.better({ rarity = "Epic", mutation = "Moonlit", at = 9 }, epic), "at equal rank a mutation wins")
	assert(not Forge.better(epic, { rarity = "Epic", mutation = "Moonlit", at = 9 }), "no mutation loses")
	assert(Forge.better(epic, { rarity = "Epic", at = 6 }), "then the earlier one wins")
	assert(not Forge.better(epic, { rarity = "Epic", at = 5 }), "equal entries are not better")

	local ranks = 0
	for i, rarity in Forge.RARITIES do
		assert(rarity.rank == i, `{rarity.id} rank matches its order`)
		assert(Forge.rarity(rarity.id) == rarity, `rarity({rarity.id}) finds it`)
		ranks += 1
	end
	assert(ranks == 5, "five rarities")
end
