--!strict
-- Keeps props on the ground when a terrain rebuild moves it (Edit mode, through MapBuilder):
--   WorldReground "mark" x0 z0 x1 z1  -- remember the ground under every prop whose pivot lies in the box
--   WorldReground "apply"             -- after the rebuild, in a later call (a raycast in the same call as a terrain
--                                       write still sees the old ground), move each marked prop by the change
-- A prop is a model up to SPAN studs across or a loose part in Workspace (not Terrain or the Camera); a wider model
-- (a foliage cluster) moves piece by piece, since the ground can change by different amounts across it. Folders that
-- their own builder rebuilds from the new terrain (SKIP) are left to it, and so are areas whose Owner is someone else.
-- "mark" leaves a prop that is already marked, so marking twice before "apply" keeps the first ground.
local ATTR = "RegroundFrom"
local OWNER = "jackon-jn"
local SPAN = 40
local SKIP = {
	Barriers = true, -- WorldBarriers: the edge and seal walls span fixed heights
	Coast = true, -- WorldCoast
	Sea = true, -- WorldSea "dress"
	Deep = true, -- WorldDeep
	GoldenVale = true, -- GoldenVale
}

return function(_Kit: any, mode: string, x0: number?, z0: number?, x1: number?, z1: number?): string
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function groundAt(p: Vector3): number?
		local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 300, p.Z), Vector3.new(0, -800, 0), params)
		return if hit then hit.Position.Y else nil
	end
	local function props(): { PVInstance }
		local list: { PVInstance } = {}
		local function visit(d: Instance)
			local owner = d:GetAttribute("Owner")
			if SKIP[d.Name] or (owner ~= nil and owner ~= OWNER) then
				return
			elseif d:IsA("BasePart") then
				table.insert(list, d)
				return
			elseif d:IsA("Model") then
				local _, size = d:GetBoundingBox()
				if math.max(size.X, size.Z) <= SPAN then
					table.insert(list, d)
					return
				end
			end
			for _, c in d:GetChildren() do
				visit(c)
			end
		end
		for _, top in workspace:GetChildren() do
			if top ~= workspace.Terrain and top ~= workspace.CurrentCamera then
				visit(top)
			end
		end
		return list
	end

	if mode == "mark" then
		assert(x0 and z0 and x1 and z1, "WorldReground: mark x0 z0 x1 z1")
		local marked = 0
		for _, prop in props() do
			local p = prop:GetPivot().Position
			if p.X >= x0 and p.X <= x1 and p.Z >= z0 and p.Z <= z1 and prop:GetAttribute(ATTR) == nil then
				local y = groundAt(p)
				if y then
					prop:SetAttribute(ATTR, y)
					marked += 1
				end
			end
		end
		return `marked {marked} props`
	end

	assert(mode == "apply", "WorldReground: mode mark x0 z0 x1 z1 | apply")
	local moved, kept = 0, 0
	for _, prop in props() do
		local from = prop:GetAttribute(ATTR)
		if typeof(from) == "number" then
			prop:SetAttribute(ATTR, nil)
			local y = groundAt(prop:GetPivot().Position)
			if y and math.abs(y - from) > 0.05 then
				prop:PivotTo(prop:GetPivot() + Vector3.new(0, y - from, 0))
				moved += 1
			else
				kept += 1
			end
		end
	end
	return `moved {moved} props, {kept} unchanged`
end
