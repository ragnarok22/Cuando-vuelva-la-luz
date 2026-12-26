extends RefCounted
## Journey simulation independent of graphics, input and wall time.
## Call step(dt, controls) at a fixed rate. The seed determines every
## random choice, so replaying the same inputs reproduces the journey.

enum State { TITLE, DRIVING, RECOVERING, TRANSITION, ENDING }

const Road := preload("res://scripts/road.gd")
const Vehicle := preload("res://scripts/vehicle.gd")
const TrafficCar := preload("res://scripts/traffic.gd")
const Collisions := preload("res://scripts/collisions.gd")
const StoryEvents := preload("res://scripts/story_events.gd")
const Anomalies := preload("res://scripts/anomalies.gd")

const TITLES := ["La misma curva", "El último botero", "La matiné", "El apagón", "De vuelta a casa"]
## These subtitles match the recordings in voice/. Update them together.
const RADIO := [
	"¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.",
	"Fíjate bien, mi vida. Ese carro de alante es el mío.",
	"¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!",
	"Tranquilo, mijo. Se fue la luz. Mira por el espejo.",
	"Ya estamos llegando a casa. Esta vez… no me sueltes la mano.",
	"Llegamos, mi niño. Ya puedes apagar el carro."
]
const Dialogue := preload("res://scripts/dialogue.gd")
const VOICE_CLIPS := ["one", "two", "three", "four", "five", "arrival"]
const STEP := 1.0 / 60.0
const TRANSITION_TIME := 1.7
const RECOVERY_TIME := 2.1

var state := State.TITLE
var short_trip := false
var run_seed := 0
var rng := RandomNumberGenerator.new()
var lap := 0
## Number of retries on this lap.
var retry := 0
## Total laps repeated during the journey.
var retries := 0
var clock := 0.0
var distance_traveled := 0.0
var state_time := 0.0
var mistakes := 0
var minor_errors := 0
var reason := ""

var car := Vehicle.new()
var red_car := TrafficCar.new()
var others: Array = []
var potholes: Array = []
var puddles: Array = []
## Physical traffic islands: {s, x, length, width}.
var islands: Array = []
var story_events := StoryEvents.new()
var anomalies := Anomalies.new()

# World state exposed to the renderer.
var blackout := Vector2(INF, INF)
## People on the seawall between these distances face the road (an anomaly).
var watchers := Vector2(INF, INF)
var power := 1.0
var era := 0.0
var child_presence := 1.0
var moon := 0.0
var cinema := {"s": -1000.0, "light_level": 0.0, "flicker": 0.0, "open": false}
var corner_light := 0.0
var home_light := 0.0
var wave := {"s": -1000.0, "t": 99.0, "strength": 0.0}
## Landmarks the player can identify by their position.
var landmarks := {}
var high_beams := 0.0
var flash_cooldown := 0.0
## Water on the windshield: steady rain, splashes and wiper sweeps.
var rain := 0.55
var splash := 0.0
var wiper_time := 9.0
## Seconds since the last manual wipe with L. Automatic sweeps do not count.
var since_manual_wipe := 99.0
var auto_wiper_timer := 0.0
## Anomalies: the speedometer stops working or the child stares.
var faulty_needle := false
var child_stare := 0.0
var looking_in_mirror := false
var horn := 0.0

# Subtitles and hints.
var speaker := ""
var narration := ""
var subtitle_time := 0.0
var voice_duration := 0.0
var hint := ""
var hint_time := 0.0
var learned := {}

## Effects carry strength and side. Voice cues carry a clip and a delay.
var outputs: Array[Dictionary] = []
## Suspension impulses since the last step: {strength, side, axis}.
var impulses: Array[Dictionary] = []

var _voice_remaining := 0.0
var _pending_lines: Array[Dictionary] = []
var _contacts := {}
var _checkpoint := {}
var _previous_wheels := []
var _in_puddle := [false, false, false, false]
var _braking := false
var _retry := false
var _retry_reason := ""


func lap_length() -> float:
	return 225.0 if short_trip else 1080.0


func progress() -> float:
	return clampf(car.s / lap_length(), 0.0, 1.0)


func start(short_mode: bool, new_seed := 20260237) -> void:
	short_trip = short_mode
	run_seed = new_seed
	rng.seed = run_seed
	clock = 0.0
	distance_traveled = 0.0
	lap = 0
	retry = 0
	retries = 0
	_retry = false
	anomalies = Anomalies.new()
	mistakes = 0
	minor_errors = 0
	learned.clear()
	outputs.clear()
	_start_lap(0.0)
	emit_event("engine")


