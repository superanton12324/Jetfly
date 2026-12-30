class_name CityField
extends RefCounted
## Brasswick and its airport for the rest of the game: where it lies, where wheels roll easily, the runway for the landing guide.
const NAME := "Brasswick"
const AIRPORT := "Brasswick Harbour Airport"
const LEVEL := 6.0
const MID := Vector3(-1650, LEVEL, 14600)      # middle of the runway, which runs east and west (09 / 27)
const HALF := 1300.0
const WIDTH := 45.0

## Runway, taxiways and apron.
static func paved(x: float, z: float) -> bool:
	if x < -2990.0 or x > -300.0 or z < 14300.0 or z > 14632.0: return false
	if absf(z - 14600.0) < 26.0 or absf(z - 14478.0) < 12.0 or (z < 14424.0 and x > -2560.0 and x < -1150.0): return true
	for l: Vector2 in [Vector2(-2935, 0), Vector2(-1650, 0), Vector2(-365, 0), Vector2(-2300, 110), Vector2(-1000, -110)]:
		if z > 14478.0 and absf(x - l.x - l.y * (z - 14478.0) / 122.0) < 13.0: return true
	return z < 14480.0 and (absf(x + 2060.0) < 12.0 or absf(x + 1620.0) < 12.0 or absf(x + 1290.0) < 12.0)

## Metres to the start of the runway for somebody who comes in over the water, else 0.
static func to_threshold(p: Vector3, v: Vector3) -> float:
	if absf(p.z - MID.z) > 90.0 or absf(v.x) < absf(v.z) * 4.0 or p.y > 200.0: return 0.0
	var d := (MID.x - p.x) * signf(v.x) - HALF
	return d if d > 0.0 and d < 3200.0 else 0.0

## Inside the built-up city, 0..1, soft at its edge.
static func inside(x: float, z: float) -> float:
	var a := Vector2(x + 4684.0, z - 12470.0).abs() - Vector2(1016.0, 2000.0); var b := Vector2(x + 2100.0, z - 12700.0).abs() - Vector2(850.0, 1540.0)
	return 1.0 - smoothstep(-20.0, 420.0, minf(maxf(a.x, a.y), maxf(b.x, b.y)))
static func over(x: float, z: float) -> bool: return x > -5900.0 and x < -300.0 and z > 10000.0 and z < 14850.0 and (x < -1050.0 or z > 14200.0)
## Where the panel says that this is the city: the rivers and bridges too.
static func named(x: float, z: float) -> bool: return over(x, z) or (x > -6900.0 and x < -5800.0 and z > 10700.0 and z < 14900.0)
