--!strict
-- Keeps the tall buildings in the far view when the streaming radius is small (#148). A model beyond
-- StreamingTargetRadius is only drawn if it is Persistent or SLIM, and SLIM bakes a still copy, so a building that
-- holds one tagged, lit or moving part cannot be SLIM as a whole (roblox-agent-studio L-038).
--   A model with only plain parts becomes SLIM itself. In any other model the plain parts move into a child Model
--   "Slim"; the model keeps its name, and its tagged, lit and invisible parts stay where they are.
-- Safe to run again, and needed after a rebuild of one of FOLDERS. Undo: restore the place version saved before.
-- Run through Studio MCP execute_luau in Edit; returns one line per model.

local CS = game:GetService("CollectionService")

local MIN_HEIGHT = 24 -- studs; the haze and the trees hide anything lower at the radius
local FOLDERS = {
	"SpawnHub.CenterSpawn",
	"SpawnHub.Houses",
	"SpawnHub.WestDistrict",
	"SpawnHub.EastDistrict",
	"SpawnHub.BookTowerEntrance",
	"SpawnHub.Playground",
	"SpawnHub.Terraces",
	"SpawnHub.SpawnGrove.Ruins",
	"SpawnHub.SpawnFrame",
	"SpawnHub.CapitalStreet", -- the capital pilot (#173); skipped while it is not built
	"Ashford.Grey", -- the four race villages
	"Millbrook.Grey",
	"Pinehollow.Grey",
	"Riverbend.Grey",
	"OpenWorld.Coast",
	"OpenWorld.POIs",
	"OpenWorld.Portals",
	"OpenWorld.Sea",
	"OpenWorld.Deep",
}
-- what a plain part may hold; a light, emitter, prompt, sound, sign or joint keeps its part out
local LOOKS = { SurfaceAppearance = true, Texture = true, Decal = true, SpecialMesh = true, BlockMesh = true }

local function isPlain(d: Instance): boolean
	if #CS:GetTags(d) > 0 then
		return false
	end
	if d:IsA("BasePart") then
		if not d.Anchored or d.Transparency >= 0.9 or d:IsA("SpawnLocation") or d:IsA("Seat") then
			return false
		end
	elseif d:IsA("Model") then
		if
			d.LevelOfDetail == Enum.ModelLevelOfDetail.SLIM
			or d.ModelStreamingMode == Enum.ModelStreamingMode.Persistent
		then
			return false
		end
	elseif not d:IsA("Folder") and not LOOKS[d.ClassName] then
		return false
	end
	for _, child in d:GetChildren() do
		if not isPlain(child) then
			return false
		end
	end
	return true
end

-- the largest plain pieces under `root`: whole sub-models where they are plain, single parts elsewhere
local function plainPieces(root: Instance, out: { Instance })
	for _, child in root:GetChildren() do
		-- an earlier run's own holder is never a piece: a copy that lost its SLIM setting would move into itself
		if child.Name == "Slim" and child:IsA("Model") then
			continue
		end
		if isPlain(child) then
			if child:IsA("BasePart") or child:FindFirstChildWhichIsA("BasePart", true) then
				table.insert(out, child)
			end
		elseif child:IsA("Folder") or (child:IsA("Model") and #CS:GetTags(child) == 0) then
			plainPieces(child, out)
		end
	end
end

local function makeSlim(model: Model)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
end

local lines: { string } = {}

local function visit(model: Model)
	if
		model.LevelOfDetail == Enum.ModelLevelOfDetail.SLIM
		or model.ModelStreamingMode == Enum.ModelStreamingMode.Persistent
		or model:GetExtentsSize().Y < MIN_HEIGHT
	then
		return
	end
	-- the portals' pocket rooms: nobody sees them from outside
	if (model.Parent :: Instance).Name == "Portals" and model.Name:match("Hall$") then
		return
	end
	if #CS:GetTags(model) > 0 then
		table.insert(lines, `{model.Name}: left alone, the model is tagged`)
	elseif isPlain(model) then
		makeSlim(model)
		table.insert(lines, `{model.Name}: SLIM`)
	else
		local pieces: { Instance } = {}
		plainPieces(model, pieces)
		local slim = model:FindFirstChild("Slim") :: Model?
		if #pieces == 0 and not slim then
			return
		end
		if not slim then
			local new = Instance.new("Model")
			new.Name = "Slim"
			new.Parent = model
			slim = new
		end
		for _, piece in pieces do
			piece.Parent = slim
		end
		makeSlim(slim :: Model)
		-- the child streams as one piece now; an Atomic parent would tie the lit windows to it again
		if model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Default
		end
		table.insert(lines, `{model.Name}: {#pieces} pieces into Slim`)
	end
end

local function walk(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			visit(child)
		elseif child:IsA("Folder") then
			walk(child)
		end
	end
end

local map = (workspace :: any).Map
local function census(): (number, number)
	local parts, tags = 0, 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
		tags += #CS:GetTags(d)
	end
	return parts, tags
end

local parts, tags = census()
for _, path in FOLDERS do
	local at: Instance? = map
	for _, name in path:split(".") do
		at = at and at:FindFirstChild(name)
	end
	local area = map:FindFirstChild(path:split(".")[1])
	if not at then
		table.insert(lines, `{path}: MISSING`)
	elseif area:GetAttribute("Owner") ~= "jackon-jn" then
		table.insert(lines, `{path}: skipped, another owner`)
	elseif at:IsA("Model") then
		visit(at)
	else
		walk(at)
	end
end
local partsAfter, tagsAfter = census()
assert(parts == partsAfter and tags == tagsAfter, "a part or a tag was lost: do not save, undo")
return table.concat(lines, "\n")