func _start_lap(v0: float) -> void:
	var x0 := Road.CENTER_LANE
	if lap > 0:
		x0 = clampf(car.lateral_offset(), Road.SEA_LANE, Road.ARCADE_LANE)
	car.place(0.0, x0, v0)
	_reset_world()
	story_events.prepare(self)
	anomalies.prepare(self, retry)
	state = State.DRIVING
	state_time = 0.0
	_pending_lines.clear()
	_voice_remaining = 0.0
	if retry == 0:
		_radio(lap)
		emit_event("radio")
		if lap == 0:
			say("destination", 2.1)
			say("way", 3.6)
	else:
		# On a repeated lap the child notices and the radio plays only static.
		var lines: Array = Dialogue.RETRY_LINES.get(_retry_reason, Dialogue.RETRY_LINES.missed)
		say(lines[(retry - 1) % lines.size()], 3.6)
		emit_event("radio", 0.5)
	save_checkpoint()


func _reset_world() -> void:
	red_car = TrafficCar.new()
	red_car.active = false
	others.clear()
	potholes.clear()
	puddles.clear()
	islands.clear()
	blackout = Vector2(INF, INF)
	watchers = Vector2(INF, INF)
	power = 0.0 if lap == 3 else 1.0
	era = 1.0 if lap == 2 else 0.0
	child_presence = 1.0
	moon = 0.0
	faulty_needle = false
	child_stare = 0.0
	cinema = {"s": -1000.0, "light_level": 0.0, "flicker": 0.0, "open": false}
	corner_light = 0.0
	home_light = 0.0
	wave = {"s": -1000.0, "t": 99.0, "strength": 0.0}
	splash = 0.0
	landmarks = {}
	_contacts.clear()
	_in_puddle = [false, false, false, false]


## Hold a reply until the current recording ends, including the radio tuning delay.
func say(id: String, duration: float) -> void:
	if _voice_remaining > 0.0:
		_pending_lines.append({"id": id, "duration": duration})
		return
	if Dialogue.DRIVER.has(id):
		speaker = "TÚ"
		narration = Dialogue.DRIVER[id]
		_cue_voice("driver/" + id, duration)
	else:
		speaker = "NIÑO"
		narration = Dialogue.CHILD[id]
		_cue_voice("child/" + id, duration)


func _radio(index: int) -> void:
	var arrival := index == 5
	speaker = "PAPÁ   /   630 AM" if arrival else "RADIO   /   630 AM"
	narration = RADIO[index]
	var duration := 6.5 if arrival else (4.6 if short_trip else 6.2)
	_cue_voice(VOICE_CLIPS[index], duration, 0.65 if arrival else 0.34)


func _cue_voice(id: String, duration: float, delay := 0.0) -> void:
	var path := "res://voice/" + id + ".ogg"
	voice_duration = 0.0
	subtitle_time = duration
	_voice_remaining = duration
	if ResourceLoader.exists(path):
		var clip: AudioStreamOggVorbis = load(path)
		voice_duration = clip.get_length()
		_voice_remaining = delay + voice_duration + 0.16
		subtitle_time = maxf(duration, _voice_remaining + 0.25)
		outputs.append({"event_name": "voice", "speaker": speaker, "clip": clip, "delay": delay})


func show_hint(text: String, duration := 3.2) -> void:
	hint = text
	hint_time = duration


## Teach each control the first time the player needs it.
func teach(key: String, text: String, duration := 4.0) -> void:
	if learned.has(key):
		return
	learned[key] = true
	show_hint(text, duration)


func emit_event(event_name: String, strength := 1.0, side := 0.0) -> void:
	outputs.append({"event_name": event_name, "strength": strength, "side": side})


