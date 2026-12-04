-- Sky and lighting per map, applied on each player's own client for the map they have loaded
-- (Controllers/MapAmbience). Lighting changes made on a client stay on that client, so riders on
-- different maps each see their own sky. In the Lobby the place's own sky and lighting are used.
-- sky = six skybox image ids { Bk, Dn, Ft, Lf, Rt, Up }; lighting = Lighting properties;
-- atmosphere / clouds (Terrain.Clouds) / bloom / sunRays / colorCorrection = those objects' properties
-- (clouds = false removes the dynamic clouds); gravity = share of normal gravity on that map.
-- backdrop = a far-off planet that follows the camera (drawn like part of the sky).
-- Skybox images are free Creator Store skies (only their image ids are used).
local function sky(ids)
	return {
		SkyboxBk = "rbxassetid://" .. ids[1],
		SkyboxDn = "rbxassetid://" .. ids[2],
		SkyboxFt = "rbxassetid://" .. ids[3],
		SkyboxLf = "rbxassetid://" .. ids[4],
		SkyboxRt = "rbxassetid://" .. ids[5],
		SkyboxUp = "rbxassetid://" .. ids[6],
	}
end

return {
	TweenSeconds = 1.5, -- blend between presets when you change map

	maps = {
		-- Cloudy, painterly afternoon: soft warm light, gentle haze.
		hill_park = {
			sky = sky({ 248433890, 248433896, 248433838, 248433904, 248433882, 248433867 }),
			celestial = true, sunSize = 14, starCount = 0,
			lighting = {
				ClockTime = 14.6, GeographicLatitude = 28, Brightness = 2.4, ExposureCompensation = 0.1,
				Ambient = Color3.fromRGB(92, 96, 112), OutdoorAmbient = Color3.fromRGB(150, 150, 165),
				ColorShift_Top = Color3.fromRGB(255, 238, 214), ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
				EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.6, ShadowSoftness = 0.45,
			},
			atmosphere = { Density = 0.3, Offset = 0.2, Color = Color3.fromRGB(205, 214, 226), Decay = Color3.fromRGB(120, 132, 150), Glare = 0.2, Haze = 1.6 },
			clouds = { Cover = 0.62, Density = 0.55, Color = Color3.fromRGB(246, 244, 240) },
			bloom = { Intensity = 0.7, Size = 30, Threshold = 1.6 },
			sunRays = { Intensity = 0.06, Spread = 0.6 },
			colorCorrection = { Brightness = 0.02, Contrast = 0.06, Saturation = 0.12, TintColor = Color3.fromRGB(255, 250, 242) },
		},
		-- Clear noon with wispy clouds.
		skate_park = {
			sky = sky({ 18586524369, 18586494459, 18586524369, 18586524369, 18586524369, 18586494073 }),
			celestial = true, sunSize = 12, starCount = 0,
			lighting = {
				ClockTime = 12.2, GeographicLatitude = 20, Brightness = 3.2, ExposureCompensation = 0,
				Ambient = Color3.fromRGB(96, 100, 112), OutdoorAmbient = Color3.fromRGB(140, 145, 160),
				ColorShift_Top = Color3.fromRGB(255, 250, 240), ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
				EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.15,
			},
			atmosphere = { Density = 0.22, Offset = 0.1, Color = Color3.fromRGB(199, 220, 240), Decay = Color3.fromRGB(106, 140, 180), Glare = 0.1, Haze = 0.8 },
			clouds = { Cover = 0.42, Density = 0.12, Color = Color3.fromRGB(255, 255, 255) },
			bloom = { Intensity = 0.5, Size = 24, Threshold = 2 },
			sunRays = { Intensity = 0.04, Spread = 0.3 },
			colorCorrection = { Brightness = 0, Contrast = 0.08, Saturation = 0.15, TintColor = Color3.fromRGB(255, 255, 255) },
		},
		-- Golden hour, just before sunset: long shadows, warm orange light, cool blue shade.
		streets = {
			sky = sky({ 600830446, 600831635, 600832720, 600886090, 600833862, 600835177 }),
			celestial = true, sunSize = 18, starCount = 0,
			lighting = {
				ClockTime = 17.35, GeographicLatitude = 24, Brightness = 2.6, ExposureCompensation = 0.15,
				Ambient = Color3.fromRGB(88, 76, 92), OutdoorAmbient = Color3.fromRGB(140, 118, 128),
				ColorShift_Top = Color3.fromRGB(255, 170, 96), ColorShift_Bottom = Color3.fromRGB(40, 30, 60),
				EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 0.8, ShadowSoftness = 0.25,
			},
			atmosphere = { Density = 0.34, Offset = 0.15, Color = Color3.fromRGB(255, 196, 150), Decay = Color3.fromRGB(150, 92, 110), Glare = 1.2, Haze = 2.2 },
			clouds = { Cover = 0.45, Density = 0.35, Color = Color3.fromRGB(255, 196, 160) },
			bloom = { Intensity = 1, Size = 36, Threshold = 1.4 },
			sunRays = { Intensity = 0.12, Spread = 0.7 },
			colorCorrection = { Brightness = 0.01, Contrast = 0.1, Saturation = 0.2, TintColor = Color3.fromRGB(255, 236, 218) },
		},
		-- Bright alpine day: crisp, high sun, thin clear air.
		mountain = {
			sky = sky({ 17838127289, 17838129609, 17838144422, 17838131484, 17838148822, 17838140709 }),
			celestial = true, sunSize = 10, starCount = 0,
			lighting = {
				ClockTime = 13, GeographicLatitude = 35, Brightness = 4, ExposureCompensation = 0.25,
				Ambient = Color3.fromRGB(110, 118, 136), OutdoorAmbient = Color3.fromRGB(170, 180, 200),
				ColorShift_Top = Color3.fromRGB(255, 252, 245), ColorShift_Bottom = Color3.fromRGB(30, 40, 60),
				EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.1,
			},
			atmosphere = { Density = 0.18, Offset = 0.05, Color = Color3.fromRGB(210, 228, 248), Decay = Color3.fromRGB(110, 150, 200), Glare = 0.3, Haze = 0.6 },
			clouds = { Cover = 0.5, Density = 0.3, Color = Color3.fromRGB(255, 255, 255) },
			bloom = { Intensity = 0.6, Size = 28, Threshold = 1.8 },
			sunRays = { Intensity = 0.05, Spread = 0.4 },
			colorCorrection = { Brightness = 0.03, Contrast = 0.1, Saturation = 0.12, TintColor = Color3.fromRGB(250, 252, 255) },
		},
		-- Deep space: starfield, a ringed gas giant, hard white sunlight, no air.
		space_station = {
			sky = sky({ 15593304635, 15593307656, 15593319759, 15593316960, 15593329329, 15593324381 }),
			celestial = true, sunSize = 6, starCount = 3000,
			lighting = {
				ClockTime = 10.5, GeographicLatitude = 60, Brightness = 3, ExposureCompensation = 0.1,
				Ambient = Color3.fromRGB(60, 72, 96), OutdoorAmbient = Color3.fromRGB(80, 96, 130),
				ColorShift_Top = Color3.fromRGB(220, 235, 255), ColorShift_Bottom = Color3.fromRGB(40, 60, 110),
				EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 1, ShadowSoftness = 0.05,
			},
			atmosphere = { Density = 0, Offset = 0, Color = Color3.fromRGB(0, 0, 0), Decay = Color3.fromRGB(0, 0, 0), Glare = 0, Haze = 0 },
			clouds = false,
			bloom = { Intensity = 1.2, Size = 32, Threshold = 1.2 },
			sunRays = { Intensity = 0.02, Spread = 0.2 },
			colorCorrection = { Brightness = 0, Contrast = 0.12, Saturation = 0.1, TintColor = Color3.fromRGB(236, 244, 255) },
			gravity = 0.2,
			backdrop = {
				planet = { diameter = 1800, distance = 4200, direction = Vector3.new(-0.55, 0.32, 0.77), color = Color3.fromRGB(226, 196, 150), ring = Color3.fromRGB(200, 196, 186), tilt = 18 },
			},
		},
	},
}
