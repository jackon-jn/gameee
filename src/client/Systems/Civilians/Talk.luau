--!strict
-- Talking to the hub's people in the Dialogue box: a greeting that depends on the player's name in town, a guard who
-- takes the fine, and a lost traveller who can be led, carried or left. T only asks; the server checks it.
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
local fine: Dialogue.Spec? = nil -- the guard box that names a fine or a debt
local named = 0 -- the gold it named
local couldPay = false

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- What PayFine would take now: the whole bounty, or as much of a debt as the purse holds.
local function due(): number
	local bounty = number("Bounty")
	return if bounty > 0 then bounty else math.min(math.ceil(number("Debt")), math.floor(number("Gold")))
end

local function pay(gold: number): Dialogue.Action
	return {
		label = `pay {gold} gold`,
		pick = function()
			Dialogue.close()
			Net.fireServer("Civilians.PayFine")
		end,
	}
end

local function guard(standing: ReputationConfig.Standing): (string, Dialogue.Action?)
	local bounty = number("Bounty")
	local debt = math.ceil(number("Debt"))
	if bounty <= 0 and debt > 0 then
		local owed = Bubbles.line("GuardDebt"):gsub("{gold}", tostring(debt))
		local gold = due() -- the server takes what there is
		if gold < 1 then
			return `{owed} (You have no gold.)`, nil
		end
		return owed, pay(gold)
	elseif bounty <= 0 then
		return Bubbles.line(if standing == "Hero" then "GuardHero" else "GuardIdle"), nil
	end
	local text = Bubbles.line(if standing == "Wanted" then "GuardWanted" else "GuardWarn")
	text = text:gsub("{gold}", tostring(bounty))
	if number("Gold") < bounty then
		return `{text} (The fine is {bounty} gold. You do not have it.)`, nil
	end
	return text, pay(bounty)
end

local function lost(id: string, mine: boolean, leading: boolean): (string, Dialogue.Action?, Dialogue.Action?)
	local function ask(label: string, action: string): Dialogue.Action
		return {
			label = label,
			pick = function()
				Dialogue.close()
				Net.fireServer("Civilians.Ask", id, action)
			end,
		}
	end
	local carry = ask("carry them", "Carry")
	if mine then
		return Bubbles.line("LostFollow"), ask("wait here", "Stay"), carry
	elseif leading then
		return `{Bubbles.line("LostAsk")} (You are already leading someone.)`, nil, nil
	end
	return Bubbles.line("LostAsk"), ask("follow me", "Follow"), carry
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
	local press: Dialogue.Action? = nil
	local hold: Dialogue.Action? = nil
	if person.role == "Guard" then
		text, press = guard(standing)
	elseif person.role == "Lost" then
		text, press, hold = lost(person.id, person.mine, person.leading)
	else
		local kind = if standing == "Hero" then "Hero" elseif standing == "Neutral" then "Greet" else "Shady"
		text = person.greeting or Bubbles.line(kind) -- a villager's line already answers to the player's name
	end
	local spec: Dialogue.Spec = {
		speaker = person.name,
		title = TITLES[person.role],
		text = text,
		press = press,
		hold = hold,
		anchor = person.root,
		range = Config.SERVER_RANGE,
	}
	named = due()
	Dialogue.show(spec)
	fine = if person.role == "Guard" and (number("Bounty") > 0 or number("Debt") > 0) then spec else nil
	couldPay = number("Gold") >= number("Bounty")
end

-- The server takes the amount of the moment it is paid: a box that names an older amount closes, and so does one
-- whose "you can pay" is no longer so. Other changes of gold leave it open.
for _, name in { "Bounty", "Debt", "Gold" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		local still = due() == named and (number("Gold") >= number("Bounty")) == couldPay
		if not still and fine and Dialogue.shows(fine) then
			Dialogue.close()
		end
	end)
end

return Talk
