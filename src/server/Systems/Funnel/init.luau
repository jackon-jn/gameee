--!strict
-- Logs the onboarding funnel (steps in src/shared/FunnelConfig.luau) through AnalyticsService, once per player per step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FunnelConfig = require(ReplicatedStorage.Shared.FunnelConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Admins = require(script.Parent.Parent.Admins)
local PlayerData = require(script.Parent.PlayerData)

local Funnel = {}

-- Saved once the title screen and cinematic are over: a returning player skips them (client reads IntroSeen).
PlayerData.register("Intro", { seen = false })

local sent: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- Logs step `id` once per player per session; analytics never breaks the caller. An admin's test powers would bend the
-- numbers, so an admin is not counted.
function Funnel.log(player: Player, id: string)
	if Admins.has(player) or (sent[player] and sent[player][id]) then
		return
	end
	for index, step in FunnelConfig.STEPS do
		if step.id == id then
			sent[player] = sent[player] or {}
			sent[player][id] = true
			local ok, err = pcall(function()
				game:GetService("AnalyticsService"):LogOnboardingFunnelStepEvent(player, index, step.name)
			end)
			if not ok then
				warn(`[Funnel] {step.name}: {err}`)
			end
			return
		end
	end
end

function Funnel.start()
	-- The client says when its title screen and cinematic are over; a step is logged once, so a lie gains nothing. Only
	-- after a bloodline is rolled (the title screen's Begin needs one). The IntroDone attribute is the server's copy,
	-- for Referral; the client sets its own the same way.
	Net.on("Funnel.IntroDone", {
		check = function(player, ...)
			local bloodline = player:GetAttribute("Bloodline")
			return select("#", ...) == 0 and type(bloodline) == "string" and bloodline ~= ""
		end,
		perSecond = 1,
	}, function(player)
		player:SetAttribute("IntroDone", true)
		local data = PlayerData.get(player)
		if data then
			data.Intro.seen = true
		end
		Funnel.log(player, "IntroDone")
	end)
	-- Always set (true or false) once the save loads, so the client knows when to stop waiting. Saves from before
	-- this key: a bloodline rolled in an earlier session means the intro was already seen.
	PlayerData.onLoaded(function(player, data)
		local rolled = type(data.Bloodline) == "table" and data.Bloodline.id ~= ""
		if rolled and not PlayerData.isFirstSession(player) then
			data.Intro.seen = true
		end
		player:SetAttribute("IntroSeen", data.Intro.seen == true)
	end)
end

return Funnel
