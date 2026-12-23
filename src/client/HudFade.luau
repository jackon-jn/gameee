--!strict
-- Fades the HUD out while a sheet is held (HeldPaper) and back in after it. Every screen under a display order goes,
-- whoever made it, and so does one that turns up or is switched on meanwhile. A faded screen is switched off and gets
-- its own transparencies back at once, so nothing can stay half faded; a value the game changes during a fade is left
-- as the game set it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FADE = 0.18 -- s
-- Temporary test buttons drawn above everything: they go too, or they would cover the sheet. Drop with the tools.
local DEV_SCREENS = { DevClock = true, WeaponLab = true }

type Part = { at: Instance, prop: string, was: number, last: number }
type Fade = { parts: { Part }, level: number } -- level: 0 as the game drew it, 1 gone (and switched off)

local player = Players.LocalPlayer
local HudFade = {}

local fades: { [ScreenGui]: Fade } = {}
local watches: { RBXScriptConnection } = {}
local stepping: RBXScriptConnection? = nil
local hiding = false
local limit = 0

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
		if not advance(dt / FADE) then
			stop()
		end
	end)
end

local function take(gui: ScreenGui)
	local over = gui.DisplayOrder >= limit and not DEV_SCREENS[gui.Name]
	if not hiding or not gui.Enabled or over or gui.Name == "TouchGui" then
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

-- Hides every screen under display order `below` until show.
function HudFade.hide(below: number)
	hiding = true
	limit = below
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
	local playerGui = player:WaitForChild("PlayerGui")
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

function HudFade.show(instant: boolean)
	hiding = false
	for _, watch in watches do
		watch:Disconnect()
	end
	table.clear(watches)
	run(instant)
end

return HudFade
