--!strict
-- One-time Edit-mode setup, saved with the place: a muted high-fantasy terrain palette with lush meadow grass, clear blue-green water, and the
-- streaming radii for the 8,192 stud world. Terrain:SetMaterialColor tints a material everywhere (the best-practice
-- SetMaterialSlot is for local variation, which this pass does not need).
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("TerrainPaletteSetup")
-- Every material here except LeafyGrass carries a photo PBR map (PbrMaps.luau); the tint multiplies the photo, so the
-- tints stay light or the ground turns black (QA gate 2026-12-16: Noctis mud and Draconic basalt read as black).
local TINTS: { [Enum.Material]: Color3 } = {
	[Enum.Material.LeafyGrass] = Color3.fromRGB(116, 158, 62), -- no photo map: darker so it matches the photo grass
	[Enum.Material.Rock] = Color3.fromRGB(245, 240, 228), -- a painted grey cliff, nearly as drawn
	[Enum.Material.Slate] = Color3.fromRGB(128, 124, 122),
	[Enum.Material.Basalt] = Color3.fromRGB(122, 116, 110),
	[Enum.Material.Ground] = Color3.fromRGB(176, 160, 134),
	[Enum.Material.Mud] = Color3.fromRGB(150, 136, 140), -- Noctis plain: a cool violet-grey over the brown photo
	[Enum.Material.Sand] = Color3.fromRGB(168, 150, 110),
	[Enum.Material.Sandstone] = Color3.fromRGB(146, 120, 90),
	[Enum.Material.Limestone] = Color3.fromRGB(150, 140, 120),
	[Enum.Material.Pavement] = Color3.fromRGB(110, 104, 96),
	[Enum.Material.Cobblestone] = Color3.fromRGB(190, 178, 156), -- every road; 104, 98, 90 read as black (2026-12-28)
	[Enum.Material.Asphalt] = Color3.fromRGB(118, 112, 108),
	[Enum.Material.Concrete] = Color3.fromRGB(110, 106, 100),
	[Enum.Material.Snow] = Color3.fromRGB(226, 230, 236),
	[Enum.Material.Glacier] = Color3.fromRGB(170, 196, 208),
	[Enum.Material.Ice] = Color3.fromRGB(150, 180, 196),
	[Enum.Material.Salt] = Color3.fromRGB(190, 184, 174),
	[Enum.Material.CrackedLava] = Color3.fromRGB(190, 70, 24),
}

return function(Kit: any): string
	local terrain = workspace.Terrain
	terrain.GrassLength = 0.4 -- longer blades stand at the shoulders and hide the arrival view
	terrain:SetMaterialColor(Enum.Material.Grass, Kit.shared("VisualDirection").GRASS) -- as the server tints it at start
	for material, color in TINTS do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterTransparency = 0.75
	terrain.WaterReflectance = 0.9
	terrain.WaterColor = Color3.fromRGB(64, 164, 176) -- 28,42,48 read as a black hole in the day lake
	workspace.StreamingMinRadius = 256
	-- 2026-12-17: 2500 cost 18 ms of render CPU at the hub (Studio, 40k vs 13k parts streamed); haze hides the difference.
	-- 2026-12-20: 1200 for the Aevrathos overhaul (15.8k parts, 28-30 ms vs 27 ms at 1024, see MVP-SPEC).
	-- 2026-12-24: 600 for the phone budget (#148); SLIM copies and Persistent landmarks draw the rest.
	workspace.StreamingTargetRadius = 600
	workspace.StreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
	local g, r = terrain:GetMaterialColor(Enum.Material.Grass), terrain:GetMaterialColor(Enum.Material.Rock)
	return `grass {g}, rock {r}, water {terrain.WaterColor} T{terrain.WaterTransparency} R{terrain.WaterReflectance}, streaming {workspace.StreamingMinRadius}/{workspace.StreamingTargetRadius} {workspace.StreamOutBehavior.Name} enabled {workspace.StreamingEnabled}`
end
