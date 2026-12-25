extends RefCounted
## 1955 Chevrolet. Kinematic bicycle model with smooth steering, progressive
## pedals, three gears, drag and limited tire grip. The car has its own
## world position and heading so it can stray from the centerline.

const Road := preload("res://scripts/road.gd")
const DrivingSettings := preload("res://scripts/driving_settings.gd")
const G := 9.81

var settings: DrivingSettings

# Physics state.
var world_x := 0.0
var s := 0.0
var heading := 0.0
## Direction of travel, which diverges from the heading as grip falls.
var course := 0.0
var speed := 0.0
## Normalized steering wheel position (−1 to 1) shown in the cockpit.
var steering_wheel := 0.0
## Front wheel angle.
var wheel_angle := 0.0
var pedal := 0.0
var brake_pressure := 0.0
var gear := 1
var shift_timer := 0.0
var rpm := 720.0
## Relative grip across all four tires (1 = normal wet asphalt).
var grip := 1.0
## Water under the left and right tires (0 to 1).
var left_water := 0.0
var right_water := 0.0

# Readings for the cockpit, audio and tests.
var longitudinal_accel := 0.0
var lateral_accel := 0.0
var yaw_rate := 0.0
var slip := 0.0
var engine_load := 0.0
var engine_braking_active := false


func _init(driving_settings: DrivingSettings = null) -> void:
	settings = driving_settings if driving_settings else load("res://data/driving.tres")


func place(s0: float, x0: float, v0 := 0.0) -> void:
	s = s0
	world_x = Road.center(s0) + x0
	heading = Road.heading(s0)
	course = heading
	speed = v0
	steering_wheel = 0.0
	wheel_angle = 0.0
	pedal = 0.0
	brake_pressure = 0.0
	gear = _gear_for_speed(v0)
	shift_timer = 0.0
	longitudinal_accel = 0.0
	lateral_accel = 0.0
	yaw_rate = 0.0
	slip = 0.0


func lateral_offset() -> float:
	return world_x - Road.center(s)


func relative_heading() -> float:
	return wrapf(heading - Road.heading(s), -PI, PI)


func position() -> Vector2:
	return Vector2(world_x, s)


func forward() -> Vector2:
	return Vector2(sin(heading), cos(heading))


func right() -> Vector2:
	return Vector2(cos(heading), -sin(heading))


func kmh() -> float:
	return speed * 3.6


## Wheel indices: front left, front right, rear left, rear right.
func wheel(i: int) -> Vector2:
	var length := settings.wheelbase * (0.5 if i < 2 else -0.5)
	var side := settings.track_width * (-0.5 if i % 2 == 0 else 0.5)
	return position() + forward() * length + right() * side


func corners() -> PackedVector2Array:
	var f := forward() * (settings.length * 0.5)
	var r := right() * (settings.width * 0.5)
	var c := position()
	return PackedVector2Array([c + f - r, c + f + r, c - f + r, c - f - r])


func available_steering() -> float:
	var q := speed / settings.reference_speed
	return settings.max_steering_angle / (1.0 + q * q)


func _gear_for_speed(current_speed: float) -> int:
	if current_speed > settings.upshift_speeds[1]:
		return 3
	if current_speed > settings.upshift_speeds[0]:
		return 2
	return 1


## Fixed step: pedals range from 0 to 1, steering from −1 (sea) to 1 (arcades).
func step(dt: float, accelerate: float, brake: float, steer: float) -> void:
	_update_pedals(dt, clampf(accelerate, 0.0, 1.0), clampf(brake, 0.0, 1.0))
	_steer(dt, clampf(steer, -1.0, 1.0))
	var v0 := speed
	var initial_course := course
	_longitudinal(dt)
	_lateral(dt)
	world_x += speed * sin(course) * dt
	s += speed * cos(course) * dt
	longitudinal_accel = (speed - v0) / dt
	lateral_accel = speed * wrapf(course - initial_course, -PI, PI) / dt


func _update_pedals(dt: float, accelerate: float, brake: float) -> void:
	var rate: float = (
		settings.throttle_rate if accelerate > pedal else settings.throttle_release_rate
	)
	pedal = move_toward(pedal, accelerate, dt * rate)
	rate = settings.brake_rate if brake > brake_pressure else settings.brake_release_rate
	brake_pressure = move_toward(brake_pressure, brake, dt * rate)


