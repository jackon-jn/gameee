--!strict
-- The prompt on a player with a broken or sprained limb (docs/MVP-SPEC.md "Limb injuries", Helping). It is made on the
-- server, so the server sees when a hold began and refuses a trigger that came without the full hold. Each client words
-- it, and hides it on its own character and while it has nothing that helps.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(ReplicatedStorage.Shared.Limbs)

local began: { [Player]: { prompt: ProximityPrompt, at: number } } = {}
local onHelp: ((helper: Player, patient: Player) -> ())? = nil

local HelpPrompt = {}

local function build(patient: Player): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = Limbs.HELP_PROMPT
	prompt.ActionText = "Treat"
	prompt.ObjectText = patient.DisplayName
	prompt.HoldDuration = Limbs.TREAT_TIME
	prompt.MaxActivationDistance = Limbs.HELP_RANGE
	prompt.RequiresLineOfSight = false
	prompt.PromptButtonHoldBegan:Connect(function(helper)
		began[helper] = { prompt = prompt, at = os.clock() }
	end)
	prompt.PromptButtonHoldEnded:Connect(function(helper)
		-- deferred: it can arrive just before the Triggered of the same hold
		local hold = began[helper]
		task.delay(1, function()
			if began[helper] == hold then
				began[helper] = nil
			end
		end)
	end)
	prompt.Triggered:Connect(function(helper)
		local hold = began[helper]
		began[helper] = nil
		if
			onHelp
			and hold
			and hold.prompt == prompt
			and os.clock() - hold.at >= Limbs.TREAT_TIME - Limbs.HELP_SLACK
		then
			onHelp(helper, patient)
		end
	end)
	return prompt
end

-- Puts the prompt on a player's root while they need help.
function HelpPrompt.show(patient: Player, root: BasePart, needed: boolean)
	local prompt = root:FindFirstChild(Limbs.HELP_PROMPT)
	if needed and not prompt then
		build(patient).Parent = root
	elseif prompt and not needed then
		prompt:Destroy()
	end
end

function HelpPrompt.start(help: (helper: Player, patient: Player) -> ())
	onHelp = help
	Players.PlayerRemoving:Connect(function(player)
		began[player] = nil
	end)
end

return HelpPrompt
