--!strict
-- Lava rules: every number the Lava system uses, and the test for a point inside a lava zone part (pure, no services).
local Lava = {}

Lava.TICK = 0.25 -- seconds between two checks of every character
Lava.DAMAGE_SHARE = 0.2 -- of MaxHealth lost per second while the feet are in lava
Lava.BOUNCE_SPEED = 45 -- studs/s straight up, set by the player's client on the server's word
Lava.BOUNCE_GAP = 1 -- seconds between two hops of one player

-- Whether `point` lies inside a zone part at `cf` of `size`: an oriented box, or for a Cylinder (its axis along the
-- part's X, as Roblox draws it) a disc of diameter min(size.Y, size.Z).
function Lava.inside(cf: CFrame, size: Vector3, cylinder: boolean, point: Vector3): boolean
	local p = cf:PointToObjectSpace(point)
	if math.abs(p.X) > size.X / 2 then
		return false
	end
	if cylinder then
		local r = math.min(size.Y, size.Z) / 2
		return p.Y * p.Y + p.Z * p.Z <= r * r
	end
	return math.abs(p.Y) <= size.Y / 2 and math.abs(p.Z) <= size.Z / 2
end

return Lava
