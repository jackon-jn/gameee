--!strict
-- Falling rocks, the client half (docs/MVP-SPEC.md "Falling rocks"): the warning (a rumble, dust from the roof and the
-- golem's orange ring, full when the rock lands), then the rock itself. Looks and sound only; the server decides who is
-- hurt. The parts live as long as one fall.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rockfall = require(ReplicatedStorage.Shared.Rockfall)
local Feel = require(script.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Sounds)

local RING_COLOR = Color3.fromRGB(255, 90, 40) -- as the golem's ring: this ground is about to hurt
local STONE = Color3.fromRGB(96, 92, 88)
local ROCK = Vector3.new(4.2, 3.4, 3.8)
local DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds" -- built-in
local DUST_LEFT = 1.5 -- seconds the dust of the landing hangs
local SHAKE, SHAKE_RANGE = 0.35, 60

local function newPart(name: string, material: Enum.Material, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Material = material
	part.Color = color
	part.Transparency = transparency
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	return part
end

local function newDust(at: Vector3): (Attachment, ParticleEmitter)
	local holder = Instance.new("Attachment")
	holder.Name = "RockfallDust"
	holder.Parent = workspace.Terrain
	holder.WorldPosition = at
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = DUST_TEXTURE
	dust.Color = ColorSequence.new(STONE:Lerp(Color3.new(1, 1, 1), 0.4))
	dust.Rate = 14
	dust.Lifetime = NumberRange.new(0.8, 1.4)
	dust.Speed = NumberRange.new(2, 6)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0, -16, 0)
	dust.Size = NumberSequence.new(1, 3)
	dust.Transparency = NumberSequence.new(0.5, 1)
	dust.Parent = holder
	return holder, dust
end

local function fall(spot: Vector3, height: number, landsAt: number)
	if workspace:GetServerTimeNow() >= landsAt then
		return
	end
	local flat = CFrame.new(spot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local outer = newPart("RockfallRing", Enum.Material.Neon, RING_COLOR, 0.8)
	local fill = newPart("RockfallRing", Enum.Material.Neon, RING_COLOR, 0.5)
	outer.Shape, fill.Shape = Enum.PartType.Cylinder, Enum.PartType.Cylinder
	outer.Size = Vector3.new(0.2, Rockfall.RADIUS * 2, Rockfall.RADIUS * 2)
	outer.CFrame, fill.CFrame = flat, flat
	local rock = newPart("RockfallRock", Enum.Material.Slate, STONE, 0)
	rock.Size = ROCK
	local tilt = CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	outer.Parent, fill.Parent = workspace, workspace
	local holder, dust = newDust(spot + Vector3.new(0, height, 0))
	Sounds.play("Rumble", spot)

	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local left = landsAt - workspace:GetServerTimeNow()
		if left > 0 then
			local wide = Rockfall.RADIUS * 2 * math.clamp(1 - left / Rockfall.WARNING, 0.05, 1)
			fill.Size = Vector3.new(0.3, wide, wide)
			-- it lets go of the roof in time to land on the second: height = g t^2 / 2
			local gone = math.sqrt(2 * height / workspace.Gravity) - left
			if gone > 0 then
				local fallen = workspace.Gravity * gone * gone / 2
				rock.CFrame = CFrame.new(spot + Vector3.new(0, math.max(height - fallen, 0), 0)) * tilt
				rock.Parent = workspace
			end
			return
		end
		link:Disconnect()
		outer:Destroy()
		fill:Destroy()
		rock:Destroy()
		holder.WorldPosition = spot + Vector3.new(0, 1, 0)
		dust.Enabled = false
		dust:Emit(24)
		Sounds.play("StarImpact", spot)
		if not GuiService.ReducedMotionEnabled then
			Feel.shake(SHAKE, spot, SHAKE_RANGE)
		end
		task.delay(DUST_LEFT, holder.Destroy, holder)
	end)
end

local System = {}

function System.start()
	Net.onClient("Rockfall.Warn", fall)
end

return System
