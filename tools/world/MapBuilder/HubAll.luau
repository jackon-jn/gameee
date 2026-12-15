--!strict
-- Runs every Hub* builder in order (each clears and rebuilds its own SpawnHub folder). In Studio prefer running
-- them one at a time through MapBuilder so a long build never freezes the editor.
local ORDER = {
	"HubGround",
	"HubLamps",
	"HubCentre",
	"HubBookTower",
	"HubWest",
	"HubEast",
	"HubPlayground",
	"HubSecrets",
}

return function(Kit: any): string
	local out = {}
	for _, name in ORDER do
		local mod = script.Parent:FindFirstChild(name)
		assert(mod and mod:IsA("ModuleScript"), `HubAll: no module {name}`)
		table.insert(out, `{name}: {(require :: any)(mod)(Kit)}`)
	end
	return table.concat(out, "; ")
end
