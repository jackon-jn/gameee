--!strict
-- The jump action of the engine's own controls (Space, the gamepad's A, the touch jump button), or nil when the engine
-- has moved it. JumpRequest repeats while held, so it tells neither one press from two nor a button that is held down.
local StarterPlayer = game:GetService("StarterPlayer")

local function jumpAction(): InputAction?
	local at: Instance? = StarterPlayer
	for _, name in { "PlayerModule", "InputContexts", "CharacterContext", "JumpAction" } do
		at = at and at:WaitForChild(name, 10)
	end
	if at and at:IsA("InputAction") then
		return at
	end
	warn("JumpAction not found: no spin dash, and mounts rise only by leaping")
	return nil
end

return jumpAction
