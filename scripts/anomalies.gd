extends RefCounted
## Anomalies along the Malecón. Normally it rains, the streetlights are on,
## the speedometer works and the child sits in the back. Dad asks the driver
## to flash the headlights if anything looks wrong. The child asks the driver
## to stop if he disappears from the back seat.
##
## Missing an anomaly or flashing the headlights without a reason makes the
## lap repeat. All random choices happen in prepare(), so the same seed
## and the same actions produce the same sequence of laps.

const Road := preload("res://scripts/road.gd")
const TrafficCar := preload("res://scripts/traffic.gd")

## The player can only see the "child_" anomalies in the mirror.
## They only start while the player is looking away.
## moon: the sky turns red. streetlight: lights go out around the car
## and come back on behind it. twin: an empty copy of Dad’s car is parked
## while he drives ahead. rain: the rain stops abruptly. needle:
## the speedometer freezes. child_stare: the child stares without blinking.
## child_missing: the back seat is empty.
const EXTERIOR := ["moon", "streetlight", "twin", "rain", "needle"]
const INTERIOR := ["child_stare", "child_missing"]
const STOP_SPEED := 2.0 / 3.6
const RAIN := 0.55
## After two consecutive failures the next attempt has no anomaly.
const FAILURE_LIMIT := 2

enum State { WAITING, ACTIVE, RESOLVED }

## {type, s, state, t, start_s}; empty on a lap without an anomaly.
var current := {}
var false_alarms := 0
## Failure outside the anomaly system, e.g. leaving the child behind in the blackout.
var forced_failure := ""
## Consecutive failed attempts on this lap.
var failures := 0
## All attempts in the current game: {lap, type, result}.
var history: Array = []
var _stopped_time := 0.0


func prepare(journey, retry: int) -> void:
	current = {}
	false_alarms = 0
	forced_failure = ""
	_stopped_time = 0.0
	var probability := 0.55
	var types: Array = EXTERIOR + INTERIOR
	if journey.lap == 0 and retry == 0:
		# Let the player learn what the street normally looks like.
		probability = 0.0
	elif journey.lap == 1 and retry == 0:
		# The second lap always has an anomaly in plain sight.
		probability = 1.0
		types = ["moon", "twin"]
	if failures >= FAILURE_LIMIT:
		probability = 0.0
	types = types.filter(func(t: String) -> bool: return _fits_lap(journey, t))
	if types.is_empty() or journey.rng.randf() >= probability:
		return
	var type: String = types[journey.rng.randi_range(0, types.size() - 1)]
	var start_s := 0.2 if journey.short_trip else 0.16
	current = {
		"type": type,
		"s": journey.lap_length() * journey.rng.randf_range(start_s, 0.58),
		"state": State.WAITING,
		"t": 0.0,
		"start_s": 0.0,
	}


## Which anomalies make sense on this lap?
func _fits_lap(journey, type: String) -> bool:
	match type:
		"streetlight":
			# The first lap has scripted outages and the fourth is already dark.
			return journey.lap in [1, 2, 4]
		"twin":
			# Only while Dad's car is ahead.
			return journey.lap in [1, 4]
		"child_missing":
			# The child disappears in the blackout; teach the rule before using it elsewhere.
			return journey.lap in [2, 4]
		"child_stare":
			return journey.lap >= 1
	return true


func has_anomaly() -> bool:
	return not current.is_empty()


func is_active() -> bool:
	return has_anomaly() and current.state == State.ACTIVE


## The player resolved any anomaly and raised no false alarms.
func is_cleared() -> bool:
	return (
		false_alarms == 0
		and forced_failure == ""
		and (not has_anomaly() or current.state == State.RESOLVED)
	)


## Selects the child's line on a retry: "false_alarm", "missed", "alone" or "".
func reason() -> String:
	if forced_failure != "":
		return forced_failure
	if has_anomaly() and current.state != State.RESOLVED:
		return "alone" if current.type == "child_missing" else "missed"
	if false_alarms > 0:
		return "false_alarm"
	return ""


## Record the attempt and return whether the player can continue.
func finish_lap(journey) -> bool:
	var ok := is_cleared()
	history.append(
		{
			"lap": journey.lap,
			"type": current.get("type", ""),
			"result": "success" if ok else reason()
		}
	)
	failures = 0 if ok else failures + 1
	return ok


