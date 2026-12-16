--!strict
-- Ecosystem creature kit (Edit-mode only): builds ServerStorage.EcoKit.<Species> Models for src/client/Systems/Ecosystem
-- from the uploaded Blender meshes. Stag, Warhorse, Knight and Drake come from ServerStorage.HubHeroKit (already
-- assembled in model space, feet on y 0, front -Z); the Wolf comes from ServerStorage.EcoRaw.CreatureWolf (a LoadAsset of
-- the uploaded GLB, turned 180 deg about Y because the importer leaves its front at +Z). Each Model is uniformly scaled so
-- its height is Ecosystem.SPECIES[id].height, anchored, non-colliding, with a hidden `Root` PrimaryPart at the feet.
-- Run: return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("EcoKit")
local SS = game:GetService("ServerStorage")

local FUR = { material = Enum.Material.Fabric, color = Color3.fromRGB(88, 90, 98) }
local EYES = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 184, 70) }

return function(Kit: any): string
	local Eco = Kit.shared("Ecosystem")
	local hero = SS:FindFirstChild("HubHeroKit")
	assert(hero, "EcoKit: ServerStorage.HubHeroKit is missing")
	local out = SS:FindFirstChild("EcoKit")
	if out then
		out:Destroy()
	end
	local kit = Instance.new("Folder")
	kit.Name = "EcoKit"

	-- every source part of a species, each as a fresh clone
	local function gather(species: string): { BasePart }
		local found: { BasePart } = {}
		local function take(container: Instance?)
			assert(container, `EcoKit: missing source for {species}`)
			for _, d in container:GetDescendants() do
				if d:IsA("MeshPart") then
					table.insert(found, d:Clone())
				end
			end
		end
		if species == "Stag" then
			take(hero:FindFirstChild("CreatureSpiritStag"))
		elseif species == "Warhorse" then
			take(hero:FindFirstChild("CreatureHorseA"))
		elseif species == "Wolf" then
			local raw = SS:FindFirstChild("EcoRaw")
			take(raw and raw:FindFirstChild("CreatureWolf"))
			local turn = CFrame.Angles(0, math.pi, 0)
			for _, p in found do
				p.CFrame = turn * p.CFrame
				local look = if p.Name:find("Glow") then EYES else FUR
				p.Material, p.Color = look.material, look.color
			end
		else
			local prefix = "Creature" .. species
			for _, child in hero:GetChildren() do
				if child.Name:sub(1, #prefix) == prefix then
					take(child)
				end
			end
		end
		assert(#found > 0, `EcoKit: no parts for {species}`)
		return found
	end

	local report = {}
	for _, species in { "Stag", "Warhorse", "Wolf", "Knight", "Drake" } do
		local parts = gather(species)
		local model = Instance.new("Model")
		model.Name = species
		for _, p in parts do
			p.Parent = model
		end
		local _, size = model:GetBoundingBox()
		local s = Eco.SPECIES[species].height / size.Y
		for _, p in parts do
			p.CFrame = CFrame.new(p.Position * s) * p.CFrame.Rotation
			p.Size *= s
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		end
		local root = Instance.new("Part")
		root.Name = "Root"
		root.Size = Vector3.one
		root.Transparency = 1
		root.Anchored, root.CanCollide, root.CanTouch, root.CanQuery, root.CastShadow = true, false, false, false, false
		root.CFrame = CFrame.identity
		root.Parent = model
		model.PrimaryPart = root
		model.Parent = kit
		local _, fit = model:GetBoundingBox()
		table.insert(report, string.format("%s %d parts x%.2f %s", species, #parts, s, tostring(fit)))
	end
	kit.Parent = SS
	return table.concat(report, "; ")
end
