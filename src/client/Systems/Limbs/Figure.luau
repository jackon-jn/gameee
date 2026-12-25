--!strict
-- The four-limb figure right of the HP bar (the minimap is on the left on phones). Shown only while a limb is hurt; tapping it asks for first aid. A broken limb
-- is bent as well as red, a splinted one is outlined, so the states read without colour.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(game:GetService("ReplicatedStorage").Shared.CombatUIConfig)
local CombatHud = require(script.Parent.Parent.CombatHud)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SIZE = Vector2.new(52, 60)
local CAPTION = 150 -- px, the caption's width
local BROKEN = Color3.fromRGB(214, 66, 54)
local COLORS: { [Limbs.Status]: Color3 } = {
	Normal = Theme.MUTED,
	Sprained = Theme.GOLD,
	Broken = BROKEN,
	Splinted = Theme.TEXT,
}
-- Centre in the figure and size, px. The figure is seen from behind like the character, so left is left.
local BODY = {
	LeftArm = { x = 13, y = 27, w = 7, h = 18 },
	RightArm = { x = 39, y = 27, w = 7, h = 18 },
	LeftLeg = { x = 21, y = 46, w = 8, h = 18 },
	RightLeg = { x = 31, y = 46, w = 8, h = 18 },
} :: { [Limbs.Limb]: { x: number, y: number, w: number, h: number } }

local Figure = {}

local button: TextButton
local caption: TextLabel
local progress: Frame
local parts: { [Limbs.Limb]: { frame: Frame, stroke: UIStroke } } = {}
local vitals: GuiObject? = nil
local scale: UIScale
local rest = 1 -- the scale the figure keeps when it is not swelling
local hurt = false

local function block(x: number, y: number, w: number, h: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	frame.BackgroundColor3 = Theme.MUTED
	frame.BorderSizePixel = 0
	Theme.corner(frame, 2)
	frame.Parent = button
	return frame
end

-- Sits against the vitals block's right edge and hides with it (dialogue, building).
local function place()
	local bar = vitals
	if bar then
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local left = bar.AbsolutePosition.X + bar.AbsoluteSize.X + 8
		local skills = (button.Parent :: ScreenGui).AbsoluteSize.X - CombatHud.reach()
		-- on a narrow phone the skill arc starts where the figure would stand: it goes above the vitals
		local over = touch and left + SIZE.X > skills
		local toolRow = CombatUIConfig.lineTop(touch) - CombatUIConfig.stackTop(touch)
		button.Position = bar.Position
			+ if over
				then UDim2.fromOffset(bar.Size.X.Offset / 2 - SIZE.X, -(bar.Size.Y.Offset + 4 + toolRow))
				else UDim2.fromOffset(bar.Size.X.Offset / 2 + 8, 0)
		button.Visible = hurt and bar.Visible
		-- Touch: a full-size button with the caption above it.
		-- PC: as tall as the bar with the caption beside it, because hints and story text stand right above the bar. Above it
		-- too when the skill slots start where the caption would stand; in the narrowest windows CombatHud lifts them out of
		-- the way (they then start left of the figure).
		rest = if touch then 1 else math.min(1, bar.Size.Y.Offset / SIZE.Y)
		scale.Scale = rest
		local above = touch or (skills > left and skills < left + SIZE.X * rest + CAPTION + 8)
		caption.AnchorPoint = if above then Vector2.new(1, 1) else Vector2.new(0, 0.5)
		caption.Position = if above then UDim2.new(1, 0, 0, -4) else UDim2.new(1, 8, 0.5, 0)
		caption.TextXAlignment = if above then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		caption.TextYAlignment = if above then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center
		if over then -- up there the caption stands beside the figure: above it would be off a short phone
			caption.AnchorPoint = Vector2.new(1, 0.5)
			caption.Position = UDim2.new(0, -8, 0.5, 0)
		end
		caption.Size = UDim2.fromOffset(CAPTION / rest, 34 / rest)
		caption.TextSize = 13 / rest -- the caption's text keeps its size while the figure shrinks
	end
end

-- `text` is the caption; `treating` runs the splint bar.
function Figure.show(character: Model?, text: string, treating: boolean)
	hurt = false
	for _, limb: Limbs.Limb in Limbs.ORDER do
		local status: Limbs.Status = Limbs.read(character, limb)
		local part = parts[limb]
		hurt = hurt or status ~= "Normal"
		part.frame.BackgroundColor3 = COLORS[status]
		part.frame.Rotation = if status == "Broken" then (if BODY[limb].x < SIZE.X / 2 then 24 else -24) else 0
		part.stroke.Enabled = status == "Splinted"
	end
	caption.Text = text
	local starts = treating and not progress.Visible -- a refresh halfway must not restart the bar
	progress.Visible = treating
	if starts then
		progress.Size = UDim2.fromOffset(0, 3)
		TweenService
			:Create(
				progress,
				TweenInfo.new(Limbs.TREAT_TIME, Enum.EasingStyle.Linear),
				{ Size = UDim2.new(1, 0, 0, 3) }
			)
			:Play()
	end
	place()
end

-- A short swell when a limb is sprained or broken.
function Figure.pulse()
	if not GuiService.ReducedMotionEnabled then
		scale.Scale = 1.35 * rest
		TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = rest }):Play()
	end
end

function Figure.build(onTap: () -> ())
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("CombatHud") -- so HudFade treats it as HUD
	button = Instance.new("TextButton")
	button.Name = "Limbs"
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0, 1)
	button.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	button.BackgroundColor3 = Theme.INK
	button.BackgroundTransparency = Theme.INK_ALPHA
	button.BorderSizePixel = 0
	button.Visible = false
	Theme.corner(button)
	Theme.stroke(button, Theme.GOLD, 1, 0.5)
	scale = Instance.new("UIScale")
	scale.Parent = button
	block(26, 11, 10, 10)
	block(26, 27, 16, 18)
	for limb: Limbs.Limb, spec in BODY do
		local frame = block(spec.x, spec.y, spec.w, spec.h)
		frame.Name = limb
		local stroke = Theme.stroke(frame, Theme.GOLD, 2, 0)
		stroke.Enabled = false
		parts[limb] = { frame = frame, stroke = stroke }
	end
	progress = Instance.new("Frame")
	progress.Name = "Progress"
	progress.AnchorPoint = Vector2.new(0, 1)
	progress.Position = UDim2.fromScale(0, 1)
	progress.BackgroundColor3 = Theme.GOLD
	progress.BorderSizePixel = 0
	progress.Visible = false
	progress.Parent = button
	caption = Theme.label(button, "", { size = 13, bold = true, color = Theme.TEXT })
	caption.TextStrokeTransparency = 0.4
	button.Activated:Connect(onTap)
	button.Parent = hud

	local bar = hud:WaitForChild("Vitals")
	if bar:IsA("GuiObject") then
		vitals = bar
		for _, property in { "AbsolutePosition", "AbsoluteSize", "Visible" } do
			bar:GetPropertyChangedSignal(property):Connect(place)
		end
		place()
	end
end

return Figure
