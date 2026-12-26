--!strict
-- Long thin lines of wind streaming out of a part's front face: a fast sword surf and a blizzard both use them. The
-- picture is the built-in soft dot drawn out along its motion, so a line thins to nothing at both ends (the trail strip
-- does not: its picture runs to both edges, and a particle made of it is a bar with cut ends).
local DOT = "rbxasset://textures/glow.png"

return function(part: BasePart, color: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = DOT
	e.Rate = 0
	e.Enabled = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Lifetime = NumberRange.new(0.3, 0.5)
	e.Speed = NumberRange.new(70, 90)
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(2, 2)
	e.Size = NumberSequence.new(7) -- long
	e.Squash = NumberSequence.new(-0.97) -- and thin
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = 0.5
	e.LightInfluence = 1 -- lit by the sky: at night the lines are as dim as the rest
	e.Color = ColorSequence.new(color)
	e.Parent = part
	return e
end
