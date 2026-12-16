--!strict
-- Headless spec for ColorPaletteConfig (`lune run test`).
local ColorPaletteConfig = require(script.Parent.ColorPaletteConfig)

return function()
	local shares = ColorPaletteConfig.SHARES
	assert(shares.primary + shares.secondary + shares.accent == 100, "shares sum to 100")
	for _, group in { ColorPaletteConfig.PRIMARY, ColorPaletteConfig.SECONDARY, ColorPaletteConfig.ACCENT } do
		assert(next(group) ~= nil, "group is not empty")
		for name, entry in group do
			assert(typeof(entry.color) == "Color3", `{name} has a Color3`)
			assert(entry.material ~= nil, `{name} has a material`)
		end
	end
end
