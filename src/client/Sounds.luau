--!strict
-- Client sound helper: plays one named sound, in 3D at a part or a position, or in 2D, with the Audio API.

local Debris = game:GetService("Debris")

local Sounds = {}

-- Asset ids ("rbxassetid://..."), each proven in Studio (IsReady, TimeLength). A name with an empty id plays nothing.
Sounds.IDS = {
	Anvil = "rbxassetid://9113133597", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Blacksmith 6", 0.75 s
	AnvilMiss = "rbxassetid://9125362690", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Some Muted 3", 1.09 s
	Reveal = "rbxassetid://9125646918", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 1.82 s
	Bell = "rbxassetid://9113804171", -- ProSoundEffects "Church Bell Single Hits Double At Head 4", 4.81 s
	StarFall = "rbxassetid://9125647212", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 2.94 s
	StarImpact = "rbxassetid://73497918690760", -- subscuwu "BF_V3_Meteor_Ground_Impact_01", 1.06 s
	ShardTake = "rbxassetid://97831431233822", -- CringeMustache "Crystal bell chime", 1.15 s
	Shutter = "rbxassetid://17208312548", -- Roblox "Roblox GUI - Camera Shutter", 0.53 s
	Rumble = "rbxassetid://18338296007", -- badtomsann "Audio/earth_rumble_2", 4.31 s
	Boing = "rbxassetid://99337878090586", -- Iampopo1701 "W18_Bounce_Spring_01", 0.44 s
	Splash = "rbxassetid://83673781452193", -- timetowitnessacrime "water splash", 1.68 s
	PenScratch = "rbxassetid://117783733322993", -- scripts/sfx_engine.py ui_pen_scratch_myth_3, 0.65 s
	PageTurn = "rbxassetid://70390414161353", -- scripts/sfx_engine.py ui_page_turn_myth_1, 0.57 s
	ChronicleBell = "rbxassetid://105544841300756", -- scripts/sfx_engine.py chronicler_bell_myth_2, 4.45 s
	-- looping ambience (Soundscape)
	FountainLoop = "rbxassetid://9120557577", -- ProSoundEffects "Water Fountain 2 (SFX)", 37.05 s
	FireLoop = "rbxassetid://236387093", -- Jontizm "Fireplace Crackle", 15.01 s
	CrowdLoop = "rbxassetid://9112841064", -- ProSoundEffects "Outdoor Walla 2 (SFX)", 71.47 s
	BirdsLoop = "rbxassetid://9112831284", -- ProSoundEffects "Morning Birds 1 (SFX)", 36.01 s
} :: { [string]: string }

local FALLBACK_SECONDS = 10

function Sounds.play(name: string, at: (BasePart | Vector3)?, volume: number?)
	local id = Sounds.IDS[name]
	if id == nil or id == "" then
		return
	end

	-- The holder owns the player, wire and emitter, so destroying it cleans up all of them.
	local holder: Instance
	local emitterParent: Instance? = nil
	local ownsHolder = true
	if typeof(at) == "Vector3" then
		local attachment = Instance.new("Attachment")
		attachment.WorldPosition = at
		attachment.Parent = workspace.Terrain
		holder, emitterParent = attachment, attachment
	elseif typeof(at) == "Instance" then
		holder, emitterParent = at, at
		ownsHolder = false
	else
		holder = Instance.new("Folder")
		holder.Parent = workspace
	end

	local player = Instance.new("AudioPlayer")
	player.Asset = id
	player.Volume = volume or 1
	player.Parent = holder

	local target: Instance
	if emitterParent ~= nil then
		local emitter = Instance.new("AudioEmitter")
		emitter.Parent = emitterParent
		target = emitter
	else
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = holder
		target = output
	end
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = target
	wire.Parent = holder

	-- A part keeps living, so remove only what we made; an Attachment or Folder is ours whole.
	local function cleanup()
		if ownsHolder then
			holder:Destroy()
		else
			player:Destroy()
			wire:Destroy()
			target:Destroy()
		end
	end
	player.Ended:Once(cleanup)
	Debris:AddItem(player, FALLBACK_SECONDS)
	Debris:AddItem(wire, FALLBACK_SECONDS)
	Debris:AddItem(target, FALLBACK_SECONDS)
	if ownsHolder then
		Debris:AddItem(holder, FALLBACK_SECONDS)
	end
	player:Play()
end

return Sounds
