--!strict
-- The townsfolk, client half (docs/MVP-SPEC.md "Townsfolk"): on `Townsfolk.Talk(id, step, n)` the Dialogue box speaks
-- the person's line for that step of their side request, with the choices that step allows (Take it, Hand in). The
-- server decides the step; this only words it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JournalRules = require(ReplicatedStorage.Shared.Journal)
local Net = require(ReplicatedStorage.Shared.Net)
local Townsfolk = require(ReplicatedStorage.Shared.Townsfolk)
local Dialogue = require(script.Parent.Dialogue)

local SIDE: { [string]: JournalRules.Side } = {}
for _, side in JournalRules.SIDE do
	SIDE[side.id] = side
end

local System = {}

local function rootOf(id: string): BasePart?
	for _, model in CollectionService:GetTagged("Townsfolk") do
		if model:GetAttribute("Person") == id then
			local root = model:FindFirstChild("HumanoidRootPart")
			return if root and root:IsA("BasePart") then root else nil
		end
	end
	return nil
end

local function speak(id: string, step: string, n: number)
	local passerby = Townsfolk.PASSERSBY[id]
	if passerby then
		local line = passerby.chat[n]
		if line then
			Dialogue.show({
				speaker = passerby.name,
				title = passerby.title,
				text = line,
				choices = {}, -- a passer-by asks nothing: walking away closes
				anchor = rootOf(id),
				range = Townsfolk.SERVER_RANGE,
			})
		end
		return
	end
	local person, side = Townsfolk.BY_ID[id], SIDE[id]
	if not person or not side then
		return
	end
	local lines = person.lines
	local bye = { label = "Goodbye", pick = Dialogue.close }
	local text: string
	local choices: { Dialogue.Choice }
	if step == "offer" then
		text = `{lines.offer} {side.text}`
		choices = {
			{
				label = `Take it ({side.gold} gold)`,
				pick = function()
					Net.fireServer("Townsfolk.Take", id)
				end,
			},
			{ label = "Not now", pick = Dialogue.close },
		}
	elseif step == "ready" then
		text = lines.ready
		choices = {
			{
				label = `Hand in ({side.gold} gold)`,
				pick = function()
					Net.fireServer("Townsfolk.HandIn", id)
				end,
			},
			{ label = "Later", pick = Dialogue.close },
		}
	elseif step == "waiting" then
		text, choices = lines.waiting, { bye }
	elseif step == "full" then
		text, choices = Townsfolk.FULL, { bye }
	else
		text, choices = lines.thanks, { bye }
	end
	Dialogue.show({
		speaker = person.name,
		title = person.title,
		text = Townsfolk.fill(text, n, side.goal, side.gold),
		choices = choices,
		anchor = rootOf(id),
		range = Townsfolk.SERVER_RANGE,
	})
end

function System.start()
	Net.onClient("Townsfolk.Talk", function(id: any, step: any, n: any)
		if type(id) == "string" and type(step) == "string" and type(n) == "number" then
			speak(id, step, n)
		end
	end)
end

return System
