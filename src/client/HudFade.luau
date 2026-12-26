--!strict
-- Fades the HUD out while there is a reason to (a held sheet, death, a camera shot) and back in when the last one goes.
-- Every screen under a display order goes, whoever made it (never the death screen, the touch controls or a screen
-- marked `ShotScreen`), and so does one that turns up or is switched on meanwhile. A faded screen is switched off and gets
-- its own transparencies back at once, so nothing can stay half faded; a value the game changes during a fade is left
-- as the game set it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FADE = 0.18 -- s, out, and back after a held sheet
local FADE_BACK = 0.4 -- s, back after a hide of everything

type Part = { at: Instance, prop: string, was: number, last: number }
type Fade = { parts: { Part }, level: number } -- level: 0 as the game drew it, 1 gone (and switched off)

local player = Players.LocalPlayer
local HudFade = {}

local fades: { [ScreenGui]: Fade } = {}
local watches: { RBXScriptConnection } = {}
local stepping: RBXScriptConnection? = nil
local reasons: { [string]: number } = {} -- why it is hidden, and under which display order
local hiding = false
local limit = 0
local seconds = FADE

local function propsOf(d: Instance): { string }
	if d:IsA("CanvasGroup") then
		return { "GroupTransparency" }
	elseif d:IsA("UIStroke") then
		return { "Transparency" }
	elseif not d:IsA("GuiObject") then
		return {}
	end
	local props = { "BackgroundTransparency" }
	if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
		table.insert(props, "TextTransparency")
		table.insert(props, "TextStrokeTransparency")
	elseif d:IsA("ImageLabel") or d:IsA("ImageButton") or d:IsA("ViewportFrame") then
		table.insert(props, "ImageTransparency")
	elseif d:IsA("ScrollingFrame") then
		table.insert(props, "ScrollBarImageTransparency")
	end
	return props
end

local function collect(parent: Instance, parts: { Part })
	for _, d in parent:GetChildren() do
		for _, prop in propsOf(d) do
			local was = (d :: any)[prop]
			if was < 1 then
				table.insert(parts, { at = d, prop = prop, was = was, last = was })
			end
		end
		if not d:IsA("CanvasGroup") then -- its group transparency already covers what is inside
			collect(d, parts)
		end
	end
end

local function apply(fade: Fade, level: number)
	for _, part in fade.parts do
		local at = part.at :: any
		if math.abs(at[part.prop] - part.last) < 1e-3 then
			part.last = part.was + (1 - part.was) * level
			at[part.prop] = part.last
		end
	end
end

-- Its owner may have closed a screen while it was hidden, which sends no signal (it was already off).
local function stillWanted(gui: ScreenGui): boolean
	if gui.Name == "Crosshair" then
		return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	end
	return not gui:GetAttribute("Shut")
end

-- Moves every fade on; returns true while one still has a way to go.
local function advance(by: number): boolean
	local busy = false
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for gui, fade in fades do
		if gui.Parent ~= playerGui then
			fades[gui] = nil
		elseif hiding and fade.level < 1 then
			if not gui.Enabled then -- the game itself switched it off: no longer ours to bring back
				apply(fade, 0)
				fades[gui] = nil
				continue
			end
			fade.level = math.min(fade.level + by, 1)
			if fade.level == 1 then
				gui.Enabled = false
				apply(fade, 0)
				table.clear(fade.parts)
			else
				apply(fade, fade.level)
				busy = true
			end
		elseif not hiding then
			if fade.level == 1 then
				if not stillWanted(gui) then
					fades[gui] = nil
					continue
				end
				collect(gui, fade.parts)
				gui.Enabled = true
			end
			fade.level = math.max(fade.level - by, 0)
			apply(fade, fade.level)
			if fade.level == 0 then
				fades[gui] = nil
			else
				busy = true
			end
		end
	end
	return busy
end

local function stop()
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function run(instant: boolean)
	stop()
	if instant or GuiService.ReducedMotionEnabled then
		advance(1)
		return
	end
	stepping = RunService.PreRender:Connect(function(dt: number)
		if not advance(dt / seconds) then
			stop()
		end
	end)
end

local function take(gui: ScreenGui)
	if not hiding or not gui.Enabled or gui.DisplayOrder >= limit or gui.Name == "TouchGui" or gui.Name == "Death" then
		return
	elseif gui:GetAttribute("ShotScreen") then
		return
	end
	local fade = fades[gui]
	if not fade then
		local parts: { Part } = {}
		collect(gui, parts)
		fades[gui] = { parts = parts, level = 0 }
	elseif fade.level == 1 then
		gui.Enabled = false -- switched back on by its system while hidden: it returns with the rest
	end
end

-- Hides every screen under display order `below` (none: every screen) until `reason` is shown again.
function HudFade.hide(reason: string, below: number?)
	reasons[reason] = below or math.huge
	limit = math.max(if hiding then limit else 0, reasons[reason])
	seconds = FADE
	local playerGui = player:WaitForChild("PlayerGui")
	if hiding then -- already watching: only take what the wider limit adds
		for _, gui in playerGui:GetChildren() do
			if gui:IsA("ScreenGui") then
				take(gui)
			end
		end
		run(false)
		return
	end
	hiding = true
	local function watch(gui: Instance)
		if gui:IsA("ScreenGui") then
			take(gui)
			table.insert(
				watches,
				gui:GetPropertyChangedSignal("Enabled"):Connect(function()
					take(gui)
					if not stepping then
						run(false)
					end
				end)
			)
		end
	end
	for _, gui in playerGui:GetChildren() do
		watch(gui)
	end
	table.insert(
		watches,
		playerGui.ChildAdded:Connect(function(gui)
			watch(gui)
			run(false)
		end)
	)
	run(false)
end

-- Drops `reason`. The HUD comes back when no other one stands.
function HudFade.show(reason: string, atOnce: boolean?)
	local below = reasons[reason]
	reasons[reason] = nil
	if not below or next(reasons) then
		return
	end
	hiding = false
	seconds = if below == math.huge then FADE_BACK else FADE
	for _, watch in watches do
		watch:Disconnect()
	end
	table.clear(watches)
	run(atOnce == true)
end

return HudFade
