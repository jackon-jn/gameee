--!strict
-- Pure zone helpers shared by the ZoneDiscovery system and the world map (docs/spec/SYSTEMS.md "ZoneDiscovery").
local ZoneDiscovery = {}

ZoneDiscovery.TICK = 0.5 -- seconds between two position checks per player

-- The first zone whose box contains `position` (WorldLayout.ZONES lists small zones before the big ones).
function ZoneDiscovery.zoneAt(zones: { any }, position: Vector3): any?
	for _, zone in zones do
		local lo, hi = zone.min, zone.max
		if
			position.X >= lo.X
			and position.X <= hi.X
			and position.Y >= lo.Y
			and position.Y <= hi.Y
			and position.Z >= lo.Z
			and position.Z <= hi.Z
		then
			return zone
		end
	end
	return nil
end

-- "A,B,C" <-> set, for the player attribute `ZonesDiscovered`.
function ZoneDiscovery.encode(found: { string }): string
	return table.concat(found, ",")
end

function ZoneDiscovery.decode(text: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

return ZoneDiscovery
