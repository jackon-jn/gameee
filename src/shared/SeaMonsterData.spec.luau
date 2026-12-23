--!strict
-- Checks the sea monster table: bites can be dodged, homes are in fitting water, pay stays near the other bosses.
local Bosses = require(script.Parent.Bosses)
local Items = require(script.Parent.Items)
local Data = require(script.Parent.SeaMonsterData)
local SeaLayout = require(script.Parent.SeaLayout)

return function()
	for id, kind in Data.KINDS do
		assert(kind.windup * Data.SWIM_SPEED > kind.radius + 1, `{id}: a swimmer can leave the mark in time`)
		assert(kind.sense < kind.giveUp and kind.roam < kind.leash, `{id}: ranges in order`)
		assert(kind.strikeRange > kind.radius and kind.cooldown > kind.windup, `{id}: strike numbers in order`)
		assert(kind.lootRadius >= kind.strikeRange * 2, `{id}: a fighter is always in loot range`)
		assert(kind.gold >= 0 and kind.gold <= kind.health / 20, `{id}: gold follows health`)
		assert(kind.gold / kind.respawn * 3600 <= 2300, `{id}: pays no more an hour than the land bosses`)
		assert(kind.item == nil or Items[kind.item], `{id}: drops a known item`)
	end
	local golem = Bosses.MINI["Ashen Warden"]
	assert(Data.KINDS.Blotwyrm.gold <= golem.gold and Data.KINDS.Blotwyrm.health >= golem.health, "wyrm pay")

	for i, spawn in Data.SPAWNS do
		local kind = Data.KINDS[spawn.kind]
		assert(kind, `spawn {i} names a kind`)
		local kept = Data.keep(kind, spawn.home)
		assert(kept and (kept - spawn.home).Magnitude < 1, `spawn {i} ({spawn.kind}) starts in its water`)
		for t = 0, 600, 5 do
			local p = Data.wander(kind, spawn.home, i, t)
			assert(Data.inLeash(kind, spawn.home, p), `spawn {i} wanders inside its leash`)
			assert(Data.keep(kind, p), `spawn {i} ({spawn.kind}) wanders into shallows at {p}`)
		end
	end

	local sea = SeaLayout.SEA_Y
	assert(Data.swims(Vector3.new(3050, sea - 20, 5080)) and Data.swims(Vector3.new(0, sea, 4900)), "swimmers")
	assert(not Data.swims(Vector3.new(3050, sea + 4, 5080)), "a surfer is left alone")
	assert(not Data.swims(Vector3.new(0, sea - 20, 0)), "nobody inland is hunted")
	for id, kind in Data.KINDS do
		local top = math.min(sea, sea - kind.minDepth + kind.strikeRange)
		local home = Vector3.new(3050, sea - 200, 5080)
		assert(Data.reaches(kind, home, Vector3.new(3050, top - 1, 5080)), `{id}: hunts and pays a swimmer it can bite`)
		assert(
			not Data.reaches(kind, home, Vector3.new(3050, top + 2, 5080)),
			`{id}: nobody is paid from over its reach`
		)
		local out = Vector3.new(3050 + kind.leash + 1, top - 1, 5080)
		assert(not Data.reaches(kind, home, out), `{id}: nobody is paid from outside its leash`)
	end
	-- a shelf inside the leash that the wyrm cannot enter: no bite there, so no pay
	local wyrm = Vector3.new(3050, -220, 5080)
	assert(not Data.reaches(Data.KINDS.Blotwyrm, wyrm, Vector3.new(3196, -70, 4708)), "no safe spot on the shelf")
	assert(Data.keep(Data.KINDS.Blotwyrm, Vector3.new(0, -40, 4900)) == nil, "the wyrm stays in the deep")
end
