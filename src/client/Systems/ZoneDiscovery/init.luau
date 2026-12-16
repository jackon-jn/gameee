--!strict
-- Zone banner: a cinematic title card, an ivory serif zone name between two gold rules on a smoky band, with a chime. One banner at a time; a newer
-- zone replaces the current one. The first visit adds a "NEW LOCATION DISCOVERED" header. A kingdom (shared/Kingdoms.luau)
-- adds its crest on both sides and its motto under the name; a later entry into a kingdom shows the same card, shorter.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Icons = require(script.Parent.Parent.Icons)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local FADE_IN, HOLD, FADE_OUT = 0.6, 2.5, 0.8
local REPEAT_HOLD = 1.4 -- hold of a kingdom banner on a later entry

local ZoneDiscovery = {}

local gui: ScreenGui? = nil
local band: CanvasGroup? = nil
local title: TextLabel? = nil
local header: TextLabel? = nil
local motto: TextLabel? = nil
local crests: { Frame } = {}
local crestIcons: { ImageLabel } = {}
local sizeLimit: UISizeConstraint? = nil
local shown = 0 -- ticket of the banner on screen; a newer one makes older timers do nothing

local INK_BAND = Color3.fromRGB(8, 7, 6)
local IVORY = Color3.fromRGB(236, 226, 200)

-- A thin gold rule that fades out at both ends.
local function rule(parent: Instance, y: number)
	local line = Instance.new("Frame")
	line.BorderSizePixel = 0
	line.BackgroundColor3 = Theme.GOLD
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, y)
	line.Size = UDim2.new(0.46, 0, 0, 1)
	local ends = Instance.new("UIGradient")
	ends.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	ends.Parent = line
	line.Parent = parent
end

local function build()
	local screen = Theme.screen("ZoneBanner", 15)
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None -- decorative band bleeds to the edges; the text sits at the centre
	local group = Instance.new("CanvasGroup")
	group.Name = "Band"
	group.BackgroundColor3 = INK_BAND -- smoky band behind the title
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, 0.34)
	group.Size = UDim2.fromScale(1, 0.2)
	local minBand = Instance.new("UISizeConstraint") -- on a 360 px tall phone the band stays tall enough for the name
	minBand.MinSize = Vector2.new(0, 96)
	minBand.Parent = group
	sizeLimit = minBand
	group.GroupTransparency = 1
	group.Visible = false
	local fade = Instance.new("UIGradient") -- dark in the middle, clear at both ends
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = group
	local grow = Instance.new("UIScale")
	grow.Name = "Grow"
	grow.Parent = group
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	box.Parent = group
	rule(box, 0.3)
	rule(box, 0.86)
	local top =
		Theme.label(box, "", { size = 15, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.fromScale(0.5, 0.06)
	top.Size = UDim2.fromScale(0.8, 0.2)
	top.TextScaled = true
	local topLimit = top:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	topLimit.MinTextSize = 10
	local name = Theme.label(box, "", { size = 58, title = true, color = IVORY, alignX = Enum.TextXAlignment.Center })
	name.TextStrokeTransparency = 0.55
	name.FontFace = Font.fromEnum(Enum.Font.Antique) -- Roman capitals, the closest Studio font to an engraved title
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.58)
	name.Size = UDim2.fromScale(0.9, 0.5)
	name.TextScaled = true -- a fixed 58 px name was clipped in the 96 px band on phones
	local nameLimit = name:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	nameLimit.MinTextSize = 18
	local line = Theme.label(box, "", { size = 20, color = IVORY, alignX = Enum.TextXAlignment.Center })
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.76)
	line.Size = UDim2.fromScale(0.7, 0.18)
	line.TextScaled = true
	line.Visible = false
	local lineLimit = line:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	lineLimit.MinTextSize = 10
	for _, x in { 0.1, 0.9 } do -- a crest on each side: round disc, the kingdom's colour, its icon in the trim colour
		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(x, 0.55)
		disc.Size = UDim2.fromScale(0.6, 0.6) -- both axes follow the band's height, so the disc stays round
		disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
		disc.BorderSizePixel = 0
		disc.Visible = false
		Theme.corner(disc, 1000)
		Theme.stroke(disc, Theme.GOLD, 2, 0.1)
		crestIcons[#crestIcons + 1] = Icons.image(disc, Icons.BOOK, IVORY)
		disc.Parent = box
		crests[#crests + 1] = disc
	end
	group.Parent = screen
	gui, band, title, header, motto = screen, group, name, top, line
end

local function zoneName(id: string): string?
	for _, zone in WorldLayout.ZONES do
		if zone.id == id then
			return zone.name
		end
	end
	return nil
end

local function show(id: string, first: boolean)
	local text = zoneName(id)
	if not text then
		return
	end
	if not gui or not band or not title or not header or not motto or not sizeLimit then
		build()
	end
	local group, name, top = band :: CanvasGroup, title :: TextLabel, header :: TextLabel
	local line, limit = motto :: TextLabel, sizeLimit :: UISizeConstraint
	local kingdom = Kingdoms.BY_ID[id]
	shown += 1
	local ticket = shown
	name.Text = if kingdom then kingdom.name else text
	top.Text = if first then "N E W   L O C A T I O N   D I S C O V E R E D" else ""
	-- A kingdom gets a taller band: crests either side, the name narrower between them, the motto beneath.
	group.Size = UDim2.fromScale(1, if kingdom then 0.26 else 0.2)
	limit.MinSize = Vector2.new(0, if kingdom then 130 else 96)
	name.Position = UDim2.fromScale(0.5, if kingdom then 0.5 else 0.58)
	name.Size = if kingdom then UDim2.fromScale(0.6, 0.34) else UDim2.fromScale(0.9, 0.5)
	line.Visible = kingdom ~= nil
	if kingdom then
		local place = Kingdoms.PLACE[id]
		line.Text = if place then `{place}  -  {kingdom.motto}` else kingdom.motto
	end
	for i, disc in crests do
		disc.Visible = kingdom ~= nil
		if kingdom then
			disc.BackgroundColor3 = kingdom.crest.color
			crestIcons[i].Image = kingdom.crest.image
			crestIcons[i].ImageColor3 = kingdom.crest.trim
		end
	end
	local hold = if kingdom and not first then REPEAT_HOLD else HOLD
	group.Visible = true
	local grow = group:FindFirstChild("Grow") :: UIScale
	grow.Scale = 1.06
	TweenService
		:Create(grow, TweenInfo.new(FADE_IN + hold, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	Sounds.play("ShardTake", nil, if first then 0.7 else 0.35)
	TweenService:Create(group, TweenInfo.new(FADE_IN, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	task.delay(FADE_IN + hold, function()
		if ticket ~= shown then
			return
		end
		local out =
			TweenService:Create(group, TweenInfo.new(FADE_OUT, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
		out.Completed:Once(function()
			if ticket == shown then
				group.Visible = false
			end
		end)
		out:Play()
	end)
end

function ZoneDiscovery.start()
	Net.onClient("ZoneDiscovery.Entered", function(id: any, first: any)
		if type(id) == "string" then
			show(id, first == true)
		end
	end)
end

-- Ids of the zones this player has discovered (read from the server-set attribute).
function ZoneDiscovery.discovered(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local text = Players.LocalPlayer:GetAttribute("ZonesDiscovered")
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

return ZoneDiscovery
