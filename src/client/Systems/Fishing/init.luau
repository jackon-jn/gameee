--!strict
-- Fishing, the client half (docs/MVP-SPEC.md "Fishing"): the remotes, the creel, the rod's input and the player's own
-- bobber. The client sends where it casts and when its reel button changed; the server owns every fish and coin.
-- Other systems read the creel through Fishing.creel, Fishing.worth and Fishing.changed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FishData = require(ReplicatedStorage.Shared.FishData)
local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local FishingSim = require(ReplicatedStorage.Shared.FishingSim)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Parent.Sounds)
local ToolPress = require(script.Parent.Parent.ToolPress)
local Banners = require(script.Parent.Banners)
local Panels = require(script.Panels)
local Reel = require(script.Reel)
local Shake = require(script.Shake)

local MAX_STEPS = 5 -- reel ticks one frame may catch up
local DIP_TIME = 0.35 -- seconds the bobber ducks on a shake
local TOASTS = {
	Dry = "No water there",
	Full = "Your creel is full. Sell some fish first.",
	Escaped = "It got away",
	Snapped = "The line snapped",
} :: { [string]: string }

local player = Players.LocalPlayer
local changedEvent = Instance.new("BindableEvent")

local creel: { FishingConfig.Caught } = {}

local phase = "Idle" -- or the server's "Floating", "Bite", "Reel"
local down = false -- the rod's button, as it physically is
local chargeAt: number? = nil -- os.clock() when the cast began to charge
local hooked = false
local rating: string? = nil -- of the last cast, until its word has shown
local dipAt = -math.huge -- os.clock() of the last shake
local bobber: BasePart? = nil
local rest = Vector3.zero -- where the server put the bobber

local sim: FishingSim.State? = nil
local simAt = 0 -- os.clock() at tick 0
local held = false -- the button as last stepped
local flips: { number } = {}

local Fishing = {}
Fishing.changed = changedEvent.Event -- fires after the creel changes

function Fishing.creel(): { FishingConfig.Caught }
	return creel
end

function Fishing.worth(): number
	local total = 0
	for _, caught in creel do
		local fish = FishData.BY_ID[caught.id]
		if fish then
			total += FishData.price(fish, caught.g)
		end
	end
	return total
end

local function reset()
	phase = "Idle"
	chargeAt = nil
	hooked = false
	sim = nil
	bobber = nil
	Reel.hide()
	Shake.stop()
end

local function castAlong(charge: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local flat = Vector3.new(1, 0, 1)
	local look = workspace.CurrentCamera.CFrame.LookVector * flat
	if look.Magnitude < 0.01 then
		look = root.CFrame.LookVector * flat
	end
	local distance = FishingConfig.MIN_CAST + (FishingConfig.MAX_CAST - FishingConfig.MIN_CAST) * charge
	rating = FishingConfig.rate(charge).id
	Net.fireServer("Fishing.Cast", root.Position + look.Unit * distance, rating)
	Sounds.play("Whoosh")
end

local function press()
	down = true
	if phase == "Idle" then
		chargeAt = os.clock()
	elseif phase == "Floating" then
		if Shake.justGone() then
			return
		end
		Shake.stop()
		Net.fireServer("Fishing.Cancel")
	elseif phase == "Bite" and not hooked then
		hooked = true
		Net.fireServer("Fishing.Hook")
	end
end

local function release()
	down = false
	local since = chargeAt
	chargeAt = nil
	Reel.meter(nil)
	-- not when the map or the book came out under a held button
	if since and phase == "Idle" and not player:GetAttribute("Reading") then
		castAlong(FishingConfig.charge(os.clock() - since))
	end
end

-- The rod was put away or the player died.
local function drop()
	if phase ~= "Idle" then
		Net.fireServer("Fishing.Cancel") -- the server only polls: a quick re-equip would leave its line out
	end
	down = false
	reset()
end

local bound: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function bind(child: Instance)
	if child:IsA("Tool") and child.Name == FishingConfig.TOOL_NAME and not bound[child] then
		bound[child] = true
		ToolPress.bind(child, press, release, function()
			return phase == "Bite" or phase == "Reel"
		end)
		child.Unequipped:Connect(drop)
	end
end

local function watch(holder: Instance)
	holder.ChildAdded:Connect(bind)
	for _, child in holder:GetChildren() do
		bind(child)
	end
end

local function onCharacter(character: Model)
	down = false
	reset()
	watch(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(drop)
	end
end

-- Your bobber arrives a moment after the "Floating" that announces it, so it is taken as it lands.
local function onBobber(part: Instance)
	if part.Name ~= "Bobber" or not part:IsA("BasePart") or part:GetAttribute("UserId") ~= player.UserId then
		return
	end
	bobber, rest = part, part.Position
	if rating then
		Reel.rating(part, rating)
		rating = nil
	end
end

local function onState(state: string, detail: any)
	if state == "Floating" then
		phase, hooked, chargeAt = "Floating", false, nil
		Reel.hide()
		Shake.start(function()
			dipAt = os.clock()
			Net.fireServer("Fishing.Shake")
		end)
	elseif state == "Bite" then
		phase, hooked = "Bite", false
		Shake.stop()
		Reel.bite(bobber)
	elseif state == "Reel" then
		local params = FishingSim.PARAMS[detail.rarity]
		phase = "Reel"
		sim = FishingSim.new(params, detail.seed)
		simAt, held, flips = os.clock(), false, {}
		Reel.show(detail.rarity)
		Reel.draw(sim :: FishingSim.State)
	elseif state == "Over" then
		reset()
		local text = TOASTS[detail.reason]
		if text then
			Banners.toast(text)
		end
	end
end

-- Never more ticks than real time has passed: the server refuses an answer that is faster.
local function stepReel(state: FishingSim.State)
	if state.result then
		return -- sent; waiting for "Over"
	end
	local due = math.floor((os.clock() - simAt) * FishingSim.TICKS_PER_SECOND)
	for _ = 1, math.min(MAX_STEPS, due - state.tick) do
		if down ~= held then
			held = down
			table.insert(flips, state.tick + 1)
		end
		FishingSim.step(state, held)
		if state.result then
			Net.fireServer("Fishing.Done", flips)
			break
		end
	end
	Reel.draw(state)
end

local function frame()
	if chargeAt then
		Reel.meter(FishingConfig.charge(os.clock() - chargeAt))
	end
	if sim then
		stepReel(sim)
	end
	if bobber and bobber.Parent then
		-- client only: a gentle bob, a deep dip while something bites
		local y = if phase == "Bite" then -0.7 else math.sin(os.clock() * 2.2) * 0.12
		local dip = (os.clock() - dipAt) / DIP_TIME
		if phase == "Floating" and dip < 1 then
			y -= math.sin(dip * math.pi) * 0.45
		end
		bobber.Position = rest + Vector3.new(0, y, 0)
	end
end

function Fishing.start()
	Net.onClient("Fishing.Creel", function(data: any)
		creel = data.fish
		changedEvent:Fire()
	end)
	Net.onClient("Fishing.Landed", function(caught: FishingConfig.Caught, isNew: boolean, isBest: boolean)
		table.insert(creel, caught)
		changedEvent:Fire()
		Panels.card(caught, isNew, isBest)
	end)
	Net.onClient("Fishing.State", onState)
	workspace.ChildAdded:Connect(onBobber)
	Panels.start(Fishing.creel, Fishing.changed)

	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
	player.CharacterAdded:Connect(onCharacter)
	RunService.RenderStepped:Connect(frame)
	if player.Character then
		onCharacter(player.Character)
	end
end

return Fishing
