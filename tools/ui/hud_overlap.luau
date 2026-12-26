-- Every drawn HUD box on screen and each pair that intersects. Run it in the CLIENT datamodel of a playtest (Studio
-- execute_luau), once per state and once per screen: 667x375, 749x388, 844x390, 932x430, 1920x1080. It hides the dev
-- test buttons first (client only). A box inside a CanvasGroup that has faded out is not drawn and is not counted.
local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function drawn(g: GuiObject): boolean
	if g:IsA("TextLabel") or g:IsA("TextButton") then
		if (g :: any).Text ~= "" and g.TextTransparency < 0.9 then
			return true
		end
	end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and g.ImageTransparency < 0.9 and g.Image ~= "" then
		return true
	end
	return g.BackgroundTransparency < 0.9
end

local boxes = {}
local view = workspace.CurrentCamera.ViewportSize
local function walk(node: Instance, gui: ScreenGui)
	for _, child in node:GetChildren() do
		if child:IsA("GuiObject") then
			if not child.Visible then
				continue
			end
			if child:IsA("CanvasGroup") and child.GroupTransparency > 0.9 then
				continue
			end
			if
				child.Name:match("Soul")
				or child.Name:match("Sun")
				or child.Name:match("DEV")
				or child.Name:match("ADM")
			then
				child.Visible = false
				continue
			end
			local s = child.AbsoluteSize
			-- a full-screen veil or shade is not a box
			if drawn(child) and s.X > 1 and s.Y > 1 and not (s.X >= view.X * 0.9 and s.Y >= view.Y * 0.5) then
				table.insert(boxes, {
					gui = gui.Name,
					name = child:GetFullName():match("PlayerGui%.(.+)$"),
					p = child.AbsolutePosition,
					s = s,
				})
				continue
			end
		end
		walk(child, gui)
	end
end
for _, gui in playerGui:GetChildren() do
	if
		gui:IsA("ScreenGui")
		and gui.Enabled
		and gui.Name ~= "TouchGui"
		and not gui.Name:match("Dev")
		and not gui.Name:match("Admin")
	then
		walk(gui, gui)
	end
end

local out = { `view {view.X}x{view.Y}, {#boxes} boxes` }
for i, a in boxes do
	table.insert(out, `  {a.name} [{math.floor(a.p.X)},{math.floor(a.p.Y)} {math.floor(a.s.X)}x{math.floor(a.s.Y)}]`)
	for j = i + 1, #boxes do
		local b = boxes[j]
		local x = math.min(a.p.X + a.s.X, b.p.X + b.s.X) - math.max(a.p.X, b.p.X)
		local y = math.min(a.p.Y + a.s.Y, b.p.Y + b.s.Y) - math.max(a.p.Y, b.p.Y)
		if x > 1 and y > 1 then
			table.insert(out, `OVERLAP {a.name} x {b.name} by {math.floor(x)}x{math.floor(y)}`)
		end
	end
end
return table.concat(out, "\n")
