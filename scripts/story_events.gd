extends RefCounted
## Fifteen story events, three per lap. Each event progresses through
## WAITING → WARNING → OPPORTUNITY → RESOLUTION → DONE. The outcome
## depends on what the driver does on the road. The player reads the
## scene and the child comments on the result recorded in the history.
## Only a crash sends the car back to a checkpoint.

const Road := preload("res://scripts/road.gd")
const TrafficCar := preload("res://scripts/traffic.gd")

enum Phase { WAITING, WARNING, OPPORTUNITY, RESOLUTION, DONE }
## Treat speeds below 2 km/h as stopped.
const STOP_SPEED := 2.0 / 3.6
const ISLAND_X := 4.3
const LINES := {
	"pothole_hit": "¡Ay! Ese hueco lleva ahí desde que yo era chiquito.",
	"pothole_avoided": "Lo viste a tiempo. Papá también lo esquivaba.",
	"braking_success": "Ese carro frena así en la misma curva. Siempre.",
	"braking_failed": "¡Cuidado! Casi nos lo llevamos.",
	"cinema_clue": "Por ahí, por donde estaba el cine.",
	"cinema_success": "Aquí me compraba papá el cartucho de maní.",
	"cinema_missed": "Ya no está. Como si nunca hubiera estado.",
	"follow_close": "No te le pegues tanto, que frena sin avisar.",
	"follow_far": "¡Que no se te pierda!",
	"follow_lost": "Se fue. Siempre se va.",
	"intersection_success": "Dobló por donde siempre. Ya sabe que lo vimos.",
	"intersection_missed": "¿Papá? ¿Por dónde se fue?",
	"facade_success": "Mira el cartel. Está igualito.",
	"stopped_car_clue": "Hay un carro parado con las luces puestas.",
	"marquee_missed": "Papá siempre paraba aquí. Siempre.",
	"wave_clue": "Las olas están brincando el muro.",
	"rule": "Si un día no me ves atrás, para el carro y espérame.",
	"mirror_return": "Aquí estoy. No me dejes.",
	"mirror_alone": "Te fuiste sin mí.",
	"honks": "Papá nunca llegaba callado. Avisaba dos veces, para que mamá abriera.",
	"corner_clue": "La esquina de Cuqui. Papá nunca pasaba sin saludarla.",
	"corner_success": "Se encendió la luz. Todavía se acuerda de nosotros.",
	"detour_red_car": "Síguelo. Él sabe por dónde.",
	"detour_arcade": "Por aquí me traía papá cuando había cola.",
	"home_clue": "Ahí. La casa de la puerta verde.",
	"home_hint": "¿Cómo avisaba papá cuando llegaba?",
	"home_locked": "No. Todavía no es aquí.",
	"home_missed": "Te pasaste de la casa.",
}

var entries: Array = []
var index := 0
## Background events on this lap, including dialogue and the first wave.
var ambience := {}
## Results for the whole game: {lap, id, result}.
var history: Array = []
var _stopped_time := 0.0


func current() -> Dictionary:
	return entries[index] if index < entries.size() else {}


## Choose a position or distance for the current mode. Scale distances
## designed for 900 m laps to the actual length of a full lap.
func _distance(journey, full_value: float, short_value: float) -> float:
	return short_value if journey.short_trip else full_value * journey.lap_length() / 900.0


## Choose an unscaled value such as a duration or an object dimension.
func _mode_value(journey, full_value: float, short_value: float) -> float:
	return short_value if journey.short_trip else full_value


func prepare(journey) -> void:
	entries.clear()
	index = 0
	ambience = {"lines": [], "wave": false}
	_stopped_time = 0.0
	match journey.lap:
		0:
			_bend_lap(journey)
		1:
			_taxi_lap(journey)
		2:
			_matinee_lap(journey)
		3:
			_blackout_lap(journey)
		4:
			_home_lap(journey)
	for event in entries:
		event["phase"] = Phase.WAITING
		event["t"] = 0.0
		event["result"] = ""
		event["lap"] = journey.lap
	# Introduce the mirror rule once, well before the player needs it.
	if journey.lap == 1 and journey.retry == 0:
		ambience.lines.append(
			{"s": 0.08 * journey.lap_length(), "text": LINES.rule, "spoken": false}
		)
	# Extra dialogue plays in quiet stretches of the full journey.
	if not journey.short_trip:
		var gaps: Array = [[0.33, 0], [0.6, 2], [0.95, 1]]
		for h in gaps:
			ambience.lines.append(
				{
					"s": h[0] * journey.lap_length(),
					"text": journey.CHILD_LINES[journey.lap][h[1]],
					"spoken": false
				}
			)


