--!strict
-- What a line shows: the cast meter and rating, the "!" and splash at the bite, and the reel track. It only draws; the rules
-- are in Shared.FishingSim. safeArea keeps fishing screens clear of the hotbar and the touch skill buttons.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local CardsAside = require(ReplicatedStorage.Shared.CardsAside)
local FishData = require(ReplicatedStorage.Shared.FishData)
local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local FishingSim = require(ReplicatedStorage.Shared.FishingSim)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)

local RATING_COLORS = { Perfect = Theme.GOLD, Great = Theme.PARCHMENT, Bad = Theme.MUTED } :: { [string]: Color3 }

local Reel = {}

Reel.VITALS = CombatUIConfig.VITALS.tall + CombatUIConfig.HOTBAR.gap -- px the vitals take at the safe area's bottom

function Reel.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- A clear frame over the screen above the hotbar; on touch it can also stay clear of the skill cluster at both sides.
function Reel.safeArea(parent: Instance, clearSides: boolean): Frame
	local bar = CombatUIConfig.HOTBAR
	local touch = Reel.isTouch()
	local bottom = (if touch then bar.touchBottom + bar.touchSlot else bar.bottom + bar.slot) + bar.gap
	local size = (parent :: ScreenGui).AbsoluteSize
	local big = math.min(size.X, size.Y) > 500 -- the large jump button, so a wider skill arc (CombatHud)
	local side = 0
	if clearSides then
		side = if touch then CombatUIConfig.touchReach(big) + 5 else 16
	end
	local area = Instance.new("Frame")
	area.Name = "Safe"
	area.BackgroundTransparency = 1
	area.Position = UDim2.fromOffset(side, 0)
	area.Size = UDim2.new(1, -2 * side, 1, -bottom)
	area.Parent = parent
	return area
end

