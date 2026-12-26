extends SceneTree
## Deterministic tests for handling, collisions and both routes.
## godot --headless --path . --script res://tests/simulation.gd

const Journey := preload("res://scripts/journey.gd")
const Vehicle := preload("res://scripts/vehicle.gd")
const Road := preload("res://scripts/road.gd")
const TestDriver := preload("res://tests/test_driver.gd")
const Child := preload("res://scripts/child.gd")
const DT := 1.0 / 60.0

var failures := 0
var checks := 0


func check(ok: bool, detail_text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", detail_text)


func controls(accelerate := 0.0, brake := 0.0, steer := 0.0) -> Dictionary:
	return {
		"accelerate": accelerate,
		"brake": brake,
		"steer": steer,
		"flash_lights": false,
		"horn": false,
		"wipe": false,
		"mirror": false
	}


func new_journey(short_trip := true) -> Journey:
	var journey := Journey.new()
	journey.start(short_trip)
	journey.outputs.clear()
	return journey


func simulate(journey: Journey, seconds: float, m: Dictionary) -> void:
	for i in int(round(seconds / DT)):
		journey.step(DT, m)


## Standalone car on a straight course without road edges or collisions.
## Use the same default resource as the game: data/driving.tres.
func _make_car() -> Vehicle:
	var c := Vehicle.new()
	c.place(0.0, 0.0, 0.0)
	return c


func test_vehicle() -> void:
	var c := _make_car()
	check(
		c.settings.resource_path == "res://data/driving.tres", "the settings come from the resource"
	)
	check(
		new_journey().car.settings.resource_path == "res://data/driving.tres",
		"the journey uses the same resource"
	)
	var t := 0.0
	while c.kmh() < 40.0 and t < 20.0:
		c.step(DT, 1.0, 0.0, 0.0)
		t += DT
	check(t >= 6.0 and t <= 8.0, "0-40 km/h in 6-8 s (%.2f s)" % t)
	for i in 60 * 40:
		c.step(DT, 1.0, 0.0, 0.0)
	check(c.kmh() >= 60.0 and c.kmh() <= 65.0, "top speed is 60-65 km/h (%.1f)" % c.kmh())
	# Brake on wet pavement from 40 km/h.
	c = _make_car()
	c.speed = 40.0 / 3.6
	c.gear = 2
	var s0 := c.s
	t = 0.0
	var peak := 0.0
	while c.speed > 0.0 and t < 10.0:
		var v0 := c.speed
		c.step(DT, 0.0, 1.0, 0.0)
		peak = maxf(peak, (v0 - c.speed) / DT)
		t += DT
	var d := c.s - s0
	check(d >= 9.0 and d <= 13.0, "stops from 40 km/h in 9-13 m (%.2f m)" % d)
	check(peak >= 5.0 and peak <= 7.0, "wet braking deceleration is 5-7 m/s² (%.2f)" % peak)
	var stopped := c.s
	for i in 180:
		c.step(DT, 0.0, 1.0, 0.0)
	check(c.speed == 0.0 and absf(c.s - stopped) < 1e-6, "S holds the car still without reversing")
	# Steering at rest turns the wheels without moving the car.
	c = _make_car()
	var stationary_time := [c.s, c.world_x, c.heading]
	for i in 300:
		c.step(DT, 0.0, 0.0, 1.0)
	check(
		[c.s, c.world_x, c.heading] == stationary_time, "steering at rest leaves the car stationary"
	)
	check(c.wheel_angle > 0.3, "steering at rest turns the wheels")
	# Steering returns to center and becomes less sensitive at speed.
	for i in 120:
		c.step(DT, 0.0, 0.0, 0.0)
	check(absf(c.steering_wheel) < 0.02, "the steering wheel centers when released")
	c.speed = 4.0
	var slow := c.available_steering()
	c.speed = 16.0
	check(c.available_steering() < slow * 0.4, "steering sensitivity decreases with speed")
	# A short key press produces a small correction without a lateral jump.
	c = _make_car()
	c.speed = 13.0
	c.gear = 2
	var x0 := c.world_x
	for i in 9:
		c.step(DT, 0.4, 0.0, 1.0)
	for i in 60:
		c.step(DT, 0.4, 0.0, 0.0)
	var detour := c.world_x - x0
	check(detour > 0.05 and detour < 1.2, "a short tap makes a small correction (%.2f m)" % detour)
	# Release W and let the car coast to a stop.
	c = _make_car()
	c.speed = 50.0 / 3.6
	c.gear = 3
	c.step(DT, 0.0, 0.0, 0.0)
	var v1 := c.speed
	for i in 60:
		c.step(DT, 0.0, 0.0, 0.0)
	check(
		c.speed < v1 and c.speed > v1 * 0.85,
		"releasing W slows the car gradually (%.1f km/h after 1 s)" % c.kmh()
	)
	for i in 60 * 60:
		c.step(DT, 0.0, 0.0, 0.0)
	check(c.speed == 0.0, "the car coasts to a stop")


## The driver can distinguish starting, hard braking and hitting water by sound.
func test_hard_braking() -> void:
	var names := {}
	for action in ["slow_down", "wheel"]:
		var journey := new_journey()
		journey.red_car.place(300.0, Road.CENTER_LANE, 10.8, 10.8)
		journey.story_events.ambience.red_car_started = true
		journey.car.speed = 11.0
		journey.car.gear = 2
		var heard := []
		for i in 150:
			journey.step(DT, controls(0.0, 1.0 if action == "slow_down" else 0.0))
			for s in journey.outputs:
				heard.append(s.event_name)
			journey.outputs.clear()
		names[action] = heard
	check(
		names.slow_down.count("hard_braking") == 1,
		"hard braking plays one sound (%d)" % names.slow_down.count("hard_braking")
	)
	check(not names.wheel.has("hard_braking"), "letting off the gas produces no braking sound")


func test_idle() -> void:
	var journey := new_journey()
	var s0: float = journey.car.s
	var x0: float = journey.car.world_x
	simulate(journey, 10.0, controls())
	check(
		journey.car.s == s0 and journey.car.world_x == x0 and journey.car.speed == 0.0,
		"the car stays still for 10 s without input"
	)
	check(
		journey.state == Journey.State.DRIVING and journey.mistakes == 0,
		"staying still incurs no penalty"
	)
	check(journey.hint.contains("W"), "a subtle hint explains how to start")
	var engine_running := false
	var v2 := Journey.new()
	v2.start(true)
	for s in v2.outputs:
		engine_running = engine_running or s.event_name == "engine"
	check(engine_running, "the engine starts at the beginning of the trip")


func test_throttle_only() -> void:
	var journey := new_journey()
	var collisions := 0
	var t := 0.0
	while t < 150.0 and journey.state != Journey.State.ENDING:
		journey.step(DT, controls(1.0))
		for s in journey.outputs:
			if s.event_name in ["crash", "impact", "scrape"]:
				collisions += 1
		journey.outputs.clear()
		t += DT
	check(journey.state != Journey.State.ENDING, "W alone cannot finish the game")
	check(collisions > 0, "W alone leads to the wall or curb on a bend")
	check(
		journey.mistakes > 0,
		"W alone causes a crash and a checkpoint reset (%d)" % journey.mistakes
	)


func test_continuity() -> void:
	# Each step must stay within the distance allowed by the current speed.
	var journey := new_journey()
	var driver := TestDriver.new("cautious")
	var worst := 0.0
	var previous: Vector2 = journey.car.position()
	for i in 60 * 40:
		var previous_state := journey.state
		journey.step(DT, driver.controls(journey, DT))
		journey.outputs.clear()
		var now: Vector2 = journey.car.position()
		if previous_state == Journey.State.DRIVING and journey.state == Journey.State.DRIVING:
			worst = maxf(worst, now.distance_to(previous) - journey.car.speed * DT)
		previous = now
	check(worst < 0.05, "no sudden lateral movement (%.3f m)" % worst)


## Use the same pothole and seed to compare braking, accelerating and swerving.
func _drive_over_pothole(run_seed: int, action: String) -> Dictionary:
	var journey := Journey.new()
	journey.start(true, run_seed)
	var b: Dictionary = journey.potholes[0]
	var puddle: Dictionary = journey.puddles[0]
	# Remove the red car to isolate the pothole.
	journey.red_car.place(b.s + 90.0, Road.CENTER_LANE, 10.8, 10.8)
	journey.story_events.ambience.red_car_started = true
	var lane: float = b.x + 0.75 * signf(b.x - Road.CENTER_LANE)
	if action == "dodge":
		lane = b.x + 1.9 * signf(b.x - puddle.x)
	journey.car.place(b.s - 28.0, lane, 9.0)
	journey.car.gear = 2
	var hits := []
	var impulses := 0.0
	while journey.car.s < b.s + 8.0 and journey.clock < 30.0:
		var m := controls()
		# Use proportional analog input to follow the wheel track precisely.
		var c = journey.car
		var heading_error: float = c.heading - Road.heading(c.s)
		m.steer = clampf(1.2 * (lane - c.lateral_offset()) - 9.0 * heading_error, -1.0, 1.0)
		if action == "slow_down" and journey.car.s > b.s - 18.0:
			# Brake and cross slowly, keeping enough throttle to avoid stopping.
			m.brake = 1.0 if journey.car.speed > 3.8 else 0.0
			m.accelerate = 0.45 if journey.car.speed < 3.0 else 0.0
		elif action != "slow_down":
			m.accelerate = 1.0
		journey.step(DT, m)
		for s in journey.outputs:
			if s.event_name == "pothole":
				hits.append(s)
		for imp in journey.impulses:
			impulses += absf(imp.strength)
		journey.outputs.clear()
		journey.impulses.clear()
	var strength := 0.0
	for g in hits:
		strength = maxf(strength, g.strength)
	return {
		"hits": hits.size(),
		"strength": strength,
		"impulses": impulses,
		"side": hits[0].side if hits.size() > 0 else 0.0,
		"history": journey.story_events.history,
		"b": b
	}


func test_pothole() -> void:
	for run_seed in [20260237, 7]:
		var slow_down := _drive_over_pothole(run_seed, "slow_down")
		var speed_up := _drive_over_pothole(run_seed, "speed_up")
		var dodge := _drive_over_pothole(run_seed, "dodge")
		print(
			(
				"  pothole %d: brake %s · accelerate %s · dodge %s"
				% [
					run_seed,
					[slow_down.hits, snappedf(slow_down.strength, 0.01)],
					[speed_up.hits, snappedf(speed_up.strength, 0.01)],
					[dodge.hits, dodge.impulses]
				]
			)
		)
		check(
			slow_down.hits > 0 and speed_up.hits > 0,
			"hitting the pothole produces a sound (%d)" % run_seed
		)
		check(
			speed_up.strength > slow_down.strength * 1.6,
			(
				"higher speeds produce stronger impacts (%.2f vs %.2f)"
				% [speed_up.strength, slow_down.strength]
			)
		)
		check(speed_up.impulses > slow_down.impulses, "the shake increases with speed")
		check(
			dodge.hits == 0 and dodge.impulses == 0.0,
			"dodging produces no sound or shake (%d)" % run_seed
		)
		# The inside wheels hit the pothole when the car passes to the outside.
		var wheel_side: float = -signf(speed_up.b.x - Road.CENTER_LANE)
		check(
			signf(speed_up.side) == wheel_side,
			"the impact comes from the side of the wheel that hit the pothole"
		)
		var success := false
		for h in dodge.history:
			success = success or (h.id == "pothole" and h.result == "success")
		check(success, "dodging resolves the event")


func test_collisions() -> void:
	# A slow scrape costs speed and emits one alert per contact.
	var journey := new_journey()
	journey.car.place(20.0, Road.SEAWALL + 1.6, 5.0)
	journey.car.heading = Road.heading(20.0) - 0.18
	journey.car.course = journey.car.heading
	var warnings := 0
	var speed_before: float = journey.car.speed
	for i in 90:
		journey.step(DT, controls(0.3))
		for s in journey.outputs:
			if s.event_name in ["scrape", "impact"]:
				warnings += 1
		journey.outputs.clear()
	check(warnings == 1, "a long scrape triggers only one warning (%d)" % warnings)
	check(journey.car.speed < speed_before, "scraping slows the car")
	check(
		journey.state == Journey.State.DRIVING and journey.mistakes == 0,
		"a scrape does not reset the car"
	)
	check(
		journey.car.lateral_offset() > Road.SEAWALL + journey.car.settings.width * 0.45,
		"the car stays inside the seawall"
	)
	# Release the wheel and drive away without getting stuck.
	for i in 180:
		journey.step(DT, controls(0.5, 0.0, 0.4))
		journey.outputs.clear()
	check(
		journey.car.speed > 2.0 and journey.car.lateral_offset() > Road.SEAWALL + 1.2,
		"the car pulls away after a scrape"
	)
	# A hard frontal collision returns the car to a safe spot.
	journey = new_journey()
	journey.car.place(14.0, 2.0, 15.0)
	journey.car.heading = Road.heading(14.0) - 0.95
	journey.car.course = journey.car.heading
	var crash := false
	for i in 120:
		journey.step(DT, controls(1.0))
		for s in journey.outputs:
			crash = crash or s.event_name == "crash"
		journey.outputs.clear()
		if journey.state == Journey.State.RECOVERING:
			break
	check(
		crash and journey.state == Journey.State.RECOVERING and journey.mistakes == 1,
		"a severe crash triggers recovery"
	)
	simulate(journey, Journey.RECOVERY_TIME + 0.1, controls())
	check(journey.state == Journey.State.DRIVING, "driving resumes")
	var x: float = journey.car.lateral_offset()
	check(x > Road.SEAWALL + 1.5 and x < Road.CURB - 1.5, "the car respawns at a safe point")
	var driver := TestDriver.new("cautious")
	var mistakes: int = journey.mistakes
	for i in 60 * 6:
		journey.step(DT, driver.controls(journey, DT))
		journey.outputs.clear()
	check(journey.mistakes == mistakes, "the driver can continue safely after respawning")
	# Hit the stationary red car.
	journey = new_journey()
	journey.red_car.place(journey.car.s + 14.0, journey.car.lateral_offset(), 0.0, 0.0)
	journey.story_events.ambience.red_car_started = true
	journey.red_car.cruise_speed = 0.0
	journey.car.speed = 9.0
	var tap := ""
	for i in 120:
		journey.step(DT, controls(1.0))
		for s in journey.outputs:
			if s.event_name in ["crash", "impact", "scrape"] and tap == "":
				tap = s.event_name
		journey.outputs.clear()
	check(tap != "", "hitting the stopped red car registers a collision")
	check(journey.car.s < journey.red_car.s + 0.5, "cars cannot pass through each other")


func test_head_movement() -> void:
	# Looking around cannot affect the simulation. The integration test
	# also checks that the headlights follow the car.
	var a := new_journey()
	var b := new_journey()
	var pa := TestDriver.new("cautious")
	var pb := TestDriver.new("cautious")
	for i in 60 * 20:
		var m := pa.controls(a, DT)
		var n := pb.controls(b, DT)
		n["view"] = Vector2(1.0, -0.4)
		a.step(DT, m)
		b.step(DT, n)
		a.outputs.clear()
		b.outputs.clear()
	check(
		a.car.position() == b.car.position() and a.car.heading == b.car.heading,
		"looking around preserves the trajectory"
	)


func test_frame_rates() -> void:
	# Compare the trajectory at 30, 60 and 120 steps per second.
	var results := []
	for hz in [30.0, 60.0, 120.0]:
		var c := _make_car()
		var dt: float = 1.0 / hz
		for i in int(hz * 6.0):
			c.step(dt, 1.0, 0.0, 0.0)
		for i in int(hz * 1.5):
			c.step(dt, 0.6, 0.0, 0.7)
		for i in int(hz * 2.0):
			c.step(dt, 0.0, 1.0, 0.0)
		results.append(c.position())
	check(
		results[0].distance_to(results[1]) < 0.6 and results[2].distance_to(results[1]) < 0.3,
		"driving is independent of the step rate (%s)" % str(results)
	)


func _drive_route(short_trip: bool, profile: String, path_choice: String) -> Dictionary:
	var journey := Journey.new()
	journey.start(short_trip)
	var driver := TestDriver.new(profile, path_choice)
	var limit := 400.0 if short_trip else 1200.0
	var laps := []
	var lap := -1
	while journey.state != Journey.State.ENDING and journey.clock < limit:
		journey.step(DT, driver.controls(journey, DT))
		journey.outputs.clear()
		journey.impulses.clear()
		if journey.lap != lap:
			lap = journey.lap
			laps.append(snappedf(journey.clock, 0.1))
	var story_events: Array = journey.story_events.history
	var ids := {}
	for h in story_events:
		ids[h.id] = h.result
	var success := 0
	for h in story_events:
		if h.result == "success":
			success += 1
	print(
		(
			"  %s %s %s: finished=%s t=%s mistakes=%d events=%d successes=%d laps=%s"
			% [
				"short_trip" if short_trip else "full_trip",
				profile,
				path_choice,
				journey.state == Journey.State.ENDING,
				journey.time_string(),
				journey.mistakes,
				story_events.size(),
				success,
				str(laps)
			]
		)
	)
	return {
		"finish": journey.state == Journey.State.ENDING,
		"t": journey.clock,
		"mistakes": journey.mistakes,
		"story_events": story_events.size(),
		"success": success,
		"journey": journey
	}


func test_routes() -> void:
	for short_trip in [true, false]:
		for path_choice in ["red_car", "arcade"]:
			var r := _drive_route(short_trip, "cautious", path_choice)
			var route_name: String = ("short " if short_trip else "full ") + path_choice
			check(r.finish, "route %s: actual controls can finish the game" % route_name)
			check(r.story_events == 15, "route %s: 15 story events" % route_name)
			check(
				r.success >= 12,
				"route %s: careful driving resolves most events (%d)" % [route_name, r.success]
			)
			check(r.mistakes == 0, "route %s: no crashes" % route_name)
			var v0: Journey = r.journey
			check(v0.retries == 0, "route %s: an attentive player avoids retries" % route_name)
			var anomalous_laps := 0
			for h in v0.anomalies.history:
				if h.type != "":
					anomalous_laps += 1
			check(
				anomalous_laps >= 1,
				"route %s: an anomaly appears (%d laps)" % [route_name, anomalous_laps]
			)
			if short_trip:
				check(
					r.t > 90.0 and r.t < 170.0, "short route takes about 2 minutes (%.0f s)" % r.t
				)
			else:
				check(
					r.t > 400.0 and r.t < 780.0, "full route takes about 10 minutes (%.0f s)" % r.t
				)
			if short_trip and path_choice == "red_car":
				var journey: Journey = r.journey
				check(journey.narration == Journey.RADIO[5], "final radio subtitle")
				check(
					journey.story_events.history[14].id == "home",
					"the final event is arriving home"
				)
	# Even reckless driving should allow recovery at a valid point.
	var t := _drive_route(true, "reckless", "red_car")
	check(t.mistakes > 0, "full throttle without dodging has consequences")
	var journey: Journey = t.journey
	check(
		journey.state != Journey.State.ENDING or t.mistakes > 0, "reckless driving has consequences"
	)


func test_without_wipers() -> void:
	var journey := Journey.new()
	journey.start(true)
	var driver := TestDriver.new("cautious")
	driver.uses_wipers = false
	while journey.state != Journey.State.ENDING and journey.clock < 400.0:
		journey.step(DT, driver.controls(journey, DT))
		journey.outputs.clear()
		journey.impulses.clear()
	var clear_lane := ""
	for h in journey.story_events.history:
		if h.id == "clear_lane":
			clear_lane = h.result
	check(journey.state == Journey.State.ENDING, "the journey can end without manual wiping")
	check(
		clear_lane != "" and clear_lane != "success",
		"automatic wipers cannot clear the windshield event (%s)" % clear_lane
	)


## Advance the child animation with the car's acceleration held constant.
func animate(
	n: Child,
	journey: Journey,
	seconds: float,
	lateral_offset := 0.0,
	longitudinal := 0.0,
	events := [],
	hits := []
) -> Dictionary:
	var minimum := {"breath": 9.0, "body_x": 99.0, "body_y": 99.0, "mouth": 9.0}
	var maximum := {"breath": -9.0, "body_x": -99.0, "lean_in": -9.0, "mouth": -9.0, "eyelid": 0.0}
	var closed_count := 0
	var closed := false
	for i in int(round(seconds / DT)):
		journey.car.lateral_accel = lateral_offset
		journey.car.longitudinal_accel = longitudinal
		n.step(DT, journey, events if i == 0 else [], hits if i == 0 else [])
		minimum.breath = minf(minimum.breath, n.breath)
		maximum.breath = maxf(maximum.breath, n.breath)
		minimum.body_x = minf(minimum.body_x, n.body.x)
		minimum.body_y = minf(minimum.body_y, n.body.y)
		maximum.body_x = maxf(maximum.body_x, n.body.x)
		maximum.lean_in = maxf(maximum.lean_in, n.lean_in)
		minimum.mouth = minf(minimum.mouth, n.mouth)
		maximum.mouth = maxf(maximum.mouth, n.mouth)
		if n.eyelid > 0.95 and not closed:
			closed_count += 1
		closed = n.eyelid > 0.95
	return {"min": minimum, "max": maximum, "blinks": closed_count}


func test_child() -> void:
	var journey := new_journey()
	var n := Child.new()
	# Use the same seed without forces to separate inertia from fidgeting.
	var twin := Child.new()
	n.start(1)
	twin.start(1)
	var stationary_time := animate(n, journey, 12.0)
	animate(twin, journey, 12.0)
	check(
		stationary_time.min.breath < -0.8 and stationary_time.max.breath > 0.8, "the child breathes"
	)
	check(
		stationary_time.blinks >= 2 and stationary_time.blinks <= 8,
		"the child blinks occasionally (%d in 12 s)" % stationary_time.blinks
	)
	check(
		stationary_time.max.body_x - stationary_time.min.body_x > 0.8,
		"the child shifts in his seat while stopped"
	)
	check(n.body.length() < 3.0, "the child stays in his seat (%.2f px)" % n.body.length())
	# In a right turn the torso moves left in the mirror.
	animate(n, journey, 1.5, 3.0)
	animate(twin, journey, 1.5)
	check(
		n.body.x - twin.body.x < -2.5,
		"the child leans outward on a bend (%.2f px)" % (n.body.x - twin.body.x)
	)
	check(n.tilt - twin.tilt < -0.03, "the child tilts his head")
	animate(n, journey, 2.5)
	animate(twin, journey, 2.5)
	check(n.body.distance_to(twin.body) < 0.3, "the child settles back after the bend")
	animate(n, journey, 1.0, 0.0, -6.0)
	animate(twin, journey, 1.0)
	check(n.lean_in - twin.lean_in > 0.015, "braking moves the child forward toward the mirror")
	animate(n, journey, 2.5)
	animate(twin, journey, 2.5)
	var bounce := 0.0
	for i in 90:
		n.step(DT, journey, [], [{"strength": 0.9, "side": 1.0, "axis": 1}] if i == 0 else [])
		twin.step(DT, journey, [], [])
		bounce = minf(bounce, n.body.y - twin.body.y)
	check(
		bounce < -1.0 and absf(n.body.y - twin.body.y) < 0.5,
		"the child bounces and settles after a pothole"
	)
	# The wave draws his gaze toward the sea.
	journey.wave = {"s": journey.car.s + 40.0, "t": -1.0, "strength": 0.5}
	animate(n, journey, 0.8)
	check(n.gaze.x < -0.6 and n.turn < -0.3, "the child looks toward the wave on the seaward side")
	journey.wave = {"s": -1000.0, "t": 99.0, "strength": 0.0}
	# He returns the driver's gaze in the mirror.
	journey.looking_in_mirror = true
	animate(n, journey, 0.08)
	check(
		absf(n.gaze.x) < 0.22 and n.turn < -0.4,
		"the eyes lead the head when looking back from the window"
	)
	animate(n, journey, 0.52)
	check(n.gaze.length() < 0.1, "the child holds the driver's gaze")
	check(
		n.lean_in > 0.025 and n.brows > 0.2, "the child leans closer when he recognizes the driver"
	)
	journey.looking_in_mirror = false
	# He only speaks during his own subtitles.
	journey = Journey.new()
	journey.say("cinema_clue", 3.0)
	var speaking := animate(n, journey, 1.5)
	check(speaking.max.mouth > 0.4, "the child moves his mouth while speaking")
	journey.subtitle_time = 0.0
	animate(n, journey, 1.0)
	check(n.mouth < 0.01, "the child closes his mouth when he stops speaking")
	journey = new_journey()
	var radio := animate(n, journey, 1.0, 0.0, 0.0, [{"event_name": "radio"}])
	check(radio.max.mouth < 0.01, "the child stays silent while the radio plays")
	check(n.gaze.y > 0.5 and n.nod > 0.4, "the child lowers his eyes and chin toward the radio")
	# Check determinism.
	var a := Child.new()
	var b := Child.new()
	a.start(5)
	b.start(5)
	animate(a, journey, 6.0, 1.0)
	animate(b, journey, 6.0, 1.0)
	check(
		a.body == b.body and a.eyelid == b.eyelid and a.gaze == b.gaze, "same seed, same gestures"
	)


## Run the test driver until the condition is met or time runs out.
func run_until(journey: Journey, driver, condition: Callable, limit := 400.0, extra := {}) -> void:
	while not condition.call() and journey.clock < limit and journey.state != Journey.State.ENDING:
		var m: Dictionary = driver.controls(journey, DT)
		m.merge(extra, true)
		journey.step(DT, m)
		journey.outputs.clear()
		journey.impulses.clear()


func test_anomalies() -> void:
	# Learn the normal street on the first lap and spot a change on the second.
	var journey := new_journey()
	check(not journey.anomalies.has_anomaly(), "the first lap has no anomaly")
	var driver := TestDriver.new("cautious")
	run_until(journey, driver, func() -> bool: return journey.lap == 1)
	check(
		journey.anomalies.has_anomaly() and journey.anomalies.current.type in ["moon", "twin"],
		"the second lap has an anomaly in plain sight"
	)
	var radio := false
	while not radio and journey.lap == 1 and journey.clock < 400.0:
		journey.step(DT, driver.controls(journey, DT))
		for s in journey.outputs:
			radio = radio or (s.event_name == "radio" and s.strength < 0.4)
		journey.outputs.clear()
		journey.impulses.clear()
	check(radio, "Dad answers with a radio click")
	run_until(
		journey,
		driver,
		func() -> bool: return journey.anomalies.current.t > 4.0 or journey.lap != 1
	)
	var twin_lit := false
	for o in journey.others:
		twin_lit = twin_lit or (o.id == "twin" and o.tail_lights > 0.05)
	check(journey.lap == 1 and journey.moon < 0.05 and not twin_lit, "the anomaly subsides")
	run_until(journey, driver, func() -> bool: return journey.lap == 2)
	check(
		journey.lap == 2 and journey.retry == 0,
		"spotting the anomaly and flashing the headlights clears the lap"
	)

	# A distracted driver repeats the lap until it has no anomaly.
	journey = new_journey()
	driver = TestDriver.new("cautious")
	driver.spots_anomalies = false
	run_until(
		journey,
		driver,
		func() -> bool: return journey.retry == 1 and journey.state == Journey.State.DRIVING
	)
	check(journey.lap == 1 and journey.retry == 1, "missing the anomaly repeats the lap")
	check(
		Journey.Dialogue.CHILD.find_key(journey.narration) in Journey.Dialogue.RETRY_LINES.missed,
		"the child notices the street repeating: %s" % journey.narration
	)
	run_until(
		journey,
		driver,
		func() -> bool: return journey.retry == 2 and journey.state == Journey.State.DRIVING
	)
	check(not journey.anomalies.has_anomaly(), "the lap has no anomaly after two failures")
	run_until(journey, driver, func() -> bool: return journey.lap == 2)
	check(
		journey.lap == 2 and journey.retries == 2, "the player can continue without getting stuck"
	)

	# An unjustified flash raises a false alarm.
	journey = new_journey()
	driver = TestDriver.new("cautious")
	run_until(journey, driver, func() -> bool: return journey.car.s > 30.0)
	journey.step(DT, {"flash_lights": true})
	check(journey.anomalies.false_alarms == 1, "an unjustified flash raises a false alarm")
	run_until(
		journey,
		driver,
		func() -> bool: return journey.retry == 1 and journey.state == Journey.State.DRIVING
	)
	check(
		(
			journey.lap == 0
			and (
				Journey.Dialogue.CHILD.find_key(journey.narration)
				in Journey.Dialogue.RETRY_LINES.false_alarm
			)
		),
		"the lap repeats: %s" % journey.narration
	)

	# Replying to Dad is a valid use of the headlights.
	journey = new_journey()
	run_until(
		journey,
		driver,
		func() -> bool:
			return (
				journey.lap == 1
				and journey.red_car.signal_time > 0.0
				and journey.red_car.s - journey.car.s < 60.0
			)
	)
	journey.step(DT, {"flash_lights": true})
	check(journey.anomalies.false_alarms == 0, "replying to Dad's flash is allowed")

	# The child disappears only when the driver looks away and returns after a stop.
	journey = new_journey()
	journey.lap = 2
	journey.anomalies.current = {
		"type": "child_missing", "s": 0.0, "state": 0, "t": 0.0, "start_s": 0.0
	}
	journey.car.s = 5.0
	simulate(journey, 0.5, {"mirror": true, "brake": 1.0})
	check(
		not journey.anomalies.is_active() and journey.child_presence == 1.0,
		"the child stays while the driver watches"
	)
	simulate(journey, 0.1, {"brake": 1.0})
	check(
		journey.anomalies.is_active() and journey.child_presence == 0.0,
		"looking away reveals an empty seat"
	)
	simulate(journey, 1.2, {"brake": 1.0})
	check(
		journey.anomalies.current.state == 2 and journey.child_presence == 1.0,
		"stopping and waiting brings him back"
	)
	check(journey.anomalies.is_cleared(), "the driver cleared this lap")

	# Fixed stare: no blinking or looking away from the driver.
	var n := Child.new()
	n.start(3)
	journey = new_journey()
	journey.child_stare = 1.0
	var blinks := animate(n, journey, 10.0)
	check(
		blinks.blinks == 0 and n.gaze.length() < 0.05,
		"the staring child never blinks or looks away"
	)

	# Different seeds should produce a variety of anomalies.
	var types := {}
	for run_seed in 30:
		var w := Journey.new()
		w.start(true, run_seed)
		for lap in 5:
			w.lap = lap
			w.anomalies.failures = 0
			w.anomalies.prepare(w, 1)
			if w.anomalies.has_anomaly():
				types[w.anomalies.current.type] = true
	check(types.size() == 7, "all seven anomaly types appear (%s)" % str(types.keys()))
	_check_anomaly_matrix()


## Starts the journey directly on one lap, forces an anomaly and drives the lap
## with an attentive test driver until it ends.
func _forced_lap(
	lap: int, type: String, fraction: float, path_choice: String, short_trip := true
) -> Journey:
	var journey := Journey.new()
	journey.start(short_trip)
	journey.lap = lap
	journey._start_lap(0.0)
	journey.outputs.clear()
	journey.anomalies.current = {
		"type": type,
		"s": journey.lap_length() * fraction,
		"state": 0,
		"t": 0.0,
		"start_s": 0.0,
	}
	var driver := TestDriver.new("cautious", path_choice)
	var limit := 200.0 if short_trip else 400.0
	run_until(journey, driver, func() -> bool: return journey.lap != lap, limit)
	return journey


func _check_anomaly_matrix() -> void:
	# Every anomaly a lap allows, on every lap, can be spotted and cleared.
	var failed := []
	var checked := 0
	var cases := []
	for lap in 5:
		var probe := Journey.new()
		probe.start(true)
		probe.lap = lap
		for type in probe.anomalies.EXTERIOR + probe.anomalies.INTERIOR:
			if not probe.anomalies._fits_lap(probe, type):
				continue
			for path_choice in ["red_car", "arcade"] if lap == 4 else ["red_car"]:
				cases.append([lap, type, 0.35, path_choice, true])
	# The twin on the full laps, early and late, where it meets more traffic.
	for lap in [1, 4]:
		for fraction in [0.2, 0.55]:
			for path_choice in ["red_car", "arcade"]:
				cases.append([lap, "twin", fraction, path_choice, false])
	for c in cases:
		var journey := _forced_lap(c[0], c[1], c[2], c[3], c[4])
		var last: Dictionary = (
			journey.anomalies.history.back() if journey.anomalies.history.size() > 0 else {}
		)
		var ok: bool = (
			journey.retries == 0
			and journey.mistakes == 0
			and last.get("result", "") == "success"
			and (journey.lap == c[0] + 1 or journey.state == Journey.State.ENDING)
		)
		checked += 1
		if not ok:
			failed.append(
				"%s/lap %d/%s/%s: %s" % [c[1], c[0], c[3], "short" if c[4] else "full", str(last)]
			)
	check(
		failed.is_empty(),
		"every anomaly on every lap can be cleared (%d cases) %s" % [checked, str(failed)]
	)

	# A crash after the twin appears puts it back instead of leaving an invisible anomaly.
	var journey := Journey.new()
	journey.start(true)
	journey.lap = 1
	journey._start_lap(0.0)
	journey.anomalies.current = {"type": "twin", "s": 40.0, "state": 0, "t": 0.0, "start_s": 0.0}
	var driver := TestDriver.new("cautious")
	driver.spots_anomalies = false
	run_until(journey, driver, func() -> bool: return journey.anomalies.is_active())
	var spot: float = journey.anomalies.current.get("spot", -1.0)
	journey.recover("test crash")
	run_until(
		journey,
		driver,
		func() -> bool: return journey.state == Journey.State.DRIVING and journey.state_time > 0.5
	)
	var twin_back := false
	for o in journey.others:
		twin_back = twin_back or (o.id == "twin" and o.active and absf(o.s - spot) < 0.1)
	check(spot > 0.0 and twin_back, "after a crash the twin car is still there")
	var twin_at := Vector2(Road.center(spot) + Road.ARCADE_LANE + 0.6, spot)
	check(
		journey.bodies().all(
			func(b: Dictionary) -> bool: return b.center.distance_to(twin_at) > 1.0
		),
		"nothing can collide with the twin car"
	)

	# Flashing all the time is not a way to spot anomalies.
	for lap in [1, 2]:
		journey = Journey.new()
		journey.start(true)
		journey.lap = lap
		journey._start_lap(0.0)
		journey.anomalies.current = {
			"type": "moon", "s": 120.0, "state": 0, "t": 0.0, "start_s": 0.0
		}
		driver = TestDriver.new("cautious")
		driver.spots_anomalies = false
		var steps := 0
		while journey.lap == lap and journey.retry == 0 and journey.clock < 200.0:
			var m: Dictionary = driver.controls(journey, DT)
			steps += 1
			if steps % 48 == 0:
				m.flash_lights = true
			journey.step(DT, m)
			journey.outputs.clear()
			journey.impulses.clear()
		check(
			journey.retry == 1,
			"flashing every 0.8 s on lap %d is a false alarm, not a strategy" % (lap + 1)
		)


func test_seed() -> void:
	var a := _drive_route(true, "cautious", "red_car")
	var b := _drive_route(true, "cautious", "red_car")
	check(a.t == b.t and a.success == b.success, "same seed, same journey")


func _initialize() -> void:
	test_vehicle()
	test_idle()
	test_hard_braking()
	test_throttle_only()
	test_continuity()
	test_pothole()
	test_collisions()
	test_head_movement()
	test_frame_rates()
	test_routes()
	test_without_wipers()
	test_child()
	test_anomalies()
	test_seed()
	print("Checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)
