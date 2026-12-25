--!strict
-- The eleven uploaded pieces of the Dark Star: mesh, middle seen from the hand, share of see-through. Made by
-- art/darkstar/build.py.
return {
	{ name = "Staff", mesh = 80985576198082, middle = Vector3.new(-0.0613, 0.8952, 0), veil = 0 },
	{ name = "FrontTop", mesh = 97765796112338, middle = Vector3.new(1.3065, 3.7694, 0), veil = 0 },
	{ name = "FrontMid", mesh = 95480906144667, middle = Vector3.new(1.4652, 3.0697, 0), veil = 0 },
	{ name = "FrontLow", mesh = 121075567071686, middle = Vector3.new(1.3065, 2.3365, 0), veil = 0 },
	{ name = "TailLow", mesh = 130382989394891, middle = Vector3.new(-1.1974, 2.345, 0), veil = 0 },
	{ name = "TailMid", mesh = 81041303671634, middle = Vector3.new(-1.9847, 3.0385, 0), veil = 0 },
	{ name = "TailTop", mesh = 101006665492720, middle = Vector3.new(-1.3503, 4.0061, -0.0383), veil = 0 },
	{ name = "Crown", mesh = 114367899231588, middle = Vector3.new(0.0188, 4.5199, 0.0156), veil = 0 },
	{
		name = "Hole",
		mesh = 85187956028239,
		middle = Vector3.new(0, 3.05, 0),
		veil = 0,
		color = Color3.fromRGB(7, 2, 15), -- unlit: a shaded ball with a highlight reads as a glass marble
		material = Enum.Material.Neon,
	},
	{ name = "Disc", mesh = 118406547339999, middle = Vector3.new(0.0249, 3.0527, 0.0039), veil = 0 },
	{ name = "Core", mesh = 115866053762345, middle = Vector3.new(1.262, 3.05, 0), veil = 0 },
}
