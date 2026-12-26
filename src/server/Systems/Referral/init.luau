--!strict
-- Invite rewards (docs/MVP-SPEC.md, Referral): a brand-new player who joined from a friend's invite gets gold once, and
-- the friend gets the same, for up to ReferralConfig.CAP new players, whether online here, elsewhere or offline (a save
-- message). In one server the new player starts beside the friend.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.ReferralConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Frontier = require(script.Parent.Frontier)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)

-- by: who invited this player (0: nobody); credited: UserIds (as strings) of the new players this one was paid for, so a
-- message delivered twice pays once.
PlayerData.register("Referral", { by = 0, credited = {} })

Net.declare("Referral.Paid")

local INTRO_WAIT = 300 -- seconds; a new player still on the title screen after this starts at the hub as usual
local GROUND_PROBE = 8 -- studs below the friend's root that must hit the map

local Referral = {}

-- Pays the inviter once for the new player `invitee`; false while their save is not loaded here (the message waits).
local function credit(inviter: Player, invitee: number): boolean
	local data = PlayerData.get(inviter)
	if not data then
		return false
	end
	local paid = data.Referral.credited
	if not Config.paysInviter(paid, invitee) then
		return true -- already paid for this player, or capped
	end
	if not Inventory.addGold(inviter, Config.GOLD) then
		return false -- wallet full: the message stays for a later session
	end
	paid[tostring(invitee)] = true
	Net.fire("Referral.Paid", inviter, "Inviter", Config.GOLD)
	return true
end

PlayerData.onMessage("Referral", function(player, message)
	if type(message.from) ~= "number" then
		return true -- malformed: drop it
	end
	return credit(player, message.from)
end)

-- Once the new player's title screen and cinematic are over (Funnel sets IntroDone), moves their character beside the
-- inviter: only on the open map (not an island), and not past a barrier they have not opened.
local function startBeside(player: Player, inviter: Player)
	local deadline = os.clock() + INTRO_WAIT
	while not player:GetAttribute("IntroDone") do
		if player.Parent ~= Players or os.clock() > deadline then
			return
		end
		task.wait(1)
	end
	if inviter.Parent ~= Players then
		return
	end
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local theirs = inviter.Character and inviter.Character:FindFirstChild("HumanoidRootPart")
	if not root or not theirs or not theirs:IsA("BasePart") or player.Character ~= character then
		return
	end
	-- The friend must stand on the open map: an island sits outside Map, and mid-jump, gliding or in deep water finds nothing below.
	local map = workspace:FindFirstChild("Map")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if map then { workspace.Terrain, map } else { workspace.Terrain }
	params.RespectCanCollide = true -- ground is what holds a body: not a bush over a bridge's edge, not the river below it
	params.IgnoreWater = true
	local down = Vector3.new(0, -GROUND_PROBE, 0)
	if not workspace:Raycast(theirs.Position, down, params) then
		return
	end
	local spot = theirs.CFrame * CFrame.new(Config.NEAR, 0, 0)
	-- a wall in between, no ground there (a bridge's edge) or a sealed region: stand where the friend stands
	if
		workspace:Raycast(theirs.Position, spot.Position - theirs.Position, params)
		or not workspace:Raycast(spot.Position, down, params)
		or not Frontier.allows(player, spot.Position)
	then
		spot = theirs.CFrame
	end
	if Frontier.allows(player, spot.Position) then
		pcall(player.RequestStreamAroundAsync, player, spot.Position, 5)
		if player.Character == character then
			character:PivotTo(spot) -- first: clearing the attribute ends the arrival shot behind the body where it stands
			player:SetAttribute("FirstArrival", nil) -- they are with their friend now: a death does not return them to the hill
		end
	end
end

local function onLoaded(player: Player, data: { [string]: any })
	local saved = data.Referral
	local inviterId = Config.inviterOf(player:GetJoinData(), player.UserId)
	if not Config.paysInvitee(inviterId, PlayerData.isFirstSession(player), saved.by) then
		return
	end
	local id = inviterId :: number
	if not Inventory.addGold(player, Config.GOLD) then
		return
	end
	saved.by = id -- in the same save as the gold, so a crash can never pay twice
	Net.fire("Referral.Paid", player, "Invited", Config.GOLD)
	local inviter = Players:GetPlayerByUserId(id)
	if inviter and credit(inviter, player.UserId) then
		task.spawn(startBeside, player, inviter)
	elseif not PlayerData.message(id, { kind = "Referral", from = player.UserId }) then
		warn(`[Referral] inviter {id} not credited for {player.UserId}`)
	end
end

function Referral.start()
	PlayerData.onLoaded(onLoaded)
end

return Referral
