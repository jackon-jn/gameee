--!strict
-- Checks the beam fog: clear at noon, never blinding, and no beams on the lowest tier.
local VisualDirection = require(script.Parent.VisualDirection)
local VolumetricConfig = require(script.Parent.VolumetricConfig)

return function()
	assert(string.match(VolumetricConfig.TEXTURE, "^rbxassetid://%d+$"), "fog texture is an asset id")
	assert(VolumetricConfig.hourly(12) == 0 and VolumetricConfig.hourly(16.5) == 0, "clear by day")
	assert(VolumetricConfig.hourly(6.5) > VolumetricConfig.hourly(1), "dawn is mistier than night")
	assert(math.abs(VolumetricConfig.hourly(0) - VolumetricConfig.hourly(24)) < 1e-6, "no jump at midnight")
	for name, thickness in VolumetricConfig.THICKNESS :: { [string]: number } do
		assert(thickness >= 0 and thickness <= 0.6, `{name} leaves the view readable in a fight`)
	end
	local one = VolumetricConfig.layer(0.5, 3)
	assert(math.abs((1 - one) ^ 3 - 0.5) < 1e-6, "rings stack to the asked thickness")
	assert(VolumetricConfig.layer(0.5, 0) == 0, "no rings, no fog")

	local last = 0
	for _, ring in VolumetricConfig.RINGS do
		assert(ring.radius > last and ring.radius >= 40, "nearest first, never on top of the player")
		last = ring.radius
	end
	for name, tier in VisualDirection.TIERS do
		assert(tier.fogRings >= 0 and tier.fogRings <= #VolumetricConfig.RINGS, `{name}.fogRings`)
	end
	assert(VisualDirection.TIERS.Performance.fogRings == 0, "no beam fog on Performance")
end
