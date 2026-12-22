--!strict
-- Headless spec for the ability data and body moves (`lune run test`): every type is a full kit, every move is sound.
local Abilities = require(script.Parent)
local MapLayout = require(script.Parent.MapLayout)

local CHANNELS = 15
local REST = { 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 }

return function()
	local seen: { [string]: boolean } = {}
	for _, kind in Abilities.TYPES do
		local data = Abilities.BY_TYPE[kind]
		assert(#data.abilities >= 20, `{kind} has {#data.abilities} abilities`)
		local styles: { [string]: number } = {}
		for _, ability in data.abilities do
			local name = `{kind}: {ability.name}`
			assert(not seen[ability.name], `{name} is there twice`)
			seen[ability.name] = true
			assert(table.find(Abilities.STYLES, ability.style), `{name} has style {ability.style}`)
			assert(ability.earn ~= "" and ability.versus ~= "", `{name} does not say how to earn or answer it`)
			assert(ability.mana > 0 and ability.mana <= 60, `{name} costs {ability.mana}`)
			assert(ability.cooldown >= 2 and ability.cooldown <= 60, `{name} waits {ability.cooldown}`)
			styles[ability.style] = (styles[ability.style] or 0) + 1

			local move = ability.move
			local keys = move.keys
			local last = keys[#keys]
			assert(#keys >= 3 and keys[1][1] == 0, `{name}: the clip starts late`)
			for i, row in keys do
				assert(#row == CHANNELS, `{name}: row {i} has {#row} numbers`)
				assert(i == 1 or row[1] > keys[i - 1][1], `{name}: row {i} is out of order`)
			end
			for channel, rest in REST do
				local ended = last[channel + 1]
				if math.abs(ended) >= 180 then -- an arm or the body may end on a whole turn
					ended -= math.round(ended / 360) * 360
				end
				assert(keys[1][channel + 1] == rest, `{name}: channel {channel} starts away from rest`)
				assert(ended == rest, `{name}: channel {channel} ends away from rest`)
			end
			assert(move.hit > 0 and move.hit <= last[1], `{name}: hits at {move.hit}`)
			assert(move.hit <= 1.6, `{name}: waits {move.hit} s before anything happens`)
			assert((move.root or 0) <= Abilities.LOCK, `{name}: holds the feet {move.root}`)
			assert(not (move.charge and move.channel), `{name}: both charge and channel`)
			assert((move.hold or 0) <= last[1], `{name}: waits past the end of its clip`)
		end
		-- One type alone must be enough to play every way: a full set led by at least two abilities of that style.
		for _, style in Abilities.STYLES do
			assert((styles[style] or 0) >= 2, `{kind} has too few {style} abilities`)
			local set = MapLayout.styleSet(data.abilities :: any, style, Abilities.SLOTS)
			assert(#Abilities.loadout(set) == Abilities.SLOTS, `{kind} {style} set is short`)
			for i, name in Abilities.loadout(set) :: { string } do
				assert(name == set[i], `{kind} {style} set changed`)
			end
		end
	end
	for pair: string in Abilities.REACTIONS :: { [string]: string } do
		local names = string.split(pair, "+")
		assert(Abilities.BY_TYPE[names[1]] and Abilities.BY_TYPE[names[2]], `{pair} names no type`)
		assert(names[1] < names[2] and Abilities.pair(names[2], names[1]), `{pair} cannot be found`)
	end

	-- A loadout from a client is never trusted.
	assert(#Abilities.loadout(nil) == Abilities.SLOTS, "nothing sent must give the start set")
	assert(#Abilities.loadout({ "nope", 5, {}, "Ember Bolt" } :: { any }) == Abilities.SLOTS, "junk must be filled up")
	local mixed: { string } = Abilities.loadout({ "Kettle Kick", "Kettle Kick", "Ember Bolt" })
	assert(
		mixed[1] == "Kettle Kick" and mixed[2] == "Ember Bolt" and #mixed == Abilities.SLOTS,
		"a repeat must be dropped"
	)
end
