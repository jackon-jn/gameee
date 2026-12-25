--!strict
-- The key list that Settings shows.
local Controls = {}

-- What each key does, for the Settings window.
Controls.KEYBOARD = {
	{ "1 - 6", "Hotbar" },
	{ "Q E R F", "Skills" },
	{ "L", "Lantern" },
	{ "K", "Call or send away your mount" },
	{ "B / I", "Bag" },
	{ "P", "Character" },
	{ "M", "Map" },
	{ "T", "Book" },
	{ "Tab", "Settings" },
	{ "G", "Guide to the goal" },
	{ "N", "Drop a beacon" },
	{ "H", "Return, when its button shows" },
	{ "Z", "Use item, hold to zoom the minimap" },
	{ "Shift", "Dash" },
	{ "C", "Crouch" },
	{ "X", "Crawl" },
	{ "Ctrl", "Shift lock" },
}
Controls.GAMEPAD = {
	{ "Select", "Map" },
	{ "Y", "Book" },
	{ "DPad Up", "Guide to the goal" },
	{ "DPad Down", "Drop a beacon" },
	{ "DPad Right", "Use item, hold to zoom the minimap" },
	{ "B", "Dash" },
}

return Controls
