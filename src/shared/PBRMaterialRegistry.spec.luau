--!strict
-- Headless spec for PBRMaterialRegistry (`lune run test`).
local PBRMaterialRegistry = require(script.Parent.PBRMaterialRegistry)

-- Base materials a MaterialVariant may sit on here: matte stone, plaster, wood, roof tiles and metal. Never Neon or Glass.
local BASES = {
	Slate = true,
	Cobblestone = true,
	Granite = true,
	Limestone = true,
	Metal = true,
	Pavement = true,
	Rock = true,
	Plaster = true,
	Wood = true,
	WoodPlanks = true,
	RoofShingles = true,
	ClayRoofTiles = true,
}

return function()
	for name, v in PBRMaterialRegistry.VARIANTS do
		assert(BASES[v.base], `{name} sits on a matte base material`)
		for _, id in { v.color, v.normal, v.roughness, v.metalness or 1 } do
			assert(type(id) == "number" and id > 0 and id % 1 == 0, `{name} map ids are asset ids`)
		end
		assert(v.studsPerTile >= 2 and v.studsPerTile <= 64, `{name} tiles at 2-64 studs`)
	end
	for name, look in PBRMaterialRegistry.LOOKS do
		assert(typeof(look.color) == "Color3", `{name} has a Color3`)
		if look.variant then
			local v = PBRMaterialRegistry.VARIANTS[look.variant]
			assert(v, `{name} names a variant in VARIANTS`)
			assert(v.base == look.material, `{name} material matches its variant's base`)
		end
		if look.material == "Neon" then
			assert(PBRMaterialRegistry.EMISSIVE[name], `{name} glows but is not listed in EMISSIVE`)
			assert(look.color.R > look.color.G and look.color.G > look.color.B, `{name} glows warm, not cyan`)
		end
		local c = look.color
		local sat = math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B)
		assert(PBRMaterialRegistry.EMISSIVE[name] or sat < 0.4, `{name} stays muted`)
	end
	for part, lookName in PBRMaterialRegistry.RUNE_PARTS do
		assert(PBRMaterialRegistry.LOOKS[lookName], `{part} maps to a look`)
		assert(not PBRMaterialRegistry.EMISSIVE[lookName], `{part} does not glow`)
	end
	assert(PBRMaterialRegistry.LOOKS[PBRMaterialRegistry.RUNE_DEFAULT], "RUNE_DEFAULT is a look")
	for material, stone in PBRMaterialRegistry.PLAIN_STONE do
		local v = PBRMaterialRegistry.VARIANTS[stone.variant]
		assert(not v or v.base == material, `{stone.variant} does not show on {material}`)
		assert(stone.lift >= 1, `{material} never gets darker`)
	end
	assert(PBRMaterialRegistry.KERB_INLAY_WIDTH > 0 and PBRMaterialRegistry.KERB_INLAY_WIDTH < 1, "inlay stays thin")
end
