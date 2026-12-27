--!strict
-- Headless spec for GlowConfig (`lune run test`).
local GlowConfig = require(script.Parent.GlowConfig)

local function lum(col: Color3): number
	return 0.2126 * col.R + 0.7152 * col.G + 0.0722 * col.B
end

local function sat(col: Color3): number
	local hi, lo = math.max(col.R, col.G, col.B), math.min(col.R, col.G, col.B)
	return if hi > 0 then (hi - lo) / hi else 0
end

return function()
	local G = GlowConfig
	assert(G.DAY_GLASS.material ~= "Neon", "day glass never glows")
	assert(lum(G.DAY_GLASS.color) < 0.25, "day glass is dark")
	local warm: { [string]: Color3 } =
		{ window = G.NIGHT_WINDOW, lamp = G.NIGHT_LAMP, flame = G.FLAME, gill = G.LANTERN_GILL }
	for name, col in warm do
		assert(col.R > col.G and col.G > col.B, `{name} glow is warm`)
		assert(lum(col) < lum(Color3.fromRGB(255, 196, 110)), `{name} is dimmer than the old pale yellow`)
	end
	local magic: { [string]: Color3 } = { flora = G.SPIRIT_FLORA, petal = G.FAIRY_PETAL, rift = G.RIFT_CRYSTAL }
	for name, col in magic do
		assert(lum(col) < 0.6 and sat(col) < 0.6, `{name} glow is dim and muted`)
	end
	local crowns = 0
	for name, col in G.CROWN_TONES do
		crowns += 1
		assert(string.match(name, "^WtCrown[A-E]$"), `crown name {name}`)
		local hue, saturation = col:ToHSV()
		assert(hue > 200 / 360 and hue < 335 / 360, `{name} is blossom: sky blue to pink, no gold`)
		assert(saturation <= 0.5, `{name} is a pastel`)
	end
	assert(crowns == 5, "five crowns")
	for name, col in G.CROWN_TONES do
		assert(lum(col) <= lum(G.CROWN_TONES.WtCrownD), `{name} is no lighter than the top crown`)
		assert(lum(col) >= lum(G.CROWN_TONES.WtCrownA), `{name} is no darker than the lowest`)
	end
	local beam = G.WAYSTONE_BEAM
	assert(beam.width > 0 and beam.width <= 5, "beam width")
	assert(beam.widthPerStud * 4000 <= 30, "and is still a thin shaft across the map")
	assert(beam.fadeTo < beam.fadeFrom, "it fades out toward the stone")
	assert(beam.farTransparency >= 0.5 and beam.farTransparency < 1, "beam stays faint but visible")
	assert(beam.color.R >= beam.color.B, "beam is warm, not sci-fi cyan")
	assert(G.FLAME_CORE.transparency > 0 and G.FLAME_CORE.transparency < 0.8, "flame core is seen but soft")
	assert(G.FLAME_CORE.maxSize >= 0.5 and G.FLAME_CORE.maxSize <= 3, "flame core fits in a bowl")
end
