--!strict
-- Saved player data through ProfileStore (docs/MVP-SPEC.md "PlayerData"). One top-level key per system, written only
-- by that system: each system calls PlayerData.register(key, default) at require time, before any start() runs.
-- Its own key "PlayerData" holds the schema version: a loaded save is brought up to date by Shared.SaveMigrations
-- before any system sees it. The store name carries the PlaceId so a test copy of the place never touches the live
-- game's saves, and Studio gets a store of its own: Rojo serves into the live place, so a playtest shares its PlaceId.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SaveMigrations = require(ReplicatedStorage.Shared.SaveMigrations)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

type Data = { [string]: any }

local LOAD_TIMEOUT = 90 -- seconds; past this a stuck load kicks the player instead of playing unsaved

local PlayerData = {}

local template: Data = { PlayerData = { version = SaveMigrations.VERSION } } -- a new save starts current
local profiles: { [Player]: any } = {}
local listeners: { (Player, Data) -> () } = {}
local handlers: { [string]: (Player, { [string]: any }) -> boolean } = {}
local store: any = nil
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

-- True during the first session a save has ever had: a brand-new player.
function PlayerData.isFirstSession(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.SessionLoadCount == 1
end

-- Queues `message` (a table with a string `kind`) for the save of `userId`, online here, elsewhere or offline; the
-- handler registered for its kind runs when that save is next open on a server. False when it could not be queued.
function PlayerData.message(userId: number, message: { [string]: any }): boolean
	assert(store, "PlayerData.message before start")
	local ok, sent = pcall(store.MessageAsync, store, `User_{userId}`, message)
	if not ok then
		warn(`[PlayerData] message to {userId} failed: {sent}`)
	end
	return ok and sent == true
end

-- Declares the handler for one message kind, at require time like register(). It returns true once the message is
-- applied to the player's data; the message is then removed in the same save. False leaves it in the save until the
-- next session of that player loads it again.
function PlayerData.onMessage(kind: string, fn: (Player, { [string]: any }) -> boolean)
	assert(not started, `PlayerData.onMessage("{kind}") after start`)
	assert(handlers[kind] == nil, `PlayerData message kind "{kind}" is already taken`)
	handlers[kind] = fn
end

local function load(player: Player)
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
	-- Before Reconcile, which would stamp the current version on an old save. migrate() works on a copy, so a save
	-- it cannot read (a failed step, or one written by a newer server) is released exactly as it was loaded.
	local migrated, data = pcall(SaveMigrations.migrate, profile.Data)
	if not migrated then
		warn(`[PlayerData] save of {player.UserId} not loaded: {data}`)
		profile:EndSession()
		if player.Parent == Players then
			player:Kick("Your save could not be read by this server. Please rejoin.")
		end
		return
	end
	profile.Data = data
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
	player:SetAttribute("SaveVersion", profile.Data.PlayerData.version)
	-- After profiles[player] is set: a handler changes the player's data through PlayerData.get.
	profile:MessageHandler(function(message: any, processed: () -> ())
		local fn = if type(message) == "table" and type(message.kind) == "string" then handlers[message.kind] else nil
		if fn and profiles[player] == profile and fn(player, message) then
			processed()
		end
	end)
	for _, fn in listeners do
		task.spawn(fn, player, profile.Data)
	end
end

function PlayerData.start()
	started = true
	local scope = if RunService:IsStudio() then "Studio_" else ""
	store = ProfileStore.New(`PlayerData_{scope}{game.PlaceId}`, template)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

return PlayerData
