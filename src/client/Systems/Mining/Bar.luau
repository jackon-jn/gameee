--!strict
-- The one name and health bar, moved to whichever node is being looked after, with the tool it needs when the one
-- owned is too weak or not in hand (docs/MVP-SPEC.md "Gathering"). A phone's HUD covers the middle of the screen, so
-- there the bar stands in the free right end of the top strip and says CRITICAL! too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local Bar = {}

local TREE_HEIGHT = 7 -- studs above a tree's foot
local SIZE = UDim2.fromOffset(170, 42)
local PHONE_SHORT_SIDE = 500 -- px, as in MemoryBook
local WORD = 0.8 -- seconds CRITICAL! stays, as in Fx

local content: Frame? = nil
local board: BillboardGui, strip: ScreenGui
local anchor: Attachment
local title: TextLabel, fill: Frame, need: TextLabel
local criticalUntil = 0

local function row(parent: Instance, y: number, color: Color3): TextLabel
	local label = Theme.label(parent, "", { size = Theme.TEXT_SMALL, title = true, color = color })
	label.AutomaticSize = Enum.AutomaticSize.None
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, 16)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextStrokeTransparency = 0.3
	return label
end

local function onPhone(): boolean
	local viewport = workspace.CurrentCamera.ViewportSize
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
		and math.min(viewport.X, viewport.Y) <= PHONE_SHORT_SIDE
end

local function make(): Frame
	anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	board = Instance.new("BillboardGui")
	board.Name = "NodeBar"
	board.Size = SIZE
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.MaxDistance = MiningConfig.BAR_RANGE * 2 -- measured from the camera; the range check is from the player
	board.Adornee = anchor
	board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	strip = Theme.screen("NodeStrip")
	strip.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	local rows = Instance.new("Frame")
	rows.AnchorPoint = Vector2.new(1, 0.5)
	rows.Size = SIZE
	rows.BackgroundTransparency = 1
	title = row(rows, 0, Theme.TEXT)
	need = row(rows, 16, Theme.EMBER)
	local back = Instance.new("Frame")
	back.Position = UDim2.new(0.2, 0, 0, 35)
	back.Size = UDim2.new(0.6, 0, 0, 5)
	back.BackgroundColor3 = Theme.INK
	back.BorderSizePixel = 0
	back.Parent = rows
	fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.EMBER
	fill.BorderSizePixel = 0
	fill.Parent = back
	return rows
end

function Bar.critical()
	criticalUntil = os.clock() + WORD
end

-- Shows `node`'s bar to a player standing at `from`, or nothing.
function Bar.show(node: Model?, from: Vector3?)
	local kind = node and MiningConfig.KINDS[node:GetAttribute("Kind") :: string]
	if not node or not from or not kind then
		if content then
			content.Visible = false
		end
		return
	end
	local rows = content or make()
	content = rows
	local phone = onPhone()
	rows.Parent = if phone then strip else board
	rows.Position = if phone then UDim2.new(1, -12, 0.5, 0) else UDim2.fromScale(1, 0.5)
	rows.Visible = true
	local body = node.PrimaryPart
	if kind.tool == "Axe" then
		local foot = node:GetPivot().Position
		local toward = (from - foot) * Vector3.new(1, 0, 1)
		local radius = node:GetAttribute("Radius")
		local out = (if type(radius) == "number" then radius else 1) + 1
		anchor.WorldPosition = foot
			+ Vector3.new(0, TREE_HEIGHT, 0)
			+ (if toward.Magnitude > 0.1 then toward.Unit * out else Vector3.zero)
	elseif body then
		anchor.WorldPosition = body.Position + Vector3.new(0, body.Size.Y + 1, 0)
	end
	title.Text = kind.name
	local tier = GatheringConfig.tierOf(Players.LocalPlayer:GetAttribute(kind.tool .. "Tier"))
	local character = Players.LocalPlayer.Character
	local held = character and character:FindFirstChildOfClass("Tool")
	-- every tier above the first starts with a vowel
	need.Text = if tier < kind.tier
		then `Needs an {GatheringConfig.TIERS[kind.tier].name} {kind.tool}`
		elseif not held or held.Name ~= kind.tool then `Equip your {kind.tool}`
		elseif phone and os.clock() < criticalUntil then "CRITICAL!"
		else ""
	local health = node:GetAttribute("Health")
	local max = node:GetAttribute("MaxHealth")
	local whole = if type(max) == "number" then max else kind.hp -- trees carry no MaxHealth
	fill.Size = UDim2.fromScale(if type(health) == "number" then math.clamp(health / whole, 0, 1) else 1, 1)
end

return Bar
