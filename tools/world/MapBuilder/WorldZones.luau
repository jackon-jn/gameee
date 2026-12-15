--!strict
-- Invisible region boxes for every WorldLayout zone (Workspace.Map.ZoneRegions), tagged ZoneRegion with the zone
-- id so systems and playtests can find them. They never collide, are not queryable and fire no touch events.
return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("ZoneRegions", "jackon-jn")
	Kit.clear(area)
	for _, z in W.ZONES do
		local box = Kit.box(area, z.id, z.min, z.max, "Glow", false)
		box.Transparency = 1
		Kit.tag(box, "ZoneRegion", { ZoneId = z.id, Layer = z.layer })
	end
	return `{#area:GetChildren()} zone boxes`
end
