--!strict
-- What the hub's people say out loud: a few small leather speech bubbles over the figures, used again and again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local MOST = 3 -- on screen at once
local WIDTH = 190 -- px
local ABOVE = Vector3.new(0, 2.7, 0) -- studs from the root to just over the head

type Bubble = { gui: BillboardGui, label: TextLabel, grow: UIScale, since: number, turn: number }

local Bubbles = {}

local pool: { Bubble } = {}

local function make(): Bubble
	local gui = Instance.new("BillboardGui")
	gui.Name = "CivilianBubble"
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(WIDTH, 80)
	gui.SizeOffset = Vector2.new(0, 0.5) -- stands on its point
	gui.StudsOffsetWorldSpace = ABOVE
	gui.LightInfluence = 0
	gui.MaxDistance = Config.CHATTER.range * 1.5
	gui.Enabled = false
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.Position = UDim2.fromScale(0.5, 1)
	box.Size = UDim2.fromOffset(WIDTH - 8, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = Theme.GLASS
	box.BackgroundTransparency = 0.1
	box.BorderSizePixel = 0
	Theme.corner(box)
	Theme.stroke(box, Theme.TAN, 1, 0.4)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 6)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = box
	local grow = Instance.new("UIScale")
	grow.Parent = box
	local label = Theme.label(box, "", {
		size = Theme.TEXT_SMALL,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	box.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { gui = gui, label = label, grow = grow, since = 0, turn = 0 }
end

local function hide(bubble: Bubble)
	bubble.gui.Enabled = false
	bubble.gui.Adornee = nil :: any
end

-- A line of that kind from CivilianConfig.LINES, picked at random.
function Bubbles.line(kind: string): string
	local lines = Config.LINES[kind]
	return lines[math.random(#lines)]
end

-- Shows a line over `root`. False when all bubbles are in use, unless it is urgent: then the oldest gives way.
function Bubbles.say(root: BasePart, kind: string, urgent: boolean?, gold: number?): boolean
	local chosen: Bubble? = nil
	for _, bubble in pool do
		if bubble.gui.Adornee == root then
			chosen = bubble -- never two over one head
			break
		elseif not bubble.gui.Enabled then
			chosen = chosen or bubble
		end
	end
	if chosen == nil and #pool < MOST then
		local fresh = make()
		table.insert(pool, fresh)
		chosen = fresh
	end
	if chosen == nil and urgent then
		for _, bubble in pool do
			if chosen == nil or bubble.since < chosen.since then
				chosen = bubble
			end
		end
	end
	if chosen == nil then
		return false
	end
	local bubble = chosen
	bubble.turn += 1
	bubble.since = os.clock()
	bubble.label.Text = (Bubbles.line(kind):gsub("{gold}", tostring(gold or 0)))
	bubble.gui.Adornee = root
	bubble.gui.Enabled = true
	bubble.grow.Scale = 0.8
	TweenService:Create(bubble.grow, Theme.MOTION.quick, { Scale = 1 }):Play()
	local turn = bubble.turn
	task.delay(Config.CHATTER.shown, function()
		if bubble.turn == turn then
			hide(bubble)
		end
	end)
	return true
end

-- Takes the bubble off a figure that is no longer drawn.
function Bubbles.hush(root: BasePart)
	for _, bubble in pool do
		if bubble.gui.Adornee == root then
			hide(bubble)
		end
	end
end

return Bubbles
