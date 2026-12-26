--!strict
-- The world event, client half (docs/MVP-SPEC.md "World event"): reads the server's workspace attributes EventState,
-- EventSite, EventBoss, EventAt and EventFire. It shows a toast when a beacon is lit (with the time until the boss
-- comes), when the boss comes, when its fire first goes out and when the fight ends. It marks the site on the minimap
-- unless the player tracks a spot of their own.
-- It draws a flame-toned shaft of light over the site with a ring at its foot, built here so it shows from anywhere
-- without streaming. Over the boss it shows a small plate with its health and the time left. Under the minimap's texts
-- and the menu row a beacon line counts down to the boss while the beacon burns, then the time left in the fight. While
-- the boss has put the site's fire out, a flag hangs over that fire and, near it, the beacon line asks to relight it.
-- During the server-wide eclipse (EclipseEndsAt) that line counts down to its end, unless an event needs it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local LightShaft = require(script.Parent.Parent.LightShaft)
local MapArt = require(script.Parent.Parent.MapArt)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Banners = require(script.Parent.Banners)
local Minimap = require(script.Parent.Minimap)

local LOOK = GlowConfig.EVENT_BEACON
local BEACON_FADE = 1.5 -- seconds: the beacon's light comes and goes
local TOAST = Color3.fromRGB(255, 178, 102)
local FLAG_SIZE = 32 -- px: the flag over a fire that is out
local PLATE_RANGE = 260 -- studs from the camera within which the boss plate shows and the fire's news counts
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

-- As it reads inside a sentence.
local function fireName(site: WorldLayout.Site): string
	return string.lower(C.FIRES[site.id] or "fire")
end

local function foeName(): string
	local bossId = workspace:GetAttribute("EventBoss")
	local boss = if type(bossId) == "string" then Bosses.MINI[bossId] else nil
	return if boss then boss.name else "A great foe"
end

