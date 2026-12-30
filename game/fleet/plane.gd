class_name PlaneSpec
extends RefCounted
## Everything that makes one aircraft different from the others. The values here are those of the light fighter, the aircraft
## the game was tuned with; fleet.gd changes them for the others. SI units, radians, -Z forward, origin = centre of gravity.

# Who it is
var id := &"light"
var name := "LF-1 Vesper"
var kind := "Light fighter"
var text := ""
var facts := ["", "", ""]         # menu: half turn, climb, length
var bars := {}                    # menu: speed, turn, climb, firepower, size, each 0..1

# Body and wing (realistic steering, and take-off with both)
var mass := 12000.0
var wing := 27.9
var span := 9.8
var inertia := Vector3(75000.0, 85000.0, 14000.0)
var lift_slope := 4.2
var flap_lift := 0.42
var induced := 0.115
var drag_zero := 0.0185
var engine := &"jet"              # jet (afterburner), fan, prop
var thrust_dry := 76000.0
var thrust_ab := 131000.0         # 0 = no afterburner
var power := 0.0                  # propeller: watts
var n_max := 9.0
var n_min := -3.0
var roll_k := 1.0                 # share of the light fighter's roll rate
var agility := 1.0                # how hard it answers
var vs := 1.0                     # its slow speeds compared with the light fighter: wheels, flaps, warnings

# Size
var wheels := PackedVector3Array([Vector3(0, -1.95, -3.05), Vector3(-1.18, -1.95, 0.35), Vector3(1.18, -1.95, 0.35)])
var belly := -1.0                 # lowest point with the wheels in
var hull := PackedVector3Array([Vector3(0, 0.0, -8.5), Vector3(0, 0.1, 6.4), Vector3(-4.8, 0.0, 1.8), Vector3(4.8, 0.0, 1.8)])
var nose := 8.4
## Pairs of points: lines that must stay clear of buildings
var rays := PackedVector3Array([Vector3(0, 0.3, 6.0), Vector3(0, 0, -8.4), Vector3(-4.8, 0, 1.8), Vector3(4.8, 0, 1.8), Vector3(0, 0.5, 5.5), Vector3(0, 3.1, 6.2)])
var tree_side := 3.2
var tree_size := 1.0

# Simple steering
var v_idle := 85.0                # speed with the throttle closed, in the middle, open, and with afterburner
var v_cruise := 190.0
var v_full := 300.0
var v_ab := 430.0
var v_min := 60.0
var v_settle := 78.0              # over the runway with little power
var v_land := Vector2(125.0, 85.0) # from here to here the nose rises for landing
var v_rotate := 78.0              # the nose lifts by itself on the runway
var rotate_most := 1.0            # share of the usual nose-up angle on the runway (long tails)
var push_most := 30.0             # m/s2
var push_ab := 40.0
var slow_most := 28.0
var climb_loss := 0.0             # share of the speed that a vertical climb costs
var follow := 4.5                 # how fast the path follows the nose
var run_push := 15.0              # take-off run
var run_brake := 9.0
var pitch_rate := 1.05
var turn_rate := 0.7
var roll_rate := 2.9
var level_rate := 2.8             # rolling in and out of turns
var aim_pitch := 1.1
var aim_turn := 0.9
var lean := 1.15                  # bank in turns
var lean_low := 0.3               # the same just above the ground
var response := 8.0
var heavy_slow := 1.0             # share of the turn rates left when slow
var flare := 1.0                  # how high the nose comes up before landing

# Pictures
var eye := Vector3(0, 0.98, -4.42)
var hud_glass := true             # the cockpit has head-up glass for the symbols
var chase := Vector2(17.5, 3.4)   # back, up
var close := Vector2(11.5, 2.1)
var wing_from := Vector3(6.4, 1.5, 5.6)
var wing_to := Vector3(-0.6, 0.35, -5.5)
var lens := 10.5                  # half the width the fly-by camera shows
var hangar := []                 # own camera moves in the menu, see ui/menu/stage.gd; empty = the usual ones, scaled
var size_k := 1.0                 # crash camera, dust and knocks

# Effects
var nozzles: Array[Vector3] = [Vector3(0, 0, 6.2)]
var flame := 1.0                  # size of the flame, 0 = none
var hot := 1.0                    # glow in the nozzle, 0 = none
var tips: Array[Vector3] = [Vector3(-4.76, 0, 2.7), Vector3(4.76, 0, 2.7)]
var vapour := 1.0                 # size of the vapour over the wings, 0 = none
var vapour_at := Vector3.ZERO
var smoke := 1.0

# Sound: file -> [volume, pitch], or the light fighter's own mixture
var sound := &"jet"
var sound_pitch := 1.0
var sound_gain := 1.0
var mask := true                  # the pilot breathes through a mask

# Weapons
var armed := true
var missiles := 6
var bombs := 6
var flares := 8
var rounds := 600
var hits := 3                     # hits it can take
var guns: Array[Vector3] = [Vector3(-0.9, 0.3, -2.5)]
var gun_rate := 45.0
var gun_damage := 1
var gun_pitch := 1.0
var stations: Array[Vector3] = [Vector3(-3.4, -0.5, 0.6), Vector3(3.4, -0.5, 0.6), Vector3(-2.4, -0.7, 0.8), Vector3(2.4, -0.7, 0.8)]

func has_ab() -> bool:
	return thrust_ab > 0.0
