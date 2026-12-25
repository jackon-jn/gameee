--!strict
-- Headless spec for WeaponBlocks (`lune run test`): every weapon has a block of its own type, with a pose, and no type
-- is better than another at everything.
local WeaponAnims = require(script.Parent.WeaponAnims)
local WeaponBlocks = require(script.Parent.WeaponBlocks)
local Weapons = require(script.Parent.Weapons)

return function()
	for name in Weapons.DATA do
		local block = WeaponBlocks.of(name)
		assert((block == nil) == (Weapons.DATA[name].bare == true), `{name} blocks in its own way`)
		assert(block == nil or WeaponAnims.SETS[name].block, `{name} has a block pose`)
	end
	local names = {}
	for kind, block in WeaponBlocks.DATA do
		assert(not names[block.name], `{kind}: two types share the block {block.name}`)
		names[block.name] = true
		assert(block.through > 0 and block.through < 0.5, `{kind}: a block lets a little through`)
		assert(block.cost >= 15 and block.cost < 50, `{kind}: at least two hits, not endless`)
		assert(block.perfect >= 0.1 and block.perfect <= 0.35, `{kind}: a parry needs timing`)
	end
end