## Fixed step with accelerate, brake, steer, flash_lights, horn, wipe and mirror inputs.
func step(dt: float, controls: Dictionary) -> void:
	state_time += dt
	subtitle_time = maxf(0.0, subtitle_time - dt)
	_voice_remaining = maxf(0.0, _voice_remaining - dt)
	if state == State.DRIVING and _voice_remaining <= 0.0 and not _pending_lines.is_empty():
		var line: Dictionary = _pending_lines.pop_front()
		say(line.id, line.duration)
	hint_time = maxf(0.0, hint_time - dt)
	high_beams = move_toward(high_beams, 0.0, dt * 1.6)
	flash_cooldown = maxf(0.0, flash_cooldown - dt)
	horn = maxf(0.0, horn - dt)
	wave.t += dt
	wiper_time += dt
	since_manual_wipe += dt
	if state == State.TITLE:
		return
	if state == State.ENDING:
		story_events.ending(self, dt)
		return
	clock += dt
	match state:
		State.TRANSITION:
			_move(dt, {"accelerate": 0.0, "brake": 0.0, "steer": 0.0})
			if state_time >= (TRANSITION_TIME * 0.7 if short_trip else TRANSITION_TIME):
				if _retry:
					retry += 1
					retries += 1
				else:
					lap += 1
					retry = 0
					anomalies.new_lap()
				_retry = false
				_start_lap(minf(car.speed, 11.0))
			return
		State.RECOVERING:
			if (
				state_time >= RECOVERY_TIME * 0.5
				and not _checkpoint.is_empty()
				and _checkpoint.get("pending", false)
			):
				restore_checkpoint()
			if state_time >= RECOVERY_TIME:
				state = State.DRIVING
				state_time = 0.0
			return
	_apply_controls(controls)
	_move(dt, controls)
	_hard_braking()
	_water_and_potholes()
	_update_traffic(dt)
	_update_windshield(dt)
	story_events.step(self, dt)
	anomalies.step(self, dt)
	if state == State.DRIVING and car.s >= lap_length():
		if lap == 4:
			car.s = lap_length()
			car.speed = 0.0
		elif anomalies.is_cleared():
			anomalies.finish_lap(self)
			state = State.TRANSITION
			state_time = 0.0
			emit_event("intersection")
		else:
			repeat_lap()


func _apply_controls(controls: Dictionary) -> void:
	looking_in_mirror = controls.get("mirror", false)
	if controls.get("flash_lights", false) and flash_cooldown <= 0.0:
		flash_cooldown = 0.4
		high_beams = 1.0
		emit_event("flash_lights")
		anomalies.flash_lights(self, story_events.flash_lights(self))
	if controls.get("horn", false):
		horn = 0.35
		emit_event("honk")
		story_events.horn(self)
	if controls.get("wipe", false) and wiper_time > 1.0:
		wipe()
		since_manual_wipe = 0.0


## An unresolved lap loops back to its start.
func repeat_lap() -> void:
	_retry_reason = anomalies.reason()
	anomalies.finish_lap(self)
	_retry = true
	state = State.TRANSITION
	state_time = 0.0
	emit_event("absence", 0.6)


func wipe() -> void:
	wiper_time = 0.0
	emit_event("wipers")


func _move(dt: float, controls: Dictionary) -> void:
	var sections := maxi(1, ceili(car.speed * dt / 0.3))
	var h := dt / sections
	var s0 := car.s
	for i in sections:
		car.step(
			h,
			controls.get("accelerate", 0.0),
			controls.get("brake", 0.0),
			controls.get("steer", 0.0)
		)
		_handle_contact(Collisions.resolve_edges(car, h), h)
		for body in bodies():
			_handle_contact(Collisions.body(car, body, h), h)
		if state != State.DRIVING and state != State.TRANSITION:
			break
	distance_traveled += maxf(0.0, car.s - s0)
	for key in _contacts.keys():
		_contacts[key] -= dt
		if _contacts[key] < -1.5:
			_contacts.erase(key)


## Play tire squeal once for each hard stop on wet pavement.
func _hard_braking() -> void:
	if (
		not _braking
		and car.brake_pressure > 0.75
		and car.speed > 5.0
		and car.longitudinal_accel < -4.5
	):
		_braking = true
		emit_event("hard_braking", clampf(car.speed / 14.0, 0.35, 1.0))
	elif _braking and (car.brake_pressure < 0.3 or car.speed < 0.5):
		_braking = false


## Solid bodies the Chevrolet can hit.
func bodies() -> Array:
	var entries := []
	if red_car.active:
		entries.append(red_car.body())
	for o in others:
		# The twin car is a ghost: the Chevrolet drives through it.
		if o.active and o.id != "twin":
			entries.append(o.body())
	# Short sections let the traffic island follow the bend in the road.
	for i in islands:
		var sections := maxi(1, ceili(i.length / 4.0))
		var step: float = i.length / sections
		for k in sections:
			var s: float = i.s - i.length * 0.5 + step * (k + 0.5)
			var r := Road.heading(s)
			entries.append(
				{
					"center": Vector2(Road.center(s) + i.x, s),
					"forward": Vector2(sin(r), cos(r)),
					"half_extents": Vector2(step * 0.5, i.width * 0.5),
					"id": "island"
				}
			)
	return entries


