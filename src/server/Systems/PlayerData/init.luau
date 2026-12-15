--!strict
-- Saved player data through ProfileStore (docs/MVP-SPEC.md "PlayerData"). One top-level key per system, written only
-- by that system: each system calls PlayerData.register(key, default) at require time, before any start() runs.
-- The store name carries the PlaceId so a test copy of the place never touches the live game's saves.
local Players = game:GetService("Players")

local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

type Data = { [string]: any }

local LOAD_TIMEOUT = 90 -- seconds; past this a stuck load kicks the player instead of playing unsaved

local PlayerData = {}

local template: Data = {}
local profiles: { [Player]: any } = {}
local listeners: { (Player, Data) -> () } = {}
local started = false

-- Declares a system's saved key and its default value (plain tables, strings, numbers and booleans only).
function PlayerData.register(key: string, default: any)
	assert(not started, `PlayerData.register("{key}") after start`)
	assert(template[key] == nil, `PlayerData key "{key}" is already taken`)
	template[key] = default
end

-- The live saved table of a loaded player, or nil before it loads and after they leave. Change only your own key.
function PlayerData.get(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Runs fn(player, data) for every player whose data loads, including those already loaded.
function PlayerData.onLoaded(fn: (Player, Data) -> ())
	table.insert(listeners, fn)
	for player, profile in profiles do
		task.spawn(fn, player, profile.Data)
	end
end

local function load(store: any, player: Player)
	local loadStart = os.clock()
	local profile = store:StartSessionAsync(`User_{player.UserId}`, {
		-- A custom Cancel turns off ProfileStore's own timeout; 90 s stays above its 40 s session steal.
		Cancel = function()
			return player.Parent ~= Players or os.clock() - loadStart > LOAD_TIMEOUT
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick("Your save could not be loaded. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your save was opened in another server. Please rejoin.")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	for _, fn in listeners do
		task.spawn(fn, player, profile.Data)
	end
end

function PlayerData.start()
	started = true
	local store = ProfileStore.New(`PlayerData_{game.PlaceId}`, template)
	Players.PlayerAdded:Connect(function(player)
		load(store, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, store, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

return PlayerData
