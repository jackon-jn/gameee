--!strict
-- Headless spec for SparringBot (`lune run test`): only known weapons and abilities pass, it stands in reach with all of
-- them, and damage off never kills.
local Abilities = require(script.Parent.Abilities)
local SparringBot = require(script.Parent.SparringBot)

return function()
	assert(SparringBot.valid("", "", true), "nothing at all is allowed: the bot rests")
	local wrong: { { any } } =
		{ { "Nope", "", true }, { "", "Nope", true }, { 1, "", true }, { "", {}, true }, { "", "", 1 } }
	for _, bad in wrong do
		assert(not SparringBot.valid(bad[1], bad[2], bad[3]), "unknown or wrongly typed choices are refused")
	end
	for _, weapon in SparringBot.WEAPONS do
		for name, ability in Abilities.BY_NAME do
			assert(SparringBot.valid(weapon.id, name, false), `{weapon.id} with {name}`)
			local gap = SparringBot.gap(weapon.id, name)
			assert(gap >= 3 and gap < SparringBot.LEASH, `{name}: stands {gap} studs away`)
			assert(weapon.id ~= "" or gap <= math.max(5, ability.move.range or 90), `{name}: out of its reach`)
		end
	end
	assert(SparringBot.share(true) > 0.1, "damage on hurts")
	assert(SparringBot.share(false) > 0 and SparringBot.share(false) * 1000 <= 1, "damage off is felt, not lost health")
end
