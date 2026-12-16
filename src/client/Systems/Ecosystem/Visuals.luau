--!strict
-- Builds the local look of one ecosystem creature: the Blender kit model (ReplicatedStorage.EcoKit.<Species>, made by
-- tools/world/MapBuilder/EcoKit.luau) when the place has it, else the part-built recipe in Ecosystem.LOOK.
-- The visual is never replicated: each client builds and moves its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Eco = require(ReplicatedStorage.Shared.Ecosystem)

export type Wing = { part: BasePart, attach: CFrame, local_: CFrame, side: number }
export type Look = { model: Model, parts: { BasePart }, tint: { BasePart }, wings: { Wing }, hover: boolean }

local Visuals = {}

local function prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

function Visuals.build(species: string): Look
	local model = Instance.new("Model")
	model.Name = species
	local parts, tint, wings = {}, {}, {}
	local kit = ReplicatedStorage:FindFirstChild("EcoKit")
	local template = kit and kit:FindFirstChild(species)
	if template and template:IsA("Model") then
		local clone = template:Clone()
		for _, d in clone:GetDescendants() do
			if d:IsA("BasePart") then
				prepare(d)
				if d.Transparency < 1 then -- the hidden Root stays hidden when a caught animal fades back in
					table.insert(parts, d)
				end
				if d.Name == "Lava" then -- a knight's glowing veins carry its faction colour
					table.insert(tint, d)
				end
			end
		end
		clone.Parent = model
		model.PrimaryPart = clone.PrimaryPart
		return { model = model, parts = parts, tint = tint, wings = wings, hover = false }
	end
	local first: BasePart? = nil
	local recipe: { Eco.Box } = Eco.LOOK[species] or {}
	for _, b in recipe do
		local part = Instance.new("Part")
		part.Size = b.size
		part.Color = b.color
		part.Material = if b.material then (Enum.Material :: any)[b.material] else Enum.Material.SmoothPlastic
		part.CastShadow = false
		prepare(part)
		local offset = CFrame.new(b.offset)
		part.CFrame = offset
		part:SetAttribute("Rel", offset)
		part.Parent = model
		first = first or part
		table.insert(parts, part)
		if b.faction then
			table.insert(tint, part)
		end
		if b.wing then
			local side: number = b.wing
			local attach = CFrame.new(side * 2, b.offset.Y, b.offset.Z)
			table.insert(
				wings,
				{ part = part :: BasePart, attach = attach, local_ = CFrame.new(side * 9, 0, 0), side = side }
			)
		end
	end
	model.PrimaryPart = first
	return { model = model, parts = parts, tint = tint, wings = wings, hover = Eco.LOOK_HOVER[species] == true }
end

-- Places the look at `base` (feet at its origin). Recipe parts move one by one; a kit model moves as a whole.
function Visuals.pose(look: Look, base: CFrame, flap: number)
	local model = look.model
	if #look.wings == 0 and model.PrimaryPart and model.PrimaryPart:GetAttribute("Rel") == nil then
		model:PivotTo(base)
		return
	end
	local wingAt: { [BasePart]: Wing } = {}
	for _, w in look.wings do
		wingAt[w.part] = w
	end
	for _, part in look.parts do
		local w = wingAt[part]
		if w then
			part.CFrame = base * w.attach * CFrame.Angles(0, 0, w.side * flap) * w.local_
		else
			part.CFrame = base * (part:GetAttribute("Rel") :: CFrame)
		end
	end
end

return Visuals
