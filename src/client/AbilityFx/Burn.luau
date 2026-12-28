--!strict
-- What Fire does to a body, drawn from the attributes the server sets: flames while it burns, and every state that a later
-- blow uses (an ember, a hot weapon, wax, a climbing flame ...), so a player sees what there is to use.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Paint = require(script.Parent.Paint)
local Fade = require(script.Parent.Fade)

local Burn = {}

local EVERY = 0.1
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromHex("ffb347")
local SMOKE = Color3.fromHex("3a3532")
local FIRE = Paint.colors("Fire").main

type State = { value: any, things: { Instance } }
local shown: { [Model]: { [string]: State } } = {}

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

local function torso(body: Model): BasePart?
	local part = body:FindFirstChild("Torso") or body:FindFirstChild("HumanoidRootPart") or body.PrimaryPart
	return if part and part:IsA("BasePart") then part else nil
end

local function limb(body: Model, name: string): BasePart?
	local part = body:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else torso(body)
end

-- Particles born inside a part of the body until the state ends.
local function cloud(part: BasePart, preset: string, color: Color3, scale: number, rate: number): Instance
	local emitter = Kit.emitter(Paint.PUFF[preset], color, scale)
	emitter.Name = "Burn"
	emitter.Rate = rate
	emitter.Shape, emitter.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	emitter.Enabled = true
	emitter.Parent = part
	return emitter
end

local function lamp(part: BasePart, range: number, color: Color3): Instance
	local light = Instance.new("PointLight")
	light.Range, light.Color, light.Brightness, light.Shadows = math.min(range, 60), color, 1.6, false
	light.Parent = part
	return light
end

local function shine(body: Model, color: Color3, fill: number): Instance
	local highlight = Instance.new("Highlight")
	highlight.FillColor, highlight.FillTransparency = color, 1 - fill
	highlight.OutlineColor, highlight.OutlineTransparency = color, 0.3
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = body
	return highlight
end

-- What each state looks like, by the attribute the server sets. Every state that another blow uses can be seen.
local STATES: { [string]: (body: Model, part: BasePart, value: any) -> { Instance } } = {
	-- the own body burns low: tall flames would hide the fight in first person
	Fire = function(body, part)
		local own = body == Players.LocalPlayer.Character
		return { cloud(part, "fire", FIRE, if own then 0.6 else 1.2, if own then 6 else 22) }
	end,
	-- the bruiser's hunger, 1 to 4: every step is one more flame on the back
	Hunger = function(_, part, grown)
		return { cloud(part, "jet", FIRE, 0.25 + grown * 0.09, 5 + grown * 4), lamp(part, 6 + grown * 5, FIRE) }
	end,
	Aflame = function(_, part)
		return { cloud(part, "fire", FIRE, 1.1, 14), lamp(part, 25, FIRE) }
	end,
	Ember = function(body)
		local head = limb(body, "Head")
		return if head then { cloud(head, "ember", GOLD, 1.6, 26), lamp(head, 7, GOLD) } else {}
	end,
	Hot = function(body, _, heat)
		local arm = limb(body, "Right Arm")
		local color = if heat == 2 then Color3.new(1, 1, 1) else Color3.fromHex("ff3a1c")
		return if arm then { cloud(arm, "ember", color, 1.8, 30), lamp(arm, 6 + heat * 3, color) } else {}
	end,
	Glow = function(body)
		return { shine(body, Color3.fromHex("ff5a1c"), 0.45) }
	end,
	Climb = function(body, _, step)
		local at = limb(body, ({ "Left Leg", "Torso", "Head" })[step] or "Torso")
		return if at then { cloud(at, "fire", WHITE, 0.6 + step * 0.2, 26), lamp(at, 6 + step * 3, WHITE) } else {}
	end,
	Torch = function(_, part, wide)
		return { lamp(part, wide, GOLD) }
	end,
	Waxed = function(body)
		local head = limb(body, "Head")
		local all = { shine(body, Color3.fromHex("fff1cf"), 0.55) }
		if head then
			table.insert(all, cloud(head, "fire", FIRE, 0.7, 14))
		end
		return all
	end,
	Blinded = function(body)
		local head = limb(body, "Head")
		local all = if head then { cloud(head, "smoke", SMOKE, 0.6, 16) } else {}
		if body == Players.LocalPlayer.Character then
			local dark = Instance.new("ColorCorrectionEffect")
			dark.Brightness, dark.Contrast, dark.Saturation = -0.45, -0.3, -0.6
			dark.Parent = Lighting
			table.insert(all, dark)
		end
		return all
	end,
	-- a friend's Campfire has saved this one: ash stays on the head while it cannot save them again
	Ash = function(body)
		local head = limb(body, "Head")
		return if head then { cloud(head, "ember", Color3.fromHex("8d8379"), 1.4, 12) } else {}
	end,
	-- red, orange, white: how far the hearth reaches and how hard it will strike
	Heated = function(body, part, heat)
		local color = ({ Color3.fromHex("ff3a1c"), Color3.fromHex("ff8a2a"), WHITE })[heat] or WHITE
		return { shine(body, color, 0.15 + 0.15 * heat), lamp(part, 14 + heat * 10, color) }
	end,
	-- the smoke hides everyone, but its owner sees who chokes. ponytail: only the owner, friends too once there are parties
	Outlined = function(body, _, owner)
		local own = Players.LocalPlayer.Character
		if not own or own.Name ~= owner then
			return {}
		end
		local line = shine(body, GOLD, 0) :: Highlight
		line.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		return { line }
	end,
}

local function clear(state: State)
	for _, thing in state.things do
		if thing:IsA("ParticleEmitter") then
			thing.Enabled = false
			Debris:AddItem(thing, thing.Lifetime.Max)
		else
			thing:Destroy()
		end
	end
end

local function read(body: Model, name: string): any
	if name ~= "Fire" then
		return body:GetAttribute(name)
	end
	local layers = body:GetAttribute("Layers")
	return if type(layers) == "string" and string.find(layers, "Fire=") then true else nil
end

function Burn.start()
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for body, states in shown do
				if not body.Parent then
					for _, state in states do
						clear(state)
					end
					shown[body] = nil
				end
			end
			Fade.each(function(body)
				local states: { [string]: State } = shown[body] or {}
				for name, draw in STATES do
					local value, state = read(body, name), states[name]
					if value ~= (if state then state.value else nil) then
						if state then
							clear(state)
							states[name] = nil
						end
						local part = torso(body)
						if value and part then
							states[name] = { value = value, things = draw(body, part, value) }
						end
					end
				end
				shown[body] = states
			end)
		end
	end)
end

return Burn
