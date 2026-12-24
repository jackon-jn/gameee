--!strict
-- The one name and health bar, moved to whichever ore rock is being looked after, with its "Critical" mark.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local Bar = {}

local CRIT_TIME = 0.6

local gui: BillboardGui? = nil
local title: TextLabel, fill: Frame, mark: TextLabel
local critUntil = 0

local function row(parent: Instance, y: number, color: Color3): TextLabel
	local label = Theme.label(parent, "", { size = Theme.TEXT_SMALL, title = true, color = color })
	label.AutomaticSize = Enum.AutomaticSize.None
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, 16)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextStrokeTransparency = 0.3
	return label
end

local function make(): BillboardGui
	local board = Instance.new("BillboardGui")
	board.Name = "OreBar"
	board.Size = UDim2.fromOffset(130, 42)
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.MaxDistance = MiningConfig.BAR_RANGE * 2 -- measured from the camera; the range check is from the player
	mark = row(board, 0, Theme.GOLD)
	title = row(board, 16, Theme.TEXT)
	local back = Instance.new("Frame")
	back.Position = UDim2.new(0.1, 0, 0, 35)
	back.Size = UDim2.new(0.8, 0, 0, 5)
	back.BackgroundColor3 = Theme.INK
	back.BorderSizePixel = 0
	back.Parent = board
	fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.EMBER
	fill.BorderSizePixel = 0
	fill.Parent = back
	board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return board
end

-- Shows `rock`'s bar, or nothing.
function Bar.show(rock: Model?)
	local body = rock and rock.PrimaryPart
	if not rock or not body then
		if gui then
			gui.Enabled = false
		end
		return
	end
	local board = gui or make()
	gui = board
	local kind = MiningConfig.KINDS[rock:GetAttribute("Kind") :: string]
	board.Adornee = body
	board.StudsOffsetWorldSpace = Vector3.new(0, body.Size.Y + 1, 0)
	board.Enabled = true
	title.Text = if kind then kind.name else rock.Name
	local health, max = rock:GetAttribute("Health") :: number?, rock:GetAttribute("MaxHealth") :: number?
	fill.Size = UDim2.fromScale(math.clamp((health or 0) / (max or 1), 0, 1), 1)
	mark.Text = if os.clock() < critUntil then "Critical" else ""
end

function Bar.critical()
	critUntil = os.clock() + CRIT_TIME
end

return Bar