local function byCamera(at: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= PLATE_RANGE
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
	Theme.stroke(strip, Theme.EDGE, 1, Theme.EDGE_ALPHA)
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

-- The flag over a fire that is out, seen through walls as far as the plate. It is no minimap mark: that one lays a gold
-- disc over the ground, where the boss's red ring has to be seen.
local function fireFlag(at: Vector3): Attachment
	local spot = Instance.new("Attachment")
	spot.Name = "EventFire"
	spot.Position = at + Vector3.new(0, 4, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(FLAG_SIZE, FLAG_SIZE)
	gui.AlwaysOnTop = true
	gui.MaxDistance = PLATE_RANGE
	gui.LightInfluence = 0
	gui.Parent = spot
	local flag = MapArt.image(gui, "flag", FLAG_SIZE)
	flag.Position = UDim2.fromScale(0.5, 0.5)
	flag.ImageColor3 = TOAST
	spot.Parent = workspace.Terrain
	return spot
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

local function toward(from: number, to: number, step: number): number
	return from + math.clamp(to - from, -step, step)
end

function WorldEvent.start()
	local column: {
		host: Part,
		shaft: LightShaft.Shaft,
		ring: LightShaft.Shaft,
		light: number, -- what the shaft and the ring show now, on the way to what the distance asks
		ringLight: number,
		grounded: boolean,
		nextLook: number,
	}? =
		nil
	local columnSite: WorldLayout.Site? = nil
	local ours: Vector2? = nil -- where we put the minimap beacon (nil: the player tracks a spot of their own)

	local function clear()
		if column then -- the old light fades on its own: an event that starts meanwhile raises a new one
			local host = column.host
			LightShaft.fade(column.shaft, 0, BEACON_FADE)
			LightShaft.fade(column.ring, 0, BEACON_FADE)
			task.delay(BEACON_FADE + 0.1, host.Destroy, host)
		end
		column, columnSite = nil, nil
		-- only while it still stands where we put it: the player may have moved it since
		local at = Minimap.beacon()
		if at and ours and (Vector2.new(at.X, at.Z) - ours).Magnitude < 1 then
			Minimap.setBeacon(nil, nil)
		end
		ours = nil
	end

	local function raise(site: WorldLayout.Site)
		if columnSite == site then
			return
		end
		clear()
		local host = LightShaft.host("EventBeacon", workspace)
		column = {
			host = host,
			shaft = LightShaft.shaft(host, LOOK.color, 0.5),
			ring = LightShaft.ring(host, LOOK.color, 0.5),
			light = 0,
			ringLight = 0,
			grounded = false, -- the ring waits until the ground there has streamed in
			nextLook = 0,
		}
		columnSite = site
		if Minimap.beacon() == nil then
			ours = site.at
			Minimap.setBeacon(site.at.X, site.at.Y)
		end
	end

	local line, lineText = beaconLine()
	local counting = 0 -- bumped on each state change, so only the newest countdown runs
	local function countdown(state: unknown, site: WorldLayout.Site?)
		counting += 1
		local mine = counting
		local event = if state == "Gathering" or state == "Active" then site else nil
		local dark = workspace:GetAttribute("EclipseEndsAt")
		line.Visible = event ~= nil or type(dark) == "number"
		if not line.Visible then
			return
		end
		task.spawn(function()
			while counting == mine do
				local at = workspace:GetAttribute("EventAt")
				local fire = workspace:GetAttribute("EventFire")
				local now = workspace:GetServerTimeNow()
				if event == nil then
					lineText.Text = `{clockText((dark :: number) - now)} · Eclipse: wardens walk`
				elseif type(at) == "number" then
					-- the time first: a long site name is cut at the end, never the countdown
					local left = clockText(C.LIMIT - (now - at))
					if state == "Gathering" then
						lineText.Text = `Foe in {clockText(at - now)} · {event.name}`
					elseif typeof(fire) == "Vector3" and byCamera(fire) then
						lineText.Text = `{left} · Relight the {fireName(event)}`
					else
						lineText.Text = `{left} left · {event.name}`
					end
				end
				task.wait(1)
			end
		end)
	end

	-- The boss put the site's fire out, or a player lit it again. Only the first time in a fight gets a toast.
	local lastFire: Vector3? = nil
	local flag: Attachment? = nil
	local told = false
	local function fireChanged(announce: boolean)
		local site = siteById(workspace:GetAttribute("EventSite"))
		local fire = workspace:GetAttribute("EventFire")
		local wasOut = lastFire
		lastFire = if typeof(fire) == "Vector3" then fire else nil
		if flag then
			flag:Destroy()
		end
		flag = if lastFire then fireFlag(lastFire) else nil
		if not site or workspace:GetAttribute("EventState") ~= "Active" then
			return
		end
		countdown("Active", site)
		if lastFire and announce and not told and byCamera(lastFire) then
			told = true
			Banners.toast(`The {fireName(site)} is out`, `Relight it and {foeName()} staggers.`, TOAST, nil, 30)
		elseif wasOut and not lastFire then
			Sounds.play("LanternLight", wasOut, nil, PLATE_RANGE)
		end
	end

	local lastState: string? = nil
	local function update(announce: boolean)
		local state = workspace:GetAttribute("EventState")
		local site = siteById(workspace:GetAttribute("EventSite"))
		if state == lastState then
			return
		end
		lastState = state :: string?
		told = told and state == "Active"
		countdown(state, site)
		if (state == "Gathering" or state == "Active") and site then
			raise(site)
		else
			clear()
		end
		if not announce or not site then
			return
		end
		local foe = foeName()
		if state == "Gathering" then
			local at = workspace:GetAttribute("EventAt")
			local wait = if type(at) == "number" then at - workspace:GetServerTimeNow() else C.GATHER
			Banners.toast(
				`A beacon burns at {site.name}`,
				`{foe} comes in {clockText(wait)}. It is marked on your map: gather there with others.`,
				TOAST,
				true,
				10
			)
		elseif state == "Active" then
			Banners.toast(`{foe} has come to {site.name}`, "Strike, mend or tend the fire to be paid.", TOAST, nil, 30)
		elseif state == "Won" then
			Banners.toast(
				`{foe} has fallen`,
				"If you fought or helped, your reward lies where it fell.",
				TOAST,
				nil,
				30
			)
		elseif state == "Lost" then
			Banners.toast(`{foe} has gone from {site.name}`, "The beacon burns out.", TOAST, nil, 30)
		end
	end

	workspace:GetAttributeChangedSignal("EventState"):Connect(function()
		update(true)
	end)
	workspace:GetAttributeChangedSignal("EclipseEndsAt"):Connect(function()
		countdown(workspace:GetAttribute("EventState"), siteById(workspace:GetAttribute("EventSite")))
		local dark = workspace:GetAttribute("EclipseEndsAt")
		if type(dark) == "number" then
			local more = math.round((C.ECLIPSE.gold - 1) * 100)
			Banners.toast(
				"The sun goes dark",
				`For {clockText(dark - workspace:GetServerTimeNow())} every warden walks, and each pays {more}% more gold.`,
				TOAST,
				true,
				10
			)
		end
	end)
	workspace:GetAttributeChangedSignal("EventFire"):Connect(function()
		fireChanged(true)
	end)
	update(false) -- a player who joins mid-event sees the column, without a stale toast
	fireChanged(false)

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
		local old = model:FindFirstChild("EventPlate") -- the same boss streamed in again
		if old then
			old:Destroy()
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
	-- widens with distance, so it keeps a few pixels' width on a phone from the far side of the map; the ring on the
	-- ground is the other way round: it shows the arena's edge to those who stand in it
	RunService.Heartbeat:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not column or not columnSite or not camera then
			return
		end
		local here = camera.CFrame.Position
		local flat = Vector2.new(here.X - columnSite.at.X, here.Z - columnSite.at.Y).Magnitude
		local seen = math.clamp((flat - LOOK.fadeTo) / (LOOK.fadeFrom - LOOK.fadeTo), 0, 1)
		local shaft, ring = column.shaft, column.ring
		local width = math.max(LOOK.width, flat * LOOK.widthPerStud)
		if math.abs(width - shaft.width) > 1 then
			local foot = Vector3.new(columnSite.at.X, -100, columnSite.at.Y)
			LightShaft.place(shaft, foot, foot + Vector3.new(0, LOOK.height, 0), width, width / 2)
		end
		if not column.grounded and flat < LOOK.fadeFrom and os.clock() >= column.nextLook then
			column.nextLook = os.clock() + 1
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { workspace.Terrain }
			local sky = Vector3.new(columnSite.at.X, LOOK.height, columnSite.at.Y)
			local hit = workspace:Raycast(sky, Vector3.new(0, -LOOK.height - 100, 0), params)
			if hit then -- 3 studs up: the arena is level only within 2.5 studs (docs/MVP-SPEC.md, Wild sites)
				column.grounded = true
				LightShaft.placeRing(ring, hit.Position + Vector3.new(0, 3, 0), C.ARENA_RADIUS, Vector3.yAxis)
			end
		end
		local near = math.clamp((LOOK.ringGone - flat) / (LOOK.ringGone - LOOK.ringSeen), 0, 1)
		local full, step = 1 - LOOK.farTransparency, dt / BEACON_FADE
		column.light = toward(column.light, full * seen, step)
		column.ringLight = toward(column.ringLight, if column.grounded then full * near else 0, step)
		LightShaft.show(shaft, column.light)
		LightShaft.show(ring, column.ringLight)
	end)
end

return WorldEvent
