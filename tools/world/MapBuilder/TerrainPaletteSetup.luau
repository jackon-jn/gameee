--!strict
-- One-time Edit-mode setup, saved with the place: a muted dark high-fantasy terrain palette, dark cold water, and the
-- streaming radii for the 12,288 stud world. Terrain:SetMaterialColor tints a material everywhere (the best-practice
-- SetMaterialSlot is for local variation, which this pass does not need).
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("TerrainPaletteSetup")
-- Grass, Ground and Rock carry photo PBR maps (PbrMaps.luau); the tint multiplies the photo, so those
-- stay light or the ground turns to mud.
local TINTS: { [Enum.Material]: Color3 } = {
	[Enum.Material.Grass] = Color3.fromRGB(176, 190, 132),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(104, 116, 64), -- no photo map: darker so it matches the photo grass
	[Enum.Material.Rock] = Color3.fromRGB(150, 146, 140),
	[Enum.Material.Slate] = Color3.fromRGB(68, 66, 63),
	[Enum.Material.Basalt] = Color3.fromRGB(68, 66, 63),
	[Enum.Material.Ground] = Color3.fromRGB(176, 160, 134),
	[Enum.Material.Mud] = Color3.fromRGB(70, 60, 48),
	[Enum.Material.Sand] = Color3.fromRGB(168, 150, 110),
	[Enum.Material.Sandstone] = Color3.fromRGB(146, 120, 90),
	[Enum.Material.Limestone] = Color3.fromRGB(150, 140, 120),
	[Enum.Material.Pavement] = Color3.fromRGB(110, 104, 96),
	[Enum.Material.Cobblestone] = Color3.fromRGB(104, 98, 90),
	[Enum.Material.Asphalt] = Color3.fromRGB(60, 58, 56),
	[Enum.Material.Concrete] = Color3.fromRGB(110, 106, 100),
	[Enum.Material.Snow] = Color3.fromRGB(226, 230, 236),
	[Enum.Material.Glacier] = Color3.fromRGB(170, 196, 208),
	[Enum.Material.Ice] = Color3.fromRGB(150, 180, 196),
	[Enum.Material.Salt] = Color3.fromRGB(190, 184, 174),
	[Enum.Material.CrackedLava] = Color3.fromRGB(190, 70, 24),
}

return function(_: any): string
	local terrain = workspace.Terrain
	for material, color in TINTS do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterTransparency = 0.75
	terrain.WaterReflectance = 0.9
	terrain.WaterColor = Color3.fromRGB(28, 42, 48)
	workspace.StreamingMinRadius = 384
	workspace.StreamingTargetRadius = 1536
	local g, r = terrain:GetMaterialColor(Enum.Material.Grass), terrain:GetMaterialColor(Enum.Material.Rock)
	return `grass {g}, rock {r}, water {terrain.WaterColor} T{terrain.WaterTransparency} R{terrain.WaterReflectance}, streaming {workspace.StreamingMinRadius}/{workspace.StreamingTargetRadius} enabled {workspace.StreamingEnabled}`
end
