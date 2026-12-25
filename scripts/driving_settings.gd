extends Resource
## Chevrolet tuning parameters in SI units: meters, seconds and radians.
## The default resource is data/driving.tres.

@export_group("Body")
@export var wheelbase := 2.92
@export var length := 4.97
@export var width := 1.88
@export var track_width := 1.50
## Driver's eye relative to the car center: lateral offset, height, forward offset.
@export var driver_eye := Vector3(-0.36, 1.69, 0.15)

@export_group("Engine")
## Full-throttle acceleration in each gear (m/s²).
@export var thrust := PackedFloat32Array([2.5, 1.8, 1.3])
## Upshift speeds (m/s).
@export var upshift_speeds := PackedFloat32Array([6.4, 11.6])
@export var shift_time := 0.32
## Overall ratio for each gear, expressed in rpm per m/s.
@export var gear_ratios := PackedFloat32Array([286.0, 165.0, 98.0])
@export var idle_rpm := 720.0
@export var top_speed := 19.6
@export var throttle_rate := 1.6
@export var throttle_release_rate := 3.5

@export_group("Resistance")
@export var rolling_resistance := 0.16
@export var air_drag := 0.0011
@export var engine_braking := 0.42
@export var water_drag := 0.9

@export_group("Brakes")
@export var max_braking := 6.1
@export var brake_rate := 9.0
@export var brake_release_rate := 6.0

@export_group("Steering")
@export var max_steering_angle := 0.52
## Above this speed, steering sensitivity falls with the square of speed.
@export var reference_speed := 6.5
@export var steering_rate := 1.9
@export var steering_return_rate := 2.6
## Play in the steering column and lag at the wheels.
@export var steering_play := 0.004
@export var wheel_lag := 0.07

@export_group("Grip")
## Fraction of gravity available for acceleration on wet asphalt.
@export var wet_grip := 0.74
## Fraction of grip retained in a puddle.
@export var puddle_grip := 0.52
## How quickly the direction of travel realigns with the chassis (1/s).
@export var grip_recovery := 9.0
@export var water_pull := 0.0065

@export_group("Collisions")
## Normal speed (m/s) at which a scrape becomes an impact.
@export var scrape_threshold := 2.2
## Normal speed (m/s) at which the car needs to respawn.
@export var crash_threshold := 5.2
