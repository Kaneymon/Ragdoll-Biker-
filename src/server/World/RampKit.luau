-- Moved to ReplicatedStorage.Shared.World.RampKit so clients can build their own ramp lane
-- (Controllers/OwnRamp). Kept here so the lobby obby's require(script.Parent.RampKit) still works.
return require(game:GetService("ReplicatedStorage").Shared.World.RampKit)
