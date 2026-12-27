--!strict
-- The bar at the top centre while a boss fights near this player: its name over a long dark-red bar with the numbers in
-- it (docs/MVP-SPEC.md, "Boss presentation"). On a phone it stands between the map and the menu row, where the quest cards
-- are: they step aside. The Chronicler's strip, the place cards and the toasts all start under its foot.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CardsAside = require(ReplicatedStorage.Shared.CardsAside)
local Minimap = require(script.Parent.Parent.Minimap)
local Steady = require(script.Parent.Parent.Parent.Steady)
local Theme = require(script.Parent.Parent.Parent.Theme)

local EVERY = 0.25 -- s between looks for the boss to show
local NEAR, FAR = 160, 200 -- studs: it comes up within NEAR and stays until FAR
local TOP, TALL = 8, 44 -- px: its foot is 52, over a phone's place cards (56) and the Chronicler's strip (62)
local WIDTH, SHARE = 480, 0.36 -- where the screen's middle is free: px at most, and of the screen
local FALLEN = 1.5 -- s the empty bar stays after the last blow

local player = Players.LocalPlayer

local HealthBar = {}

-- A mini-boss fights once it is awake; the golem walks its round in peace until somebody hurts it.
local function fights(model: Model, humanoid: Humanoid): boolean
	local awake = model:GetAttribute("Awake")
	if awake == nil and not model:GetAttribute("WorldEvent") then
		return humanoid.Health < humanoid.MaxHealth
	end
	return awake ~= false
end

local function here(): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root.Position else nil
end

-- The boss to show: the one that shows already while it is in reach, else the nearest.
local function pick(bosses: { [Model]: number }, alive: (Model) -> boolean, showing: Model?): Model?
	local at = here()
	local best: Model? = nil
	local nearest = math.huge
	if not at then
		return nil
	end
	for model in bosses do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and model:IsDescendantOf(workspace) and alive(model) and fights(model, humanoid) then
			local far = (model:GetPivot().Position - at).Magnitude
			if model == showing and far <= FAR then
				return model
			elseif far <= NEAR and far < nearest then
				best, nearest = model, far
			end
		end
	end
	return best
end

-- The plate over its head need not name it a second time (init, `plate`; an event boss is named by its EventPlate).
local function nameOverhead(model: Model, on: boolean)
	local plate = model:FindFirstChild("BossPlate")
	local title = plate and plate:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Visible = on and not model:GetAttribute("WorldEvent")
	end
end

local function strip(parent: Instance, name: string, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	Theme.corner(frame, 2)
	frame.Parent = parent
	return frame
end

function HealthBar.watch(bosses: { [Model]: number }, nameOf: (string) -> string, alive: (Model) -> boolean)
	local screen = Theme.screen("BossBar", 6) -- a low HUD screen, so it hides with the HUD
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local box = Theme.panel(screen, "Box")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Visible = false
	local center = Enum.TextXAlignment.Center
	local title = Theme.label(box, "", { size = Theme.TEXT_BODY, title = true, alignX = center })
	title.Position, title.Size = UDim2.fromOffset(8, 3), UDim2.new(1, -16, 0, 18)
	title.TextWrapped, title.TextTruncate = false, Enum.TextTruncate.AtEnd
	local track = strip(box, "Track", Theme.SHADOW)
	track.BackgroundTransparency = 0.4
	track.Position, track.Size = UDim2.new(0, 10, 1, -20), UDim2.new(1, -20, 0, 14)
	local lost = strip(track, "Lost", Theme.PARCHMENT) -- the pale part a blow took, which drains after it
	local fill = strip(track, "Fill", Theme.WAX)
	local numbers = Theme.label(track, "", { size = Theme.TEXT_CAPTION, bold = true, alignX = center })
	numbers.Size, numbers.TextWrapped = UDim2.fromScale(1, 1), false

	local showing: Model? = nil
	local links: { RBXScriptConnection } = {}

	local function draw(humanoid: Humanoid, atOnce: boolean)
		local size = UDim2.fromScale(math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1), 1)
		numbers.Text = `{math.ceil(math.max(humanoid.Health, 0))} / {math.ceil(humanoid.MaxHealth)}`
		if atOnce or GuiService.ReducedMotionEnabled then
			fill.Size, lost.Size = size, size
		else
			TweenService:Create(fill, Theme.MOTION.quick, { Size = size }):Play()
			TweenService:Create(lost, Theme.MOTION.drain, { Size = size }):Play()
		end
	end

	local function close()
		for _, link in links do
			link:Disconnect()
		end
		table.clear(links)
		if showing then
			nameOverhead(showing, true)
		end
		showing = nil
		box.Visible = false
		CardsAside.set(player, "boss", false)
	end

	local function open(model: Model)
		close()
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		local function changed()
			draw(humanoid, false)
		end
		showing = model
		nameOverhead(model, false)
		title.Text = nameOf(model:GetAttribute("BossId") :: string)
		table.insert(links, humanoid.HealthChanged:Connect(changed))
		table.insert(links, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(changed))
		draw(humanoid, true)
		box.Visible = true
	end

	while true do
		task.wait(EVERY)
		Steady.step("HealthBar", function()
			local model = pick(bosses, alive, showing)
			if model ~= showing then
				local before = showing
				if before and here() and before:IsDescendantOf(workspace) and not alive(before) then
					task.wait(FALLEN) -- it fell: the empty bar is the last thing it shows
					model = pick(bosses, alive, nil)
				end
				if model then
					open(model)
				else
					close()
				end
			end
			if showing then
				local centre, width = Minimap.lineSpan(screen.AbsoluteSize.X)
				box.Position = UDim2.new(if centre then 0 else 0.5, centre or 0, 0, TOP)
				box.Size =
					UDim2.fromOffset(if centre then width else math.min(WIDTH, screen.AbsoluteSize.X * SHARE), TALL)
				CardsAside.set(player, "boss", centre ~= nil) -- only a phone's cards stand there
			end
		end)
	end
end

return HealthBar
