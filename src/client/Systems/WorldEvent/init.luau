--!strict
-- The world event, client half (docs/MVP-SPEC.md "World event"): reads the server's workspace attributes EventState,
-- EventSite and EventAt. It shows a toast when a beacon is lit (with the time until the boss comes), when the boss
-- comes and when the fight ends. It marks the site on the minimap unless the player tracks a spot of their own. It
-- draws a flame-toned column over the site, built here so it shows from anywhere without streaming. Over the boss it
-- shows a small plate with its health and the time left. Under the minimap's texts and the menu row a beacon line
-- counts down to the boss while the beacon burns, then the time left in the fight.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Theme = require(script.Parent.Parent.Theme)
local Banners = require(script.Parent.Banners)
local Minimap = require(script.Parent.Minimap)

local LOOK = GlowConfig.EVENT_BEACON
local TOAST = Color3.fromRGB(255, 178, 102)
local PLATE_RANGE = 260 -- studs from the camera within which the boss plate shows
local LINE_WIDTH, LINE_TALL = 240, 24 -- px: the beacon line; on touch it is as wide as the time badge
local LINE_CLEAR = 218 -- px right of the screen's middle that stay free: half the forge hint (client Intro) and a gap

local function siteById(id: unknown): WorldLayout.Site?
	for _, site in WorldLayout.WILD_SITES do
		if site.id == id then
			return site
		end
	end
	return nil
end

local function clockText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- The plate over the event boss: its name, a health bar and the time left, on a dark strip.
local function plate(model: Model, root: BasePart, name: string): (BillboardGui, Frame, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "EventPlate"
	gui.Size = UDim2.fromOffset(230, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + 4, 0)
	gui.MaxDistance = PLATE_RANGE
	gui.LightInfluence = 0
	gui.Adornee = root
	local strip = Instance.new("Frame")
	strip.Size = UDim2.fromScale(1, 1)
	strip.BackgroundColor3 = Theme.INK
	strip.BackgroundTransparency = Theme.INK_ALPHA
	strip.Parent = gui
	Theme.corner(strip)
	Theme.stroke(strip, Theme.GOLD, 1, 0.4)
	local title = Theme.label(strip, name, { title = true, size = Theme.TEXT_SMALL })
	title.Size = UDim2.new(1, -60, 0, 20)
	title.Position = UDim2.fromOffset(8, 2)
	local left = Theme.label(strip, "", { size = Theme.TEXT_SMALL, alignX = Enum.TextXAlignment.Right })
	left.Size = UDim2.fromOffset(52, 20)
	left.Position = UDim2.new(1, -60, 0, 2)
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -16, 0, 8)
	track.Position = UDim2.new(0, 8, 1, -13)
	track.BackgroundColor3 = Theme.SHADOW
	track.BackgroundTransparency = 0.4
	track.BorderSizePixel = 0
	track.Parent = strip
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Theme.EMBER
	fill.BorderSizePixel = 0
	fill.Parent = track
	gui.Parent = model
	return gui, fill, left
end

-- The beacon line: a slim strip under the minimap's texts and, with a mouse or gamepad, under the menu row there (both
-- screens use the same safe insets). Hidden until a beacon burns.
local function beaconLine(): (Frame, TextLabel)
	local screen = Theme.screen("BeaconLine", 1) -- a low HUD screen, so it hides with the HUD like the time badge
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local box = Theme.panel(screen, "Line")
	box.Visible = false
	local text = Theme.label(box, "", { size = Theme.TEXT_SMALL - 1, bold = true, alignX = Enum.TextXAlignment.Center })
	text.Size = UDim2.fromScale(1, 1)
	text.TextTruncate = Enum.TextTruncate.AtEnd
	box.AnchorPoint = Vector2.new(0.5, 0)
	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local centre, top = Minimap.underSpot()
		local width = Banners.CHIP_WIDTH
		if not touch then
			-- in a narrow window the line gets shorter and moves to the edge, so it never lies on the forge hint
			local room = workspace.CurrentCamera.ViewportSize.X / 2 - LINE_CLEAR
			width = math.clamp(room - Minimap.MARGIN, 120, LINE_WIDTH)
			centre = math.max(centre, width / 2 - room)
		end
		local menu = CombatUIConfig.MENU
		box.Position = UDim2.new(
			1,
			math.min(centre, -Minimap.MARGIN - width / 2),
			0,
			top + (if touch then 0 else menu.size + menu.gap)
		)
		box.Size = UDim2.fromOffset(width, LINE_TALL)
	end
	Minimap.resized:Connect(place)
	place()
	return box, text
end

local WorldEvent = {}

