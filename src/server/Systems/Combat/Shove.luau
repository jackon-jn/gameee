--!strict
-- Pushes a body along the floor for a moment, without throwing it up. A LinearVelocity replicates to the client that
-- owns a player's character, so this moves players too (setting AssemblyLinearVelocity on the server does not).
local Debris = game:GetService("Debris")

local TIME = 0.2 -- seconds

return function(root: BasePart, velocity: Vector3, seconds: number?)
	local attachment = Instance.new("Attachment")
	attachment.Name = "Shove"
	local force = Instance.new("LinearVelocity")
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis, force.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	force.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	force.ForceLimitsEnabled = false
	force.Attachment0 = attachment
	force.Parent = attachment
	attachment.Parent = root
	Debris:AddItem(attachment, seconds or TIME)
end
