-- Short key labels for an input action (Config/Controls) on this device: the key's name on PC
-- ("Q", "1", "Left Click"), the button's name on a gamepad ("X", "L1"), nothing on phones (the
-- button is on screen). Also the platform's glyph image for a gamepad button when Roblox has one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Controls = require(Shared.Config.Controls)
local Localize = require(Shared.Services.Localize)
local Input = require(script.Parent.Parent.Controllers.Input)

local KeyHint = {}

local byName = {}
for _, action in Controls.actions do
	byName[action.name] = action
end

local MOUSE = { -- mouse buttons (Enum.UserInputType) -> Config/Text key
	[Enum.UserInputType.MouseButton1] = "KEY_MOUSE1",
	[Enum.UserInputType.MouseButton2] = "KEY_MOUSE2",
}

-- A key's, mouse button's or gamepad button's name as players read it ("Space", "Q", "Left
-- Click", "R1"). Roblox's own string for Space is a blank space, so blanks fall back to the name.
function KeyHint.label(key: EnumItem): string
	if MOUSE[key] then
		return Localize.get(MOUSE[key])
	end
	local ok, text = pcall(UserInputService.GetStringForKeyCode, UserInputService, key)
	if ok and type(text) == "string" and string.find(text, "%S") then
		return text
	end
	return (string.gsub(key.Name, "^Button", ""))
end

-- Returns text?, image? for the action's key on this device (both nil on phones).
function KeyHint.get(name: string): (string?, string?)
	local action = byName[name]
	local device = Input.device()
	if not action or device == "touch" then
		return nil, nil
	end
	local key = action.keys[if device == "console" then 2 else 1]
	if not key then
		return nil, nil
	end
	if device == "console" then
		local ok, image = pcall(UserInputService.GetImageForKeyCode, UserInputService, key)
		local text = (string.gsub(key.Name, "^Button", ""))
		return text, if ok and type(image) == "string" and image ~= "" then image else nil
	end
	return KeyHint.label(key), nil
end

return KeyHint
