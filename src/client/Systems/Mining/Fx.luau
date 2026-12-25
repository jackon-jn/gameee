--!strict
-- What a blow shows besides its chips: one flash on the node, a puff of dust and the word of a critical blow
-- (docs/MVP-SPEC.md "Gathering").
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Parent.Theme)

local Fx = {}

local FLASH = 0.08
local WORD = 0.8 -- seconds CRITICAL! stays
local DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds" -- built-in

local highlight: Highlight? = nil
local flashes = 0
local puff: ParticleEmitter? = nil
local puffAt: Attachment

local function newHighlight(): Highlight
	local made = Instance.new("Highlight")
	made.DepthMode = Enum.HighlightDepthMode.Occluded
	made.OutlineTransparency = 1
	made.FillTransparency = 0.45
	made.Parent = workspace
	return made
end

local function newPuff(): ParticleEmitter
	puffAt = Instance.new("Attachment")
	puffAt.Parent = workspace.Terrain
	local made = Instance.new("ParticleEmitter")
	made.Texture = DUST_TEXTURE
	made.Rate = 0
	made.Lifetime = NumberRange.new(0.4, 0.8)
	made.Speed = NumberRange.new(1, 4)
	made.SpreadAngle = Vector2.new(180, 180)
	made.Size = NumberSequence.new(0.8, 2.4)
	made.Transparency = NumberSequence.new(0.55, 1)
	made.Parent = puffAt
	return made
end

function Fx.flash(node: Model, color: Color3)
	local made = highlight or newHighlight()
	highlight = made
	made.FillColor = color
	made.Adornee = node
	made.Enabled = true
	flashes += 1
	local ticket = flashes
	task.delay(FLASH, function()
		if ticket == flashes then
			made.Enabled = false
			made.Adornee = nil
		end
	end)
end

function Fx.dust(at: Vector3, color: Color3, count: number)
	local made = puff or newPuff()
	puff = made
	puffAt.WorldPosition = at
	made.Color = ColorSequence.new(color:Lerp(Theme.PARCHMENT, 0.5))
	made:Emit(count)
end

function Fx.critical(at: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	anchor.WorldPosition = at
	local board = Instance.new("BillboardGui")
	board.Name = "Critical"
	board.Size = UDim2.fromOffset(200, 44)
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.Adornee = anchor
	board.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
	local word = Theme.label(board, "CRITICAL!", { size = 34, title = true, color = Theme.GOLD })
	word.Size = UDim2.fromScale(1, 1)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.TextStrokeTransparency = 0.2
	board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not GuiService.ReducedMotionEnabled then
		local size = Instance.new("UIScale")
		size.Scale = 0.5
		size.Parent = word
		TweenService:Create(size, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		TweenService:Create(board, TweenInfo.new(WORD), { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) }):Play()
		TweenService:Create(word, TweenInfo.new(WORD, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end
	task.delay(WORD, function()
		board:Destroy()
		anchor:Destroy()
	end)
end

return Fx
