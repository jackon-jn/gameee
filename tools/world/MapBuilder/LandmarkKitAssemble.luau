--!strict
-- Builds ServerStorage.LandmarkKit from the raw GLB imports in ServerStorage.LandmarkKitRaw (tools/blender_landmark_kit.py):
-- one Model per raw child (the castle and the six region landmarks), parts keep their <Piece>_<Look> name, pivot =
-- the asset origin.
-- Run in Edit through execute_luau:  return require(game.ServerStorage.WorldTools.MapBuilder.LandmarkKitAssemble:Clone())(nil)
-- insert_asset drops and turns what it inserts: put a fresh GLB import back first with raw.<name>:PivotTo(CFrame.new())
-- (a GLB import's pivot is its Blender origin).
local SS = game:GetService("ServerStorage")

-- Looks: the shared Aevrathos table (tools/world/aev_materials.luau) first, then the castle's own three.
local LOOKS: any = (require :: any)(SS.WorldTools.aev_materials:Clone())
local M = Enum.Material
local CASTLE = {
	Ivory = { material = M.Marble, variant = "Aev_WeatheredMarble", color = Color3.fromRGB(236, 228, 206) },
	RoofSky = { material = M.RoofShingles, variant = "Aev_SlateRoofTiles", color = Color3.fromRGB(70, 96, 150) },
	Win = { material = M.Neon, color = Color3.fromRGB(255, 214, 140) },
}
-- Looks nobody stands on or bumps into (no collision), looks that cast no shadow, and see-through looks.
local NONSOLID = {
	Win = true,
	Iron = true,
	Cloth = true,
	ClothBlue = true,
	Canvas = true,
	Glow = true,
	Lava = true,
	Water = true,
	Leaf = true,
	LeafDark = true,
	LeafGold = true,
}
local LIT = { Win = true, Glow = true, Lava = true, Water = true }
local ALPHA = { Water = 0.55 }
-- The tree trunk is an open tube whose Precise collision leaves a walk-in gap at its foot: one solid convex Hull.
local HULL = { Trunk = true, WtTrunk = true }
-- The abyss kit's own lift car and the headframe parts on the shaft axis: the real elevator (WorldWell) runs there.
local SKIP = { DeckAbyLift = true, AbyWellB = true, AbyWellC = true, ["AbyWell_Crystal"] = true }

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
			if not (piece and suffix) or SKIP[piece] or SKIP[p.Name] then
				continue
			end
			local look = LOOKS[suffix] or (CASTLE :: any)[suffix]
			if not look then
				table.insert(missing, p.Name)
				continue
			end
			-- walk decks always collide, precisely; limbs are out of reach
			local deck = string.sub(piece, 1, 4) == "Deck"
			local solid = deck or not (NONSOLID[suffix] or string.find(piece, "Limbs", 1, true))
			local c = p:Clone()
			c.Parent = model
			c.Anchored = true
			c.Material = look.material
			c.MaterialVariant = look.variant or ""
			c.Color = look.color
			c.Transparency = (ALPHA :: any)[suffix] or 0
			c.CanCollide = solid
			c.CanQuery = solid
			c.CanTouch = false
			c.CastShadow = not LIT[suffix]
			c.CollisionFidelity = if not solid
				then Enum.CollisionFidelity.Box
				elseif HULL[piece] then Enum.CollisionFidelity.Hull
				else Enum.CollisionFidelity.PreciseConvexDecomposition
			built += 1
		end
		model.WorldPivot = CFrame.new()
	end
	return `LandmarkKit: {built} meshes, {#out:GetChildren()} models, unmatched: {table.concat(missing, ",")}`
end
