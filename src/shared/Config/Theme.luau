-- UI design tokens: one source for shapes, fonts and sizes so every screen matches.
return {
	Font = { -- world signs (Lobby)
		Title = Enum.Font.FredokaOne,
		Body = Enum.Font.FredokaOne,
	},
	-- Screen UI. The menu kit's font (Saira) isn't in Roblox; Titillium Web is the closest match.
	Face = {
		Title = Font.fromName("TitilliumWeb", Enum.FontWeight.Bold),
		Heading = Font.fromName("TitilliumWeb", Enum.FontWeight.SemiBold),
		Body = Font.fromName("TitilliumWeb", Enum.FontWeight.SemiBold),
		Small = Font.fromName("TitilliumWeb", Enum.FontWeight.Regular),
		Caption = Font.fromName("TitilliumWeb", Enum.FontWeight.Heavy, Enum.FontStyle.Italic), -- "Press W to ride!"
		Clip = Font.fromEnum(Enum.Font.FredokaOne), -- clipboard kit (insurance payout)
		Mono = Font.fromName("RobotoMono", Enum.FontWeight.Medium), -- receipt lines on the payout form
	},
	TextSize = { Huge = 72, Title = 44, Heading = 30, Body = 24, Small = 20 },
	Corner = UDim.new(0, 18),
	SmallCorner = UDim.new(0, 12),
	Stroke = 4,
	Padding = 14,
	ButtonHeight = 64,
	CardHeight = 130,
	TabHeight = 54,
	PanelCorner = 18, -- on-screen corner size of image panels
	KitScale = 0.55, -- SliceScale for the menu kit's 2x art (panel, rows)
	MenuButton = Vector2.new(305, 106), -- left menu plates (image canvas, units)
	WindowSize = UDim2.new(0.62, 0, 0.8, 0),
	WindowMax = Vector2.new(760, 720),
	DesignHeight = 900, -- screen height the pixel sizes are designed for
	MinScale = 0.5,
	MaxScale = 1.25,
}
