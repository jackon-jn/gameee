--!strict
-- Builds ServerStorage.LandmarkKit from the raw GLB imports in ServerStorage.LandmarkKitRaw (tools/blender_landmark_kit.py):
-- one Model per raw child (castle, tree, cinder, noctis), parts keep their <Piece>_<Look> name, pivot = the asset origin.
-- Run in Edit through execute_luau:  return require(game.ServerStorage.WorldTools.MapBuilder.LandmarkKitAssemble:Clone())(nil)
-- insert_asset drops and turns what it inserts: put a fresh GLB import back first with raw.<name>:PivotTo(CFrame.new())
-- (a GLB import's pivot is its Blender origin).
local SS = game:GetService("ServerStorage")

type Look = { mat: Enum.Material, variant: string, color: Color3, solid: boolean, precise: boolean?, alpha: number? }
local M = Enum.Material
local LOOKS: { [string]: Look } = {
	Ivory = {
		mat = M.Marble,
		variant = "Aev_WeatheredMarble",
		color = Color3.fromRGB(236, 228, 206),
		solid = true,
		precise = true,
	},
	Gold = { mat = M.Metal, variant = "Aev_TarnishedGold", color = Color3.fromRGB(214, 170, 70), solid = true },
	RoofSky = {
		mat = M.RoofShingles,
		variant = "Aev_SlateRoofTiles",
		color = Color3.fromRGB(70, 96, 150),
		solid = true,
	},
	Win = { mat = M.Neon, variant = "", color = Color3.fromRGB(255, 214, 140), solid = false },
	Iron = { mat = M.Metal, variant = "", color = Color3.fromRGB(60, 56, 56), solid = false },
	Cloth = { mat = M.Fabric, variant = "", color = Color3.fromRGB(150, 30, 40), solid = false },
	Bark = {
		mat = M.Wood,
		variant = "Aev_GnarledBark",
		color = Color3.fromRGB(88, 70, 58),
		solid = true,
		precise = true,
	},
	-- plain LeafyGrass: the Aev_GoldenLeaf texture reads rust-red like the Wilds trees, not gold
	GoldLeaf = { mat = M.LeafyGrass, variant = "", color = Color3.fromRGB(226, 168, 52), solid = false },
	Glow = { mat = M.Neon, variant = "", color = Color3.fromRGB(255, 220, 130), solid = false },
	Obsidian = {
		mat = M.Basalt,
		variant = "Aev_ObsidianCrimson",
		color = Color3.fromRGB(44, 30, 44),
		solid = true,
		precise = true,
	},
	Crimson = { mat = M.Glass, variant = "", color = Color3.fromRGB(190, 30, 60), solid = false },
	DarkStone = { mat = M.Slate, variant = "Aev_CarvedStone", color = Color3.fromRGB(58, 54, 60), solid = true },
	Basalt = { mat = M.Basalt, variant = "Aev_ObsidianCrimson", color = Color3.fromRGB(52, 46, 50), solid = true },
	Lava = { mat = M.Neon, variant = "", color = Color3.fromRGB(255, 96, 24), solid = false },
	Water = { mat = M.Glass, variant = "", color = Color3.fromRGB(150, 200, 220), solid = false, alpha = 0.55 },
	Foam = { mat = M.SmoothPlastic, variant = "", color = Color3.fromRGB(235, 244, 250), solid = false, alpha = 0.35 },
	Stone = { mat = M.Limestone, variant = "Aev_CarvedStone", color = Color3.fromRGB(150, 142, 128), solid = true },
	MossyRock = { mat = M.Rock, variant = "Aev_MossyRock", color = Color3.fromRGB(112, 112, 98), solid = true },
}
-- Per-piece collision: limbs are out of reach (no collision); the Cinderhold plinth ring and manor get precise
-- collision so the entrance gap and the courtyard stay open (Default fidelity would fill them); the tree trunk is an
-- open tube whose Precise and Default collision leave a walk-in gap at its foot, so it gets one solid convex Hull.
local NONSOLID: { [string]: boolean } = { Limbs = true, Bridge = true } -- WorldLandmarks adds the bridge's walk collision
local PRECISE: { [string]: boolean } = { Plinth = true, Manor = true }
local HULL: { [string]: boolean } = { Trunk = true }

return function(_: any): string
	local out = SS:FindFirstChild("LandmarkKit") or Instance.new("Folder")
	out.Name = "LandmarkKit"
	out.Parent = SS
	local raw = SS:WaitForChild("LandmarkKitRaw")
	local built, missing = 0, {}
	for _, src in raw:GetChildren() do
		local old = out:FindFirstChild(src.Name)
		if old then
			old:Destroy()
		end
		local model = Instance.new("Model")
		model.Name = src.Name
		model.Parent = out -- CollisionFidelity writes on parts outside the DataModel are ignored
		for _, p in src:GetDescendants() do
			if not p:IsA("MeshPart") then
				continue
			end
			local piece, suffix = string.match(p.Name, "^(.-)_([^_]+)$")
			local look = suffix and LOOKS[suffix]
			if not look then
				table.insert(missing, p.Name)
				continue
			end
			local solid = look.solid and not NONSOLID[piece :: string]
			local c = p:Clone()
			c.Parent = model
			c.Anchored = true
			c.Material = look.mat
			c.MaterialVariant = look.variant
			c.Color = look.color
			c.Transparency = look.alpha or 0
			c.CanCollide = solid
			c.CanQuery = solid
			c.CanTouch = false
			c.CastShadow = look.solid
			if not solid then
				c.CollisionFidelity = Enum.CollisionFidelity.Box
			elseif HULL[piece :: string] then
				c.CollisionFidelity = Enum.CollisionFidelity.Hull
			elseif look.precise or PRECISE[piece :: string] then
				c.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
			end
			built += 1
		end
		model.WorldPivot = CFrame.new()
	end
	return `LandmarkKit: {built} meshes, {#out:GetChildren()} models, unmatched: {table.concat(missing, ",")}`
end
