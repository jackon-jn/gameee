--!strict
-- The wielder left standing in the stopped second. Every blow of the combo keeps the pose of its stroke; in the summon
-- those five moments stand round the enemy, still in mid-blow, and when time moves on each of them finishes its stroke
-- straight through it.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Cut = require(script.Parent.Cut)
local Stage = require(script.Parent.Stage)

local Images = {}

local ICE = Color3.fromRGB(52, 88, 150)
local RIM = Color3.fromRGB(190, 246, 255)
local LUNGE = 0.11 -- seconds a moment takes through its enemy

type Limb = { part: BasePart, from: CFrame }
type Pose = { limbs: { Limb }, blade: CFrame }

local SEEN = 0.12 -- how clear the bodies are
local poses: { [Model]: { [number]: Pose } } = setmetatable({}, { __mode = "k" }) :: any

-- Keeps how `char` and its sword stand right now, as moment `step`.
function Images.keep(char: Model, handle: BasePart, step: number)
	local base = char.PrimaryPart
	if not base then
		return
	end
	local limbs: { Limb } = {}
	for _, thing in char:GetChildren() do
		local part = if thing:IsA("Accessory") then thing:FindFirstChild("Handle") else thing
		if part and part:IsA("BasePart") and part.Transparency < 0.9 then
			table.insert(limbs, { part = part, from = base.CFrame:ToObjectSpace(part.CFrame) })
		end
	end
	local mine = poses[char] or {}
	mine[step] = { limbs = limbs, blade = base.CFrame:ToObjectSpace(handle.CFrame) }
	poses[char] = mine
end

local function copy(part: BasePart): BasePart
	local new = part:Clone()
	for _, thing in new:GetChildren() do
		if thing:IsA("SpecialMesh") then
			thing.TextureId = ""
		elseif not thing:IsA("DataModelMesh") then
			thing:Destroy()
		end
	end
	if new:IsA("MeshPart") then
		new.TextureID = ""
	end
	new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch = true, false, false, false
	new.CastShadow, new.LocalTransparencyModifier = false, 0
	-- the wielder as it was, gone cold: its own colours still tell the arms from the legs
	new.Material, new.Color, new.Transparency = Enum.Material.SmoothPlastic, part.Color:Lerp(ICE, 0.62), SEEN
	return new
end

-- Moment `step` of `char` stands with its root at `frame` until `lands` seconds from now, then goes through `goal`.
function Images.stand(char: Model, step: number, frame: CFrame, lands: number, goal: Vector3)
	local mine = poses[char]
	local pose = mine and (mine[step] or select(2, next(mine)))
	if not pose then
		return
	end
	local model = Instance.new("Model")
	local parts: { Limb } = {}
	for _, limb in pose.limbs do
		if limb.part.Parent then
			local part = copy(limb.part)
			part.Parent = model
			table.insert(parts, { part = part, from = limb.from })
		end
	end
	local light = Instance.new("Highlight")
	light.OutlineColor = RIM
	light.FillTransparency, light.OutlineTransparency = 1, 0
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = model
	light.Parent = model
	model.Parent = Kit.folder()
	local blade = Stage.take("Echo")
	if blade then
		blade.part.Parent = model
	end
	local function place(at: CFrame)
		-- one that rushes past the camera would fill the view
		local clear = math.clamp(((at.Position - workspace.CurrentCamera.CFrame.Position).Magnitude - 7) / 4, 0, 1)
		light.Enabled = clear > 0.5
		for _, limb in parts do
			limb.part.CFrame = at * limb.from
			limb.part.Transparency = 1 - (1 - SEEN) * clear
		end
		if blade then
			blade.part.CFrame = Stage.at(blade, at * pose.blade, 1)
			blade.part.Transparency = 1 - Cut.clear(at * pose.blade, 1)
		end
	end
	place(frame)
	local way = (goal - frame.Position).Unit
	local far = (goal - frame.Position).Magnitude + 5
	local hot = false
	Stage.run(lands + LUNGE, function(t)
		if t < lands then
			place(frame)
			return
		end
		if not hot then
			hot = true
			light.FillColor, light.OutlineColor = Stage.LANDED, Color3.new(1, 1, 1)
			light.FillTransparency = 0.25
			Cut.puff(frame.Position - Vector3.yAxis * 2, 2, 0.9)
		end
		place(frame + way * far * ((t - lands) / LUNGE))
	end, function()
		if blade then
			Stage.give(blade)
		end
		model:Destroy()
		Cut.dashes(frame.Position + way * far, way * 40, 5, 40)
	end)
end

return Images
