--!strict
-- Flames on every body that carries Fire layers (attribute Layers, set by the server): more and taller with each layer, blue
-- at the most. They go out when the layers run out or an ability takes them, so a player sees what there is to use.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Abilities = require(game:GetService("ReplicatedStorage").Shared.Abilities)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Paint = require(script.Parent.Paint)
local Fade = require(script.Parent.Fade)

local Burn = {}

local EVERY = 0.1
local BLUE = Color3.fromHex("3f8cff")

type Flame = { n: number, emitter: ParticleEmitter }
local flames: { [Model]: Flame } = {}

-- Fire on a box that the caller moves; it goes on burning where the box has been. The answer puts it out.
function Burn.on(size: Vector3, tall: number, rate: number, preset: string?): (BasePart, () -> ())
	local part = Kit.part("Burning")
	part.Size = size
	local all = {}
	for i, name in { preset or "fire", "ember" } do
		local emitter = Kit.emitter(Paint.PUFF[name], Paint.colors("Fire").main, if i == 1 then tall else 1)
		emitter.Shape, emitter.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		emitter.Rate = if i == 1 then rate else rate * 0.3
		emitter.Enabled = true
		emitter.Parent = part
		all[i] = emitter
	end
	return part, function()
		for _, emitter in all do
			emitter.Enabled = false
		end
		Debris:AddItem(part, 2)
	end
end

-- Fire that flies along with the shot of a far weapon while its owner's weapon burns. ponytail: only Fire has a look, a
-- table by element when Water gets one.
function Burn.shot(char: Model, small: boolean): (BasePart?, () -> ())
	local owner = Players:GetPlayerFromCharacter(char)
	if owner and owner:GetAttribute("Element") == "Fire" then
		return Burn.on(Vector3.one * 0.4, if small then 0.35 else 0.8, 80, "jet")
	end
	return nil, function() end
end

local function douse(body: Model)
	local flame = flames[body]
	if flame then
		flames[body] = nil
		flame.emitter.Enabled = false
		Debris:AddItem(flame.emitter, flame.emitter.Lifetime.Max)
	end
end

local function light(body: Model, n: number)
	local root = body:FindFirstChild("Torso") or body:FindFirstChild("HumanoidRootPart") or body.PrimaryPart
	if not (root and root:IsA("BasePart")) then
		return
	end
	-- the own body burns low: tall flames would hide the fight in first person
	local own = body == Players.LocalPlayer.Character
	local tall = if own then 0.6 else 0.9 + 0.1 * n
	local color = if n >= Abilities.LAYERS then BLUE else Paint.colors("Fire").main
	local emitter = Kit.emitter(Paint.PUFF.fire, color, tall)
	emitter.Name = "Burn"
	emitter.Rate = if own then 6 else 6 + 5 * n
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Enabled = true
	emitter.Parent = root
	flames[body] = { n = n, emitter = emitter }
end

function Burn.start()
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for body in flames do
				if not body.Parent then
					flames[body] = nil
				end
			end
			Fade.each(function(body)
				local layers = body:GetAttribute("Layers")
				local n = if type(layers) == "string" then tonumber(string.match(layers, "Fire=(%d+)")) or 0 else 0
				local flame = flames[body]
				if n ~= (if flame then flame.n else 0) then
					douse(body)
					if n > 0 then
						light(body, n)
					end
				end
			end)
		end
	end)
end

return Burn
