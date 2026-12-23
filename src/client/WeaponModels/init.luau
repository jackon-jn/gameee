--!strict
-- The drawn weapon models. Each `<id>` module here holds packed triangles (made by art/soulsword/export.py); this turns
-- them into MeshParts on this client, so nothing is uploaded. Where the experience does not allow the mesh API,
-- `load` returns nil and the caller keeps whatever model the Tool came with.
-- Model space: grip at the origin, blade along +Y, front +Z, studs.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local WeaponModels = {}

local MAX_KEPT = 4 -- built weapons kept in memory; ones still held by someone stay longer
local PER_STEP = 2500 -- triangles or points built before giving the frame back
local VERTEX = 12 -- bytes per point: position u16 x3, normal i8 x3, colour u8 x3

type Template = { pieces: { MeshPart }, meshes: { EditableMesh }, copies: { Instance }, used: number }

local built: { [string]: Template } = {}
local building: { [string]: boolean } = {}
local blocked = false
local unfinished: { EditableMesh } = {} -- made for a weapon that is not complete yet; freed if it fails

local function read(id: string): (Vector3?, Vector3?, string?)
	local module = script:FindFirstChild(id)
	if not (module and module:IsA("ModuleScript")) then
		return nil, nil, nil
	end
	local head = (require :: any)(module)
	local data = { head.data }
	for index = 2, head.parts do
		table.insert(data, (require :: any)(script:WaitForChild(`{id}_{index}`)).data)
	end
	return head.low, head.size, table.concat(data)
end

local function shape(bytes: buffer, low: Vector3, size: Vector3): (MeshPart, EditableMesh)
	local points, faces = buffer.readu16(bytes, 0), buffer.readu16(bytes, 2)
	local mesh = AssetService:CreateEditableMesh()
	table.insert(unfinished, mesh)
	local vertices: { number } = table.create(points)
	local normals: { number } = table.create(points)
	local colors: { number } = table.create(points)
	local at, foot = 4, math.huge
	for index = 1, points do
		local x, y, z = buffer.readu16(bytes, at), buffer.readu16(bytes, at + 2), buffer.readu16(bytes, at + 4)
		vertices[index] = mesh:AddVertex(low + Vector3.new(x, y, z) / 65535 * size)
		foot = math.min(foot, low.Y + y / 65535 * size.Y)
		normals[index] = mesh:AddNormal(
			Vector3.new(buffer.readi8(bytes, at + 6), buffer.readi8(bytes, at + 7), buffer.readi8(bytes, at + 8)).Unit
		)
		colors[index] = mesh:AddColor(
			Color3.fromRGB(buffer.readu8(bytes, at + 9), buffer.readu8(bytes, at + 10), buffer.readu8(bytes, at + 11)),
			1
		)
		at += VERTEX
		if index % PER_STEP == 0 then
			task.wait()
		end
	end
	for index = 1, faces do
		local a = buffer.readu16(bytes, at) + 1
		local b = buffer.readu16(bytes, at + 2) + 1
		local c = buffer.readu16(bytes, at + 4) + 1
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
		mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
		at += 6
		if index % PER_STEP == 0 then
			task.wait()
		end
	end
	-- a fixed-size copy costs the memory budget far less than the growable one
	local fixed = AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
	table.insert(unfinished, fixed)
	mesh:Destroy()
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(fixed),
		{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise } :: any
	)
	part:SetAttribute("Foot", foot) -- the mesh is drawn from the handle, not from its own middle
	return part, fixed
end

local function forget(id: string)
	for _, mesh in built[id].meshes do
		mesh:Destroy()
	end
	for _, piece in built[id].pieces do
		piece:Destroy()
	end
	built[id] = nil
end

-- Forgets the oldest weapon nobody holds once there are more than `most`; false when there was none to forget.
local function trim(newest: string, most: number): boolean
	local count, oldest = 0, nil :: string?
	for id, template in built do
		count += 1
		local held = false
		for index = #template.copies, 1, -1 do
			if template.copies[index]:IsDescendantOf(game) then
				held = true
			else
				table.remove(template.copies, index)
			end
		end
		if id ~= newest and not held and (not oldest or template.used < built[oldest].used) then
			oldest = id
		end
	end
	if count > most and oldest then
		forget(oldest)
		return true
	end
	return false
end

local function make(id: string): Template?
	local low, size, data = read(id)
	if not (low and size and data) then
		return nil
	end
	local template: Template = { pieces = {}, meshes = {}, copies = {}, used = os.clock() }
	for kind, text in string.gmatch(data, "(%a+):([^;]+)") do
		local part, mesh = shape(EncodingService:Base64Decode(buffer.fromstring(text :: string)), low, size)
		part.Name = kind
		part.Material = if kind == "metal" then Enum.Material.Metal else Enum.Material.Neon
		part.Reflectance = if kind == "metal" then 0.04 else 0
		-- Metal turns the baked blue steel too blue in daylight: a warm tint brings it back to grey.
		part.Color = if kind == "metal" then Color3.fromRGB(200, 180, 170) else Color3.new(1, 1, 1)
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		part.CastShadow = kind == "metal"
		table.insert(template.pieces, part)
		table.insert(template.meshes, mesh)
	end
	return template
end

-- make(), but a failure half way leaves no mesh behind (they would keep the memory full).
local function attempt(id: string): (boolean, any)
	table.clear(unfinished)
	local ok, result = pcall(make, id)
	if not ok then
		for _, mesh in unfinished do
			mesh:Destroy()
		end
	end
	table.clear(unfinished)
	return ok, result
end

-- Whether `id` can be shown right now without waiting.
function WeaponModels.ready(id: string): boolean
	return built[id] ~= nil
end

-- Builds a weapon once. Yields. False when there is no such model or the mesh API is not allowed here.
function WeaponModels.load(id: string): boolean
	while next(building) do -- one at a time, so two never fill the memory together
		task.wait()
	end
	if built[id] or blocked then
		return built[id] ~= nil
	end
	building[id] = true
	trim(id, MAX_KEPT - 1)
	local ok, result = attempt(id)
	while not ok and trim(id, 0) do
		task.wait() -- out of mesh memory: made room, try again
		ok, result = attempt(id)
	end
	building[id] = nil
	if not ok then
		blocked = string.find(tostring(result), "not accessible", 1, true) ~= nil
		warn(`[WeaponModels] {id}: {result}`)
		return false
	end
	if result then
		built[id] = result
	end
	return result ~= nil
end

-- A copy of a loaded weapon welded to `root` at `offset`, inside a Model named "Look" under `parent`.
function WeaponModels.attach(id: string, root: BasePart, offset: CFrame, parent: Instance): Model?
	local template = built[id]
	if not template then
		return nil
	end
	template.used = os.clock()
	local look = Instance.new("Model")
	look.Name = "Look"
	for _, piece in template.pieces do
		local copy = piece:Clone()
		copy.Anchored = false
		copy.CFrame = root.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = root, copy, offset
		weld.Parent = copy
		copy.Parent = look
	end
	look.Parent = parent
	table.insert(template.copies, look)
	return look
end

-- The same copy without joints, for a thing whose parts are moved one by one.
function WeaponModels.loose(id: string, parent: Instance): Model?
	local template = built[id]
	if not template then
		return nil
	end
	template.used = os.clock()
	local look = Instance.new("Model")
	look.Name = id
	for _, piece in template.pieces do
		local copy = piece:Clone()
		copy.Anchored, copy.CastShadow, copy.Transparency = true, false, 1
		copy.Parent = look
	end
	look.Parent = parent
	table.insert(template.copies, look)
	return look
end

return WeaponModels
