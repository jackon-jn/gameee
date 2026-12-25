--!strict
-- Share/invite card after the local player's boss kill or high-rank forge: Share (screenshot) and Invite friends.
-- Triggers are existing remotes (MemoryBook.Added, Limbs.Comeback, Forge.Result); numbers live in MomentsConfig.
local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Forge = require(ReplicatedStorage.Shared.Forge)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Config = require(ReplicatedStorage.Shared.MomentsConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Theme)

local Moments = {}

local player = Players.LocalPlayer
local shown = 0
local lastShown = -math.huge
local current: ScreenGui? = nil

local function share(gui: ScreenGui)
	gui.Enabled = false -- keep the card out of the picture
	task.wait(0.1)
	CaptureService:TakeScreenshotCaptureAsync(function(result, capture)
		gui:Destroy()
		if result ~= Enum.ScreenshotCaptureResult.Success or not capture then
			return
		end
		local ok = pcall(function()
			CaptureService:PromptShareCapture(
				Content.fromObject(capture),
				Config.LAUNCH_DATA,
				function() end,
				function() end
			)
		end)
		if not ok then -- shortcut: gallery save when sharing is unavailable
			pcall(function()
				CaptureService:PromptSaveCapturesToGallery({ capture }, function() end)
			end)
		end
	end)
end

local function invite()
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and can then
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = Config.INVITE_MESSAGE
			pcall(function()
				SocialService:PromptGameInvite(player, options)
			end)
		end
	end)
end

local function show(title: string)
	local now = os.clock()
	if current or shown >= Config.MAX_PER_SESSION or now - lastShown < Config.COOLDOWN then
		return
	end
	shown += 1
	lastShown = now
	local gui = Theme.screen("MomentCard", 30)
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	current = gui
	local card = Theme.panel(gui, "Card")
	card.AnchorPoint = Vector2.new(0.5, 1)
	local tall = 32 + Config.BUTTON_HEIGHT + 10
	local up = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
		then Config.TOUCH_BOTTOM_OFFSET
		else Config.BOTTOM_OFFSET
	card.Position = UDim2.new(0.5, 0, 1, -math.min(up, gui.AbsoluteSize.Y - tall)) -- never off a short phone
	card.Size = UDim2.fromOffset(Config.CARD_WIDTH, tall)
	local label = Theme.label(card, title, { size = 18, title = true, color = Theme.GOLD })
	label.Position = UDim2.fromOffset(10, 4)
	label.Size = UDim2.new(1, -20, 0, 24)
	local function add(text: string, column: number, onTap: () -> ()): TextButton
		local button = Theme.button(card, text, 18)
		button.Position = UDim2.new((column - 1) * 0.5, if column == 1 then 10 else 5, 0, 32)
		button.Size = UDim2.new(0.5, -15, 0, Config.BUTTON_HEIGHT)
		button.Activated:Connect(onTap)
		return button
	end
	add(Config.SHARE_TEXT, 1, function()
		share(gui)
	end)
	add(Config.INVITE_TEXT, 2, function()
		invite()
		gui:Destroy()
	end)
	gui.Destroying:Connect(function()
		if current == gui then
			current = nil
		end
	end)
	task.delay(Config.DISPLAY_SECONDS, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

function Moments.start()
	Net.onClient("MemoryBook.Added", function(id: any)
		if type(id) == "string" and Config.isBossId(id) then
			-- the first kill of a boss: Limbs.Comeback follows, but the cooldown would drop its card
			show(if Limbs.onOneLeg(player.Character) then Config.TITLE_COMEBACK else Config.TITLE_BOSS)
		end
	end)
	Net.onClient("Limbs.Comeback", function()
		show(Config.TITLE_COMEBACK)
	end)
	Net.onClient("Forge.Result", function(_anvil: any, result: any)
		if type(result) ~= "table" or result.userId ~= player.UserId then
			return
		end
		local rarity = if type(result.rarity) == "string" then Forge.rarity(result.rarity) else nil
		if rarity and rarity.rank >= Config.FORGE_MIN_RANK then
			task.delay(Config.FORGE_DELAY, show, Config.TITLE_FORGE)
		end
	end)
end

return Moments
