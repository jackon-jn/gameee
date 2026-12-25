--!strict
-- The people of the hub as this player sees them (docs/MVP-SPEC.md "Civilians and guards"). The server writes where
-- each person walks from, to and when; here a figure follows that line on the server's clock, moves its limbs, speaks
-- and talks. Only people near the camera are drawn, and nothing runs while there are none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Banners = require(script.Parent.Banners)
local Bubbles = require(script.Bubbles)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Figures = require(script.Figures)
local Kneel = require(script.Kneel)
local Net = require(ReplicatedStorage.Shared.Net)
local R6Pose = require(script.Parent.Parent.R6Pose)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local Seal = require(script.Seal)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Sounds = require(script.Parent.Parent.Sounds)
local Greeting = require(script.Greeting)
local Talk = require(script.Talk)
local Theme = require(script.Parent.Parent.Theme)
local Villages = require(ReplicatedStorage.Shared.Villages)

local SMOOTH = 12 -- how fast a figure closes on its line; hides the joints between legs
local SNAP = 25 -- studs off its line at which a figure jumps there instead
local TURN = 8
local STRIDE = 4.5 -- studs in one cycle of CivilianWalk
local THINK = 0.5 -- seconds between two looks at who speaks or salutes
local SALUTE = { range = 20, every = 30 } -- studs to a hero, seconds between two salutes by one guard
local PAY_WITHIN = 6 -- seconds for the second press that pays a debt
-- In the arms of whoever carries them: in front of the chest, lying across (R6Pose "Carried" lies along Z).
local IN_ARMS = CFrame.new(0, 0.4, -1.5) * CFrame.Angles(0, math.pi / 2, 0)

type Vis = {
	model: Model, -- the server's hidden body
	root: BasePart,
	id: string,
	role: string,
	look: Config.Look,
	folk: Figures.Folk?, -- villagers only
	keeper: boolean, -- sells at a stall: the prompt is the server's
	from: Vector3,
	to: Vector3,
	t0: number,
	speed: number,
	facing: number,
	state: string,
	leader: number?, -- UserIds
	carrier: number?,
	figure: Figures.Figure?,
	shown: boolean,
	pos: Vector3,
	yaw: number,
	playing: { [string]: number }, -- motions running on the figure and their pace
	holding: Model?, -- the character whose arms are held out for them
	speakAt: number,
	saluteAt: number,
	changed: RBXScriptConnection?,
}

local player = Players.LocalPlayer
local active: { [Model]: Vis } = {}
local folder: Folder
local stepping: RBXScriptConnection? = nil
local payUntil = 0

local function angleLerp(a: number, b: number, t: number): number
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * t
end

local function rootOf(who: Player?): BasePart?
	local character = who and who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function motion(v: Vis, figure: Figures.Figure, name: string, rate: number?)
	if v.playing[name] == rate then
		return
	end
	v.playing[name] = rate :: any
	if rate then
		R6Pose.play(figure.model, name, rate)
	else
		R6Pose.stop(figure.model, name)
	end
end

local function hold(v: Vis, character: Model?)
	if v.holding == character then
		return
	end
	if v.holding then
		R6Pose.stop(v.holding, "CarryHold")
	end
	v.holding = character
	if character then
		R6Pose.play(character, "CarryHold")
	end
end

