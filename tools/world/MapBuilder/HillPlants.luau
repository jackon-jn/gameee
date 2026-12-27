--!strict
-- The dark plants beside the arrival hill and the walking line take GoldenVale's matte leaf shade. Run after the
-- steps that plant OpenWorld and SpawnHub.
-- true under one of our own areas; a plant nobody owns is left alone
local function ours(d: Instance): boolean
	local up: Instance? = d
	while up do
		local owner = up:GetAttribute("Owner")
		if owner ~= nil then
			return owner == "jackon-jn"
		end
		up = up.Parent
	end
	return false
end

return function(_Kit: any): string
	local DARK = Color3.fromRGB(62, 108, 38)
	local SHADE = Color3.fromRGB(98, 130, 56) -- GoldenVale's LEAF_SHADE
	local NAMES = { LeafDark = true, Fern = true }
	local map = workspace:FindFirstChild("Map") :: Instance
	local count = 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and NAMES[d.Name] and d.Color:ToHex() == DARK:ToHex() and ours(d) then
			local at = d.Position
			local along = math.clamp(at.X, -985, -470) -- hill, gate, clock tower
			if (at.X - along) ^ 2 + at.Z ^ 2 < 150 ^ 2 then
				d.Material, d.MaterialVariant, d.Color = Enum.Material.SmoothPlastic, "", SHADE
				count += 1
			end
		end
	end
	return `{count} plants lightened`
end
