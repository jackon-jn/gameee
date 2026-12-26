--!strict
-- What the capital's builders share (ArrivalGrey, UpperTown, TowerRead, CapitalTwins, CapitalLooks): a painted part,
-- the pointed roof and the count that they print at the end.
export type Finish = { look: string, tone: Color3 } -- a look of aev_materials and the paint over it

local CapitalParts = {}

function CapitalParts.paint(Kit: any, part: BasePart, finish: Finish): BasePart
	Kit.apply(part, finish.look)
	part.Color = finish.tone
	part:SetAttribute("PbrLook", nil) -- or the next matte_stone run would bring the old stone back
	part:SetAttribute("PbrOrig", nil)
	return part
end

-- Triangles are estimated by shape: Studio cannot count a primitive's.
local SHAPES: { [Enum.PartType]: number } = {
	[Enum.PartType.Ball] = 400,
	[Enum.PartType.Cylinder] = 96,
	[Enum.PartType.Wedge] = 8,
	[Enum.PartType.CornerWedge] = 6,
}
function CapitalParts.tally(roots: { Instance }): string
	local parts, triangles, lights = 0, 0, 0
	for _, root in roots do
		for _, d in root:GetDescendants() do
			if d:IsA("PointLight") then
				lights += 1
			elseif d:IsA("BasePart") and d.Transparency < 1 then
				parts += 1
				triangles += if d:IsA("WedgePart")
					then 8
					elseif d:IsA("CornerWedgePart") then 6
					elseif d:IsA("Part") then SHAPES[d.Shape] or 12
					else 0
			end
		end
	end
	return `parts {parts}, about {triangles} triangles, lights {lights}`
end

-- A pointed roof on the frame `eaves`: four corner wedges, whose peak is at their local +X/-Z corner.
function CapitalParts.spire(parent: Instance, name: string, eaves: CFrame, across: number, high: number): { BasePart }
	local quarters: { BasePart } = {}
	for quarter = 0, 3 do
		local part = Instance.new("CornerWedgePart")
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false -- roofs: nobody gets up there
		part.Size = Vector3.new(across / 2, high, across / 2)
		part.CFrame = eaves * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.new(-across / 4, high / 2, across / 4)
		part.Parent = parent
		table.insert(quarters, part)
	end
	return quarters
end

return CapitalParts