function WorldEvent.start()
	local column: Part? = nil
	local columnSite: WorldLayout.Site? = nil
	local markedSite = false -- the minimap beacon is ours (the player tracked nothing of their own)

	local function clear()
		if column then
			column:Destroy()
		end
		column, columnSite = nil, nil
		if markedSite then
			markedSite = false
			Minimap.setBeacon(nil, nil)
		end
	end

	local function raise(site: WorldLayout.Site)
		if columnSite == site then
			return
		end
		clear()
		local p = Instance.new("Part")
		p.Name = "EventBeacon"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = LOOK.color
		p.Size = Vector3.new(LOOK.width, LOOK.height, LOOK.width)
		p.CFrame = CFrame.new(site.at.X, LOOK.height / 2 - 100, site.at.Y)
		p.Transparency = 1
		p.Parent = workspace
		column, columnSite = p, site
		if Minimap.beacon() == nil then
			markedSite = true
			Minimap.setBeacon(site.at.X, site.at.Y)
		end
	end

	local line, lineText = beaconLine()
	local counting = 0 -- bumped on each state change, so only the newest countdown runs
	local function countdown(state: unknown, site: WorldLayout.Site?)
		counting += 1
		local mine = counting
		line.Visible = (state == "Gathering" or state == "Active") and site ~= nil
		if not line.Visible or not site then
			return
		end
		task.spawn(function()
			while counting == mine do
				local at = workspace:GetAttribute("EventAt")
				local now = workspace:GetServerTimeNow()
				if type(at) == "number" then
					-- the time first: a long site name is cut at the end, never the countdown
					lineText.Text = if state == "Gathering"
						then `Foe in {clockText(at - now)} · {site.name}`
						else `{clockText(C.LIMIT - (now - at))} left · {site.name}`
				end
				task.wait(1)
			end
		end)
	end

	local lastState: string? = nil
	local function update(announce: boolean)
		local state = workspace:GetAttribute("EventState")
		local site = siteById(workspace:GetAttribute("EventSite"))
		if state == lastState then
			return
		end
		lastState = state :: string?
		countdown(state, site)
		if (state == "Gathering" or state == "Active") and site then
			raise(site)
		else
			clear()
		end
		if not announce or not site then
			return
		end
		local boss = Bosses.MINI[C.BOSS[site.id] or ""]
		local foe = if boss then boss.name else "A great foe"
		if state == "Gathering" then
			local at = workspace:GetAttribute("EventAt")
			local wait = if type(at) == "number" then at - workspace:GetServerTimeNow() else C.GATHER
			Banners.toast(
				`A beacon burns at {site.name}`,
				`{foe} comes in {clockText(wait)}. It is marked on your map: gather there with others.`,
				TOAST,
				true
			)
		elseif state == "Active" then
			Banners.toast(`{foe} has come to {site.name}`, "Fight together: everyone who stays gets a share.", TOAST)
		elseif state == "Won" then
			Banners.toast(`{foe} has fallen`, "Each who stayed in the fight finds a share where it fell.", TOAST)
		elseif state == "Lost" then
			Banners.toast(`{foe} has gone from {site.name}`, "The beacon burns out.", TOAST)
		end
	end

	workspace:GetAttributeChangedSignal("EventState"):Connect(function()
		update(true)
	end)
	update(false) -- a player who joins mid-event sees the column, without a stale toast

	-- the boss plate, on each event boss that streams in
	local function watch(model: Instance)
		if not model:IsA("Model") or not model:GetAttribute("WorldEvent") then
			return
		end
		local humanoid = model:WaitForChild("Humanoid", 10)
		local boss = Bosses.MINI[model:GetAttribute("BossId") :: string]
		local root = model.PrimaryPart
		if not (humanoid and humanoid:IsA("Humanoid") and root) then
			return
		end
		local _, fill, left = plate(model, root, if boss then boss.name else "Beacon foe")
		local function refresh()
			fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1)
		end
		humanoid.HealthChanged:Connect(refresh)
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh)
		refresh()
		task.spawn(function()
			while model.Parent do
				local stood = workspace:GetAttribute("EventAt")
				left.Text = if type(stood) == "number"
					then clockText(C.LIMIT - (workspace:GetServerTimeNow() - stood))
					else ""
				task.wait(1)
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal("MiniBoss"):Connect(watch)
	for _, model in CollectionService:GetTagged("MiniBoss") do
		task.spawn(watch, model)
	end

	-- the column fades out as the camera comes close, so it marks the place from afar but never fills the screen, and
	-- widens with distance, so it keeps a few pixels' width on a phone from the far side of the map
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not column or not columnSite or not camera then
			return
		end
		local here = camera.CFrame.Position
		local flat = Vector2.new(here.X - columnSite.at.X, here.Z - columnSite.at.Y).Magnitude
		local seen = math.clamp((flat - LOOK.fadeTo) / (LOOK.fadeFrom - LOOK.fadeTo), 0, 1)
		column.Transparency = 1 - (1 - LOOK.farTransparency) * seen
		local width = math.max(LOOK.width, flat * LOOK.widthPerStud)
		if math.abs(width - column.Size.X) > 1 then
			column.Size = Vector3.new(width, LOOK.height, width)
		end
	end)
end

return WorldEvent
