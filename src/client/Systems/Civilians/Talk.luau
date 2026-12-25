--!strict
-- Talking to the hub's people in the Dialogue box: a greeting that depends on the player's name in town, a guard who
-- takes the fine, and a lost traveller who can be led, carried or left. Choices only ask; the server checks them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bubbles = require(script.Parent.Bubbles)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Dialogue = require(script.Parent.Parent.Dialogue)
local Net = require(ReplicatedStorage.Shared.Net)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)

local TITLES = { Townsperson = "Townsfolk", Guard = "The Watch", Lost = "Far from home" } :: { [string]: string }

local player = Players.LocalPlayer

local Talk = {}

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function bye(label: string): Dialogue.Choice
	return { label = label, pick = Dialogue.close }
end

local function guard(standing: ReputationConfig.Standing): (string, { Dialogue.Choice })
	local bounty = number("Bounty")
	if bounty <= 0 then
		return Bubbles.line(if standing == "Hero" then "GuardHero" else "GuardIdle"), { bye("Goodbye") }
	end
	local text = Bubbles.line(if standing == "Wanted" then "GuardWanted" else "GuardWarn")
	text = text:gsub("{gold}", tostring(bounty))
	if number("Gold") < bounty then
		return text, { bye(`I do not have {bounty} gold`) }
	end
	return text,
		{
			{
				label = `Pay {bounty} gold`,
				pick = function()
					Dialogue.close()
					Net.fireServer("Civilians.PayFine")
				end,
			},
			bye("Not now"),
		}
end

local function lost(id: string, mine: boolean, leading: boolean): (string, { Dialogue.Choice })
	local function ask(label: string, action: string): Dialogue.Choice
		return {
			label = label,
			pick = function()
				Dialogue.close()
				Net.fireServer("Civilians.Ask", id, action)
			end,
		}
	end
	if mine then
		return Bubbles.line("LostFollow"),
			{ ask("I will carry you", "Carry"), ask("Wait here", "Stay"), bye("Keep going") }
	elseif leading then
		return Bubbles.line("LostAsk"), { bye("I am already leading someone") }
	end
	return Bubbles.line("LostAsk"), { ask("Follow me", "Follow"), ask("I will carry you", "Carry"), bye("Not now") }
end

export type Person = {
	id: string,
	role: string,
	name: string,
	root: BasePart,
	mine: boolean, -- a traveller already following this player
	leading: boolean, -- this player already leads some traveller
	greeting: string?, -- a villager's own
}

function Talk.open(person: Person)
	local standing: ReputationConfig.Standing = ReputationConfig.standing(number("Reputation"), number("Bounty"))
	local text: string
	local choices: { Dialogue.Choice }
	if person.role == "Guard" then
		text, choices = guard(standing)
	elseif person.role == "Lost" then
		text, choices = lost(person.id, person.mine, person.leading)
	else
		local kind = if standing == "Hero" then "Hero" elseif standing == "Neutral" then "Greet" else "Shady"
		text = person.greeting or Bubbles.line(kind) -- a villager's line already answers to the player's name
		choices = { bye("Goodbye") }
	end
	Dialogue.show({
		speaker = person.name,
		title = TITLES[person.role],
		text = text,
		choices = choices,
		anchor = person.root,
		range = Config.SERVER_RANGE,
	})
end

return Talk
