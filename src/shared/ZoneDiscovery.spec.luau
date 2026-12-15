--!strict
-- Headless spec for ZoneDiscovery helpers (`lune run test`).
local ZoneDiscovery = require(script.Parent.ZoneDiscovery)

return function()
	local zones = {
		{ id = "Small", min = Vector3.new(0, 0, 0), max = Vector3.new(10, 10, 10) },
		{ id = "Big", min = Vector3.new(-100, -100, -100), max = Vector3.new(100, 100, 100) },
	}
	assert((ZoneDiscovery.zoneAt(zones, Vector3.new(5, 5, 5)) :: any).id == "Small", "first match wins")
	assert((ZoneDiscovery.zoneAt(zones, Vector3.new(50, 5, 5)) :: any).id == "Big", "falls through to the big one")
	assert(ZoneDiscovery.zoneAt(zones, Vector3.new(500, 5, 5)) == nil, "outside every zone")
	assert((ZoneDiscovery.zoneAt(zones, Vector3.new(5, 50, 5)) :: any).id == "Big", "height counts")
	local set = ZoneDiscovery.decode(ZoneDiscovery.encode({ "A", "B" }))
	assert(set.A and set.B and not set.C, "round trip")
	assert(next(ZoneDiscovery.decode(nil)) == nil and next(ZoneDiscovery.decode("")) == nil, "empty")
end