func _handle_contact(c: Dictionary, h: float) -> void:
	if c.is_empty():
		return
	var key: String = c.obstacle
	# Gaps shorter than 1.4 s belong to the same contact.
	var fresh: bool = not _contacts.has(key) or _contacts[key] < -1.4
	_contacts[key] = 0.0
	if c.has("push") and key == "red_car":
		red_car.s -= c.push.y
		red_car.speed += c.get("closing_speed", 0.0) * 0.25
	if c.type == "crash":
		emit_event("crash", 1.0, c.side)
		impulses.append({"strength": 1.4, "side": c.side, "axis": 1})
		story_events.record_contact()
		recover("Choque. Otra vez la misma curva.")
		return
	if fresh:
		emit_event("impact" if c.type == "impact" else "scrape", c.strength, c.side)
		impulses.append(
			{
				"strength": c.strength * (0.9 if c.type == "impact" else 0.35),
				"side": c.side,
				"axis": 1 if key != "seawall" and key != "curb" else 0
			}
		)
		story_events.record_contact()
	else:
		# Keep the scraping sound going while the surfaces touch.
		emit_event("scraping", clampf(car.speed / 12.0, 0.1, 1.0) * h * 60.0, c.side)


func _water_and_potholes() -> void:
	var left_side := 0.0
	var right_side := 0.0
	for i in 4:
		var p := Road.local(car.wheel(i))
		var wetness := false
		for puddle in puddles:
			if _inside(p, puddle):
				wetness = true
		if wetness:
			if i % 2 == 0:
				left_side += 0.5
			else:
				right_side += 0.5
		if wetness and not _in_puddle[i] and car.speed > 3.0 and i < 2:
			var f := clampf(car.speed / 14.0, 0.2, 1.0)
			emit_event("splash_sound", f, -1.0 if i % 2 == 0 else 1.0)
			splash = maxf(splash, 0.22 * f)
		_in_puddle[i] = wetness
		for b in potholes:
			var inside := _inside(p, b)
			if inside and not b.hit[i]:
				var f := clampf(car.speed / 13.0, 0.18, 1.1)
				var side := -1.0 if i % 2 == 0 else 1.0
				emit_event("pothole", f, side)
				impulses.append({"strength": f, "side": side, "axis": 1 if i < 2 else -1})
				car.speed = maxf(0.0, car.speed - 0.45 * f)
				car.heading += side * 0.012 * f
				b.hits += 1
			b.hit[i] = inside
	car.left_water = left_side
	car.right_water = right_side
	car.grip = lerpf(1.0, car.settings.puddle_grip, (left_side + right_side) * 0.5)


func _inside(p: Vector2, zone: Dictionary) -> bool:
	var ds: float = (p.x - zone.s) / zone.rs
	var dx: float = (p.y - zone.x) / zone.rx
	return ds * ds + dx * dx < 1.0


func _update_traffic(dt: float) -> void:
	var all_cars := [red_car] + others
	for c in all_cars:
		if not c.active:
			continue
		var ahead := {}
		var best := INF
		# Treat the player's car as an obstacle if it is ahead in this lane.
		if (
			car.s > c.s
			and absf(car.lateral_offset() - c.x) < (car.settings.width + c.width) * 0.5 + 0.25
		):
			best = car.s - c.s
			ahead = {"s": car.s, "speed": car.speed}
		for o in all_cars:
			if o == c or not o.active or o.id == "twin":
				continue
			if (
				o.s > c.s
				and o.s - c.s < best
				and absf(o.x - c.x) < (o.width + c.width) * 0.5 + 0.25
			):
				best = o.s - c.s
				ahead = {"s": o.s, "speed": o.speed}
		c.step(dt, ahead)


func _update_windshield(dt: float) -> void:
	# Rain triggers automatic sweeps. L starts a sweep early.
	auto_wiper_timer += dt
	if auto_wiper_timer > 10.5 and wiper_time > 2.0:
		auto_wiper_timer = 0.0
		wipe()
	# One full sweep takes 0.94 s and clears accumulated water.
	if wiper_time < 0.94:
		splash = move_toward(splash, 0.0, dt * 1.9)
	else:
		splash = move_toward(splash, 0.0, dt * 0.012)


