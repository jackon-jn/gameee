--!strict
-- Bloodline reveal card (name in the bloodline's colour) after a shrine reroll, and the notice when gold is short.
-- Rolls in the tome menu are shown there (Intro/BloodlineTab.luau), so the card waits for IntroDone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local SHOW_SECONDS = 4

local Bloodline = {}

local gui: ScreenGui? = nil
local ticket = 0

local function reveal(id: string, isNew: boolean)
	local line = Bloodlines.get(id)
	if not line then
		return
	end
	if gui then
		gui:Destroy()
	end
	ticket += 1
	local mine = ticket
	local screen = Theme.screen("BloodlineReveal", 16)
	gui = screen
	local card = Theme.panel(screen, "Card")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.42)
	card.Size = UDim2.fromScale(0.5, 0.3)
	card.BackgroundTransparency = 1
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(260, 150)
	limit.MaxSize = Vector2.new(520, 220)
	limit.Parent = card
	Theme.stroke(card, line.color, 2, 0.1)
	local head = Theme.label(card, if isNew then "YOUR BLOODLINE" else "BLOODLINE CHANGED", {
		size = 16,
		bold = true,
		color = Theme.GOLD,
		alignX = Enum.TextXAlignment.Center,
	})
	head.Position = UDim2.fromScale(0.05, 0.08)
	head.Size = UDim2.fromScale(0.9, 0.16)
	local name = Theme.label(
		card,
		line.name,
		{ size = 48, title = true, color = line.color:Lerp(Theme.INK_TEXT, 0.45), alignX = Enum.TextXAlignment.Center }
	)
	name.Position = UDim2.fromScale(0.05, 0.24)
	name.Size = UDim2.fromScale(0.9, 0.36)
	local lore = Theme.label(card, line.lore, { size = 15, color = Theme.TEXT, alignX = Enum.TextXAlignment.Center })
	lore.Position = UDim2.fromScale(0.08, 0.62)
	lore.Size = UDim2.fromScale(0.84, 0.3)
	TweenService:Create(card, TweenInfo.new(0.5), { BackgroundTransparency = Theme.PAPER_ALPHA }):Play()
	Sounds.play("Reveal", nil, 0.6)
	task.delay(SHOW_SECONDS, function()
		if ticket == mine and screen.Parent then
			screen:Destroy()
			gui = nil
		end
	end)
end

function Bloodline.start()
	Net.onClient("Bloodline.Revealed", function(id: any, isNew: any)
		if type(id) == "string" and Players.LocalPlayer:GetAttribute("IntroDone") then
			reveal(id, isNew == true)
		end
	end)
	Net.onClient("Bloodline.Refused", function(why: any)
		if not Players.LocalPlayer:GetAttribute("IntroDone") then
			return -- the tome menu shows its own note
		end
		local text = if why == "locked"
			then "Your bloodline is locked. Unlock it in the tome menu when you next join."
			else `Not enough gold. A reroll costs {Bloodlines.REROLL_COST} gold.`
		Banners.toast("Bloodline", text, Theme.MUTED)
	end)
end

return Bloodline
