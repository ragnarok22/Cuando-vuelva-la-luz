extends RefCounted
## The test driver uses the same cues as the player: the street, traffic,
## lights, visible potholes and puddles, storefronts, the mirror, the
## windshield and subtitles. It presses digital keys without reading
## the expected outcome of an event.
##
## For anomalies, anomalies.visible() reports when an attentive driver
## could spot the change: it must be active, within sight and visible
## for long enough to notice.
##
## "cautious": avoid obstacles, keep a safe gap and respond to signals.
## "reckless": stay in the lane at full throttle without dodging or braking.

const Road := preload("res://scripts/road.gd")

var profile := "cautious"
## At the final fork, "red_car" follows the car and "arcade" takes the curbside path.
var path_choice := "red_car"
var cruise_speed := 13.2
## Set to false to verify that automatic wipes do not count as manual input.
var uses_wipers := true
## Set to false to simulate a distracted driver who misses every anomaly.
var spots_anomalies := true
var _light_cooldown := 0.0
var _horn := 0.0
var _honks := 0
var _red_car_flashing := false
var _wipe_cooldown := 0.0
var _stopped_time := 0.0
var _cinema_seen := -1.0
var _corner_seen := -1.0
var _memory := false
var _lap := -1


func _init(p := "cautious", c := "red_car") -> void:
	profile = p
	path_choice = c


func controls(journey, dt: float) -> Dictionary:
	var inputs := {
		"accelerate": 0.0,
		"brake": 0.0,
		"steer": 0.0,
		"flash_lights": false,
		"horn": false,
		"wipe": false,
		"mirror": false
	}
	var c = journey.car
	if journey.lap != _lap:
		_lap = journey.lap
		_cinema_seen = -1.0
		_corner_seen = -1.0
		_memory = false
		_honks = 0
	_light_cooldown = maxf(0.0, _light_cooldown - dt)
	_horn = maxf(0.0, _horn - dt)
	_wipe_cooldown = maxf(0.0, _wipe_cooldown - dt)
	var lane: float = Road.CENTER_LANE
	var target := cruise_speed
	if profile == "reckless":
		return _drive(journey, inputs, lane, 16.0)
	# Keep both wheel tracks clear of the pothole and away from the puddle.
	for b in journey.potholes:
		var d: float = b.s - c.s
		if d > -3.0 and d < 48.0:
			var options := [b.x - 1.6, b.x + 1.6]
			var best: float = options[0]
			var distance := -INF
			for x in options:
				var dry := 99.0
				for puddle in journey.puddles:
					if absf(puddle.s - b.s) < 8.0:
						dry = minf(dry, absf(x - puddle.x) - puddle.rx)
				if dry > distance:
					distance = dry
					best = x
			lane = best
	# If water covers the seaward lane, move toward the arcades.
	for puddle in journey.puddles:
		var d: float = puddle.s - c.s
		if d > -5.0 and d < 40.0 and puddle.rx > 2.0:
			lane = Road.ARCADE_LANE
	# Keep a safe distance from the red car and watch its brake lights.
	var red_car = journey.red_car
	if red_car.active:
		var gap: float = red_car.s - c.s - red_car.length
		# Account for both the occupied lane and the target lane.
		if gap > -1.0 and minf(absf(red_car.x - lane), absf(red_car.x - c.lateral_offset())) < 2.2:
			var desired_gap: float = 6.0 + 1.7 * c.speed
			target = minf(target, red_car.speed + (gap - desired_gap) * 0.45)
			if red_car.brake_light > 0.5 and gap < 22.0:
				target = minf(target, red_car.speed - 1.0)
		# Answer the red car's visible signals with a flash.
		var flashing: bool = red_car.signal_time > 0.0
		if flashing and not _red_car_flashing and gap > 0.0 and gap < 55.0:
			_request_lights(inputs)
		_red_car_flashing = flashing
	# Flash once when the distant cinema sign flickers.
	if (
		journey.cinema.flicker > 0.5
		and not journey.cinema.open
		and journey.cinema.s - c.s < 170.0
		and journey.cinema.s - c.s > 20.0
		and _cinema_seen < 0.0
	):
		_cinema_seen = journey.clock
		_request_lights(inputs)
	# Approach a lit cinema on a dark street slowly in the arcade lane.
	if (
		journey.cinema.light_level > 0.3
		and journey.cinema.s - c.s > -4.0
		and journey.cinema.s - c.s < 150.0
	):
		lane = Road.ARCADE_LANE
		if journey.lap == 2 and not _memory:
			target = minf(target, _stop_at(c, journey.cinema.s + 1.0))
		elif journey.cinema.s - c.s < 45.0:
			target = minf(target, 4.2)
	# Slow down for waves breaking over the seawall.
	var wave_distance: float = journey.wave.s - c.s
	if wave_distance > -2.0 and wave_distance < 110.0 and journey.wave.t < 0.5:
		target = minf(target, 6.4)
	# Wipe when water obscures the view.
	if uses_wipers and journey.windshield_coverage() > 0.25 and _wipe_cooldown <= 0.0:
		inputs.wipe = true
		_wipe_cooldown = 1.2
	# Flash the headlights to tell Dad about a visible anomaly.
	if (
		spots_anomalies
		and journey.anomalies.visible(journey)
		and journey.anomalies.current.type != "child_missing"
	):
		_request_lights(inputs)
	# If the seat is empty, watch the mirror and stop until the child returns.
	if journey.child_presence < 0.5 and (spots_anomalies or journey.lap == 3):
		inputs.mirror = true
		target = 0.0
	# Honk a greeting when passing the familiar corner.
	if journey.landmarks.has("corner") and _corner_seen < 0.0:
		var d: float = journey.landmarks.corner - c.s
		if d < 30.0 and d > -4.0:
			_corner_seen = journey.clock
			_request_horn(inputs)
	# Choose a path around the traffic island.
	for i in journey.islands:
		var d: float = i.s - c.s
		if d > -i.length * 0.5 - 4.0 and d < i.length * 0.5 + 60.0:
			lane = 6.0 if path_choice == "arcade" else Road.CENTER_LANE
			if path_choice == "arcade":
				target = minf(target, 8.0)
	# Stop at the door and honk twice.
	if journey.landmarks.has("home"):
		var d: float = journey.landmarks.home - c.s
		if d < 160.0:
			lane = Road.ARCADE_LANE
			target = minf(target, _stop_at(c, journey.landmarks.home))
			if c.speed < 0.3 and absf(d) < 10.0:
				_stopped_time += dt
				if _stopped_time > 1.3 and _honks < 2 and _horn <= 0.0:
					_honks += 1
					_request_horn(inputs)
					_horn = 0.45
	# Pass stopped cars in a free lane or brake behind them.
	for o in journey.others:
		if not o.active:
			continue
		var d: float = o.s - c.s
		if d > -6.0 and d < 75.0 and absf(o.x - lane) < 2.0 and o.speed < 1.0:
			lane = _free_lane(journey, o)
			if absf(c.lateral_offset() - o.x) < 2.0 and d > 0.0:
				target = minf(target, _stop_at(c, o.s - o.length - 4.0) + 2.0)
	# Wait for the memory to finish while stopped under the cinema sign.
	if (
		journey.lap == 2
		and not _memory
		and journey.cinema.light_level > 0.3
		and absf(journey.cinema.s + 1.0 - c.s) < 6.0
		and c.speed < 0.5
	):
		_stopped_time += dt
		if _stopped_time < 1.6 or journey.subtitle_time > 0.0:
			target = 0.0
		else:
			_memory = true
	elif not journey.landmarks.has("home"):
		_stopped_time = 0.0
	return _drive(journey, inputs, lane, target)


