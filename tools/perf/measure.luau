--!strict
-- Frame budget measurement (docs/spec/PHASE1.md, Frame budget): visits the six camera points, waits for streaming,
-- and prints triangles, draw calls, FPS and memory for each quality tier.
--
-- How to run: start Play, get through the book menu until the character stands in the world, keep the Studio window in
-- front, then run this whole file with execute_luau in the Client datamodel (the command bar works too). It returns at once
-- and prints "PERF" lines as it goes (about 5 minutes); "PERF done" ends the run. For rows that can be compared, set
-- the server's workspace attributes `DebugClock` = 16.5 and `DebugWeather` = "Clear" first (Studio only). "Clear" ends a running weather but does not stop the next one of the
-- timetable: check the workspace attribute `NextWeatherAt` before a run.
--
-- A number from a PC, also in the Device Simulator, says nothing about phone FPS: only triangles and draw calls carry
-- over.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local SceneAnalysisService = game:GetService("SceneAnalysisService")

local TIERS = { "Ultra", "Balanced", "Performance" }
local POINTS = { -- where the camera's subject stands (x, z) and the way it looks (north is -Z)
	{ name = "hill", at = Vector2.new(-985, 0), look = Vector2.new(1, 0) },
	{ name = "hillwest", at = Vector2.new(-985, 0), look = Vector2.new(-1, 0) }, -- the catacombs and the far west
	{ name = "plaza", at = Vector2.new(0, 100), look = Vector2.new(0, -1) },
	{ name = "street", at = Vector2.new(-165, 0), look = Vector2.new(-1, 0) },
	{ name = "westmeadow", at = Vector2.new(-640, 20), look = Vector2.new(-1, 0) },
	{ name = "noctisroad", at = Vector2.new(-2100, 392), look = Vector2.new(-1, 0) },
}

local player = Players.LocalPlayer

local function sizes(node: any): (number, number)
	local s = node.Sizes or node
	return s.Triangles or 0, s.Drawcalls or 0
end

local function groundAt(at: Vector2, character: Model): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(at.X, 1500, at.Y), Vector3.new(0, -1600, 0), params)
	return if hit then hit.Position.Y else nil
end

local function measure(): ()
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local camera = workspace.CurrentCamera
	local device = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "touch" else "keyboard"
	local quality = (settings() :: any).Rendering.QualityLevel.Name
	print(
		`PERF run: {device}, viewport {camera.ViewportSize}, graphics {quality}, clock {game:GetService("Lighting").ClockTime}, weather {workspace:GetAttribute(
			"Weather"
		)}`
	)

	local standing = CFrame.new(0, 200, 0)
	local view = camera.CFrame
	local hold = RunService.Heartbeat:Connect(function()
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(standing)
	end)
	RunService:BindToRenderStep("PerfCamera", Enum.RenderPriority.Last.Value + 100, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 70
		camera.CFrame = view
	end)

	local function visit(point: typeof(POINTS[1]))
		local forward = Vector3.new(point.look.X, 0, point.look.Y)
		local function place(ground: number)
			local feet = Vector3.new(point.at.X, ground + 3, point.at.Y)
			standing = CFrame.lookAt(feet, feet + forward)
			view = CFrame.lookAt(feet - forward * 16 + Vector3.new(0, 8, 0), feet + forward * 60 + Vector3.new(0, 2, 0))
		end
		place(120)
		task.wait(4)
		-- streamed in when the number of instances stops growing
		local last, still = 0, 0
		for _ = 1, 40 do
			local count = #workspace:GetDescendants()
			still = if count - last < count * 0.005 then still + 1 else 0
			last = count
			if still >= 3 and groundAt(point.at, character) then
				break
			end
			task.wait(1)
		end
		local ground = groundAt(point.at, character)
		if not ground then
			print(`PERF {point.name}: no ground streamed in, measured at height 60`)
		end
		place(ground or 60)

		for _, tier in TIERS do
			-- The game's automatic quality stepping keeps running and may overwrite the tier: take the row again then.
			local frames, total, composition = 0, 0, nil :: any
			for _ = 1, 4 do
				player:SetAttribute("QualityTier", tier)
				task.wait(4)
				frames, total = 0, 0
				local frame = RunService.RenderStepped:Connect(function(dt)
					frames += 1
					total += dt
				end)
				task.wait(4)
				frame:Disconnect()
				composition = SceneAnalysisService:GetTriangleCompositionAsync()
				if player:GetAttribute("QualityTier") == tier then
					break
				end
				composition = nil
			end
			assert(composition, `{point.name}: the game would not hold the {tier} tier`)
			assert(player.Character == character, "the character respawned")
			local triangles, draws = sizes(composition)
			local parts = {}
			for _, child in composition.Children or {} do
				local t, d = sizes(child)
				table.insert(parts, `{child.Name} {t}/{d}`)
			end
			print(
				`PERF {point.name} {tier} ({device}): triangles {triangles}, drawcalls {draws}, fps {math.floor(
					frames / total + 0.5
				)}, `
					.. `memory {math.floor(Stats:GetTotalMemoryUsageMb())} MB, ground {math.floor(ground or -1)} | `
					.. table.concat(parts, "; ")
			)
		end
	end

	local tierBefore = player:GetAttribute("QualityTier")
	local ok, err = pcall(function()
		for _, point in POINTS do
			visit(point)
		end
	end)

	hold:Disconnect()
	RunService:UnbindFromRenderStep("PerfCamera")
	camera.CameraType = Enum.CameraType.Custom
	player:SetAttribute("QualityTier", tierBefore)
	print(if ok then "PERF done" else `PERF aborted: {err}`)
end

task.spawn(measure)
return "measuring: read the PERF lines in the console"
