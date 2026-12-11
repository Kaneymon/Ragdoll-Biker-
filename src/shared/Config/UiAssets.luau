-- UI images uploaded to Roblox. V3 (menus and HUD) and Clip (insurance payout) are the game's two
-- kits, from assets/ui (all 1024 px or smaller, so Roblox keeps them pixel for pixel). The first
-- block is the older Basic GUI Bundle (assets/GUI/Basic_GUI_Bundle.zip), kept for its icons.
-- slice = the stretchable middle of a 9-slice image in pixels of the uploaded image (Roblox shrinks
-- uploads to 1024 px wide: Box 1510 -> 1024, Pill 1159 -> 1024); radius = its corner size.
return {
	Box = { image = "rbxassetid://85284961757670", slice = Rect.new(95, 95, 929, 929), radius = 95 }, -- white, tinted per use
	Pill = { image = "rbxassetid://118148846335115", slice = Rect.new(159, 154, 865, 162), radius = 158 }, -- white, tinted per use
	Pills = { -- ready-made coloured buttons (same shape as Pill)
		green = "rbxassetid://97723939025294",
		blue = "rbxassetid://123977359820336",
		orange = "rbxassetid://119837585646076",
		grey = "rbxassetid://139377516166348",
	},
	Banners = { -- curved window headers
		blue = "rbxassetid://134121849765526",
		green = "rbxassetid://106388791932569",
		orange = "rbxassetid://123375814550165",
		red = "rbxassetid://96068567202568",
	},
	Icons = {
		coin = "rbxassetid://100176258221276",
		star = "rbxassetid://124379504804882",
		lock = "rbxassetid://129332880753717",
		cross = "rbxassetid://109481817701636",
		closeCircle = "rbxassetid://82920361589628",
		shop = "rbxassetid://140548033078089",
		menu = "rbxassetid://125369633556860",
	},

	-- Injury badges from the clipboard kit (gui-kit/icons, 256 px), shown on the in-run injury feed.
	-- Config/Injuries picks one per injury with its badge field.
	InjuryBadges = {
		bone = "rbxassetid://71706821146622",
		cracked = "rbxassetid://109984375721496",
		broken = "rbxassetid://119895862616225",
		bits = "rbxassetid://77801894449566",
		bruise = "rbxassetid://102836003332591",
		bleeding = "rbxassetid://102652378799543",
		skull = "rbxassetid://131503179947095",
	},

	-- Menu kit v3 (assets/ui/v3; art drawn at 2x). slice = SliceCenter in image pixels, height = image height.
	V3 = {
		panel = { image = "rbxassetid://88308251392497", slice = Rect.new(140, 116, 684, 508) },
		row = { image = "rbxassetid://120383962277572", slice = Rect.new(52, 20, 796, 196) },
		plate = { image = "rbxassetid://130082110735110", slice = Rect.new(48, 16, 456, 164) },
		ribbon = { image = "rbxassetid://127039566918232", slice = Rect.new(231, 100, 742, 120), height = 222 },
		close = "rbxassetid://72729257260699",
		tab = {
			slice = Rect.new(72, 60, 244, 88),
			active = "rbxassetid://85222740576887",
			orange = "rbxassetid://110373702776474",
			grey = "rbxassetid://89337491010027",
			dark = "rbxassetid://78797584284811",
			blue = "rbxassetid://91981940580859",
			purple = "rbxassetid://100444010850283",
			red = "rbxassetid://109415829201278",
		},
		flag = {
			slice = Rect.new(72, 100, 294, 112),
			height = 212,
			lime = "rbxassetid://125326526059640",
			blue = "rbxassetid://136744359624442",
			grey = "rbxassetid://74937067653813",
			gold = "rbxassetid://122639593070513",
			red = "rbxassetid://108722662978806",
			purple = "rbxassetid://126722622120988",
			orange = "rbxassetid://109096227368614",
		},
		menu = {
			hazard = "rbxassetid://133457898234261",
			purple = "rbxassetid://81526447820809",
			blue = "rbxassetid://81833493797306",
			red = "rbxassetid://101685775278464",
			green = "rbxassetid://122477660698948",
			-- gold = the MAPS plate (assets/ui/v3/menu_gold.png): not uploaded yet, blue until it is
		},
		boost = { frame = "rbxassetid://91941707160845", fill = "rbxassetid://75323323093627", fillRed = "rbxassetid://81700839042987" },
		money = "rbxassetid://139781428503766",
		level = "rbxassetid://138096066611225",
		star = "rbxassetid://125338060851137",
		rays = "rbxassetid://97554193021157", -- white sunburst, tinted (assets/ui/v3/rays.png, tools/ui_rays.py)
		glow = "rbxassetid://118910222579410", -- white radial glow, tinted (assets/ui/v3/glow.png, tools/ui_glow.py)
		-- playtime reward gift boxes (assets/ui/v3/gift_*.png, tools/ui_gift.py)
		gifts = {
			red = "rbxassetid://113902401363243",
			green = "rbxassetid://82182158092357",
			purple = "rbxassetid://89346487578404",
		},
		icons = {
			arrow = "rbxassetid://96050157648589",
			cash = "rbxassetid://97941456268189",
			gear = "rbxassetid://98683892136936",
			cart = "rbxassetid://136824442098864",
			shirt = "rbxassetid://97855837494510",
			play = "rbxassetid://135085522149298",
			home = "rbxassetid://96540227532182",
			clock = "rbxassetid://91991965803406", -- assets/ui/v3/icon_clock.png (tools/ui_icon_clock.py)
			-- map = assets/ui/v3/icon_map.png: not uploaded yet (no icon until it is)
		},
	},
	-- Clipboard kit (assets/ui/clipboard) for the insurance payout.
	Clip = {
		board = { image = "rbxassetid://115360878995694", slice = Rect.new(84, 84, 364, 364) },
		clip = "rbxassetid://71796443994088",
		paper = "rbxassetid://80624809897585",
		tape = { image = "rbxassetid://109986113474968", slice = Rect.new(60, 20, 948, 124), height = 144 },
		pill = { slice = Rect.new(90, 78, 398, 82), height = 160, green = "rbxassetid://89256629433486", blue = "rbxassetid://100694026876660" },
		maskingTape = { image = "rbxassetid://91244672829251", aspect = 240 / 100 }, -- holds the x-ray photo up
	},
	-- Payout x-ray (assets/ui/xray, drawn by tools/xray/build_xray.js; layout in Config/XrayArt):
	-- the film with the soft tissue, and the bones sprite sheet(s).
	Xray = {
		background = "rbxassetid://128178490753085",
		sheets = { "rbxassetid://86250430472871" },
	},
}
