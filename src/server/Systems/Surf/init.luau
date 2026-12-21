--!strict
-- Surfing, server half: accepts "Surf.Set" from a live character near sea level and mirrors it to the cosmetic Player
-- attribute "Surfing" that every client reads to draw the page board. Cleared on death, respawn and leave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local Surf = {}

local charConns: { [Player]: { RBXScriptConnection } } = {}

local function clear(player: Player)
	player:SetAttribute("Surfing", nil)
end

local function disconnect(player: Player)
	local conns = charConns[player]
	if conns then
		charConns[player] = nil
		for _, c in conns do
			c:Disconnect()
		end
	end
end

local function bindCharacter(player: Player, char: Model)
	disconnect(player)
	clear(player)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	charConns[player] = {
		hum.Died:Connect(function()
			clear(player)
		end),
	}
end

local function allowed(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	local y = root.Position.Y
	return y >= WorldLayout.SEA_Y - 8 and y <= WorldLayout.SEA_Y + 12
end

function Surf.start()
	Net.on("Surf.Set", {
		perSecond = 4, -- a toggle, not a stream: other clients rebuild a board on each change
		check = function(_, on)
			return type(on) == "boolean"
		end,
	}, function(player: Player, on: boolean)
		if not on then
			clear(player)
		elseif allowed(player) then
			player:SetAttribute("Surfing", true)
		end
	end)

	local function track(player: Player)
		player.CharacterAdded:Connect(function(char)
			bindCharacter(player, char)
		end)
		if player.Character then
			bindCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		disconnect(player)
		clear(player)
	end)
end

return Surf
