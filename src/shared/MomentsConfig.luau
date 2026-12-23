--!strict
-- Numbers and strings for the share/invite card shown after a boss kill or a high-rank forge (client Moments).
local Forge = require(script.Parent.Forge)

local MomentsConfig = {}

MomentsConfig.COOLDOWN = 300 -- seconds between two cards, so it never nags
MomentsConfig.MAX_PER_SESSION = 4
MomentsConfig.DISPLAY_SECONDS = 8
MomentsConfig.FORGE_DELAY = 4 -- seconds after Forge.Result: after the longest reveal (climb 1.5 + hold 0.6 + mutation 0.7)
MomentsConfig.FORGE_MIN_RANK = Forge.ANNOUNCE_RANK
MomentsConfig.BOSS_PREFIXES = { "boss:", "mini:" } -- MemoryBook.Added ids that mean a boss or warden kill
MomentsConfig.BUTTON_HEIGHT = 44 -- px, the phone touch minimum
MomentsConfig.CARD_WIDTH = 320 -- two buttons side by side
-- px from the bottom safe edge: above the vitals bar and the forge hint, between the thumbstick and the ability buttons
-- (the left column holds the minimap and quest line, the right one the touch buttons)
-- the vitals span 82-124 px up on desktop and 130-172 on touch (CombatUIConfig.HOTBAR), so clear them by 8 px
MomentsConfig.BOTTOM_OFFSET = 132
MomentsConfig.TOUCH_BOTTOM_OFFSET = 180
MomentsConfig.SHARE_TEXT = "Share"
MomentsConfig.INVITE_TEXT = "Invite friends"
MomentsConfig.TITLE_BOSS = "A legend is written"
MomentsConfig.TITLE_COMEBACK = "Won on one leg"
MomentsConfig.TITLE_FORGE = "A fine piece forged"
MomentsConfig.INVITE_MESSAGE = "Come adventure with me!"
MomentsConfig.LAUNCH_DATA = "moment" -- passed to PromptShareCapture, max 200 chars

function MomentsConfig.isBossId(id: string): boolean
	for _, prefix in MomentsConfig.BOSS_PREFIXES do
		if string.sub(id, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

return MomentsConfig
