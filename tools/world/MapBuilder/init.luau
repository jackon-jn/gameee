--!strict
-- Batch map builder (Edit mode only). Each child module (Hub*, World*) returns function(Kit, ...) that builds one
-- part of the map from HubLayout / WorldLayout into Workspace.Map.<Area>. Run one from execute_luau or the command bar:
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("HubCentre")
-- The clone dodges Studio's require cache, so the latest Rojo-synced source always runs.
return function(which: string, ...: any): any
	local mod = script:FindFirstChild(which)
	assert(mod and mod:IsA("ModuleScript"), `MapBuilder: no module {which}`)
	local Kit = (require :: any)(script:FindFirstChild("Kit"))
	local t0 = os.clock()
	local result = (require :: any)(mod)(Kit, ...)
	return `{which} built in {math.round(os.clock() - t0)} s: {result}`
end