# Lap 1: The same bend.
func _bend_lap(journey) -> void:
	var side: float = -1.0 if journey.rng.randf() < 0.5 else 1.0
	var sb: float = _distance(journey, 96.0, 58.0) + journey.rng.randf_range(-5.0, 5.0)
	var clear_lane_side: String = "arcade" if journey.rng.randf() < 0.5 else "sea"
	entries.append({"id": "pothole", "s": sb, "side": side})
	entries.append(
		{
			"id": "braking",
			"zone": Vector2(_distance(journey, 150.0, 82.0), _distance(journey, 260.0, 135.0)),
			"clear_lane_side": clear_lane_side
		}
	)
	entries.append(
		{
			"id": "cinema",
			"s": _distance(journey, 450.0, 150.0),
			"cinema": _distance(journey, 640.0, 204.0),
			"clue": _distance(journey, 120.0, 46.0),
			"pace": _mode_value(journey, 1.5, 0.9)
		}
	)
	# The headlights reveal a pothole in one wheel track and a puddle beside it.
	var xb := Road.CENTER_LANE + side * 0.72
	journey.potholes.append(
		{"s": sb, "x": xb, "rx": 0.42, "rs": 0.62, "hit": [false, false, false, false], "hits": 0}
	)
	journey.puddles.append(
		{"s": sb + 2.0, "x": Road.CENTER_LANE - side * 0.55, "rx": 0.95, "rs": 3.4}
	)
	# The red Chevrolet waits ahead with its lights on.
	journey.red_car.place(_distance(journey, 44.0, 34.0), Road.CENTER_LANE, 0.0, 0.0)
	ambience["red_car_started"] = false
	# A parked Lada blocks one lane in the braking zone.
	var lada := TrafficCar.new()
	lada.id = "lada"
	lada.model = "lada"
	lada.length = 4.1
	lada.width = 1.62
	var zone: Vector2 = entries[1].zone
	lada.park(
		zone.x + (zone.y - zone.x) * 0.45,
		Road.SEA_LANE if clear_lane_side == "arcade" else Road.ARCADE_LANE
	)
	journey.others.append(lada)
	ambience["wave_s"] = _distance(journey, 345.0, 150.0)


# Lap 2: The last cab driver.
func _taxi_lap(journey) -> void:
	entries.append(
		{
			"id": "recognize",
			"s": _distance(journey, 40.0, 12.0),
			"limit": _distance(journey, 330.0, 82.0)
		}
	)
	entries.append({"id": "follow", "finish": _distance(journey, 640.0, 165.0)})
	entries.append({"id": "respond", "intersection": _distance(journey, 720.0, 196.0)})
	journey.red_car.place(_distance(journey, 75.0, 40.0), Road.ARCADE_LANE, 9.0, 9.0)
	var lada := TrafficCar.new()
	lada.id = "lada"
	lada.model = "lada"
	lada.length = 4.1
	lada.width = 1.62
	lada.place(_distance(journey, 98.0, 54.0), Road.CENTER_LANE, 9.5, 9.5)
	journey.others.append(lada)
	ambience["signal_timer"] = 1.0


# Lap 3: The matinee.
func _matinee_lap(journey) -> void:
	var cinema := _distance(journey, 640.0, 186.0)
	entries.append(
		{
			"id": "facade",
			"cinema": cinema,
			"zone":
			Vector2(
				cinema - _distance(journey, 170.0, 100.0), cinema - _distance(journey, 80.0, 58.0)
			)
		}
	)
	entries.append({"id": "stopped_car", "s": cinema - _distance(journey, 52.0, 40.0)})
	entries.append({"id": "marquee", "cinema": cinema})
	journey.cinema = {"s": cinema, "light_level": 0.15, "flicker": 0.0, "open": false}


