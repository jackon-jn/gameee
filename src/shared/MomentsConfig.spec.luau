--!strict
-- Headless spec for MomentsConfig (`lune run test`).
local MomentsConfig = require(script.Parent.MomentsConfig)

return function()
	local M = MomentsConfig
	assert(M.COOLDOWN >= 60, "cards are spaced out")
	assert(M.MAX_PER_SESSION >= 1 and M.MAX_PER_SESSION <= 10, "a few cards a session at most")
	assert(M.DISPLAY_SECONDS >= 5 and M.DISPLAY_SECONDS <= 15, "long enough to tap, short enough not to nag")
	assert(M.BUTTON_HEIGHT >= 44, "touch target")
	assert(M.CARD_WIDTH >= 2 * 120 + 30, "two buttons fit side by side")
	assert(M.BOTTOM_OFFSET >= 132, "card sits above the desktop vitals (top at 124 px)")
	assert(M.TOUCH_BOTTOM_OFFSET >= 180, "card sits above the touch vitals (top at 172 px)")
	assert(M.FORGE_MIN_RANK >= 1, "forge rank comes from Forge")
	assert(#M.LAUNCH_DATA <= 200, "launch data limit")
	assert(M.isBossId("boss:StoneGolem") and M.isBossId("mini:Warden"), "boss ids count")
	assert(not M.isBossId("zone:Hub") and not M.isBossId("way:Castle") and not M.isBossId(""), "other ids do not")
end
