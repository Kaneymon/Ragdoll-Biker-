-- Short key labels for an input action (Config/Controls) on this device: the key's name on PC
-- ("Q", "1"), the button's name on a gamepad ("X", "L1"), nothing on phones (the button is on
-- screen). Also the platform's glyph image for a gamepad button when Roblox has one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Controls = require(Shared.Config.Controls)
local Input = require(script.Parent.Parent.Controllers.Input)

local KeyHint = {}

local byName = {}
for _, action in Controls.actions do
	byName[action.name] = action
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
	local text = UserInputService:GetStringForKeyCode(key)
	return if text ~= "" then text else key.Name, nil
end

return KeyHint
