--!strict
-- Draws every ability on this client. The server tells what happened (Abilities.Fx); this finds the look that belongs to
-- it, makes the Fx object it paints with (Paint), moves what flies or follows, and ends what lasts.
-- Looks: Looks/<Type>[ability][look name], else Default[look name], else Default[the shape it is based on].
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local Net = require(ReplicatedStorage.Shared.Net)

local Kit = require(script.Parent.FireballFx.Kit)

local Body = require(script.Body)
local Flames = require(script.Flames)
local Forge = require(script.Forge)
local SkyAim = require(script.SkyAim)
local Fade = require(script.Fade)
local Creatures = require(script.Creatures)
local Default = require(script.Default)
local Paint = require(script.Paint)
local SoundBank = require(script.SoundBank)

type Data = { [string]: any }
type Look = (Paint.Fx) -> ()

local FAR, GONE = 80, 220 -- studs from the camera: fewer particles, nothing at all
local CORE_GAP = 0.4 -- seconds between two white cores, whichever body they are on: never more than 3 flashes a second
local LATE = 0.6 -- seconds after its time a lasting look ends by itself when the server never said so

local AbilityFx = {}
local player = Players.LocalPlayer
local looks: { [string]: { [string]: Look } } = {} -- [ability or reaction name]
local live: { [number]: Paint.Fx } = {}

-- The type whose colours and sounds a name uses, and its palette.
local function kindOf(name: string): string
	local ability = Abilities.BY_NAME[name]
	return if ability then ability.type else name
end

for pair, name in Abilities.REACTIONS :: { [string]: string } do
	local first, second = string.match(pair, "^(%a+)%+(%a+)$")
	local a, b = Paint.colors(first or ""), Paint.colors(second or "")
	Paint.PALETTE[name] = { core = a.core, main = a.main:Lerp(b.main, 0.35), deep = b.deep, accent = b.main }
end
Paint.PALETTE.Guard = Paint.PALETTE.Light

local function lookOf(name: string, look: string, base: string?): Look?
	local own = looks[name]
	local defaults = Default :: any
	return (own and own[look]) or defaults[look] or (base and ((own and own[base]) or defaults[base]))
end

local function rootOf(body: any): BasePart?
	if typeof(body) == "Instance" and body:IsA("Model") then
		return (body:FindFirstChild("HumanoidRootPart") or body.PrimaryPart) :: BasePart?
	end
	return nil
end

-- A place the server named: a point, a body, or the id of a thing that lives here.
local function placeOf(where: any): Paint.Place?
	if type(where) == "number" then
		local fx = live[where]
		return if fx then fx.part else nil
	elseif typeof(where) == "Vector3" or typeof(where) == "Instance" then
		return where :: any
	end
	return nil
end

local function flatLook(body: Model): Vector3
	local root = rootOf(body)
	local ahead = if root then root.CFrame.LookVector * Vector3.new(1, 0, 1) else Vector3.zero
	return if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.zAxis
end

-- Moves fx.part along the flight the server computes too (Cast.stepShot).
local function fly(fx: Paint.Fx)
	local data = fx.data
	fx:each(nil, function(_, dt): boolean?
		local at, velocity = fx.part.Position, data.velocity :: Vector3
		local home = Paint.where(data.target)
		if home and data.turn then
			local want = home - at
			if want.Magnitude > 0.5 then
				local way = velocity.Unit:Lerp(want.Unit, math.min(1, dt * data.turn))
				velocity = (if way.Magnitude > 0.01 then way.Unit else want.Unit) * velocity.Magnitude
			end
		end
		velocity -= Vector3.yAxis * (data.gravity or 0) * dt
		data.velocity = velocity
		at += velocity * dt
		fx.at = at
		if velocity.Magnitude > 0.1 then
			fx.dir = velocity.Unit
			fx.part.CFrame = CFrame.lookAlong(at, velocity)
		else
			fx.part.Position = at
		end
		return nil
	end)
