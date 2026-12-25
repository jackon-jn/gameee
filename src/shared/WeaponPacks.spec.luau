--!strict
-- Headless spec for WeaponPacks (`lune run test`): what the other weapon specs cannot see about a pack.
local WeaponPacks = require(script.Parent.WeaponPacks)
local WeaponStyles = require(script.Parent.WeaponStyles)

return function()
	local names: { [string]: string } = {}
	for id, pack in WeaponPacks do
		assert(string.match(id, "^%a+$"), `{id}: letters only`)
		assert(pack.style.kind == id, `{id}: its kind is its id`)
		assert(type(pack.style.class) == "string", `{id}: says which type of weapon it is`)
		local pull = pack.style.pull or 1
		assert(pull > 0 and pull <= 60, `{id}: pull is 0 to 60 studs/s`)
		assert(WeaponStyles.DATA[id] == pack.style, `{id}: is in WeaponStyles`)
		assert(not names[pack.style.name], `{id}: has the name of {names[pack.style.name]}`)
		names[pack.style.name] = id
		for clip in pack.motion do
			assert(string.sub(clip, 1, #id) == id, `{id}: its clip {clip} must start with {id}`)
		end
		for move in pack.body.moves do
			assert(string.sub(move, 1, #id) == id, `{id}: its move {move} must start with {id}`)
		end
	end
end
