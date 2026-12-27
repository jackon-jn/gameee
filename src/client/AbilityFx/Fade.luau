--!strict
-- Bodies with the attribute Hidden fade out: a friend or yourself stays a faint outline, an enemy nearly vanishes.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Fade = {}

local ALLY, ENEMY = 0.65, 0.96
local EVERY = 0.1
local STEP = 0.2 -- of the way each time, so it takes about half a second

local share: { [Model]: number } = {}
local bars: { [Humanoid]: Enum.HumanoidHealthDisplayType } = setmetatable({}, { __mode = "k" }) :: any -- as they were

-- Every body an ability can touch.
function Fade.each(act: (Model) -> ())
	for _, player in Players:GetPlayers() do
		if player.Character then
			act(player.Character)
		end
	end
	for _, tag in { "Enemy", "Summon", "Friend" } do
		for _, body in CollectionService:GetTagged(tag) do
			if body:IsA("Model") then
				act(body)
			end
		end
	end
end

local function paint(body: Model, amount: number)
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = amount
		elseif part:IsA("Humanoid") then
			local own = bars[part] or part.HealthDisplayType
			bars[part] = if amount > 0 then own else nil :: any
			part.HealthDisplayType = if amount > 0.8 then Enum.HumanoidHealthDisplayType.AlwaysOff else own
		end
	end
end

function Fade.start()
	local me = Players.LocalPlayer
	task.spawn(function()
		while true do
			task.wait(EVERY)
			Fade.each(function(body)
				if body:GetAttribute("Hidden") and not share[body] then
					share[body] = 0
				end
			end)
			for body, now in share do
				local goal = 0
				if not body.Parent then
					share[body] = nil
					continue
				end
				if body:GetAttribute("Hidden") then
					local side = me.Character and me.Character:GetAttribute("Side")
					local ally = body == me.Character
						or CollectionService:HasTag(body, "Friend")
						or (side ~= nil and side == body:GetAttribute("Side"))
					goal = if ally then ALLY else ENEMY
				end
				local new = if goal > now then math.min(now + STEP, goal) else math.max(now - STEP, goal)
				paint(body, new)
				share[body] = if new == 0 and goal == 0 then nil :: any else new
			end
		end
	end)
end

return Fade
