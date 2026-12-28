--!strict
-- CombatHud card of the chosen passive: its name, what it does, and how it stands now (ready, working, waiting), with a
-- line for the time that is left. It lights up while the passive works. Hidden without a passive.
-- Reads the LocalPlayer attributes FirePassive, PassiveState, PassiveEnds and PassiveLevel, which the server sets.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SIZE = CombatUIConfig.PASSIVE
local PAD = 10
local LINE = 3
local LIT = Color3.fromRGB(96, 40, 20) -- the glass while the passive works
local FLASH = Color3.fromRGB(255, 170, 90)

local player = Players.LocalPlayer

local Passive = {}

local card: Frame
local title: TextLabel
local text: TextLabel
local status: TextLabel
local fill: Frame
local tap: TextButton
local onTouch = false
local open = false -- on touch: the text shows after a tap
local wasOn = false
local ends: number? = nil -- server time at which the state ends by itself
local whole = 1 -- how long the state lasts altogether
local words = ""
local filling = false -- the line grows while the player waits, and drains while the passive works

local function drawTime()
	local left = if ends then math.max(ends - workspace:GetServerTimeNow(), 0) else 0
	status.Text = if ends then `{words} · {math.ceil(left)} s` else words
	local share = if ends then math.clamp(left / whole, 0, 1) else 0
	fill.Size = UDim2.new(if filling then 1 - share else share, 0, 0, LINE)
end

local function show()
	local passive = Abilities.PASSIVES[player:GetAttribute("FirePassive") :: any]
	card.Visible = passive ~= nil
	if not passive then
		wasOn = false
		return
	end
	local state = player:GetAttribute("PassiveState")
	local on, ready = state == "on", state == "ready"
	title.Text = passive.name
	text.Text = passive.text
	words = if on
		then passive.on[player:GetAttribute("PassiveLevel") :: any] or passive.on[1]
		elseif ready then passive.ready
		else passive.wait
	local newEnd = player:GetAttribute("PassiveEnds") :: number?
	if newEnd and (not ends or math.abs(newEnd - ends) > 0.3) then
		whole = math.max(newEnd - workspace:GetServerTimeNow(), 0.1)
	end
	ends = newEnd
	filling = not on
	fill.Visible = newEnd ~= nil
	status.TextColor3 = if on then FLASH elseif ready then Theme.GOLD else Theme.MUTED
	title.TextColor3 = if on or ready then Theme.TEXT else Theme.MUTED
	Theme.stroke(card, if on then Theme.EMBER else Theme.GOLD, if on then 2 else 1, if on or ready then 0 else 0.5)
	if on and not wasOn then
		card.BackgroundColor3 = FLASH
	end
	if on ~= wasOn then
		TweenService:Create(card, Theme.MOTION.drain, { BackgroundColor3 = if on then LIT else Theme.GLASS }):Play()
	end
	wasOn = on
	drawTime()
end

local function size()
	local long = not onTouch or open
	card.Size = UDim2.fromOffset(SIZE.width, if long then SIZE.tall else SIZE.short)
	text.Visible = long
end

function Passive.build(screen: ScreenGui)
	card = Theme.panel(screen, "Passive")
	card.AnchorPoint = Vector2.new(0.5, 1)
	title = Theme.label(card, "", { size = Theme.TEXT_BODY, title = true })
	title.Position = UDim2.fromOffset(PAD, 5)
	title.Size = UDim2.new(1, -PAD * 2, 0, 18)
	status = Theme.label(card, "", { size = Theme.TEXT_SMALL, bold = true })
	status.Position = UDim2.fromOffset(PAD, 23)
	status.Size = UDim2.new(1, -PAD * 2, 0, 16)
	text = Theme.label(card, "", { size = 12, alignY = Enum.TextYAlignment.Top })
	text.Position = UDim2.fromOffset(PAD, 42)
	text.Size = UDim2.new(1, -PAD * 2, 1, -48)
	fill = Instance.new("Frame")
	fill.Name = "Time"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.EMBER
	fill.BorderSizePixel = 0
	fill.Parent = card
	tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 5
	tap.Parent = card
	tap.Activated:Connect(function()
		open = not open
		size()
	end)

	for _, name in { "FirePassive", "PassiveState", "PassiveEnds", "PassiveLevel" } do
		player:GetAttributeChangedSignal(name):Connect(show)
	end
	RunService.Heartbeat:Connect(function()
		if ends and card.Visible then
			drawTime()
		end
	end)
	show()
end

-- Left of the hotbar; above the vitals on touch and in a window too narrow for both.
function Passive.layout(touch: boolean, width: number)
	onTouch = touch
	tap.Visible = touch
	local bar = CombatUIConfig.HOTBAR
	local aside = CombatUIConfig.VITALS.width / 2 + bar.gap * 2 + SIZE.width / 2
	if touch or width / 2 < aside + SIZE.width / 2 + bar.gap then
		card.Position = UDim2.new(0.5, 0, 1, -CombatUIConfig.stackTop(touch))
	else
		card.Position = UDim2.new(0.5, -aside, 1, -bar.bottom)
	end
	size()
end

return Passive
