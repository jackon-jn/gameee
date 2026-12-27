--!strict
-- Five hidden foreshadowing anomalies deep in the old ruins: a sealed metallic rift with a torn, glowing "Unwritten Error"
-- page pinned to it. They are the only out-of-era things in the week-1 world. Each model's Slab part is tagged UnwrittenError
-- (attribute AnomalyId) for the MemoryBook; nothing else in the game reads them.
local SITES = {
	{ id = "RiftWestRuins", poi = "trapRuinsWest", off = Vector2.new(46, -52) },
	{ id = "RiftEastRuins", poi = "trapRuinsEast", off = Vector2.new(-44, 50) },
	{ id = "RiftTemple", poi = "templeRuins", off = Vector2.new(-120, -110) },
	{ id = "RiftCatacombs", poi = "catacombs", off = Vector2.new(10, 120) },
	{ id = "RiftSealCircle", poi = "sealCircleWest", off = Vector2.new(-60, 56) },
}

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Anomalies")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Anomalies")
	for _, site in SITES do
		local c = W.POI[site.poi] + site.off
		local y = (H.sample(c.X, c.Y))
		local yaw = CFrame.Angles(0, math.rad(37 * #site.id % 360), 0)
		local base = CFrame.new(c.X, y, c.Y) * yaw
		local m = Kit.model(folder, site.id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		Kit.part(
			m,
			"Slab",
			Vector3.new(9, 15, 1.4),
			base * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.rad(4)),
			"Iron",
			true
		)
		Kit.part(m, "Seal", Vector3.new(1.2, 13, 0.4), base * CFrame.new(0, 7, -0.9), "Glow", false).Color =
			Color3.fromRGB(110, 190, 255)
		Kit.part(m, "Seam", Vector3.new(8, 0.5, 0.4), base * CFrame.new(0, 9, -0.9), "Glow", false).Color =
			Color3.fromRGB(110, 190, 255)
		local page = Kit.part(
			m,
			"TornPage",
			Vector3.new(3, 4, 0.1),
			base * CFrame.new(2.6, 5.5, -1.3) * CFrame.Angles(0.15, 0.2, 0.35),
			"Glow",
			false
		)
		page.Color = Color3.fromRGB(240, 232, 200)
		Kit.light(page, Color3.fromRGB(140, 200, 255), 18, 1.2)
		m.PrimaryPart = m:FindFirstChild("Slab") :: BasePart
		Kit.tag(m.PrimaryPart, "UnwrittenError", { AnomalyId = site.id })
		Kit.flush(20)
	end
	return `{#SITES} anomalies`
end
