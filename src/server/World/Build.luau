-- Moved to ReplicatedStorage.Shared.World.Build so clients can build their own ramp lane
-- (Controllers/OwnRamp). Kept here so every server builder's require(script.Parent.Build) still works.
return require(game:GetService("ReplicatedStorage").Shared.World.Build)
