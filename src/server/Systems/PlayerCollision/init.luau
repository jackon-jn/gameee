--!strict
-- Players walk through each other: character parts go into a collision group that does not collide with itself. Developer
-- characters are in Frontier's own group (it opens sealed regions), so that group is set to pass through players too.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local GROUP = "PlayerBody"
local DEV_GROUP = "DevCharacter" -- owned by Frontier, which may start later

local PlayerCollision = {}

local function setPart(part: Instance)
	if part:IsA("BasePart") and part.CollisionGroup == "Default" then
		part.CollisionGroup = GROUP
	end
end

local function onCharacter(char: Model)
	char.DescendantAdded:Connect(setPart)
	for _, part in char:GetDescendants() do
		setPart(part)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

function PlayerCollision.start()
	for _, group in { GROUP, DEV_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP, DEV_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(DEV_GROUP, DEV_GROUP, false)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return PlayerCollision
