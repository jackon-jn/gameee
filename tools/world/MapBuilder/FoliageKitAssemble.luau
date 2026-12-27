--!strict
-- Builds ServerStorage.FoliageKit from the raw GLB imports in ServerStorage.FoliageKitRaw (tools/blender_foliage_kit.py):
-- one Model per asset, pivot at the asset's base centre, trunk and canopy as separate MeshParts. Canopies are
-- tagged WindSway and never collide; trunks, rocks and ruins collide. Run in Edit through execute_luau:
--   return require(game.ServerStorage.WorldTools.MapBuilder.FoliageKitAssemble:Clone())(nil)
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")

-- Blender slot order: origin = ((i % 9) * 70, (i // 9) * 80); the GLB import maps Blender (x, y, z) to Roblox (-x, z, y).
local TREES =
	{ "GnarledOak_A", "GnarledOak_B", "WindsweptPine", "GoldenMaple_L", "GoldenMaple_M", "Deadwood", "CharredTrunk" }
local SMALL = {
	"FernBush",
	"GoldenTallGrass",
	"WildflowerPatch",
	"NightBloom",
	"SpiritLanternFlora",
	"MossyBoulderCluster",
	"BasaltBoulder",
	"FallenLog",
	"BrokenStoneWall",
	"VinePillar",
	"LanternPost",
	"RuinedViaduct",
}

type Look = { mat: Enum.Material, variant: string, color: Color3, solid: boolean, sway: boolean? }
local M = Enum.Material
local LOOKS: { [string]: Look } = {
	Bark = { mat = M.Wood, variant = "Aev_GnarledBark", color = Color3.fromRGB(88, 70, 58), solid = true },
	Charred = { mat = M.Wood, variant = "Aev_CharredWood", color = Color3.fromRGB(36, 32, 30), solid = true },
	MossyRock = { mat = M.Rock, variant = "Aev_MossyRock", color = Color3.fromRGB(112, 112, 98), solid = true },
	Stone = { mat = M.Limestone, variant = "Aev_CarvedStone", color = Color3.fromRGB(150, 142, 128), solid = true },
	Obsidian = { mat = M.Basalt, variant = "Aev_ObsidianCrimson", color = Color3.fromRGB(44, 30, 44), solid = true },
	Leaf = {
		mat = M.LeafyGrass,
		variant = "Aev_LeafCanopy",
		color = Color3.fromRGB(191, 197, 139), -- a light tint: the photo is dark (CapitalLooks LEAF_TONES)
		solid = false,
		sway = true,
	},
	GoldLeaf = {
		mat = M.LeafyGrass,
		variant = "Aev_GoldenLeaf",
		color = Color3.fromRGB(206, 150, 52),
		solid = false,
		sway = true,
	},
	Fern = { mat = M.LeafyGrass, variant = "Aev_LeafCanopy", color = Color3.fromRGB(161, 171, 113), solid = false },
	Grass = { mat = M.LeafyGrass, variant = "Aev_LeafCanopy", color = Color3.fromRGB(168, 150, 78), solid = false },
	Flower = { mat = M.SmoothPlastic, variant = "", color = Color3.fromRGB(200, 90, 130), solid = false },
	Crimson = { mat = M.SmoothPlastic, variant = "", color = Color3.fromRGB(170, 30, 60), solid = false },
	Violet = { mat = M.SmoothPlastic, variant = "", color = Color3.fromRGB(130, 60, 170), solid = false },
	Glow = {
		mat = M.Neon,
		variant = "",
		color = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.GlowConfig:Clone()).SPIRIT_FLORA,
		solid = false,
	},
}
-- lantern post cores burn warm (PBRMaterialRegistry.LOOKS.Firelight); the spirit flora keeps a dim teal glow
local FIRE = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.PBRMaterialRegistry:Clone()).LOOKS.Firelight
local FIRELIGHT: Look = { mat = M.Neon, variant = "", color = FIRE.color, solid = false }

return function(_: any): string
	local out = SS:FindFirstChild("FoliageKit") or Instance.new("Folder")
	out.Name = "FoliageKit"
	out.Parent = SS
	local raw = SS:WaitForChild("FoliageKitRaw")
	local built, missing = 0, {}
	local function run(file: string, names: { string }, rowLen: number)
		local src = raw:FindFirstChild(file)
		if not src then
			table.insert(missing, file)
			return
		end
		local models: { [string]: Model } = {}
		for _, p in src:GetDescendants() do
			if not p:IsA("MeshPart") then
				continue
			end
			local asset, suffix = string.match(p.Name, "^(.+)_([^_]+)$")
			local slot = asset and table.find(names, asset)
			local look = suffix and (if asset == "LanternPost" and suffix == "Glow" then FIRELIGHT else LOOKS[suffix])
			if not (asset and slot and look) then
				table.insert(missing, p.Name)
				continue
			end
			local model = models[asset]
			if not model then
				local old = out:FindFirstChild(asset)
				if old then
					old:Destroy()
				end
				local m = Instance.new("Model")
				m.Name = asset
				models[asset] = m
				model = m
			end
			local c = p:Clone()
			c.Name = suffix
			c.Anchored = true
			c.Material = look.mat
			c.MaterialVariant = look.variant
			c.Color = look.color
			c.CanCollide = look.solid
			c.CanQuery = look.solid
			c.CanTouch = false
			c.CastShadow = look.solid or look.sway == true
			if look.sway then
				CS:AddTag(c, "WindSway")
			end
			c.Parent = model
			built += 1
		end
		for asset, model in models do
			local i = (table.find(names, asset) :: number) - 1 + (if file == "FoliageKitSmall" then #TREES else 0)
			model.WorldPivot = CFrame.new(-(i % rowLen) * 70, 0, (i // rowLen) * 80)
			model.Parent = out
		end
	end
	run("FoliageKitTrees", TREES, 9)
	run("FoliageKitSmall", SMALL, 9)
	return `FoliageKit: {built} meshes, {#out:GetChildren()} models, unmatched: {table.concat(missing, ",")}`
end
