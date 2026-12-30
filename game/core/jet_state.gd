class_name JetState
extends RefCounted
## Everything other systems may read about the jet. The flight model writes it.

var position := Vector3.ZERO
var basis := Basis.IDENTITY          # -Z forward, +Y up, +X right wing
var velocity := Vector3.ZERO         # m/s, world space
var angular_velocity := Vector3.ZERO # rad/s, world space
var airspeed := 0.0                  # m/s
var mach := 0.0
var altitude := 0.0                  # metres above sea level
var agl := 0.0                       # metres above ground or water
var vertical_speed := 0.0
var g_load := 1.0
var aoa := 0.0                       # degrees
var sideslip := 0.0                  # degrees
var heading := 0.0                   # 0..360, 0 = north = -Z
var pitch := 0.0                     # degrees
var roll := 0.0                      # degrees, right wing down = positive
var throttle := 0.0                  # 0..1
var engine_rpm := 0.0                # 0..1, lags the throttle
var afterburner := 0.0               # 0..1
var stick := Vector2.ZERO            # x roll right, y pull up; -1..1
var rudder := 0.0                    # -1..1, right = positive
var gear := 1.0                      # 1 = down, 0 = up, between = moving
var flaps := 0.0                     # 0..1
var airbrake := 0.0                  # 0..1
var wheel_brake := 0.0
var canopy := 0.0                    # 0 = closed, 1 = open
var on_ground := true
var crashed := false
var stalling := false
var warning := ""                    # "", "PULL UP", "STALL", "GEAR", "TURN BACK"
