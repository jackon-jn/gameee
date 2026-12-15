--!strict
-- Sets every HiddenRune that floats more than 2 studs above the ground back down onto it (2026-12-15). Runes 2 and 3
-- stood on the old south overlook and descent path; archiving those left them in the air, out of the 8-stud prompt
-- range from any ground. Each rune keeps its x, z and rotation and sinks 0.5 into the surface below. Safe to run again.
local CS = game:GetService("CollectionService")

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = CS:GetTagged("HiddenRune")

local moved = {}
for _, rune in CS:GetTagged("HiddenRune") do
	assert(rune:IsA("BasePart"), "HiddenRune must be a BasePart")
	local bottom = rune.Position.Y - rune.Size.Y / 2
	local hit = workspace:Raycast(rune.Position, Vector3.new(0, -200, 0), params)
	if hit and bottom - hit.Position.Y > 2 then
		local drop = bottom - hit.Position.Y + 0.5
		rune.CFrame = rune.CFrame - Vector3.new(0, drop, 0)
		table.insert(
			moved,
			string.format("rune %s down %.1f onto %s", rune:GetAttribute("Index"), drop, hit.Instance.Name)
		)
	end
end
return if #moved > 0 then table.concat(moved, "\n") else "nothing floats"
