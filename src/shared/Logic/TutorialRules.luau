-- Tutorial rules shared by server and client (Config/Tutorial): the stand-in stats every tutorial
-- rider gets, the road's shape down the hill and where riders start. Pure apart from reading config.
local Config = script.Parent.Parent.Config
local Tutorial = require(Config.Tutorial)
local BikeUpgrades = require(Config.BikeUpgrades)
local Location = require(script.Parent.Location)

local TutorialRules = {}

-- Stats --------------------------------------------------------------------------------------------
local levels = {}
for _, def in BikeUpgrades do -- (Config/BikeUpgrades is the list itself)
	levels[def.id] = math.min(Tutorial.bikeLevel, def.maxLevel)
end
table.freeze(levels)

-- The bike repair levels the rider's bike handles with (Logic/StarterHandling): on the tutorial
-- hill every repair counts as Config/Tutorial bikeLevel (a clean, quick-spinning bike), elsewhere
-- the profile's own.
function TutorialRules.bikeLevels(profile, location)
	if location == Location.TUTORIAL then
		return levels
	end
	return profile and profile.bike
end

-- A stand-in profile for Progression.stats on the tutorial hill: the repairs at the tutorial level,
-- no biker items, no passes or power-ups and normal gravity, so every new player gets the same jump.
function TutorialRules.profile(profile)
	local stand = table.clone(profile)
	stand.bike = table.clone(levels)
	stand.items = { owned = {}, equipped = {} }
	stand.lane = nil
	stand.passes, stand.powerups = {}, {}
	stand.settings = table.clone(profile.settings)
	stand.settings.gravity = 1
	return stand
end

-- The road ------------------------------------------------------------------------------------------
-- The road's pieces top to bottom (Config/Tutorial profile), each { id, from, to (world points on
-- the road's centre line), along (unit vector down it), normal (its up), length (studs along it),
-- angle (degrees down) }.
local pieces = nil
function TutorialRules.pieces()
	if not pieces then
		pieces = {}
		local at = Tutorial.origin
		for _, spec in Tutorial.profile do
			local drop = spec.length * math.tan(math.rad(spec.angle))
			local to = at + Vector3.new(0, -drop, spec.length)
			local along = (to - at).Unit
			table.insert(pieces, {
				id = spec.id,
				style = spec.style,
				from = at,
				to = to,
				along = along,
				normal = along:Cross(Vector3.xAxis).Unit, -- up, tilted with the slope
				length = (to - at).Magnitude,
				angle = spec.angle,
			})
			at = to
		end
	end
	return pieces
end

function TutorialRules.piece(id)
	for _, piece in TutorialRules.pieces() do
		if piece.id == id then
			return piece
		end
	end
	return nil
end

-- Where a rider starts: on the start deck, facing downhill. side = -1..1 across the spread.
function TutorialRules.spawnCFrame(hover: number, side: number?): CFrame
	local start = TutorialRules.pieces()[1]
	local at = start.from + Vector3.new((side or 0) * Tutorial.spawn.spread, hover, Tutorial.spawn.along)
	return CFrame.lookAt(at, at + Vector3.zAxis)
end

return TutorialRules