func _steer(dt: float, steer: float) -> void:
	if absf(steer) > 0.01:
		# Countersteer faster than the initial turn.
		var rate: float = settings.steering_rate
		if signf(steer) != signf(steering_wheel) and absf(steering_wheel) > 0.02:
			rate += settings.steering_return_rate
		steering_wheel = move_toward(steering_wheel, steer, dt * rate)
	else:
		steering_wheel = move_toward(steering_wheel, 0.0, dt * settings.steering_return_rate)
	# Take up the play in the steering column before the wheels turn.
	var control_input := steering_wheel * available_steering()
	var goal := wheel_angle
	if control_input > wheel_angle + settings.steering_play:
		goal = control_input - settings.steering_play
	elif control_input < wheel_angle - settings.steering_play:
		goal = control_input + settings.steering_play
	if absf(steering_wheel) < 0.001 and absf(wheel_angle) < settings.steering_play * 2.0:
		goal = 0.0
	wheel_angle = lerpf(wheel_angle, goal, 1.0 - exp(-dt / settings.wheel_lag))


func _longitudinal(dt: float) -> void:
	var mu: float = settings.wet_grip * grip
	# Upshifts interrupt power; downshifts are immediate.
	if shift_timer > 0.0:
		shift_timer = maxf(0.0, shift_timer - dt)
	elif gear < 3 and speed > settings.upshift_speeds[gear - 1] and pedal > 0.15:
		gear += 1
		shift_timer = settings.shift_time
	if gear > 1 and speed < settings.upshift_speeds[gear - 2] - 1.6:
		gear -= 1
	var thrust := 0.0
	if shift_timer <= 0.0:
		var roof := clampf(speed / settings.top_speed, 0.0, 1.0)
		thrust = pedal * settings.thrust[gear - 1] * (1.0 - roof * roof * roof)
		thrust = minf(thrust, mu * G * 0.6)
	var resistance := 0.0
	if speed > 0.0:
		var engine_braking: float = (
			settings.engine_braking * (1.0 - pedal) * (1.25 - 0.25 * gear) * minf(1.0, speed / 3.0)
		)
		resistance = (
			settings.rolling_resistance
			+ settings.air_drag * speed * speed
			+ engine_braking
			+ (left_water + right_water) * 0.5 * settings.water_drag
		)
	var braking := brake_pressure * minf(settings.max_braking, mu * G * 0.95)
	engine_load = clampf(thrust / maxf(0.01, settings.thrust[0]), 0.0, 1.0)
	speed += (thrust - resistance - braking) * dt
	# Braking and friction can stop the car but cannot reverse it.
	if speed <= 0.0:
		speed = 0.0
	engine_braking_active = speed == 0.0 and brake_pressure > 0.3
	# Engine speed for the sound and cockpit instruments.
	var engine_speed: float = settings.idle_rpm + speed * settings.gear_ratios[gear - 1]
	if shift_timer > 0.0:
		engine_speed = (
			lerpf(
				settings.idle_rpm + speed * settings.gear_ratios[gear - 1],
				settings.idle_rpm + speed * settings.gear_ratios[gear - 2],
				shift_timer / settings.shift_time
			)
			* (1.0 - 0.15 * sin(PI * shift_timer / settings.shift_time))
		)
	rpm = lerpf(
		rpm,
		maxf(settings.idle_rpm + pedal * 260.0 * float(speed < 1.0), engine_speed),
		1.0 - exp(-dt * 9.0)
	)


func _lateral(dt: float) -> void:
	var mu: float = settings.wet_grip * grip
	var desired := speed * tan(wheel_angle) / settings.wheelbase
	var max_speed := mu * G / maxf(speed, 1.0)
	yaw_rate = clampf(desired, -max_speed, max_speed)
	# Wet tires pull the car toward the wetter side.
	yaw_rate += (right_water - left_water) * settings.water_pull * speed
	heading += yaw_rate * dt
	# Available grip determines how closely travel follows the chassis.
	var difference := wrapf(heading - course, -PI, PI)
	var k: float = settings.grip_recovery * grip * grip
	var turn := difference * (1.0 - exp(-k * dt))
	var limit := mu * G / maxf(speed, 0.5) * dt
	course += clampf(turn, -limit, limit)
	slip = wrapf(heading - course, -PI, PI)
	if speed < 0.05:
		course = heading


## Checkpoint snapshot.
func save_state() -> Dictionary:
	return {
		"world_x": world_x,
		"s": s,
		"heading": heading,
		"course": course,
		"speed": speed,
		"gear": gear
	}


func restore_state(d: Dictionary) -> void:
	world_x = d.world_x
	s = d.s
	heading = d.heading
	course = d.course
	speed = d.speed
	gear = d.gear
	steering_wheel = 0.0
	wheel_angle = 0.0
	pedal = 0.0
	brake_pressure = 0.0
	shift_timer = 0.0
	left_water = 0.0
	right_water = 0.0
	grip = 1.0
