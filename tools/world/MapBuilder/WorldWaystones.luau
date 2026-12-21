--!strict
-- A waystone at every WorldLayout.WAYSTONES site except the hub's own: marble base, the hero rune obelisk, glow orb,
-- and a campfire at the Dawn Meadow camp. A hidden part in the obelisk is the tagged part (tag Waystone; attributes
-- WaystoneId, Label, Landing, Layer) the Waystones system reads. With an id (MapBuilder("WorldWaystones", "SouthShore"))
-- only that stone is (re)built, so stones later passes dressed or copied (vista_hook's Meadowgate) are kept.
local HK = require(script.Parent.HubHeroKit)
local P = require(script.Parent.HubParts)

return function(Kit: any, only: string?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local Sea = Kit.shared("SeaLayout") -- stones on the Southern Sea islands stand on its ground, not WorldHeight's
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = if only then nil else area:FindFirstChild("Waystones")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Waystones")
	local n = 0
	for _, site in W.WAYSTONES do
		local stale = if only == site.id then folder:FindFirstChild(site.id) else nil
		if stale then
			stale:Destroy()
		end
		if site.id ~= "Hub" and (only == nil or only == site.id) then
			n += 1
			local x, z = site.at.X, site.at.Y
			local y = if site.layer == "Underground"
				then W.UNDER.starlightAbyss.floorY + 1.5
				elseif Sea.inSea(x, z) then (Sea.groundAt(x, z))
				else (H.sample(x, z))
			local model = Kit.model(folder, site.id)
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			Kit.disc(model, "Base", site.at, y + 0.8, 11, 4, "Marble").Color = Color3.fromRGB(210, 206, 198)
			Kit.disc(model, "Step", site.at, y + 1.6, 7.5, 2, "WhiteStone")
			-- gold rune circle laid on the base: its stone face 0.03 above the marble, the gold rim proud of it
			HK.place("HubQueueCircleGold", model, CFrame.new(x, y + 0.43, z), Vector3.one * 0.72, "RuneCircle")
			HK.place("HubRuneObelisk", model, CFrame.new(x, y + 1.6, z), nil, "RuneObelisk") -- 18.4 tall, on the step
			local stone =
				Kit.part(model, "Obelisk", Vector3.new(3.2, 11, 3.2), CFrame.new(x, y + 7.2, z), "Rune", false)
			stone.Transparency = 1
			local orb = Kit.ball(model, "Orb", Vector3.new(x, y + 22.6, z), 3, "Glow", false)
			orb.Color = Color3.fromRGB(150, 210, 255)
			Kit.light(orb, Color3.fromRGB(150, 210, 255), 40, 1.6)
			model.PrimaryPart = stone
			Kit.tag(stone, "Waystone", {
				WaystoneId = site.id,
				Label = site.label,
				Layer = site.layer,
				Landing = Vector3.new(x, y + 3.5, z + 14),
			})
			if site.id == "DawnCamp" then
				local fx, fz = x + 16, z + 8
				local camp =
					HK.place("BiomeCampfire", model, CFrame.new(fx, H.sample(fx, fz) - 0.2, fz), nil, "Campfire")
				local embers = camp:FindFirstChild("Glow") :: BasePart
				P.fire(embers, 5)
				Kit.light(embers, Color3.fromRGB(255, 160, 70), 30, 1.4)
				Kit.tag(embers, "AmbientLoop", { Loop = "FireLoop", Range = 50 })
				-- a spirit stag grazing at the camp's edge, turned toward the fire
				local sx, sz = x - 22, z + 14
				HK.place(
					"CreatureSpiritStag",
					model,
					CFrame.new(sx, H.sample(sx, sz) - 0.2, sz) * CFrame.Angles(0, math.rad(-70), 0),
					nil,
					"SpiritStag"
				)
			end
		end
	end
	return `{n} waystones`
end