end

-- The part of a wall or a summon. The message can come before the body does, so it is also looked up by its number.
local function bodyOf(data: Data): BasePart?
	local things = workspace:FindFirstChild("AbilityThings")
	for _, model in if things and data.thing then things:GetChildren() else {} do
		if model:IsA("Model") and model:GetAttribute("Thing") == data.thing then
			return model.PrimaryPart
		end
	end
	return nil
end

-- Keeps fx.part with what it belongs to: a body, another thing, a part, or on its way from one point to another.
local function follow(fx: Paint.Fx)
	local data = fx.data
	local part: BasePart? = data.part
	local host = data.host or data.target
	local late = part == nil and (data.base == "minion" or data.base == "wall")
	-- A body as `to` is where a line ends, except for a thing that flies to it.
	local from = fx.at
	local to: any = if typeof(data.to) == "Vector3" or data.base == "zone" then data.to else nil
	if not part and not late and not host and not to then
		return
	end
	fx:each(nil, function(_, _, age): boolean?
		local at: Vector3?
		if late and not part then
			part = bodyOf(data)
		end
		if part and part.Parent then
			fx.part.CFrame = part.CFrame
			at = part.Position
		elseif host then
			at = Paint.where(placeOf(host))
		elseif to then
			local goal = Paint.where(placeOf(to))
			at = goal and from:Lerp(goal, math.min(1, age / math.max(fx.time, 0.1)))
		end
		if at then
			fx.at = at
			fx.part.Position = at
		end
		return nil
	end)
end

local function drawn(look: Look, fx: Paint.Fx)
	local ok, err = xpcall(look :: any, debug.traceback, fx)
	if not ok then
		warn(`[AbilityFx] {fx.name}, {fx.look}: {err}`)
	end
end

local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when a body last got a burst
local coreAt = 0 -- when the last white core was drawn

-- What every ability shares, on top of its own drawing: the type's circle opens under the caster, and a drawn burst
-- cracks open on whoever is hit. Bigger for costly abilities and heavy blows.
-- Abilities played by hand (in hand, placed, steered) are solid fire from end to end (Forge) and get none of it.
local function flourish(fx: Paint.Fx, look: string)
	local ability = Abilities.BY_NAME[fx.name]
	if ability and (ability.move.ready or ability.move.place or ability.move.dive) then
		return
	end
	if look == "cast" and ability then
		local size = 6 + math.min(ability.mana, 50) * 0.12
		fx:sigil({ size = size, from = 0.15, time = 0.75, fadeIn = 0.08, fadeOut = 0.45, spin = 150 })
		fx:ring({ from = 1, to = size * 0.6, time = 0.3, thick = 0.12, color = fx.c.accent })
	elseif fx.data.base == "hit" and fx.target then
		local now, damage = os.clock(), fx.data.damage or 0
		local small = damage < 8
		if damage <= 0 or now - (struck[fx.target] or 0) < (if small then 0.5 else 0.12) then
			return
		end
		struck[fx.target] = now
		-- Far blows are drawn bigger, so they still read on screen.
		local camera = workspace.CurrentCamera
		local gap = if camera then (camera.CFrame.Position - fx.at).Magnitude else 0
		local size = math.clamp(3 + damage * 0.12, 3.5, 9) * math.clamp(gap / 28, 1, 1.8)
		local common = { at = fx.at, face = true, from = 0.35, fadeIn = 0.03, turn = math.random(0, 359) }
		-- a dark rim behind and a white core in front for the first frames, so the star reads on any ground; the core is a
		-- flash: not with Reduced Motion
		local eye = if camera then (camera.CFrame.Position - fx.at).Unit else Vector3.zAxis
		local rim: any = table.clone(common)
		rim.size, rim.time, rim.fadeOut, rim.color = size * 1.15, 0.24, 0.14, Color3.fromRGB(40, 28, 60)
		rim.glow, rim.offset = 1, eye * -0.1
		fx:flat("impactBurst", rim)
		if now - coreAt >= CORE_GAP and not GuiService.ReducedMotionEnabled then
			coreAt = now
			local core: any = table.clone(common)
			core.size, core.time, core.fadeIn, core.fadeOut = size, 0.05, 0.01, 0.01
			core.color, core.glow, core.offset = Color3.fromRGB(255, 250, 235), 1, eye * 0.1
			fx:flat("impactBurst", core)
		end
		local burst: any = table.clone(common)
		burst.size, burst.time, burst.fadeOut, burst.color = size, 0.24, 0.14, fx.c.main
		fx:flat("impactBurst", burst)
		if not small then
			local ring: any = table.clone(common)
			ring.size, ring.time, ring.fadeOut, ring.color = size * 1.35, 0.32, 0.22, fx.c.accent
			fx:flat("ringBroken", ring)
			-- a touch screen draws half of what is asked (fx.scale): 8 gives its 4
			local streaks = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 8 else 6
			fx:puff("streak", { at = fx.at, amount = streaks, dir = fx.dir, color = fx.c.accent })
		end
	end