local function show(v: Vis, figure: Figures.Figure, on: boolean)
	v.shown = on
	table.clear(v.playing) -- R6Pose forgets a figure that leaves the world
	if not on then
		Bubbles.hush(figure.root)
	end
	figure.model.Parent = if on then folder else nil
	if on then
		for _, part in figure.model:GetChildren() do
			if part:IsA("BasePart") then
				part.CanCollide = false -- the engine turns the torso solid with every entry; it would shove the carrier along
			end
		end
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local ease = 1 - math.exp(-SMOOTH * dt)
	local built = false
	for _, v in active do
		local at, moving = v.root.Position, false
		local arms: BasePart? = nil
		if v.carrier then
			arms = rootOf(Players:GetPlayerByUserId(v.carrier))
			at = if arms then arms.Position else at
		else
			at, moving = Config.positionAt(v.from, v.to, v.t0, v.speed, now)
		end
		local distance = (at - eye).Magnitude
		local near = distance < Config.DRAW and v.state ~= "Gone" and (v.carrier == nil or arms ~= nil)
		if near and v.figure == nil and not built then
			built = true -- one a frame
			v.figure = Figures.build(v.role, v.look, v.folk)
		end
		local figure = v.figure
		if figure == nil then
			continue
		end
		local cf: CFrame
		if arms then
			cf = arms.CFrame * IN_ARMS
			v.pos = at
		else
			v.pos = if near ~= v.shown or (at - v.pos).Magnitude > SNAP then at else v.pos:Lerp(at, ease)
			v.yaw = angleLerp(v.yaw, v.facing, math.min(1, dt * TURN))
			local float = if figure.hover then figure.hover + math.sin(os.clock() * 3 + v.t0) * 0.25 else 0
			cf = CFrame.new(v.pos + Vector3.new(0, figure.height + float, 0)) * CFrame.Angles(0, v.yaw, 0)
		end
		if near ~= v.shown then
			if near then
				figure.model:PivotTo(cf) -- every limb, before the joints take over
			end
			show(v, figure, near)
		end
		if not near then
			hold(v, nil)
			continue
		end
		if figure.root.CFrame ~= cf then
			figure.root.CFrame = cf
		end
		local lively = distance < Config.ANIMATE
		motion(v, figure, "CivilianIdle", if lively and arms == nil then 1 else nil)
		motion(v, figure, "CivilianWalk", if lively and moving then math.clamp(v.speed / STRIDE, 0.8, 3) else nil)
		motion(v, figure, "Carried", if arms then 1 else nil)
		hold(v, if arms then arms.Parent :: Model else nil)
		Figures.carrySpear(figure, moving)
	end
end

local function heroNear(at: Vector3): boolean
	for _, other in Players:GetPlayers() do
		local root = rootOf(other)
		if root and (root.Position - at).Magnitude <= SALUTE.range then
			local score, bounty = other:GetAttribute("Reputation"), other:GetAttribute("Bounty")
			if
				type(score) == "number"
				and type(bounty) == "number"
				and ReputationConfig.standing(score, bounty) == "Hero"
			then
				return true
			end
		end
	end
	return false
end

local function debt(): number
	return tonumber(player:GetAttribute("Debt")) or 0
end

-- What someone says to nobody in particular; nil when they have nothing to say now.
local function smallTalk(v: Vis): string?
	if v.role ~= "Lost" and debt() > 0 then
		return nil -- nobody chats with a debtor
	elseif v.role == "Townsperson" and (v.state == "Idle" or v.state == "Walk") then
		return "Chatter"
	elseif v.role == "Guard" and v.state == "Idle" then
		return "GuardIdle"
	elseif v.role == "Lost" and v.leader == player.UserId and v.carrier == nil then
		return "LostFollow"
	end
	return nil
end

local function inEarshot(figure: Figures.Figure): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (figure.root.Position - camera.CFrame.Position).Magnitude <= Config.CHATTER.range
end

local function think()
	local now = os.clock()
	for _, v in active do
		local figure = v.figure
		if figure == nil or not v.shown then
			continue
		end
		local heard = inEarshot(figure)
		if v.role == "Guard" and v.state == "Idle" and now >= v.saluteAt and heroNear(figure.root.Position) then
			v.saluteAt = now + SALUTE.every
			R6Pose.play(figure.model, "CivilianSalute")
			if heard then
				Bubbles.say(figure.root, "GuardHero")
			end
		elseif heard and now >= v.speakAt then
			local kind = smallTalk(v)
			if kind and Bubbles.say(figure.root, kind) then
				v.speakAt = now + Config.CHATTER.every * (1 + math.random())
			end
		end
	end
end

-- Runs the figures while there are any.
local function wake()
	if stepping then
		return
	end
	local mine = RunService.RenderStepped:Connect(step)
	stepping = mine
	task.spawn(function()
		while stepping == mine do
			think()
			task.wait(THINK)
		end
	end)
end

local function leadsSomeone(): boolean
	for _, v in active do
		if v.leader == player.UserId then
			return true
		end
	end
	return false
end

local SHOUTS = { Shout = "Witness", Flee = "Hurt", Chase = "GuardChase", Safe = "LostSafe" } :: { [string]: string } -- on a new state

