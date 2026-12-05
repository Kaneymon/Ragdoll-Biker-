-- Speed soft cap (Config/ImpactFx SpeedCap): past Knee studs/s, real speed gains count x Scale.
--   virtual speed = what the HUD, records, damage reports and payouts use; it keeps growing as if
--                   there were no cap, so the economy doesn't change.
--   actual speed  = how fast the bike and body really move.
-- The two are the same up to Knee. Pure and shared: the client caps and converts, the server's
-- sanity caps (RunTracker) use the same curve.
local ImpactFx = require(script.Parent.Parent.Config.ImpactFx)

local SpeedCurve = {}

local C = ImpactFx.SpeedCap
local F = ImpactFx.SpeedFeel

-- Actual studs/s -> virtual studs/s.
function SpeedCurve.toVirtual(actual: number): number
	if actual <= C.Knee then
		return actual
	end
	return C.Knee + (actual - C.Knee) / C.Scale
end

-- Virtual studs/s -> actual studs/s.
function SpeedCurve.toActual(virtual: number): number
	if virtual <= C.Knee then
		return virtual
	end
	return C.Knee + (virtual - C.Knee) * C.Scale
end

-- The same for velocities: same direction, speed converted.
function SpeedCurve.toVirtualVector(velocity: Vector3): Vector3
	local speed = velocity.Magnitude
	if speed <= C.Knee then
		return velocity
	end
	return velocity * (SpeedCurve.toVirtual(speed) / speed)
end

function SpeedCurve.toActualVector(velocity: Vector3): Vector3
	local speed = velocity.Magnitude
	if speed <= C.Knee then
		return velocity
	end
	return velocity * (SpeedCurve.toActual(speed) / speed)
end

-- The actual speed after a push took it from `before` to `after` (actual studs/s): the part of a
-- gain that lies past Knee counts x Scale. Losses stay as they are.
function SpeedCurve.capSpeed(before: number, after: number): number
	if after <= before or after <= C.Knee then
		return after
	end
	local from = math.max(before, C.Knee)
	return from + (after - from) * C.Scale
end

-- The velocity after a push took it from `before` to `after`: after's direction at the capped speed.
function SpeedCurve.capVelocity(before: Vector3, after: Vector3): Vector3
	local speed = after.Magnitude
	local capped = SpeedCurve.capSpeed(before.Magnitude, speed)
	if capped >= speed then
		return after
	end
	return after * (capped / speed)
end

-- What to add instead of `delta` to `velocity` so the gain is capped. scale = State.timeScale when
-- both are slow-motion velocities (they are turned into real speeds for the knee and back).
function SpeedCurve.capDelta(velocity: Vector3, delta: Vector3, scale: number?): Vector3
	local s = scale or 1
	local before = velocity / s
	return (SpeedCurve.capVelocity(before, before + delta / s) - before) * s
end

-- The virtual size of a sudden change of velocity from `before` to `after` (actual, real speeds):
-- hits are scored with this, so a crash at a reading of 5000 counts as a 5000 crash.
function SpeedCurve.virtualChange(before: Vector3, after: Vector3): number
	return (SpeedCurve.toVirtualVector(after) - SpeedCurve.toVirtualVector(before)).Magnitude
end

-- 0..1 speed feel (Config/ImpactFx SpeedFeel): 0 up to Knee, 1 at FullAt virtual studs/s.
function SpeedCurve.feel(virtual: number): number
	return math.clamp((virtual - C.Knee) / (F.FullAt - C.Knee), 0, 1) ^ F.Curve
end

return SpeedCurve
