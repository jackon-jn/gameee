--!strict
-- The white inside the clouds: two unlit sheets that stay in front of the camera, the far one solid at full depth, so
-- the change of sky behind them is never seen. Follows the camera every frame, but only while the eye is in the clouds.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local STEP = "CloudWhiteout"
local SHEETS = { { away = 45, share = 0.45 }, { away = 160, share = 1 } } -- studs ahead; how solid at full depth
-- Neon comes out about 1.8 times brighter than its colour here, and past white the screen burns out
local NIGHT, DAY, LOW_SUN = Color3.fromRGB(62, 66, 88), Color3.fromRGB(132, 135, 148), Color3.fromRGB(138, 131, 134)

local Whiteout = {}

local sheets: { Part } = {}
local shown = false

local function follow()
	local camera = Workspace.CurrentCamera
	if camera then
		for i, sheet in sheets do
			sheet.CFrame = camera.CFrame * CFrame.new(0, 0, -SHEETS[i].away)
		end
	end
end

local function build()
	for _, spec in SHEETS do
		local sheet = Instance.new("Part")
		sheet.Name = "CloudWhite"
		sheet.Anchored = true
		sheet.CanCollide, sheet.CanQuery, sheet.CanTouch, sheet.CastShadow = false, false, false, false
		sheet.Material = Enum.Material.Neon -- unlit: the sheet must not shade with the view direction
		sheet.Size = Vector3.new(spec.away * 8, spec.away * 5, 0.2) -- fills an ultra-wide screen at a widened view
		table.insert(sheets, sheet)
	end
end

-- `mist` 0 to 1: how deep in the clouds. `day` 0 to 1, `low` 0 to 1: how golden the sun is.
function Whiteout.update(mist: number, day: number, low: number)
	if mist <= 0 then
		if shown then
			shown = false
			RunService:UnbindFromRenderStep(STEP)
			for _, sheet in sheets do
				sheet.Parent = nil
			end
		end
		return
	end
	if #sheets == 0 then
		build()
	end
	local colour = NIGHT:Lerp(DAY:Lerp(LOW_SUN, low), day)
	for i, sheet in sheets do
		sheet.Color = colour
		sheet.Transparency = 1 - mist * SHEETS[i].share
	end
	if not shown then
		shown = true
		follow()
		for _, sheet in sheets do
			sheet.Parent = Workspace
		end
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, follow)
	end
end

return Whiteout