-- Takes over what the server wrote about them.
local function read(v: Vis)
	local model = v.model
	local from, to = model:GetAttribute("From"), model:GetAttribute("To")
	if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
		v.from, v.to = from, to
	end
	v.t0 = tonumber(model:GetAttribute("T0")) or 0
	v.speed = tonumber(model:GetAttribute("Speed")) or 0
	v.facing = tonumber(model:GetAttribute("Yaw")) or 0
	v.leader = tonumber(model:GetAttribute("Leader"))
	v.carrier = tonumber(model:GetAttribute("Carrier"))
	local state = tostring(model:GetAttribute("State"))
	if state ~= v.state then
		local shout = SHOUTS[state]
		if shout and v.state ~= "" and v.figure and v.shown and inEarshot(v.figure) then
			Bubbles.say(v.figure.root, shout, true)
		end
		v.state = state
	end
	if v.role == "Lost" then
		Seal.lead(leadsSomeone())
		local prompt = v.root:FindFirstChildOfClass("ProximityPrompt")
		if prompt then -- someone else's traveller, or one just home, has nothing to ask
			prompt.Enabled = state ~= "Safe" and (v.leader == nil or v.leader == player.UserId)
			prompt.ActionText = if v.carrier == player.UserId then "Set down" else "Talk"
		end
	end
end

local function add(model: Instance)
	local root = model:WaitForChild("Root", 10)
	if not model:IsA("Model") or not root or not root:IsA("BasePart") then
		return
	end
	if active[model] or not model:IsDescendantOf(workspace) then
		return
	end
	local role = tostring(model:GetAttribute("Role"))
	local look = Config.PEOPLE[tonumber(model:GetAttribute("Look")) or 1] or Config.PEOPLE[1]
	if role == "Guard" then
		look = Config.GUARD_LOOK
	elseif role == "Lost" then
		look = Config.LOST_LOOK
	elseif role == "Villager" then
		look = table.clone(look)
		look.name = model.Name
	end
	local folk: Figures.Folk? = nil
	local village = (Villages :: any)[tostring(model:GetAttribute("Village"))] :: Villages.Village?
	if village then
		local id = tostring(model:GetAttribute("Id"))
		folk = { race = village.race, i = tonumber(id:match("%d+$")) or 1, accent = village.accent }
	end
	local now = os.clock()
	local v: Vis = {
		model = model,
		root = root,
		id = tostring(model:GetAttribute("Id")),
		role = role,
		look = look,
		folk = folk,
		keeper = model:GetAttribute("Keeper") == true,
		from = root.Position,
		to = root.Position,
		t0 = 0,
		speed = 0,
		facing = 0,
		state = "",
		leader = nil,
		carrier = nil,
		figure = nil,
		shown = false,
		pos = root.Position,
		yaw = 0,
		playing = {},
		holding = nil,
		speakAt = now + math.random() * Config.CHATTER.every,
		saluteAt = 0,
		changed = nil,
	}
	active[model] = v
	read(v)
	v.yaw = v.facing
	v.changed = model.AttributeChanged:Connect(function()
		read(v)
	end)
	wake()
end

local function remove(model: Instance)
	local v = active[model :: Model]
	if v == nil then
		return
	end
	active[model :: Model] = nil
	if v.changed then
		v.changed:Disconnect()
	end
	hold(v, nil)
	if v.figure then
		Bubbles.hush(v.figure.root)
		v.figure.model:Destroy()
	end
	Seal.lead(leadsSomeone())
	if next(active) == nil and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- A keeper's prompt says what the kit costs this player, or that there is no sale, while it is on screen.
local function onPromptShown(prompt: ProximityPrompt)
	local model = prompt:FindFirstAncestorOfClass("Model")
	if not (model and model:GetAttribute("Keeper")) then
		return
	end
	local function say()
		local race = tostring(model:GetAttribute("Race"))
		local wary = (tonumber(model:GetAttribute(`Wary{player.UserId}`)) or 0) > workspace:GetServerTimeNow()
		local refused = wary or (tonumber(player:GetAttribute("Bounty")) or 0) > 0 -- the server's own two refusals
		local price = if refused then nil else ReputationConfig.shown(player, Limbs.KIT_PRICE, race)
		prompt.ActionText = if price then `Buy first-aid kit ({price} gold)` else "Won't sell to you"
	end
	say()
	local mine, theirs = player.AttributeChanged:Connect(say), model.AttributeChanged:Connect(say)
	prompt.PromptHidden:Once(function()
		mine:Disconnect()
		theirs:Disconnect()
	end)