func _request_lights(inputs: Dictionary) -> void:
	if _light_cooldown <= 0.0:
		inputs.flash_lights = true
		_light_cooldown = 0.6


func _request_horn(inputs: Dictionary) -> void:
	inputs.horn = true


func _stop_at(c, target_s: float) -> float:
	var remainder: float = target_s - c.s
	if remainder <= 0.4:
		return 0.0
	return minf(cruise_speed, sqrt(2.0 * 2.2 * remainder))


func _free_lane(journey, obstruction) -> float:
	for x in [Road.CENTER_LANE, Road.SEA_LANE, Road.ARCADE_LANE]:
		if absf(x - obstruction.x) < 2.0:
			continue
		var clear_lane_side := true
		for o in journey.others:
			if (
				o != obstruction
				and o.active
				and absf(o.x - x) < 2.0
				and absf(o.s - obstruction.s) < 25.0
			):
				clear_lane_side = false
		if clear_lane_side:
			return x
	return Road.CENTER_LANE


## Use pure pursuit with a target ahead in the lane and digital steering inputs.
func _drive(journey, inputs: Dictionary, lane: float, target: float) -> Dictionary:
	var c = journey.car
	var look: float = 9.0 + c.speed * 0.85
	var sp: float = c.s + look
	var dx: float = Road.center(sp) + lane - c.world_x
	var error := wrapf(atan2(dx, look) - c.heading, -PI, PI)
	var distance := sqrt(dx * dx + look * look)
	var wheel_angle := atan(2.0 * c.settings.wheelbase * sin(error) / distance)
	var desired_gap: float = clampf(wheel_angle / maxf(c.available_steering(), 0.001), -1.0, 1.0)
	var remainder: float = desired_gap - c.steering_wheel
	if remainder > 0.04:
		inputs.steer = 1.0
	elif remainder < -0.04:
		inputs.steer = -1.0
	if c.speed < target - 0.3:
		inputs.accelerate = 1.0
	elif c.speed > target + 1.2 or target <= 0.0:
		inputs.brake = 1.0
	return inputs
