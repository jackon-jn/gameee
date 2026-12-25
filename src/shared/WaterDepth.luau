--!strict
-- Studs of terrain water over a point, or nil when the point is dry. Reads the voxel column above it, so lakes work
-- and an air pocket under the sea stays dry. `up`: how far over the point to look, where the full depth is not needed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.DepthConfig)

local CELL = 4

local function depthAt(at: Vector3, up: number?): number?
	local low = Vector3.new(at.X // CELL, at.Y // CELL, at.Z // CELL) * CELL
	local region = Region3.new(low, low + Vector3.new(CELL, up or Config.READ_UP, CELL))
	local cells = (Workspace.Terrain:ReadVoxelChannels(region, CELL, { "LiquidOccupancy" }) :: any).LiquidOccupancy
	local column = {}
	for i, row in cells[1] do
		column[i] = row[1]
	end
	local surface = Config.surfaceOf(column, low.Y)
	return if surface and surface > at.Y then surface - at.Y else nil
end

return depthAt