end

local function onPrompt(prompt: ProximityPrompt)
	local line = prompt:GetAttribute("Line")
	if type(line) == "string" then
		Banners.toast(prompt.ObjectText, line) -- the thing at a meeting spot
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	local v = if model then active[model] else nil
	if v == nil or v.keeper then
		return -- a keeper's sale is the server's own
	end
	if v.carrier == player.UserId then
		Net.fireServer("Civilians.Ask", v.id, "Stay")
		return
	end
	local figure = v.figure
	if v.role == "Guard" and debt() > 0 and (tonumber(player:GetAttribute("Bounty")) or 0) <= 0 then
		-- shortcut: two presses pay a debt; the dialogue box takes this over with the one T prompt
		if (tonumber(player:GetAttribute("Gold")) or 0) < 1 then
			if figure then
				Bubbles.say(figure.root, "Owes", true) -- the server takes nothing from an empty purse, so say so
			end
		elseif os.clock() < payUntil then
			payUntil = 0
			Net.fireServer("Civilians.PayFine")
		elseif figure then
			payUntil = os.clock() + PAY_WITHIN
			Bubbles.say(figure.root, "GuardDebt", true, debt())
		end
		return
	end
	if v.role == "Townsperson" or v.role == "Villager" then
		local wary = (tonumber(v.model:GetAttribute(`Wary{player.UserId}`)) or 0) > workspace:GetServerTimeNow()
		if wary or debt() > 0 then
			if figure then
				Bubbles.say(figure.root, if wary then "Wary" else "Owes", true)
			end
			return
		end
	end
	local village = (Villages :: any)[tostring(v.model:GetAttribute("Village"))] :: Villages.Village?
	local said: string? = nil
	if village then
		said = Greeting.line(village.race, v.root) or "..."
	end
	Talk.open({
		id = v.id,
		role = v.role,
		name = v.look.name,
		root = v.root,
		mine = v.leader == player.UserId,
		leading = leadsSomeone(),
		greeting = said,
	})
end

local function onNews(kind: any, gold: any)
	if type(kind) ~= "string" or type(gold) ~= "number" then
		return
	end
	if kind == "Warned" then
		Banners.toast("The Watch saw that", "Strike again and the guards come for you.", Theme.EMBER)
	elseif kind == "Wanted" then
		Sounds.play("Bell")
		Banners.toast(`Wanted: {gold} gold`, "Pay a guard, or stay out of their reach.", Theme.EMBER)
	elseif kind == "Arrested" then
		Banners.toast(
			"Arrested",
			if debt() > 0
				then `The Watch took {gold} gold. You still owe {debt()}.`
				else `The Watch took {gold} gold. You are free to go.`,
			Theme.EMBER
		)
	elseif kind == "Paid" then
		Banners.toast(
			"Fine paid",
			if debt() > 0 then `{gold} gold. You still owe {debt()}.` else `{gold} gold. The Watch lets it rest.`,
			Theme.GOLD
		)
	elseif kind == "Bought" then
		Sounds.play("Coin")
		Banners.toast("First-aid kit", `A splint and a bandage for {gold} gold.`, Theme.GOLD)
	elseif kind == "Short" then
		Banners.toast("Not enough gold", `The kit costs you {gold} gold here.`, Theme.EMBER)
	elseif kind == "Full" then
		Banners.toast("Your pack is full", "You cannot carry another kit.", Theme.EMBER)
	elseif kind == "NoSale" then
		Banners.toast("No sale", "They will not deal with you while your name is like this.", Theme.EMBER)
	elseif kind == "Rescued" then
		Sounds.play("QuestChime")
		Banners.toast(
			"Traveller safe",
			if gold > 0 then `{gold} gold, and a better name in town.` else "The town thanks you.",
			Theme.GOLD
		)
	end
end

local Civilians = {}

function Civilians.start()
	folder = Instance.new("Folder")
	folder.Name = "CivilianVisuals"
	folder.Parent = workspace
	Seal.start()
	Kneel.start()
	Net.onClient("Civilians.News", onNews)
	ProximityPromptService.PromptShown:Connect(onPromptShown)
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	CollectionService:GetInstanceAddedSignal(Config.TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.TAG):Connect(remove)
	for _, model in CollectionService:GetTagged(Config.TAG) do
		task.spawn(add, model)
	end
	Figures.start()
end

return Civilians
