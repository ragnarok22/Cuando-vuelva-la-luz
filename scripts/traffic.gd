extends RefCounted
## A traffic car follows the road in (s, x) coordinates.
## Both the red Chevrolet and parked cars use this class.
## Story events supply commands independently of player input and wall time.

const Road := preload("res://scripts/road.gd")

var id := "red_car"
var model := "chevrolet"
var s := 0.0
var x := Road.CENTER_LANE
var speed := 0.0
var active := false
## Target speed and available acceleration.
var cruise_speed := 0.0
var acceleration := 1.5
var decel := 2.0
var target_x := Road.CENTER_LANE
var lateral_speed := 0.0
## Tail lights (0..1), brake lights (0..1), hazards and signals.
var tail_lights := 1.0
var brake_light := 0.0
var signal_time := 0.0
var flash_rate := 0.0
var blinker := 0
var length := 4.97
var width := 1.88
## Scheduled braking: time remaining and target speed.
var braking := 0.0
var braking_speed := 0.0
var braking_decel := 4.5
## Minimum gap to the next car in the same lane.
var safe_gap := 9.0
var _clock := 0.0


func place(s0: float, x0: float, v0: float, initial_cruise := -1.0) -> void:
	s = s0
	x = x0
	target_x = x0
	speed = v0
	cruise_speed = v0 if initial_cruise < 0.0 else initial_cruise
	active = true
	braking = 0.0
	signal_time = 0.0
	blinker = 0
	lateral_speed = 0.0


func park(s0: float, x0: float) -> void:
	place(s0, x0, 0.0, 0.0)
	tail_lights = 0.25


func brake(target_speed: float, duration: float, strength := 4.5) -> void:
	braking = duration
	braking_speed = target_speed
	braking_decel = strength


func change_lane(destination: float) -> void:
	target_x = destination
	blinker = int(signf(destination - x))


func flash_tail_lights(duration: float, pace := 2.6) -> void:
	signal_time = duration
	flash_rate = pace


func heading() -> float:
	return Road.heading(s) + atan2(lateral_speed, maxf(speed, 0.8))


func center() -> Vector2:
	return Vector2(Road.center(s) + x, s)


func forward() -> Vector2:
	var r := heading()
	return Vector2(sin(r), cos(r))


func velocity() -> Vector2:
	return forward() * speed


func body() -> Dictionary:
	return {
		"center": center(),
		"forward": forward(),
		"half_extents": Vector2(length * 0.5, width * 0.5),
		"velocity": velocity(),
		"movable": speed > 0.1 or cruise_speed > 0.0,
		"id": id
	}


## Current tail light intensity (0..1).
func tail_light() -> float:
	var flicker := 0.0
	if signal_time > 0.0:
		flicker = float(fmod(_clock * flash_rate, 1.0) < 0.5)
	return clampf(maxf(tail_lights * 0.32 + brake_light * 0.68, flicker), 0.0, 1.0)


## ahead: {s, speed} of the closest body ahead in this lane, or {}.
func step(dt: float, ahead: Dictionary) -> void:
	_clock += dt
	signal_time = maxf(0.0, signal_time - dt)
	if not active:
		return
	var goal := cruise_speed
	var strength := decel
	if braking > 0.0:
		braking -= dt
		goal = minf(goal, braking_speed)
		strength = braking_decel
	if not ahead.is_empty():
		var gap: float = ahead.s - s - length
		if gap < safe_gap * 2.5:
			# Match the speed of the vehicle ahead.
			var allowed: float = maxf(0.0, ahead.speed + (gap - safe_gap) * 0.45)
			if allowed < goal:
				goal = allowed
				strength = maxf(strength, 4.0 if gap < safe_gap else 2.6)
	var before := speed
	if speed < goal:
		speed = move_toward(speed, goal, acceleration * dt)
	else:
		speed = move_toward(speed, goal, strength * dt)
	var slowing := (before - speed) / dt
	var target_brake := 1.0 if slowing > 0.9 or (speed < 0.15 and cruise_speed > 0.0) else 0.0
	brake_light = move_toward(
		brake_light, target_brake, dt * (14.0 if target_brake > brake_light else 5.0)
	)
	# Change lanes smoothly while moving.
	var remainder := target_x - x
	var desired_speed := clampf(remainder * 0.9, -1.4, 1.4) * minf(1.0, speed / 3.0)
	lateral_speed = move_toward(lateral_speed, desired_speed, dt * 1.6)
	x += lateral_speed * dt
	if absf(remainder) < 0.08:
		blinker = 0
	s += speed * dt


func save_state() -> Dictionary:
	return {
		"s": s,
		"x": x,
		"speed": speed,
		"active": active,
		"cruise_speed": cruise_speed,
		"target_x": target_x,
		"tail_lights": tail_lights,
		"acceleration": acceleration,
		"decel": decel,
		"safe_gap": safe_gap,
		"id": id,
		"model": model,
		"length": length,
		"width": width,
		"signal_time": signal_time,
		"flash_rate": flash_rate
	}


func restore_state(d: Dictionary) -> void:
	id = d.id
	model = d.model
	length = d.length
	width = d.width
	s = d.s
	x = d.x
	speed = d.speed
	active = d.active
	cruise_speed = d.cruise_speed
	target_x = d.target_x
	tail_lights = d.tail_lights
	acceleration = d.acceleration
	decel = d.decel
	safe_gap = d.safe_gap
	braking = 0.0
	signal_time = d.signal_time
	flash_rate = d.flash_rate
	blinker = 0
	lateral_speed = 0.0
	brake_light = 0.0