## Fraction of the driver's view obscured by water (0 to 1).
func windshield_coverage() -> float:
	return clampf(splash, 0.0, 1.0)


func splash_water(strength: float) -> void:
	splash = clampf(splash + strength, 0.0, 1.0)
	emit_event("splash_event", strength, -1.0)


# Checkpoints.


func save_checkpoint() -> void:
	var entries := []
	for o in others:
		entries.append(o.save_state())
	_checkpoint = {
		"car": car.save_state(),
		"red_car": red_car.save_state(),
		"others": entries,
		"story_events": story_events.save_state(),
		"x": clampf(car.lateral_offset(), Road.SEA_LANE, Road.ARCADE_LANE),
		"world":
		{
			"blackout": blackout,
			"power": power,
			"era": era,
			"child_presence": child_presence,
			"moon": moon,
			"cinema": cinema.duplicate(),
			"corner_light": corner_light,
			"home_light": home_light,
			"wave": wave.duplicate(),
			"potholes": potholes.duplicate(true),
			"puddles": puddles.duplicate(true),
			"islands": islands.duplicate(true),
			"landmarks": landmarks.duplicate(),
		},
		"pending": false,
	}


func recover(cause: String) -> void:
	if state != State.DRIVING:
		return
	_pending_lines.clear()
	reason = cause
	mistakes += 1
	state = State.RECOVERING
	state_time = 0.0
	_checkpoint["pending"] = true
	emit_event("error")


func restore_checkpoint() -> void:
	_checkpoint["pending"] = false
	var c: Dictionary = _checkpoint.car.duplicate()
	car.restore_state(c)
	# Respawn aligned with a lane at a safe speed.
	car.world_x = Road.center(car.s) + _checkpoint.x
	car.heading = Road.heading(car.s)
	car.course = car.heading
	car.speed = minf(car.speed, 8.0)
	red_car.restore_state(_checkpoint.red_car)
	others.clear()
	for d in _checkpoint.others:
		var o := TrafficCar.new()
		o.restore_state(d)
		others.append(o)
	var w: Dictionary = _checkpoint.world
	blackout = w.blackout
	power = w.power
	era = w.era
	child_presence = w.child_presence
	moon = w.moon
	cinema = w.cinema.duplicate()
	corner_light = w.corner_light
	home_light = w.home_light
	wave = w.wave.duplicate()
	potholes = w.potholes.duplicate(true)
	puddles = w.puddles.duplicate(true)
	islands = w.islands.duplicate(true)
	landmarks = w.landmarks.duplicate()
	story_events.restore_state(_checkpoint.story_events)
	splash = 0.0
	_contacts.clear()
	_clear_spot()
	for b in potholes:
		b.hit = [false, false, false, false]
	_in_puddle = [false, false, false, false]


## If the checkpoint is blocked, move back along the lane until it is clear.
func _clear_spot() -> void:
	for attempt in 40:
		var clear_lane_side := true
		for body in bodies():
			var o: Dictionary = body
			# half_extents holds half the other body's length and width.
			var half: Vector2 = o.half_extents + Vector2(1.2, 0.6)
			var d: Vector2 = o.center - car.position()
			if (
				absf(d.dot(o.forward)) < half.x + car.settings.length * 0.5
				and absf(d.cross(o.forward)) < half.y + car.settings.width * 0.5
			):
				clear_lane_side = false
				break
		if clear_lane_side:
			_safe_speed()
			return
		var x := car.lateral_offset()
		car.s -= 1.5
		car.world_x = Road.center(car.s) + x
		car.heading = Road.heading(car.s)
		car.course = car.heading


## Leave enough braking distance when respawning behind another car.
func _safe_speed() -> void:
	for body in bodies():
		var o: Dictionary = body
		var d: Vector2 = o.center - car.position()
		var ahead: float = d.dot(car.forward()) - o.half_extents.x - car.settings.length * 0.5
		if ahead > -1.0 and absf(d.cross(car.forward())) < 2.4:
			car.speed = minf(car.speed, sqrt(2.0 * 3.0 * maxf(0.0, ahead - 6.0)))


func arrive() -> void:
	state = State.ENDING
	state_time = 0.0
	emit_event("ending")
	_pending_lines.clear()
	_radio(5)


func time_string() -> String:
	return "%02d:%02d" % [int(clock / 60.0), int(fmod(clock, 60.0))]