# Lap 4: The blackout.
func _blackout_lap(journey) -> void:
	var wave := _distance(journey, 250.0, 80.0)
	entries.append({"id": "waves", "wave": wave})
	entries.append({"id": "clear_lane", "wave": wave, "length": _distance(journey, 90.0, 45.0)})
	entries.append(
		{
			"id": "mirror",
			"s": _distance(journey, 610.0, 160.0),
			"margin": _distance(journey, 150.0, 48.0)
		}
	)


# Lap 5: Back home.
func _home_lap(journey) -> void:
	var corner := _distance(journey, 230.0, 68.0)
	var island := _distance(journey, 480.0, 116.0)
	var home := _distance(journey, 846.0, 202.0)
	entries.append({"id": "corner", "s": corner})
	entries.append({"id": "detour", "s": island, "length": _mode_value(journey, 58.0, 32.0)})
	entries.append({"id": "home", "s": home})
	journey.landmarks["corner"] = corner
	journey.landmarks["home"] = home
	var lada := TrafficCar.new()
	lada.id = "lada"
	lada.model = "lada"
	lada.length = 4.1
	lada.width = 1.62
	lada.park(corner - 9.0, Road.ARCADE_LANE + 0.55)
	journey.others.append(lada)
	ambience["honks"] = false


# Event lifecycle.


func step(journey, dt: float) -> void:
	_dialogue(journey)
	_idle_hint(journey, dt)
	match journey.lap:
		0:
			_bend_ambience(journey, dt)
		1:
			_taxi_ambience(journey, dt)
	journey.cinema.flicker = (
		maxf(0.0, journey.cinema.flicker - dt * 0.15) if journey.cinema.flicker < 0.99 else 1.0
	)
	var event := current()
	if event.is_empty():
		return
	event.t += dt
	call("_" + event.id, journey, event, dt)
	if event.phase == Phase.DONE:
		history.append({"lap": journey.lap, "id": event.id, "result": event.result})
		index += 1


func _set_phase(journey, event: Dictionary, f: int) -> void:
	if f == Phase.WARNING and event.phase == Phase.WAITING:
		# Save a checkpoint just before the warning.
		journey.save_checkpoint()
	event.phase = f
	event.t = 0.0


func _finish_event(journey, event: Dictionary, result: String) -> void:
	event.result = result
	if result == "minor":
		journey.minor_errors += 1
	_set_phase(journey, event, Phase.DONE)


func _dialogue(journey) -> void:
	for f in ambience.lines:
		if not f.spoken and journey.car.s > f.s and journey.subtitle_time <= 0.0:
			f.spoken = true
			journey.say("NIÑO", f.text, 4.6)


func _idle_hint(journey, dt: float) -> void:
	_stopped_time = _stopped_time + dt if journey.car.speed < 0.3 else 0.0
	if _stopped_time > 7.0 and journey.hint_time <= 0.0 and not _expects_stop(journey):
		journey.show_hint("W  ·  ACELERAR", 3.0)


func _expects_stop(journey) -> bool:
	var event := current()
	return (
		not event.is_empty()
		and event.id in ["marquee", "mirror", "home", "respond"]
		and event.phase >= Phase.OPPORTUNITY
	)


func _bend_ambience(journey, dt: float) -> void:
	if not ambience.red_car_started and (journey.car.speed > 1.2 or journey.state_time > 7.0):
		ambience.red_car_started = true
		journey.red_car.cruise_speed = 10.8
	# A wave breaks against the seawall well after the braking event.
	if not ambience.wave and index >= 2 and journey.car.s > ambience.wave_s - 34.0:
		ambience.wave = true
		journey.wave = {"s": ambience.wave_s, "t": -2.2, "strength": 0.45}
		journey.emit_event("waves", 0.5, -1.0)
	if ambience.wave and journey.wave.t >= 0.0 and journey.wave.t - dt < 0.0:
		journey.emit_event("wave", 0.55, -1.0)
		journey.splash_water(0.32)


func _taxi_ambience(journey, dt: float) -> void:
	# Dad's car flashes twice every few seconds until the driver responds.
	if index == 0:
		ambience.signal_timer -= dt
		if ambience.signal_timer <= 0.0:
			ambience.signal_timer = 3.6
			journey.red_car.flash_tail_lights(0.95, 2.1)


