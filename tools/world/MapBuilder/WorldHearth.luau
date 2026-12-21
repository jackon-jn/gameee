--!strict
-- Hearth pass (Ice Guy review, 2026-12-22), in every Map area we own:
--   1. every legacy Fire becomes a cel flame (MapBuilder/Hearth.flame at its Size); the Fire is removed
--   2. spawn-grove torches (a TorchFlicker light beside a "Flames" emitter on the stock fire_main texture) get the
--      same cel flame, keeping their embers
--   3. each pocket hall (an InteriorAnchor's model) gets its screen and sconce, and a cel flame on its two brazier
--      Flame balls, tinted by the brazier's own light (Noctis Crypt burns lavender)
--   4. campfires (BiomeCampfire, Campfire) get a cel flame on their Glow
--   5. every flame, torch, lantern and hall PointLight becomes a two-layer light (Hearth.fill); a lantern is a
--      NightGlow part with a warm (HubParts.WARM) light or a Lantern ball, so street posts, roadside stone lanterns
--      and house lamps all get the same falloff
-- Safe to run again: converted Fires are gone, halls with a HallScreen and lights with HearthBase are skipped.
-- Run in Edit after a MapBuilder rebuild: return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldHearth")
local CollectionService = game:GetService("CollectionService")

return function(_Kit: any): string
	local Hearth = (require :: any)(script.Parent.Hearth)
	local WARM = (require :: any)(script.Parent.HubParts).WARM:ToHex()
	local map: Instance = (workspace :: any).Map
	local areas: { Instance } = {}
	for _, area in map:GetChildren() do
		if area:GetAttribute("Owner") == "jackon-jn" then
			table.insert(areas, area)
		end
	end
	local function ours(inst: Instance): boolean
		for _, area in areas do
			if inst:IsDescendantOf(area) then
				return true
			end
		end
		return false
	end

	local fires, torches, halls, fills = 0, 0, 0, 0
	for _, area in areas do
		for _, d in area:GetDescendants() do
			if d:IsA("Fire") and d.Parent and d.Parent:IsA("BasePart") then
				Hearth.flame(d.Parent, d.Size)
				d:Destroy()
				fires += 1
			elseif d:IsA("Model") and (d.Name == "BiomeCampfire" or d.Name == "Campfire") then
				local glow = d:FindFirstChild("Glow")
				if glow and glow:IsA("BasePart") and not glow:FindFirstChild("Hearth") then
					Hearth.flame(glow, Hearth.CAMPFIRE)
					fires += 1
				end
			end
		end
	end

	for _, light in CollectionService:GetTagged("TorchFlicker") do
		local part = light.Parent
		local old = part and part:FindFirstChild("Flames")
		if part and part:IsA("BasePart") and old and old:IsA("ParticleEmitter") and ours(part) then
			if string.find(old.Texture, "fire_main", 1, true) then
				local size = old.Size.Keypoints[1].Value
				Hearth.flame(part, size * 2)
				old:Destroy()
				torches += 1
			end
		end
	end

	local hallModels: { [Instance]: boolean } = {}
	for _, anchor in CollectionService:GetTagged("InteriorAnchor") do
		local model = anchor.Parent
		if model and ours(model) then
			hallModels[model] = true
			local floor: BasePart? = nil
			for _, child in model:GetChildren() do
				if child.Name == "Floor" and child:IsA("BasePart") then
					floor = child
				end
			end
			if floor and Hearth.hall(model, floor) then
				halls += 1
			end
			for _, child in model:GetChildren() do
				if child.Name == "Flame" and child:IsA("BasePart") and not child:FindFirstChild("Hearth") then
					local glow = child:FindFirstChildOfClass("PointLight")
					Hearth.flame(child, Hearth.HALL.FLAME, glow and glow.Color)
				end
			end
		end
	end

	for _, area in areas do
		for _, d in area:GetDescendants() do
			if d:IsA("PointLight") and d.Name ~= "FillLight" then
				local host = d.Parent
				local part = if host and host:IsA("Attachment") then host.Parent else host
				local flame = part ~= nil and part:FindFirstChild("Hearth") ~= nil
				local lantern = part ~= nil
					and (
						part.Name == "Lantern"
						or (CollectionService:HasTag(part, "NightGlow") and d.Color:ToHex() == WARM)
					)
				local inHall = false
				for model in hallModels do
					if d:IsDescendantOf(model) then
						inHall = true
					end
				end
				if
					(flame or lantern or inHall or CollectionService:HasTag(d, "TorchFlicker"))
					and Hearth.fill(d :: PointLight)
				then
					fills += 1
				end
			end
		end
	end

	return `{fires} fires and campfires and {torches} torches to cel flame, {halls} halls dressed, {fills} two-layer lights`
end