end

-- Shows one event. Also used for what the local player casts, before the server answers.
function AbilityFx.show(caster: Model, name: string, look: string, id: number, data: Data): Paint.Fx?
	local draw = lookOf(name, look, data.base)
	local root = rootOf(caster)
	local kind = kindOf(name)
	local target: Model? = if typeof(data.target) == "Instance" and data.target:IsA("Model") then data.target else nil
	local at: Vector3 = (if typeof(data.at) == "Vector3" then data.at else nil)
		or (if typeof(data.from) == "Vector3" and look ~= "hit" and data.base ~= "hit" then data.from else nil)
		or Paint.where(target)
		or (if root then root.Position else Vector3.zero)
	local aim = data.to or data.aim or Paint.where(target)
	local to: Vector3 = if typeof(aim) == "Vector3" then aim else at
	local dir: Vector3 = data.dir or data.velocity or Vector3.zero
	if dir.Magnitude < 0.01 then
		local from = if typeof(data.from) == "Vector3" then data.from elseif root then root.Position else at
		dir = to - from
	end
	dir = if dir.Magnitude > 0.05 then dir.Unit elseif root then flatLook(caster) else Vector3.zAxis

	local mine = caster == player.Character
	local camera = workspace.CurrentCamera
	local gap = if camera then (camera.CFrame.Position - at).Magnitude else 0
	local lasting = data.thing ~= nil or (data.velocity ~= nil and look ~= "turn")
	if not mine and gap > (if lasting then GONE * 1.5 else GONE) then
		return nil
	end
	local part = Kit.part("AbilityFx")
	part.CFrame = CFrame.lookAlong(at, dir, if math.abs(dir.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis)
	local fx = Paint.new({
		caster = caster,
		mine = mine,
		name = name,
		kind = kind,
		look = look,
		id = data.thing or data.shot or id,
		at = at,
		to = to,
		dir = dir,
		radius = data.radius or 4,
		time = data.time or 0,
		target = target,
		data = data,
		c = Paint.colors(kind),
		part = part,
		lasting = lasting,
		alive = true,
		how = nil,
		scale = (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1)
			* (if gap > FAR and not mine then 0.4 else 1),
		ends = {},
	})
	if data.a or data.b then -- a link: its two ends as places that move
		local a, b = data.a, data.b
		data.a = function()
			return Paint.where(placeOf(a))
		end
		data.b = function()
			return Paint.where(placeOf(b))
		end
	end
	if lasting then
		local old = live[fx.id]
		if old then
			old:stop()
		end
		live[fx.id] = fx
		fx:onEnd(function()
			if (live[fx.id] :: any) == fx then
				live[fx.id] = nil
			end
		end)
		if data.velocity then
			fly(fx)
		else
			follow(fx)
		end
		if fx.time > 0 then
			task.delay(fx.time + LATE + (if look == "charge" then 1.5 else 0), function()
				fx:stop()
			end)
		end
	else
		task.delay(math.max(fx.time, 0.5) + 3, function()
			part:Destroy()
		end)
	end
	if draw then
		drawn(draw, fx)
	end
	flourish(fx, look)
	return fx
end

-- When this player's own cast (or throw, lob...) was last shown ahead of the server's word, per ability and look.
local predicted: { [string]: number } = {}

function AbilityFx.predict(caster: Model, name: string, data: Data, look: string?)
	local what = look or "cast"
	predicted[name .. what] = os.clock()
	AbilityFx.show(caster, name, what, 0, data)
end

-- True once for a look that `predict` has already shown.
local function foreseen(name: string, look: string): boolean
	local at = predicted[name .. look]
	predicted[name .. look] = nil
	return at ~= nil and os.clock() - at < 2
end

local function onEvent(caster: Model?, name: string, look: string, id: number, data: Data)
	-- What ends or moves something already shown must work after its caster is gone.
	if look == "end" then
		if caster and caster.Parent then
			Body.release(caster, name)
		end
		local fx = live[id]
		if fx then
			if typeof(data.at) == "Vector3" and not fx.data.target then
				fx.at = data.at
			end
			fx:stop(data.how)
		end
		return
	elseif look == "turn" then
		local fx = live[data.shot]
		if fx then
			fx.part.Position = data.at
			fx.data.velocity, fx.data.target = data.velocity, data.target
		end
	elseif look == "steer" then
		local fx = live[data.thing]
		if fx then
			fx.data.goal = data.at
		end
		return
	elseif look == "shotEnd" then
		local flying = live[data.shot]
		if flying then
			flying.at = data.at
			flying.part.Position = data.at
			flying:stop()
		end
		look = (data.of or "shot") .. "End"
		data.base = "shotEnd"
	end
	if not caster or not caster.Parent then
		if look == "kilnEnd" and live[data.thing] then
			live[data.thing]:stop()
		end
		return
	end
	local mine = caster == player.Character
	if mine and foreseen(name, look) then
		return -- shown the moment the key went down (Systems/Abilities)
	elseif look == "cast" then
		local ability = Abilities.BY_NAME[name]
		Body.play(caster, name, ability ~= nil and ability.move.channel ~= nil)
	elseif look == "charge" then
		if not mine then
			Body.play(caster, name, true)
		end
	elseif look == "throw" or look == "lob" then
		Body.phase(caster, name, look)
	elseif look == "raise" then
		Body.phase(caster, name, look, (Abilities.BY_NAME[name].move.channel or 0) + 1)
	elseif look == "dive" then
		Body.phase(caster, name, "rise", Casting.RISE + Casting.HOVER + 1)
	elseif look == "ignite" then
		Body.phase(caster, name, "fall", data.time + 0.4)
	elseif look == "diveEnd" then
		Body.phase(caster, name, "land")
	elseif look == "release" or look == "away" or look == "kilnEnd" or look == "fall" then
		Body.release(caster, name)
	elseif look == "again" and not mine then
		Body.play(caster, name)
	end
	AbilityFx.show(caster, name, look, id, data)
end

function AbilityFx.start()
	for role, variants in SoundBank do
		Kit.SOUNDS[role] = variants :: any
	end
	-- first: a mesh needs more of the memory budget at once than any picture
	task.spawn(function()
		Flames.start()
		Creatures.start()
	end)
	Paint.start()
	Body.start()
	Forge.start()
	SkyAim.start()
	Fade.start()
	for _, file in script.Looks:GetChildren() do
		if file:IsA("ModuleScript") then
			local ok, all = pcall(require :: any, file)
			if ok then
				for name, list in all do
					looks[name] = list
				end
			else
				warn(`[AbilityFx] {file.Name} failed to load: {all}`)
			end
		end
	end
	Net.onClient("Abilities.Fx", onEvent)
end

return AbilityFx
