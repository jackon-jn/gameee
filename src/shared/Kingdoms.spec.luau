--!strict
-- Headless spec for the Kingdoms data (`lune run test`): all five realm ids carry a name, motto, crest, mood, fx and bed in range.
local Kingdoms = require(script.Parent.Kingdoms)

local function inRange(value: number, lo: number, hi: number): boolean
	return value >= lo and value <= hi
end

return function()
	assert(#Kingdoms.IDS == 5, "five realm ids")
	for _, id in Kingdoms.IDS do
		local k = Kingdoms.BY_ID[id]
		assert(k and k.id == id, id .. " missing or wrong id")
		assert(#k.name > 0 and #k.motto > 0, id .. " needs name and motto")
		assert(string.match(k.crest.image, "^rbxassetid://%d+$"), id .. " crest image")
		local m = k.mood
		assert(inRange(m.weight, 0.1, 1), id .. " weight")
		assert(inRange(m.saturation, -0.5, 0.5), id .. " saturation")
		assert(inRange(m.haze, 0, 10) and inRange(m.density, 0, 1), id .. " haze/density")
		assert(inRange(m.brightnessMul, 0.25, 2), id .. " brightnessMul")
		assert(inRange(m.exposureAdd, -1, 1), id .. " exposureAdd")
		assert(m.cover == nil or inRange(m.cover, 0, 1), id .. " cover")
		for _, shade in { m.ambient or Color3.new(), m.outdoor or Color3.new() } do
			assert(math.max(shade.R, shade.G, shade.B) < 0.7, id .. " shade is darker than daylight")
		end
		assert(m.moonScale == nil or inRange(m.moonScale, 1, 4), id .. " moonScale")
		assert(m.clock == nil or inRange(m.clock, 0, 24), id .. " clock")
		assert(m.rays == nil or inRange(m.rays, 0, 1), id .. " rays")
		local n = m.night
		if n then
			assert(inRange(n.weight, 0.1, 1) and inRange(n.saturation, -0.5, 0.5), id .. " night weight/saturation")
			assert(inRange(n.haze, 0, 10) and inRange(n.density, 0, 1), id .. " night haze/density")
			assert(inRange(n.brightnessMul, 0.5, 2), id .. " night brightnessMul")
			assert(inRange(n.exposureAdd, 0, 1), id .. " night exposureAdd never darkens")
			assert(inRange(n.cover, 0, 1) and inRange(n.cloudDensity, 0, 1), id .. " night clouds")
			assert(n.ambient.B > n.ambient.R and n.outdoor.B > n.outdoor.R, id .. " night shade is cool")
		end
		assert(inRange(k.fx.rate, 0, 100) and inRange(k.fx.size, 0.05, 2), id .. " fx")
		assert(inRange(k.bed.volume, 0, 1) and #k.bed.sound > 0, id .. " bed")
	end

	-- realmAt skips non-kingdom zones listed first and returns nil outside every realm.
	local box = function(id: string, lo: number, hi: number)
		return { id = id, min = Vector3.new(lo, -10, lo), max = Vector3.new(hi, 10, hi) }
	end
	local zones = { box("Village", 0, 10), box("RealmSylvana", -100, 100) }
	assert(Kingdoms.realmAt(zones, Vector3.new(5, 0, 5)) == "RealmSylvana", "village inside a realm")
	assert(Kingdoms.realmAt(zones, Vector3.new(500, 0, 0)) == nil, "outside every realm")
	assert(Kingdoms.realmAt({}, Vector3.zero) == nil, "no zones")
end
