-- Read-only asset check for plants, rocks and small decoration. Changes nothing: paste into execute_luau (Edit) and read
-- the report. Set ROOT to one area to check only that. The rules, for anything new you import:
--   1. Leaves, grass and flowers: CanCollide, CanTouch and CanQuery off, so they cost no physics and never block a sword.
--   2. CollisionFidelity Box on small or non-solid meshes; Hull on rocks; Precise only where players walk on or inside.
--   3. RenderFidelity Automatic for far-seen meshes. Performance cut 9-24% of triangles here but added 26-47 draw calls
--      (measured 2026-12-23), so it is not a default.
--   4. CastShadow off under VisualDirection.SHADOW_MIN_SIZE studs.
--   5. Same mesh, same material, same texture for copies: they draw together.
--   6. Tag a leaf MeshPart WindSway and it sways (client WindSway); anchored parts only.
local CollectionService = game:GetService("CollectionService")
local ROOT = workspace
local SMALL = 4 -- VisualDirection.SHADOW_MIN_SIZE
local WALKABLE = 40 -- studs; a "grass" piece this wide is ground to walk on, not a plant
local LEAVES = { "leaf", "leaves", "grass", "fern", "flower", "bush", "canopy", "foliage", "petal" }

local counts, examples = {}, {}
local function flag(rule: string, part: BasePart)
	counts[rule] = (counts[rule] or 0) + 1
	examples[rule] = examples[rule] or part:GetFullName()
end

local meshes: { [string]: { [string]: boolean } } = {}
local checked = 0
for i, part in ROOT:GetDescendants() do
	if i % 20000 == 0 then
		task.wait()
	end
	if not part:IsA("BasePart") or part:IsA("Terrain") then
		continue
	end
	checked += 1
	local name = string.lower(part.Name)
	local leafy = false
	for _, word in LEAVES do
		leafy = leafy or string.find(name, word, 1, true) ~= nil
	end
	local size = math.max(part.Size.X, part.Size.Y, part.Size.Z)
	if leafy and part.CanCollide and size < WALKABLE and not string.find(name, "door", 1, true) then
		flag("leaf that collides", part)
	end
	if leafy and not part.CanCollide and part.CanTouch then
		flag("leaf with CanTouch on", part)
	end
	if size < SMALL and part.CastShadow and part.Transparency < 1 then
		flag("small part with a shadow", part)
	end
	if part:IsA("MeshPart") then
		if not part.CanCollide and part.CanQuery and part.CollisionFidelity ~= Enum.CollisionFidelity.Box then
			flag("non-solid mesh that rays still hit, without Box", part)
		end
		if part.CollisionFidelity == Enum.CollisionFidelity.PreciseConvexDecomposition and size < SMALL then
			flag("small mesh with Precise collision", part)
		end
		if part.RenderFidelity == Enum.RenderFidelity.Precise then
			flag("RenderFidelity Precise (no far detail levels)", part)
		end
		local looks = meshes[part.MeshId] or {}
		looks[`{part.Material.Name}|{part.MaterialVariant}|{part.TextureID}`] = true
		meshes[part.MeshId] = looks
	end
end
for _, part in CollectionService:GetTagged("WindSway") do
	if part:IsA("BasePart") and not part.Anchored then
		flag("WindSway part that is not anchored", part)
	end
end
for id, looks in meshes do
	local n = 0
	for _ in looks do
		n += 1
	end
	if n > 3 then
		counts["one mesh in more than 3 materials"] = (counts["one mesh in more than 3 materials"] or 0) + 1
		examples["one mesh in more than 3 materials"] = `{id} ({n})`
	end
end

local lines = { `checked {checked} parts under {ROOT:GetFullName()}` }
for rule, n in counts do
	table.insert(lines, `{n}  {rule}  e.g. {examples[rule]}`)
end
return table.concat(lines, "\n")