# Lap 1.


func _pothole(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	match event.phase:
		Phase.WAITING:
			if s > event.s - 62.0:
				_set_phase(journey, event, Phase.WARNING)
		Phase.WARNING:
			if s > event.s - 30.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if s > event.s + journey.car.settings.wheelbase + 1.0:
				var hits: int = journey.potholes[0].hits
				journey.say("NIÑO", LINES.pothole_hit if hits > 0 else LINES.pothole_avoided, 3.4)
				event.hits = hits
				_finish_event(journey, event, "minor" if hits > 0 else "success")


func _braking(journey, event: Dictionary, _dt: float) -> void:
	var red_car = journey.red_car
	var gap: float = red_car.s - journey.car.s
	match event.phase:
		Phase.WAITING:
			# If the player falls behind, the red car slows down before the bend.
			if ambience.red_car_started:
				red_car.cruise_speed = 6.0 if gap > 58.0 else 10.8
			if red_car.s > event.zone.x and gap < 42.0 or red_car.s > event.zone.y:
				_set_phase(journey, event, Phase.WARNING)
				red_car.cruise_speed = 10.8
				red_car.brake(red_car.speed - 2.5, 0.7, 2.2)
		Phase.WARNING:
			if event.t > 1.25:
				_set_phase(journey, event, Phase.OPPORTUNITY)
				red_car.brake(1.2, 2.2 if journey.short_trip else 2.7, 5.4)
				event.taps = 0
		Phase.OPPORTUNITY:
			if journey.car.s > red_car.s + red_car.length:
				event.passed = true
			if event.t > 5.2 or event.get("passed", false):
				journey.say(
					"NIÑO", LINES.braking_failed if event.taps > 0 else LINES.braking_success, 3.4
				)
				_finish_event(journey, event, "minor" if event.taps > 0 else "success")
				red_car.cruise_speed = 11.5


func _cinema(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	var cinema: float = event.cinema
	match event.phase:
		Phase.WAITING:
			if s > event.s:
				_set_phase(journey, event, Phase.WARNING)
				event.dark_blocks = 0
				journey.blackout = Vector2(cinema + 260.0, INF)
		Phase.WARNING:
			# Blocks go dark one at a time, starting in the distance.
			var blocks_out := int(event.t / event.pace)
			if blocks_out > event.dark_blocks and journey.blackout.x > s + 70.0:
				event.dark_blocks = blocks_out
				journey.blackout.x -= Road.BLOCK_LENGTH
				journey.emit_event("blackout", 0.6, 0.6)
			if event.dark_blocks >= 2 or s > cinema - event.clue:
				journey.cinema = {"s": cinema, "light_level": 1.0, "flicker": 1.0, "open": true}
				journey.say("NIÑO", LINES.cinema_clue, 4.0)
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			var x: float = journey.car.lateral_offset()
			if (
				s > cinema - 24.0
				and s < cinema + 3.0
				and x > Road.LANE_DIVIDERS[2] - 0.3
				and journey.car.speed < 22.0 / 3.6
			):
				journey.say("NIÑO", LINES.cinema_success, 4.2)
				journey.emit_event("memory")
				journey.blackout = Vector2(INF, INF)
				_finish_event(journey, event, "success")
			elif s > cinema + 4.0:
				# After the player passes the cinema, its sign goes dark and the street lights up.
				journey.cinema.light_level = 0.0
				journey.cinema.open = false
				journey.blackout = Vector2(INF, INF)
				journey.say("NIÑO", LINES.cinema_missed, 3.4)
				_finish_event(journey, event, "minor")


# Lap 2.


func _recognize(journey, event: Dictionary, _dt: float) -> void:
	match event.phase:
		Phase.WAITING:
			if journey.car.s > event.s:
				_set_phase(journey, event, Phase.WARNING)
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if event.get("seen", false):
				journey.red_car.flash_tail_lights(1.3, 3.0)
				journey.red_car.change_lane(Road.CENTER_LANE)
				journey.red_car.cruise_speed = 12.0
				journey.others[0].change_lane(Road.ARCADE_LANE)
				journey.others[0].cruise_speed = 7.0
				journey.say("NIÑO", journey.CHILD_LINES[1][0], 3.6)
				_finish_event(journey, event, "success")
			elif journey.car.s > event.limit:
				journey.red_car.change_lane(Road.CENTER_LANE)
				journey.red_car.cruise_speed = 12.0
				journey.others[0].change_lane(Road.ARCADE_LANE)
				_finish_event(journey, event, "minor")


func _follow(journey, event: Dictionary, dt: float) -> void:
	var red_car = journey.red_car
	var dist: float = red_car.s - journey.car.s - red_car.length
	match event.phase:
		Phase.WAITING:
			_set_phase(journey, event, Phase.WARNING)
			event.close_time = 0.0
			event.far_time = 0.0
			event.warnings = 0
			_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			# Vary the pace by road section to mimic a cab driver working at night.
			var pace := [12.5, 8.0, 14.5, 9.5, 12.0]
			var pace_stage := clampi(int(red_car.s / (event.finish / 5.0)), 0, 4)
			red_car.cruise_speed = pace[pace_stage]
			if pace_stage == 3 and not event.get("hard_braking", false):
				event.hard_braking = true
				red_car.brake(3.0, 1.6, 4.2)
			# Measure headway in seconds and allow more leeway at low speeds.
			var separation := dist / maxf(journey.car.speed, 4.0)
			if separation < 0.6 and journey.car.speed > 4.0:
				event.close_time += dt
			else:
				event.close_time = maxf(0.0, event.close_time - dt * 0.5)
			if event.close_time > 2.6:
				event.close_time = 0.0
				event.warnings += 1
				red_car.brake(red_car.speed - 2.0, 0.5, 3.0)
				journey.say("NIÑO", LINES.follow_close, 3.0)
			if dist > 70.0:
				event.far_time += dt
				# Pull over and slow down at a natural waiting point.
				red_car.cruise_speed = minf(red_car.cruise_speed, 4.0)
				if event.far_time > 3.5 and not event.get("called_out", false):
					event.called_out = true
					journey.say("NIÑO", LINES.follow_far, 2.6)
			else:
				event.far_time = maxf(0.0, event.far_time - dt)
			if dist > 115.0 and event.far_time > 7.0:
				# If the driver loses the red car, it stays away for the rest of the lap.
				red_car.active = false
				journey.say("NIÑO", LINES.follow_lost, 3.0)
				_finish_event(journey, event, "minor")
				return
			if red_car.s > event.finish:
				_finish_event(journey, event, "minor" if event.warnings > 0 else "success")


func _respond(journey, event: Dictionary, dt: float) -> void:
	var red_car = journey.red_car
	match event.phase:
		Phase.WAITING:
			red_car.cruise_speed = 9.0
			if red_car.s > event.intersection - 60.0:
				_set_phase(journey, event, Phase.WARNING)
				red_car.change_lane(Road.ARCADE_LANE)
		Phase.WARNING:
			# Stop at the intersection and flash the lights.
			red_car.cruise_speed = 0.0
			red_car.decel = 3.0
			if red_car.s > event.intersection - 2.0:
				red_car.brake(0.0, 30.0, 4.0)
			if red_car.speed < 0.3:
				_set_phase(journey, event, Phase.OPPORTUNITY)
				event.signal_time = 0.0
		Phase.OPPORTUNITY:
			event.signal_time -= dt
			if event.signal_time <= 0.0:
				event.signal_time = 2.4
				red_car.flash_tail_lights(1.2, 3.2)
			if event.get("seen", false):
				red_car.braking = 0.0
				red_car.cruise_speed = 7.0
				red_car.change_lane(13.0)
				journey.say("NIÑO", LINES.intersection_success, 3.6)
				_set_phase(journey, event, Phase.RESOLUTION)
				event.result = "success"
			if journey.car.s > red_car.s + 2.0:
				red_car.active = false
				journey.say("NIÑO", LINES.intersection_missed, 3.2)
				_finish_event(journey, event, "minor")
		Phase.RESOLUTION:
			if red_car.x > 10.0:
				red_car.active = false
				_finish_event(journey, event, "success")


# Lap 3.


func _facade(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	match event.phase:
		Phase.WAITING:
			# The player can flash the lights as soon as the marquee starts flickering.
			if s > event.zone.x - 80.0:
				_set_phase(journey, event, Phase.WARNING)
				journey.cinema.flicker = 1.0
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if event.get("seen", false):
				journey.cinema = {
					"s": event.cinema, "light_level": 1.0, "flicker": 0.0, "open": true
				}
				journey.era = 1.0
				journey.say("NIÑO", LINES.facade_success, 3.4)
				_finish_event(journey, event, "success")
			elif s > event.zone.y:
				journey.cinema.light_level = 0.55
				journey.cinema.flicker = 0.0
				journey.say("NIÑO", journey.CHILD_LINES[2][2], 3.6)
				_finish_event(journey, event, "minor")


func _stopped_car(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	match event.phase:
		Phase.WAITING:
			if s > event.s - 95.0:
				_set_phase(journey, event, Phase.WARNING)
				var stopped := TrafficCar.new()
				stopped.id = "stopped_car"
				stopped.model = "lada"
				stopped.length = 4.1
				stopped.width = 1.62
				stopped.park(event.s, Road.ARCADE_LANE - 0.2)
				stopped.flash_tail_lights(999.0, 1.6)
				journey.others.append(stopped)
				event.taps = 0
				journey.say("NIÑO", LINES.stopped_car_clue, 3.0)
		Phase.WARNING:
			if s > event.s - 45.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if s > event.s + 3.0:
				_finish_event(journey, event, "minor" if event.taps > 0 else "success")


func _marquee(journey, event: Dictionary, dt: float) -> void:
	var s: float = journey.car.s
	var cinema: float = event.cinema
	match event.phase:
		Phase.WAITING:
			_set_phase(journey, event, Phase.WARNING)
			event.stationary_time = 0.0
			_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			var inside: bool = (
				s > cinema - 9.0 and s < cinema + 12.0 and journey.car.lateral_offset() > 3.4
			)
			event.stationary_time = (
				event.stationary_time + dt if inside and journey.car.speed < STOP_SPEED else 0.0
			)
			if event.stationary_time >= 1.0:
				journey.say("NIÑO", journey.CHILD_LINES[2][1], 5.0)
				journey.emit_event("memory")
				journey.cinema.flicker = 1.0
				_set_phase(journey, event, Phase.RESOLUTION)
			elif s > cinema + 14.0:
				journey.cinema.light_level = 0.2
				journey.say("NIÑO", LINES.marquee_missed, 3.2)
				_finish_event(journey, event, "minor")
		Phase.RESOLUTION:
			# Resume the journey when the memory finishes playing.
			if event.t > (2.8 if journey.short_trip else 4.6):
				_finish_event(journey, event, "success")


# Lap 4.


func _waves(journey, event: Dictionary, dt: float) -> void:
	var s: float = journey.car.s
	var wave: float = event.wave
	match event.phase:
		Phase.WAITING:
			if s > wave - 95.0:
				_set_phase(journey, event, Phase.WARNING)
				journey.wave = {"s": wave, "t": -99.0, "strength": 0.25}
				journey.say("NIÑO", LINES.wave_clue, 3.2)
				event.rumble_timer = 0.0
		Phase.WARNING:
			event.rumble_timer -= dt
			if event.rumble_timer <= 0.0:
				event.rumble_timer = 2.2
				journey.emit_event("waves", clampf(1.0 - (wave - s) / 95.0, 0.3, 1.0), -1.0)
			if s > wave - 40.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if s > wave - 7.0:
				var fast: bool = journey.car.speed > 30.0 / 3.6
				journey.wave = {"s": wave, "t": 0.0, "strength": 1.0 if fast else 0.5}
				journey.emit_event("wave", 1.0 if fast else 0.6, -1.0)
				journey.splash_water(0.92 if fast else 0.45)
				journey.auto_wiper_timer = 0.0
				event.fast = fast
				if fast:
					# The wave pushes the car toward the arcades and briefly reduces grip.
					journey.car.course += 0.05
					journey.car.heading += 0.035
					journey.car.speed *= 0.86
				_finish_event(journey, event, "minor" if fast else "success")


func _clear_lane(journey, event: Dictionary, dt: float) -> void:
	var s: float = journey.car.s
	var start_s: float = event.wave + 8.0
	match event.phase:
		Phase.WAITING:
			_set_phase(journey, event, Phase.WARNING)
			# Water covers the seaward lanes, leaving the arcade lane clear.
			var n := int(event.length / 9.0)
			for i in n:
				var sc: float = start_s + 6.0 + i * 9.0
				journey.puddles.append(
					{"s": sc, "x": -1.0 + sin(i * 1.7) * 0.6, "rx": 3.4, "rs": 5.2}
				)
				journey.puddles.append(
					{"s": sc + 4.0, "x": 2.0 + cos(i * 2.3) * 0.5, "rx": 1.5, "rs": 3.6}
				)
			event.clean = false
			event.wet = 0.0
			event.start_time = 0.0
		Phase.WARNING:
			event.start_time += dt
			if journey.since_manual_wipe < 0.2:
				event.clean = true
			if s > start_s - 25.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if journey.since_manual_wipe < 0.2:
				event.clean = true
			if journey.car.left_water + journey.car.right_water > 0.0:
				event.wet += dt
			if s > start_s + event.length:
				_finish_event(
					journey, event, "success" if event.clean and event.wet < 0.6 else "minor"
				)


func _mirror(journey, event: Dictionary, dt: float) -> void:
	var s: float = journey.car.s
	match event.phase:
		Phase.WAITING:
			if s > event.s - 130.0:
				_set_phase(journey, event, Phase.WARNING)
		Phase.WARNING:
			if s > event.s:
				# The empty seat is only visible in the mirror.
				journey.child_presence = 0.0
				journey.emit_event("absence")
				event.stationary_time = 0.0
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			event.stationary_time = (
				event.stationary_time + dt if journey.car.speed < STOP_SPEED else 0.0
			)
			if event.stationary_time >= 1.0:
				journey.child_presence = 1.0
				journey.say("NIÑO", LINES.mirror_return, 3.4)
				journey.emit_event("memory")
				_set_phase(journey, event, Phase.RESOLUTION)
			elif s > event.s + event.margin:
				# If the driver leaves him behind, the seat stays empty and the lap repeats.
				journey.anomalies.forced_failure = "alone"
				_finish_event(journey, event, "minor")
		Phase.RESOLUTION:
			if event.t > (1.0 if journey.short_trip else 1.8):
				journey.say("NIÑO", LINES.honks, 4.0)
				_finish_event(journey, event, "success")


# Lap 5.


func _corner(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	match event.phase:
		Phase.WAITING:
			if s > event.s - 85.0:
				_set_phase(journey, event, Phase.WARNING)
				journey.say("NIÑO", LINES.corner_clue, 4.0)
		Phase.WARNING:
			if s > event.s - 42.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if event.get("greeting", false):
				journey.corner_light = 1.0
				journey.emit_event("memory")
				journey.say("NIÑO", LINES.corner_success, 3.4)
				_finish_event(journey, event, "success")
			elif s > event.s + 6.0:
				_finish_event(journey, event, "minor")


func _detour(journey, event: Dictionary, _dt: float) -> void:
	var s: float = journey.car.s
	var start: float = event.s
	match event.phase:
		Phase.WAITING:
			if s > start - 110.0:
				_set_phase(journey, event, Phase.WARNING)
				# Two paths diverge around a roadwork island and rejoin beyond it.
				journey.islands.append(
					{
						"s": start + event.length * 0.5,
						"x": ISLAND_X,
						"length": event.length,
						"width": 0.6
					}
				)
				journey.red_car.place(
					s + 55.0, Road.CENTER_LANE, maxf(journey.car.speed, 8.0), 10.0
				)
				event.taps = 0
		Phase.WARNING:
			if s > start - 20.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			if s > start + event.length * 0.5 and not event.has("passage"):
				event.passage = "arcade" if journey.car.lateral_offset() > ISLAND_X else "red_car"
			if s > start + event.length + 2.0:
				if event.get("passage", "red_car") == "red_car":
					journey.say("NIÑO", LINES.detour_red_car, 3.2)
					journey.red_car.cruise_speed = 9.0
				else:
					journey.say("NIÑO", LINES.detour_arcade, 3.6)
					journey.red_car.cruise_speed = 15.0
				ambience["path_choice"] = event.get("passage", "red_car")
				_finish_event(journey, event, "minor" if event.taps > 0 else "success")


func _home(journey, event: Dictionary, dt: float) -> void:
	var s: float = journey.car.s
	var home: float = event.s
	if (
		journey.red_car.active
		and ambience.get("path_choice", "") == "red_car"
		and event.phase < Phase.RESOLUTION
	):
		# The red car waits just beyond the house.
		if journey.red_car.s > home + 18.0:
			journey.red_car.cruise_speed = 0.0
			journey.red_car.change_lane(Road.ARCADE_LANE)
	elif journey.red_car.active and journey.red_car.s > home + 120.0:
		journey.red_car.active = false
	match event.phase:
		Phase.WAITING:
			if s > home - 125.0:
				_set_phase(journey, event, Phase.WARNING)
				journey.say("NIÑO", LINES.home_clue, 3.6)
				event.stationary_time = 0.0
				event.taps = []
		Phase.WARNING:
			if s > home - 40.0:
				_set_phase(journey, event, Phase.OPPORTUNITY)
		Phase.OPPORTUNITY:
			var inside: bool = absf(s - home) < 11.0 and journey.car.lateral_offset() > 3.2
			event.stationary_time = (
				event.stationary_time + dt if inside and journey.car.speed < STOP_SPEED else 0.0
			)
			var now: float = journey.clock
			var valid := []
			for t in event.taps:
				if now - t < 3.0:
					valid.append(t)
			event.taps = valid
			if event.stationary_time >= 1.0 and event.taps.size() >= 2:
				if journey.anomalies.is_cleared():
					_set_phase(journey, event, Phase.RESOLUTION)
					journey.home_light = 0.01
				else:
					# The door stays shut if the driver missed something on this lap.
					journey.say("NIÑO", LINES.home_locked, 3.0)
					event.taps = []
					journey.repeat_lap()
					return
			elif event.stationary_time > 12.0 and not event.get("hint", false):
				event.hint = true
				journey.say("NIÑO", LINES.home_hint, 3.0)
			if s > home + 15.0:
				journey.say("NIÑO", LINES.home_missed, 2.6)
				journey.recover("Te pasaste de la casa. Otra vez la misma curva.")
		Phase.RESOLUTION:
			# The entrance lights up and the door sounds.
			journey.home_light = minf(1.0, journey.home_light + dt * 0.8)
			if event.t > 1.2 and not event.get("door", false):
				event.door = true
				journey.emit_event("door", 0.8, 0.7)
			if event.t > 2.8:
				_finish_event(journey, event, "success")
				journey.anomalies.finish_lap(journey)
				journey.arrive()


# Responses to controls and collisions.


## Return true if a story event used this flash.
func flash_lights(journey) -> bool:
	var event := current()
	if event.is_empty() or event.phase != Phase.OPPORTUNITY:
		return false
	var red_car = journey.red_car
	var gap: float = red_car.s - journey.car.s
	match event.id:
		"recognize":
			# Accept a reply during the signal or shortly afterward while the car is in sight.
			if red_car.active and gap > 0.0 and gap < 62.0 and ambience.signal_timer > 1.05:
				event.seen = true
		"respond":
			if gap > 0.0 and gap < 48.0:
				event.seen = true
		"facade":
			var cinema: float = event.cinema
			if cinema - journey.car.s < 175.0:
				event.seen = true
	return event.get("seen", false)


func horn(journey) -> void:
	var event := current()
	if event.is_empty() or event.phase != Phase.OPPORTUNITY:
		return
	match event.id:
		"corner":
			event.greeting = true
		"home":
			event.taps.append(journey.clock)


func contact(_journey, c: Dictionary) -> void:
	var event := current()
	if event.is_empty():
		return
	if event.phase >= Phase.WARNING and event.has("taps") and event.taps is int:
		event.taps += 1


func ending(journey, dt: float) -> void:
	journey.home_light = minf(1.0, journey.home_light + dt * 0.5)


func save_state() -> Dictionary:
	return {
		"entries": entries.duplicate(true), "index": index, "ambience": ambience.duplicate(true)
	}


func restore_state(_journey, d: Dictionary) -> void:
	entries = d.entries.duplicate(true)
	index = d.index
	ambience = d.ambience.duplicate(true)