func new_lap() -> void:
	failures = 0


func step(journey, dt: float) -> void:
	if not has_anomaly():
		return
	var anomaly := current
	anomaly.t += dt
	if anomaly.state == State.WAITING:
		var inside: bool = anomaly.type.begins_with("child_")
		# The back seat changes while the driver looks away.
		if journey.car.s > anomaly.s and not (inside and journey.looking_in_mirror):
			anomaly.state = State.ACTIVE
			anomaly.t = 0.0
			anomaly.start_s = journey.car.s
			if anomaly.type == "twin":
				_park_twin(journey)
	if anomaly.state == State.ACTIVE and anomaly.type == "child_missing":
		_stopped_time = _stopped_time + dt if journey.car.speed < STOP_SPEED else 0.0
		if _stopped_time >= 1.0:
			_resolve(journey)
			journey.say("NIÑO", "Aquí estoy.", 2.4)
	_apply(journey, dt)


## Ease the world into the anomaly and back to normal after resolution.
func _apply(journey, dt: float) -> void:
	var anomaly := current
	var anomaly_strength: float = 1.0 if anomaly.state == State.ACTIVE else 0.0
	match anomaly.type:
		"moon":
			journey.moon = move_toward(
				journey.moon, 0.9 * anomaly_strength, dt * (0.3 if anomaly_strength > 0.0 else 0.6)
			)
		"streetlight":
			# A patch of darkness follows the car.
			var s: float = journey.car.s
			journey.blackout = (
				Vector2(s - 20.0, s + 45.0) if anomaly_strength > 0.0 else Vector2(INF, INF)
			)
		"twin":
			for o in journey.others:
				if o.id == "twin":
					o.tail_lights = move_toward(o.tail_lights, anomaly_strength, dt * 0.8)
		"rain":
			journey.rain = move_toward(journey.rain, RAIN * (1.0 - anomaly_strength), dt * 0.4)
			if anomaly_strength > 0.0:
				journey.splash = move_toward(journey.splash, 0.0, dt * 0.5)
		"needle":
			journey.faulty_needle = anomaly_strength > 0.0
		"child_stare":
			journey.child_stare = move_toward(journey.child_stare, anomaly_strength, dt * 1.5)
		"child_missing":
			journey.child_presence = 1.0 - anomaly_strength


## A flash used by a story event, such as replying to Dad, cannot also
## report an anomaly.
func flash_lights(journey, handled: bool) -> void:
	if handled:
		return
	if is_active() and current.type != "child_missing":
		_resolve(journey)
		return
	if _has_reason(journey):
		return
	false_alarms += 1


## The driver can legitimately flash the lights at Dad or at the cinema
## even when there is no anomaly.
func _has_reason(journey) -> bool:
	if is_active():
		return true
	var s: float = journey.car.s
	var red_car = journey.red_car
	if (
		red_car.active
		and red_car.s > s
		and red_car.s - s < 65.0
		and (journey.lap == 1 or red_car.signal_time > 0.0)
	):
		return true
	return (
		journey.cinema.s - s > -10.0
		and journey.cinema.s - s < 200.0
		and (journey.cinema.light_level > 0.3 or journey.cinema.flicker > 0.3)
	)


## Park an identical red Chevrolet by the arcades with its tail lights on.
func _park_twin(journey) -> void:
	var twin := TrafficCar.new()
	twin.id = "twin"
	twin.model = "chevrolet"
	twin.park(journey.car.s + (55.0 if journey.short_trip else 95.0), Road.ARCADE_LANE + 0.6)
	twin.tail_lights = 1.0
	journey.others.append(twin)


func _resolve(journey) -> void:
	current.state = State.RESOLVED
	current.t = 0.0
	# Dad answers with a single click on the radio.
	journey.emit_event("radio", 0.35)


## What an attentive player could see now, for the test driver.
func visible(journey) -> bool:
	if not is_active():
		return false
	match current.type:
		"twin":
			for o in journey.others:
				if o.id == "twin":
					return o.s - journey.car.s < 70.0
			return false
		"child_stare", "child_missing":
			return current.t > 0.6
	return current.t > 1.5