local function box(parent: Instance, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	Theme.corner(frame)
	frame.Parent = parent
	return frame
end

local meterGui: ScreenGui? = nil
local meterFill: Frame? = nil
local reelGui: ScreenGui? = nil
local playerBar: Frame
local marker: Frame
local progress: Frame
local bang: BillboardGui? = nil

-- alpha 0 to 1; nil hides it.
function Reel.meter(alpha: number?)
	if not alpha then
		if meterGui then
			meterGui:Destroy()
			meterGui, meterFill = nil, nil
		end
		return
	end
	if not meterFill then
		local gui = Theme.screen("FishingMeter", 6)
		local back = box(Reel.safeArea(gui, false), Theme.INK, Theme.INK_ALPHA)
		back.AnchorPoint = Vector2.new(0.5, 1)
		back.Position = UDim2.new(0.5, 0, 1, -Reel.VITALS)
		back.Size = UDim2.fromOffset(160, 10)
		Theme.stroke(back, Theme.EDGE, 1, Theme.EDGE_ALPHA)
		meterGui, meterFill = gui, box(back, Theme.GOLD, 0)
		local upTo = 1
		for _, cast in FishingConfig.CASTS do -- best first: the zones at the top of the meter
			if cast.from > 0 then
				local zone = box(back, Theme.PARCHMENT, if upTo == 1 then 0.45 else 0.75)
				zone.Position = UDim2.fromScale(cast.from, 0)
				zone.Size = UDim2.fromScale(upTo - cast.from, 1)
				zone.ZIndex = 2 -- stays marked once the fill passes under it
				upTo = cast.from
			end
		end
	end
	(meterFill :: Frame).Size = UDim2.fromScale(alpha, 1)
end

-- The cast's rating word by the bobber for a second.
function Reel.rating(bobber: BasePart, id: string)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(120, 32)
	board.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	board.AlwaysOnTop = true
	local word = Theme.label(
		board,
		id,
		{ size = 24, title = true, color = RATING_COLORS[id], alignX = Enum.TextXAlignment.Center }
	)
	word.Size = UDim2.fromScale(1, 1)
	board.Parent = bobber
	task.delay(1, board.Destroy, board)
end

function Reel.clearBite()
	if bang then
		bang:Destroy()
		bang = nil
	end
end

-- The "!" and splash at the bobber; only the sound when it has not streamed in.
function Reel.bite(bobber: BasePart?)
	Reel.clearBite()
	if not bobber or not bobber.Parent then
		Sounds.play("Splash")
		return
	end
	Sounds.play("Splash", bobber)

	local splash = Instance.new("ParticleEmitter")
	splash.Enabled = false
	splash.Color = ColorSequence.new(Color3.fromRGB(220, 238, 250))
	splash.Size = NumberSequence.new(0.3, 0)
	splash.Lifetime = NumberRange.new(0.4, 0.7)
	splash.Speed = NumberRange.new(6, 11)
	splash.SpreadAngle = Vector2.new(45, 45)
	splash.Acceleration = Vector3.new(0, -30, 0)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Parent = bobber
	splash:Emit(18)
	task.delay(1, splash.Destroy, splash)

	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(40, 56)
	board.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	board.AlwaysOnTop = true
	local mark =
		Theme.label(board, "!", { size = 48, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	mark.Size = UDim2.fromScale(1, 1)
	board.Parent = bobber
	bang = board
end

function Reel.hide()
	Reel.meter(nil)
	Reel.clearBite()
	if reelGui then
		reelGui:Destroy()
		reelGui = nil
		CardsAside.set(Players.LocalPlayer, "reel", false)
	end
end

function Reel.show(rarity: string)
	Reel.hide()
	local gui = Theme.screen("FishingReel", 6)
	reelGui = gui
	local width = if Reel.isTouch() then 34 else 46

	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	if Reel.isTouch() then -- the free strip between the minimap and the Bag button, above the health bar
		CardsAside.set(Players.LocalPlayer, "reel", true) -- the quest cards stand there
		holder.Position = UDim2.new(0.5, -145, 0.02, 0)
		holder.Size = UDim2.new(0, 200, 0.76, 0)
	else
		holder.AnchorPoint = Vector2.new(0, 0.5)
		holder.Position = UDim2.new(0.5, 40, 0.5, 0)
		holder.Size = UDim2.new(0, 200, 0.96, 0)
	end
	holder.Parent = Reel.safeArea(gui, false)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(200, 260 + 36)
	limit.Parent = holder

	local track = box(holder, Theme.INK, Theme.INK_ALPHA)
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.fromScale(0.5, 0)
	track.Size = UDim2.new(0, width, 1, -36)
	Theme.stroke(track, Theme.EDGE, 1, Theme.EDGE_ALPHA)
	playerBar = box(track, Theme.GOLD, 0.1)
	playerBar.AnchorPoint = Vector2.new(0, 1)
	marker = box(track, Theme.PARCHMENT, 0)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.new(0.7, 0, 0, 8)
	marker.ZIndex = 2
	Theme.stroke(marker, Theme.WOOD_DARK, 1, 0)

	local strip = box(holder, Theme.INK, Theme.INK_ALPHA)
	strip.Position = UDim2.new(0.5, width / 2 + 6, 0, 0)
	strip.Size = UDim2.new(0, 8, 1, -36)
	progress = box(strip, FishData.RARITY[rarity].color, 0)
	progress.AnchorPoint = Vector2.new(0, 1)
	progress.Position = UDim2.fromScale(0, 1)

	local hint =
		Theme.label(holder, "Hold to pull, release to give line", { size = 12, alignX = Enum.TextXAlignment.Center })
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0, 1)
	hint.Size = UDim2.new(1, 0, 0, 32)
end

-- 0 is the bottom of the track.
function Reel.draw(state: FishingSim.State)
	if not reelGui then
		return
	end
	local width = state.params.bar
	playerBar.Position = UDim2.fromScale(0, 1 - state.bar / FishingSim.WIDTH)
	playerBar.Size = UDim2.fromScale(1, width / FishingSim.WIDTH)
	playerBar.BackgroundTransparency = if state.inside then 0.1 else 0.55
	marker.Position = UDim2.fromScale(0.5, 1 - state.fish / FishingSim.WIDTH)
	progress.Size = UDim2.fromScale(1, math.clamp(state.progress / FishingSim.FULL, 0, 1))
end

return Reel
