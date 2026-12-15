--!strict
-- A waystone at every WorldLayout.WAYSTONES site except the hub's own: marble base, rune obelisk, glow orb. The
-- obelisk is the tagged part (tag Waystone; attributes WaystoneId, Label, Landing, Layer) the Waystones system reads.
return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Waystones")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Waystones")
	local n = 0
	for _, site in W.WAYSTONES do
		if site.id ~= "Hub" then
			n += 1
			local x, z = site.at.X, site.at.Y
			local y = if site.layer == "Underground" then W.UNDER.starlightAbyss.floorY + 1.5 else (H.sample(x, z))
			local model = Kit.model(folder, site.id)
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			Kit.disc(model, "Base", site.at, y + 0.8, 11, 4, "Marble").Color = Color3.fromRGB(210, 206, 198)
			Kit.disc(model, "Step", site.at, y + 1.6, 7.5, 2, "WhiteStone")
			local stone = Kit.part(model, "Obelisk", Vector3.new(3.2, 11, 3.2), CFrame.new(x, y + 7.2, z), "Rune")
			local orb = Kit.ball(model, "Orb", Vector3.new(x, y + 14.2, z), 3, "Glow", false)
			orb.Color = Color3.fromRGB(150, 210, 255)
			Kit.light(orb, Color3.fromRGB(150, 210, 255), 40, 1.6)
			model.PrimaryPart = stone
			Kit.tag(stone, "Waystone", {
				WaystoneId = site.id,
				Label = site.label,
				Layer = site.layer,
				Landing = Vector3.new(x, y + 3.5, z + 14),
			})
		end
	end
	return `{n} waystones`
end
