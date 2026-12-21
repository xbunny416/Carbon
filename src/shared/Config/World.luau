--!strict
-- Character movement, players per server and the desert map.
return {
	WalkSpeed = 16,
	JumpHeight = 7.2,
	MaxPlayers = 12, -- set the same value in Game Settings > Places
	-- The desert map (maps/layouts/Desert.luau is built from these, bible §5.1): a square Size studs wide with its
	-- ground top at Origin — 1 stud up, so a Baseplate left in the place from Studio's template (top at Y = 0) is
	-- buried inside the ground instead of flickering with it. The open sand center (within CenterHalfSize of the
	-- middle) holds the player spawn pads and nothing else; each zone is the ring from the previous edge out to
	-- MaxDistance (distance = max(|x|, |z|) from the center).
	Map = {
		Origin = { 0, 1, 0 },
		Size = 2048,
		CenterHalfSize = 60,
		Zones = {
			{ Id = "Scrublands", MaxDistance = 500 },
			{ Id = "MesaFlats", MaxDistance = 800 },
			{ Id = "Badlands", MaxDistance = 1024 },
		},
	},
	-- Realistic ground and rock (owner, 2026-12-21): the texture of every part made of a Base material is replaced by
	-- a MaterialVariant using these colour maps (images made with Studio's material generator; Services/SurfaceService
	-- creates the variants, Controllers/SurfaceController switches the materials over). StudsPerTile is how big one
	-- picture is. The car physics still sees the real material (Sand / Ground / ...), so driving feel is unchanged.
	Surfaces = {
		{ Base = "Sand", Name = "CarOffSand", ColorMap = 125996483107086, StudsPerTile = 48 }, -- flat sand with pebbles
		{ Base = "Ground", Name = "CarOffDirt", ColorMap = 81783531579994, StudsPerTile = 24 }, -- packed gravelly dirt
		{ Base = "Sandstone", Name = "CarOffMesaRock", ColorMap = 103123843295131, StudsPerTile = 40 }, -- red strata
	},
	-- The light of the desert (owner, 2026-12-21: realistic, gritty, no cartoon): a low warm sun, dust in the air, a
	-- desaturated high-contrast grade. Services/LightingService applies it at start-up (and removes duplicate effects
	-- left in the place). Colors are { r, g, b } from 0 to 1.
	Lighting = {
		Properties = {
			ClockTime = 15.8, -- late afternoon: long shadows, warm light
			Brightness = 3.2,
			ExposureCompensation = -0.1,
			EnvironmentDiffuseScale = 0.5, -- less sky fill, so shadows are dark
			EnvironmentSpecularScale = 1,
			ShadowSoftness = 0.1,
			OutdoorAmbient = { 0.34, 0.3, 0.26 },
			Ambient = { 0.18, 0.16, 0.14 },
			ColorShift_Top = { 1, 0.93, 0.82 }, -- the sun's own tint
		},
		Atmosphere = {
			Density = 0.34,
			Offset = 0.1,
			Color = { 0.86, 0.74, 0.58 }, -- dust haze near the horizon
			Decay = { 0.4, 0.5, 0.66 }, -- the sky overhead stays a dusty blue
			Glare = 0.4,
			Haze = 2,
		},
		ColorCorrection = { Brightness = -0.02, Contrast = 0.12, Saturation = -0.26, TintColor = { 1, 0.96, 0.9 } },
		Bloom = { Intensity = 0.3, Size = 18, Threshold = 1.9 },
		SunRays = { Intensity = 0.07, Spread = 0.5 },
		DepthOfField = { Enabled = false },
		Sky = { StarCount = 1500, SunAngularSize = 9 },
	},
}
