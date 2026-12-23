--!strict
-- The camera work of an anime finishing blow, for the one who strikes only: a kick of the lens. No filter over the
-- picture: it stays clear in a weapon fight.
-- Nothing here plays with reduced motion on.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ViewAngle = require(script.Parent.Parent.ViewAngle)

local Cinema = {}

local player = Players.LocalPlayer

local function mine(char: Model): boolean
	return char == player.Character and not GuiService.ReducedMotionEnabled
end

-- The lens: narrows by `pull` degrees over `hold` seconds, snaps `kick` degrees wide and settles.
local lens = 0 -- degrees now on the normal view angle
local turnOf = 0
function Cinema.lens(char: Model, pull: number, hold: number, kick: number)
	if not mine(char) then
		return
	end
	turnOf += 1
	local turn, start = turnOf, os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		if turn ~= turnOf then
			link:Disconnect() -- a newer blow took the lens over, degrees and all
			return
		end
		local t = os.clock() - start
		local goal = if t < hold then -pull * math.sin(t / hold * math.pi / 2) else kick * math.exp(-9 * (t - hold))
		if t > hold + 0.7 then
			goal = 0
			link:Disconnect()
		end
		ViewAngle.setBase(ViewAngle.base() - lens + goal)
		lens = goal
	end)
end

return Cinema
