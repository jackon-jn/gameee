--!strict
-- The key list that Settings shows. Every key is bound by the system that owns it.
local Controls = {}

Controls.KEYBOARD = {
	{ "1 - 6", "Hotbar" },
	{ "Left click", "Attack" },
	{ "F", "Block and parry" },
	{ "Q E R", "Abilities" },
	{ "V", "Swap to your other three abilities" },
	{ "Shift", "Dash" },
	{ "Space x2", "Double jump" },
	{ "C", "Crouch, or slide while running" },
	{ "X", "Crawl" },
	{ "O", "Surf" },
	{ "Y", "Call or send away your mount" },
	{ "Q E R", "Riding: get off, rear, look back" },
	{ "U", "First aid" },
	{ "Z", "Use item, hold to zoom the minimap" },
	{ "L", "Lantern" },
	{ "B / I", "Bag" },
	{ "P", "Character" },
	{ "M", "Map" },
	{ "J", "Memory Book" },
	{ "K", "Powers" },
	{ "Tab", "Settings" },
	{ "T", "Talk, read and open" },
	{ "G", "Guide to the goal" },
	{ "N", "Drop a beacon" },
	{ "H", "Return, when its button shows" },
	{ "Ctrl", "Shift lock" },
}
Controls.GAMEPAD = {
	{ "R2", "Attack" },
	{ "L2", "Block" },
	{ "L1 R1 Y", "Abilities" },
	{ "L3", "Swap to your other abilities" },
	{ "B", "Dash" },
	{ "R3", "Crouch, or slide while running" },
	{ "Select", "Map" },
	{ "DPad Left", "Memory Book" },
	{ "DPad Up", "Guide to the goal" },
	{ "DPad Down", "Drop a beacon" },
	{ "DPad Right", "Use item, hold to zoom the minimap" },
}

return Controls
