--!strict
-- The first draw through the wielder's own eyes. The hand is out of the picture then, so the show stands in the view:
-- seven moments of the sword stand in a half circle, flat side to the eye, run together before it, and the whole sword
-- sinks to the corner where it is held between blows (`rest` of the pack), until the real one is there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Clips = require(ReplicatedStorage.Shared.WeaponPacks.ZeroSecond.Clips)

local Client = script.Parent.Parent.Parent
local EyesHold = require(Client.Systems.Combat.EyesHold)
local ViewAngle = require(Client.ViewAngle)

local Cut = require(script.Parent.Cut)
local Stage = require(script.Parent.Stage)

local Eyes = {}

local COUNT = 7
local STEP = math.rad(15) -- between two moments
local GATHER, FORMED = 0.9, 1.06 -- the same as for everyone else
local SINKS, HELD = 1.22, 1.75 -- the whole sword leaves the middle of the view, is in its corner
local ARRIVES = 0.24 -- seconds the real one takes to its corner once the clip is over
-- where the moments become one: right before the eye, flat side to it, from the lower right to the upper left
local MIDDLE = CFrame.new(1.5, -1.45, -3.4) * CFrame.Angles(0, math.rad(-14), math.rad(48))
local CLOSE = 0.6 -- its size there

function Eyes.own(char: Model): boolean
	return char == Players.LocalPlayer.Character and ViewAngle.first()
end

function Eyes.reveal(char: Model, rest: CFrame, scale: number)
	local _, yaw = workspace.CurrentCamera.CFrame:ToOrientation()
	local blow = char:GetAttribute("Attack")
	-- a blow, a block or another view ends the show at once
	local function over(): boolean
		return not char.Parent
			or char:GetAttribute("Attack") ~= blow
			or char:GetAttribute("Blocking") == true
			or not ViewAngle.first()
	end
	for i = 1, COUNT do
		local piece = Stage.take("Echo")
		if not piece then
			return
		end
		local from = 0.06 + 0.105 * (i - 1)
		local spot = CFrame.Angles(0, yaw - STEP * (i - (COUNT + 1) / 2), 0)
			* CFrame.new(0, -2, -6.6)
			* CFrame.Angles(math.rad(-6), 0, 0)
		local lit = false
		piece.part.Transparency = 1
		Stage.run(FORMED, function(t)
			if t < from or over() then
				piece.part.Transparency = 1
				return
			end
			local eye = workspace.CurrentCamera.CFrame
			local stands = CFrame.new(eye.Position) * spot
			if not lit then
				lit = true
				Cut.star((stands * CFrame.new(0, 3.6, 0)).Position, 1.3, false)
			end
			local pull = Stage.ease(t, GATHER, FORMED) ^ 2
			local rise = CFrame.new(0, -0.6 * (1 - Stage.ease(t, from, from + 0.07)), 0)
			piece.part.Transparency = 0.12
			piece.part.CFrame = Stage.at(piece, (stands * rise):Lerp(eye * MIDDLE, pull), 0.72 + (CLOSE - 0.72) * pull)
		end, function()
			Stage.give(piece)
		end)
	end
	local sword: { Stage.Piece } = {}
	for _, name in { "Blade", "Hilt" } do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 1
			table.insert(sword, piece)
		end
	end
	local whole = false
	local keys = Clips.moves.summon.keys
	local corner = keys[#keys][1] + ARRIVES
	-- the real one swings past the eye on its way to the hand: it is not drawn until it is in the corner
	local real: { any } = {}
	local tool = char:FindFirstChildOfClass("Tool")
	for _, thing in (tool or Instance.new("Folder")):GetDescendants() do
		if thing:IsA("BasePart") then
			table.insert(real, thing)
		end
	end
	Stage.run(corner, function(t)
		if not over() then
			for _, part in real do
				part.LocalTransparencyModifier = 1
			end
		end
		local seen = t >= FORMED and not over()
		if seen then
			local camera = workspace.CurrentCamera
			local eye = camera.CFrame
			local held = EyesHold.at(rest, eye, camera.ViewportSize, camera.FieldOfView, Vector3.zero)
			local sunk = Stage.ease(t, SINKS, HELD)
			local at = (eye * MIDDLE):Lerp(held, sunk)
			for _, piece in sword do
				piece.part.CFrame = Stage.at(piece, at, CLOSE + (1 - CLOSE) * sunk)
			end
			if not whole then
				whole = true
				local guard = at * CFrame.new(0, 0.9 * CLOSE, 0)
				Cut.star(guard.Position, 1.8, false)
				Cut.slivers(guard.Position, guard.YVector * 30, 14 * scale)
			end
		end
		for _, piece in sword do
			piece.part.Transparency = if seen then 0 else 1
		end
	end, function()
		for _, piece in sword do
			Stage.give(piece)
		end
	end)
end

return Eyes
