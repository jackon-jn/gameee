--!strict
-- Sanctuary Village lift (Edit mode only). The hub was built flat on ground Y 0; this moves it onto
-- HubLayout.groundY. Rigid sections move as one piece by the ground height at an anchor. Elsewhere, each building,
-- yard or model moves by the ground height under its own centre, and loose parts that touch each other move
-- together. A section that is done gets the attribute SanctuaryLift, so the pass is safe to run again.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("VillageLift")
return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local hub = Kit.area("SpawnHub", "jackon-jn")

	-- Rigid sections and the ground point they were built against.
	local RIGID: { [string]: Vector2 } = {
		CenterSpawn = Vector2.zero,
		BookTowerEntrance = Vector2.new(0, -147), -- the forecourt; the tower interior is relative to it
	}
	local RIGID_OWN_CENTRE = { WorldMapKiosk = true }
	-- built at their final heights on the terrain (HubGround, HubLamps, HubTerraces, UpperTown): never lifted
	local ON_GROUND = { Streets = true, Terraces = true, CapitalStreet = true, UpperTown = true }

	local function partsOf(inst: Instance): { BasePart }
		local list = {}
		if inst:IsA("BasePart") then
			table.insert(list, inst)
		end
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(list, d)
			end
		end
		return list
	end

	local function centreOf(list: { BasePart }): Vector2
		local minV, maxV = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, p in list do
			local h = p.Size / 2
			minV = minV:Min(p.Position - h)
			maxV = maxV:Max(p.Position + h)
		end
		local c = (minV + maxV) / 2
		return Vector2.new(c.X, c.Z)
	end

	local function shift(list: { BasePart }, dy: number)
		local offset = CFrame.new(0, dy, 0)
		for _, p in list do
			p.CFrame = offset * p.CFrame
		end
	end

	-- Union-find over loose parts whose boxes touch (0.5 stud margin), so a lamp or a pier moves as one piece.
	local function clusters(list: { BasePart }): { { BasePart } }
		local parent = {}
		for i = 1, #list do
			parent[i] = i
		end
		local function find(i: number): number
			while parent[i] ~= i do
				parent[i] = parent[parent[i]]
				i = parent[i]
			end
			return i
		end
		-- bounding spheres: generous for long thin parts, which only merges a few extra neighbours
		local pos: { Vector3 }, rad: { number } = {}, {}
		for i, p in list do
			pos[i] = p.Position
			rad[i] = p.Size.Magnitude / 2 + 0.5
		end
		for i = 1, #list do
			for j = i + 1, #list do
				if (pos[i] - pos[j]).Magnitude <= rad[i] + rad[j] then
					parent[find(i)] = find(j)
				end
			end
		end
		local groups: { [number]: { BasePart } } = {}
		for i, p in list do
			local root = find(i)
			groups[root] = groups[root] or {}
			table.insert(groups[root], p)
		end
		local out = {}
		for _, g in groups do
			table.insert(out, g)
		end
		return out
	end

	local moved, skipped = 0, {}
	for _, section in hub:GetChildren() do
		if section:GetAttribute("SanctuaryLift") or ON_GROUND[section.Name] then
			table.insert(skipped, section.Name)
			continue
		end
		local anchor = RIGID[section.Name]
		if anchor or RIGID_OWN_CENTRE[section.Name] then
			local list = partsOf(section)
			local at = anchor or centreOf(list)
			shift(list, HL.groundY(at.X, at.Y))
			moved += 1
		else
			local loose = {}
			for _, child in section:GetChildren() do
				if child:IsA("BasePart") then
					table.insert(loose, child)
				elseif child.Name == "Lamps" and child:IsA("Folder") then
					-- the lamp folder holds loose posts and lanterns: cluster them like loose parts
					for _, p in partsOf(child) do
						table.insert(loose, p)
					end
				else
					local list = partsOf(child)
					if #list > 0 then
						local at = centreOf(list)
						shift(list, HL.groundY(at.X, at.Y))
						moved += 1
					end
				end
			end
			for _, group in clusters(loose) do
				local at = centreOf(group)
				shift(group, HL.groundY(at.X, at.Y))
				moved += 1
			end
		end
		section:SetAttribute("SanctuaryLift", true)
	end
	return `lifted {moved} groups; already done: {table.concat(skipped, ", ")}`
end
