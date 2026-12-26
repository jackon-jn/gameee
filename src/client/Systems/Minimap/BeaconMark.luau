--!strict
-- The tracked spot's marker over the world: icon, distance in metres and the pin's note. Off screen it waits on an
-- oval round the middle of the view (clear of the HUD in the corners; on touch beside the character,
-- CombatUIConfig.beaconSpot) with an arrow the way to turn. It is a low HUD screen, so it fades away with the rest while
-- a map is held.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Theme = require(script.Parent.Parent.Parent.Theme)

local ORDER = 1
local ABOVE = 7 -- studs over the ground
local HIDE_WITHIN = 10 -- studs along the ground: standing on it, the marker would only be in the way

export type Look = { glyph: string, color: Color3, note: string }

local player = Players.LocalPlayer
local BeaconMark = {}

local screen: ScreenGui? = nil
local watch: RBXScriptConnection? = nil

function BeaconMark.hide()
	if watch then
		watch:Disconnect()
		watch = nil
	end
	if screen then
		screen:Destroy()
		screen = nil
	end
end

function BeaconMark.show(at: Vector3, look: Look)
	BeaconMark.hide()
	local gui = Theme.screen("BeaconMark", ORDER)
	gui.IgnoreGuiInset = true
	screen = gui

	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.BackgroundTransparency = 1
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Size = UDim2.fromOffset(40, 40)
	mark.Parent = gui
	local back = MapArt.image(mark, "ring", 40)
	back.Position = UDim2.fromScale(0.5, 0.5)
	back.ImageColor3 = Theme.GOLD
	local icon = MapArt.image(mark, look.glyph, 24)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ImageColor3 = look.color
	local arrow = MapArt.image(mark, "arrow", 18)
	arrow.ImageColor3 = Theme.GOLD

	local function line(name: string, y: number, size: number, color: Color3): TextLabel
		local label = Theme.label(mark, "", {
			size = size,
			bold = true,
			color = color,
			alignX = Enum.TextXAlignment.Center,
		})
		label.Name = name
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 1, y)
		-- as wide as its words: a wide empty box would lie over the skill buttons
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextWrapped = false
		label.Size = UDim2.fromOffset(0, size + 4)
		return label
	end
	local distance = line("Distance", 0, 16, Theme.PARCHMENT)
	local note = line("Note", 19, 14, Theme.GOLD)
	note.Text = look.note
	local noteHalf = 0 -- px; kept, because a hidden label may have no size
	local right = false -- it stood right of the character last

	local target = at + Vector3.new(0, ABOVE, 0)
	local shown = -1
	watch = RunService.PreRender:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local camera = workspace.CurrentCamera
		local studs = if root and root:IsA("BasePart")
			then ((root.Position - at) * Vector3.new(1, 0, 1)).Magnitude
			else 0
		mark.Visible = studs > HIDE_WITHIN
		if not mark.Visible then
			return
		end
		local metres = math.floor(studs * CombatUIConfig.METRES_PER_STUD + 0.5)
		if metres ~= shown then
			shown = metres
			distance.Text = `{metres} m`
		end
		local view = camera.ViewportSize
		local point = camera:WorldToViewportPoint(target)
		local from = Vector2.new(point.X, point.Y) - view / 2
		if point.Z < 0 then
			local side = camera.CFrame:PointToObjectSpace(target)
			from = Vector2.new(side.X, math.max(-side.Y, 0) + math.abs(side.Z)) -- behind: low in the view, to its side
		end
		local reach = (from / (view * CombatUIConfig.BEACON.oval)).Magnitude
		local way = if from.Magnitude > 0 then from.Unit else nil
		local off = point.Z < 0 or reach > 1
		if way and off then
			from /= reach
		end
		local held, noted = from, true
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			noteHalf = math.max(noteHalf, note.AbsoluteSize.X / 2)
			local half, words = distance.AbsoluteSize.X / 2, if look.note == "" then nil else noteHalf
			held, noted = CombatUIConfig.beaconSpot(view, from, off, half, words, right)
			right = held.X > 0
		end
		note.Visible = noted
		local outside = off or held ~= from
		from = held
		arrow.Visible = outside
		if outside and way then
			arrow.Position = UDim2.new(0.5, way.X * 30, 0.5, way.Y * 30)
			arrow.Rotation = math.deg(math.atan2(way.X, -way.Y))
		end
		mark.Position = UDim2.fromOffset(view.X / 2 + from.X, view.Y / 2 + from.Y)
	end)
end

return BeaconMark
