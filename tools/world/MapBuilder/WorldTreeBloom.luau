--!strict
-- The World Tree in blossom (Edit mode, saved with the place): its crowns take GlowConfig.CROWN_TONES (sky blue below,
-- lavender, pink on top) near and far, its hidden greybox lobes and its drifting motes lose their gold, and curtains of
-- blossom strands hang under each crown. Run it after SurfaceArt, which still sets the old gold glow.
--   MapBuilder("WorldTreeBloom")   MapBuilder("WorldTreeBloom", "revert")
-- A second run builds the same strands again and adds nothing. What it recoloured is marked, so it can be undone. The
-- strands hang outside the tree's "Impostor" folder: Ambience/Skyline draws every part in there as the far copy.
local V3 = Vector3.new
local MARK = "WorldTreeBloom_"
local STRANDS = "BlossomStrands"
local ARRIVAL = Vector2.new(-1025, -12) -- the hill new players look from: each crown's first cluster faces it
local LOBES = { A = "Lobe1", B = "Lobe2", C = "Lobe3", D = "Lobe4", E = "Lobe5", F = "Lobe6" }
local TURNS: { [string]: { number } } = { -- where a crown's clusters hang, in degrees from the side of the arrival hill
	A = { 0, 110, -110 },
	B = { 0, 110, -110 },
	C = { 0, 110, -110 },
	D = { 0, 110, -110 },
	E = { 55, -55 },
	F = { 55, -55 },
}
local REACH = { 0.75, 1, 0.85 } -- the three strands of a cluster: how long each is
local WIDTHS = { 1, 0.72, 0.45 } -- a strand's blocks from the top, as shares of its top width; the fourth is the tip
local TIP = 12
local SPREAD = 60 -- studs between the strands of a cluster
local OVERLAP = 6

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert", "WorldTreeBloom: no mode | revert")
	local area = (workspace :: any).Map.OpenWorld
	assert(area:GetAttribute("Owner") == "jackon-jn", "WorldTreeBloom: the area belongs to someone else")
	local tree = area.LandmarkGreybox.WorldTreeGreybox
	local built = tree:FindFirstChild(STRANDS)
	if built then
		built:Destroy()
	end
	if mode == "revert" then
		local undone = 0
		for _, d in tree:GetDescendants() do
			for key, old in d:GetAttributes() do
				local name = string.match(key, `^{MARK}(%w+)$`)
				if name then
					if name == "GlowColor" then
						d:SetAttribute(name, old)
					else
						(d :: any)[name] = old
					end
					d:SetAttribute(key, nil)
					undone += 1
				end
			end
		end
		return `{undone} colours back, strands removed`
	end

	local tones: { [string]: Color3 } = Kit.shared("GlowConfig").CROWN_TONES
	local top = tones.WtCrownB:Lerp(tones.WtCrownD, 0.5) -- crown F, as landmark_dress gives it
	local function paint(d: any, color: any)
		if d:GetAttribute(`{MARK}Color`) == nil then
			d:SetAttribute(`{MARK}Color`, d.Color)
		end
		d.Color = color
	end

	local Site = (require :: any)(script.Parent.SiteTools)(Kit)
	local strand = Site.mesh("Env_BlossomStrand") -- one mesh a strand, in place of its four blocks
	local function dress(part: BasePart, color: Color3)
		part.Color = color
		part.CastShadow = false
		part:SetAttribute("GlowColor", color)
		part:SetAttribute("FarGlowAt", 400) -- as the crowns (landmark_dress, FarRead)
		part:AddTag("FarGlow")
	end
	local folder = Instance.new("Folder")
	folder.Name = STRANDS
	folder.Parent = tree
	local rng = Random.new(20261228)
	local crowns, missing = 0, {}
	for letter, lobeName in LOBES do
		local tone = tones[`WtCrown{letter}`] or top
		local kit = tree.Kit:FindFirstChild(`LmTreeCrown{letter}`)
		local leaves = kit and kit:FindFirstChild("LeafGold")
		local biggest: BasePart?, half = nil, Vector3.zero -- the lobe's largest clump and its half axes
		for _, clump in tree.Impostor[lobeName]:GetDescendants() do
			if clump:IsA("BasePart") and (clump.Name == "LobeClump" or clump.Name == "LobeGlow") then
				paint(clump, tone)
				local mesh = clump:FindFirstChildOfClass("SpecialMesh")
				local size = if mesh then clump.Size * mesh.Scale / 2 else clump.Size / 2
				if clump.Name == "LobeClump" and size.X > half.X then
					biggest, half = clump, size
				end
			end
		end
		if not leaves or not biggest then
			table.insert(missing, letter)
			continue
		end
		crowns += 1
		if leaves:GetAttribute(`{MARK}GlowColor`) == nil then
			leaves:SetAttribute(`{MARK}GlowColor`, leaves:GetAttribute("GlowColor"))
		end
		leaves:SetAttribute("GlowColor", tone)
		paint(leaves, tone)

		-- the kit's crown is 0.8 of the greybox lobe across; the strands start inside its ragged lower edge
		local cf, a, b = biggest.CFrame, half.X * 0.8, half.Z * 0.8
		local toHill = cf:VectorToObjectSpace(V3(ARRIVAL.X - cf.X, 0, ARRIVAL.Y - cf.Z))
		for _, turn in TURNS[letter] do
			local angle = math.atan2(toHill.Z, toHill.X) + math.rad(turn)
			local rim = V3(math.cos(angle) * a, 0, math.sin(angle) * b) * 0.85
			local along = V3(-math.sin(angle) * a, 0, math.cos(angle) * b).Unit
			for i, reach in REACH do
				local hang = cf * (rim + along * (i - 2) * SPREAD) - V3(0, half.Y * 0.3, 0)
				local out = cf:VectorToWorldSpace(rim) * V3(1, 0, 1)
				local joint = CFrame.lookAt(hang, hang + out) * CFrame.Angles(rng:NextNumber(0, 0.08), 0, 0)
				local width = rng:NextNumber(45, 70)
				local first, total = joint, OVERLAP
				for k = 1, 4 do
					local long = math.max(60, rng:NextNumber(80, 110) * reach)
					local wide = if k == 4 then TIP else width * WIDTHS[k]
					total += long - OVERLAP
					if not strand then
						local cframe = joint * CFrame.new(0, -long / 2, 0)
						local size = V3(wide, long, wide * 0.35)
						local block = Kit.part(folder, "BlossomStrand", size, cframe, "HRoof", false)
						-- not LeafyGrass: PbrMaps lays the dark terrain photo over it
						block.Material, block.MaterialVariant = Enum.Material.SmoothPlastic, ""
						dress(block, tone:Lerp(Color3.new(), 0.24 - 0.05 * k)) -- lighter towards the tip, out of the crown's shade
					end
					joint *= CFrame.new(0, OVERLAP - long, 0) * CFrame.Angles(
						rng:NextNumber(-0.07, 0.04),
						rng:NextNumber(-0.3, 0.3),
						rng:NextNumber(-0.06, 0.06)
					)
				end
				if strand then
					local s = V3(width / strand.X, total / strand.Y, width * 0.4 / strand.Z)
					local cframe = first * CFrame.new(0, -total, 0)
					Site.place(folder, "Env_BlossomStrand", cframe, s, function(part)
						dress(part, tone:Lerp(Color3.new(), 0.1))
					end)
				end
			end
		end
	end
	local motes = 0
	for _, anchor in tree:GetChildren() do
		local emitter = if anchor.Name == "Motes" then anchor:FindFirstChildOfClass("ParticleEmitter") else nil
		if emitter then
			paint(emitter, ColorSequence.new(tones.WtCrownD))
			motes += 1
		end
	end
	local lost = if #missing > 0 then `; NO crown {table.concat(missing, ", ")} on the map` else ""
	return `{crowns} crowns in blossom, {motes} mote clouds; strands: {Kit.tally(folder)}{lost}`
end
