--!strict
-- The pieces of the Dawnbreaker: hilt, the sun in its guard, the stub of the blade and the nine shards that float.
-- `middle` is each piece's middle seen from the hand (+Y along the blade); with it as it stands here the blade is whole.

return {
	{ name = "Hilt", mesh = 87460532808873, middle = Vector3.new(0.0580, 0.3127, 0), veil = 0 },
	{
		name = "Sun",
		mesh = 90561368965022,
		middle = Vector3.new(-0.0241, 1.3024, 0),
		veil = 0,
		color = Color3.fromRGB(255, 150, 120),
		material = Enum.Material.Neon,
	},
	{ name = "Stub", mesh = 104051181128045, middle = Vector3.new(0.1313, 2.8318, 0), veil = 0 },
	{ name = "Shard1", mesh = 113919997595816, middle = Vector3.new(0.6017, 3.9819, 0), veil = 0 },
	{ name = "Shard2", mesh = 126207761848849, middle = Vector3.new(0.2564, 4.0421, 0), veil = 0 },
	{ name = "Shard3", mesh = 139052118325227, middle = Vector3.new(-0.0058, 4.3711, 0), veil = 0 },
	{ name = "Shard4", mesh = 121686976261343, middle = Vector3.new(-0.2971, 4.3936, 0), veil = 0 },
	{ name = "Shard5", mesh = 121961186134492, middle = Vector3.new(0.4809, 4.5581, 0), veil = 0 },
	{ name = "Shard6", mesh = 117709313095353, middle = Vector3.new(0.2748, 4.9119, 0), veil = 0 },
	{ name = "Shard7", mesh = 87928182295816, middle = Vector3.new(-0.2236, 4.9687, 0), veil = 0 },
	{ name = "Shard8", mesh = 97660947896196, middle = Vector3.new(0.0546, 4.9588, 0), veil = 0 },
	{ name = "Shard9", mesh = 116636177545711, middle = Vector3.new(0.1759, 5.4801, 0), veil = 0 },
}
