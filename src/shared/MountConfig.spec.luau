--!strict
-- Headless spec for the mounts' rows and shared numbers (`lune run test`).
local Ecosystem = require(script.Parent.Ecosystem)
local MountConfig = require(script.Parent.MountConfig)
local SeaLayout = require(script.Parent.SeaLayout)
local SeaMonsterData = require(script.Parent.SeaMonsterData)
local SurfConfig = require(script.Parent.SurfConfig)

return function()
	assert(MountConfig.SERVER_RANGE > MountConfig.RIDE_RANGE, "the server forgives a little")
	assert(MountConfig.CALL_AHEAD < MountConfig.RIDE_RANGE, "a called mount is within reach of its prompt")
	assert(MountConfig.AWAY > MountConfig.CALL_COOLDOWN, "losing a mount costs more than calling one")
	assert(MountConfig.MOUNTS[MountConfig.DEFAULT], "the default mount exists")
	assert(MountConfig.DETAIL_RANGE < MountConfig.DRAW_RANGE, "a far mount loses its detail before it goes")
	assert(MountConfig.REAR_COOLDOWN > MountConfig.REAR_TIME, "one rear ends before the next")

	for id, row in MountConfig.MOUNTS do
		assert(row.trot < row.gallop, `{id}: a gallop is faster than a trot`)
		if row.kind == "Water" then
			local rider = SeaLayout.SEA_Y + row.seat
			assert(
				not SeaMonsterData.swims(Vector3.new(0, rider, SeaLayout.HALF + 500)),
				`{id}: monsters leave it alone`
			)
			assert(row.dive and row.dive < row.gallop, `{id}: dives, slower than it swims`)
		else
			assert(row.gallop < SurfConfig.SPEED, `{id}: sword surfing stays the fastest way over open land`)
			assert(row.sounds.rear, `{id}: rears with a sound`)
		end
		assert(row.skins[row.skin], `{id}: its default skin exists`)
		assert((row.unlock == nil) ~= (row.price == nil), `{id}: is either earned or bought`)
		assert(not row.price or (row.price > 0 and row.price % 1 == 0), `{id}: has a real price`)
		for name, skin in row.skins do
			local built = skin.look ~= nil and Ecosystem.LOOK[skin.look] ~= nil
			local worn = skin.coat ~= nil and string.match(skin.coat, "^rbxassetid://%d+$") ~= nil
			assert(built ~= worn, `{id}: skin {name} can be drawn`)
		end
		local speed = 0
		for _ = 1, 600 do
			speed = MountConfig.nextSpeed(row, speed, MountConfig.topSpeed(row, true), 1 / 60)
		end
		assert(speed == row.gallop, `{id}: reaches the gallop and stays there`)
		assert(MountConfig.nextSpeed(row, speed, 0, 10) == 0, `{id}: stops at zero, not below`)
		assert(MountConfig.maxTurn(row, row.gallop, 1) < MountConfig.maxTurn(row, 0, 1), `{id}: turns wider at speed`)
		assert(MountConfig.maxTurn(row, row.gallop * 3, 1) > 0, `{id}: always turns a little`)
	end

	-- Which mount a call brings.
	local function none(): boolean
		return false
	end
	local function story(attribute: string): boolean
		return attribute == "MountUnlocked"
	end
	local fresh = { owned = {}, selected = MountConfig.DEFAULT, skins = {} } :: MountConfig.Saved
	assert(MountConfig.chosen(fresh, none, false) == nil, "nothing before the stable")
	local id, skin = MountConfig.chosen(fresh, story, false)
	assert(id == "Stag" and skin == "Rune", "the story's stag in its own coat")
	local gone = { owned = { Moa = true }, selected = "Moa", skins = { Stag = "Gold" } } :: MountConfig.Saved
	id, skin = MountConfig.chosen(gone, story, false)
	assert(id == "Stag" and skin == "Rune", "an id or skin that no longer exists falls back")
	assert(MountConfig.chosen(gone, none, false) == nil, "an id that no longer exists grants nothing")

	-- At sea.
	local function both(attribute: string): boolean
		return attribute == "MountUnlocked" or attribute == "SharkUnlocked"
	end
	assert(MountConfig.chosen(fresh, story, true) == nil, "a stag does not come to deep water")
	assert(MountConfig.chosen(fresh, both, true) == "Shark", "the shark does, whatever is selected")
	assert(MountConfig.chosen(fresh, both, false) == "Stag", "and never on land")
	local tamer = { owned = {}, selected = "Shark", skins = {} } :: MountConfig.Saved
	assert(MountConfig.chosen(tamer, both, false) == "Stag", "not even when it is selected")
	assert(MountConfig.refuse(fresh, "Shark", none, 1e6), "the shark is earned, not bought")

	-- Buying.
	assert(MountConfig.refuse(fresh, "Horse", none, 499), "too little gold")
	assert(MountConfig.refuse(fresh, "Horse", none, 500) == nil, "just enough gold")
	assert(MountConfig.refuse(fresh, "Stag", none, 1e6), "the stag is earned, not bought")
	assert(MountConfig.refuse(fresh, "Moa", none, 1e6), "nothing to buy under an unknown id")
	local rider = { owned = { Horse = true }, selected = "Horse", skins = { Horse = "Zebra" } } :: MountConfig.Saved
	assert(MountConfig.refuse(rider, "Horse", none, 1e6), "not twice")
	local bought, coat = MountConfig.chosen(rider, story, false)
	assert(bought == "Horse" and coat == "Zebra", "the bought horse in the coat picked for it")

	-- One more row is one more mount.
	MountConfig.MOUNTS.Wolf = table.clone(MountConfig.MOUNTS.Stag)
	MountConfig.MOUNTS.Wolf.unlock = nil
	local pack = { owned = { Wolf = true }, selected = "Wolf", skins = {} } :: MountConfig.Saved
	assert(MountConfig.chosen(pack, story, false) == "Wolf", "the selected mount wins")
	pack.owned = {}
	assert(MountConfig.chosen(pack, story, false) == "Stag", "selecting is not owning")
	MountConfig.MOUNTS.Wolf = nil :: any
end
