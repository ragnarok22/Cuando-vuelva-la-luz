extends RefCounted
## The child in the rearview mirror. A fixed physics step drives
## his posture and expression:
## - body and head inertia as the car moves;
## - breathing, blinking and attention to the passing scenery;
## - reactions to potholes, braking, the horn, waves and the blackout;
## - facial expressions and mouth movements based on subtitles.
## This animation uses a seed for reproducible tests and never changes gameplay.
## Offsets in pixels of the 1672 × 941 artwork; angles in radians.

var rng := RandomNumberGenerator.new()

# Pose rendered by the cockpit.
var body := Vector2.ZERO
var head := Vector2.ZERO
var tilt := 0.0
var lean_in := 0.0
## Face rotation: −1 toward the sea (left), 1 toward the arcades.
var turn := 0.0
## Nod: positive when the chin drops.
var nod := 0.0
## Gaze ranges from −1 to 1 on each axis. At (0, 0) he looks at the driver.
var gaze := Vector2.ZERO
## 0 open, 1 closed.
var eyelid := 0.0
## Breathing phase from −1 to 1.
var breath := 0.0
var mouth := 0.0
var rounding := 0.0
var brows := 0.0
var soften := 0.0
var fear := 0.0

var _body_velocity := Vector2.ZERO
var _head_velocity := Vector2.ZERO
var _tilt_velocity := 0.0
var _lean_velocity := 0.0
var _turn_velocity := 0.0
var _nod_velocity := 0.0
var _phase := 0.0
var _next_blink := 2.0
var _blink_time := -1.0
var _repeat := false
var _next_glance := 2.5
var _target := Vector2.ZERO
var _fixed := 0.0
var _target_turn := 0.0
var _detail := Vector2.ZERO
var _fixation := 0.0
var _eye_contact := 0.0
var _listening := 0.0
var _fright := 0.0
var _line := ""
var _gestures := PackedVector2Array()
var _duration := 0.0
var _voice := 0.0
var _clock := 0.0
## Independent phases keep the child moving slightly in his seat.
var _restlessness := PackedFloat32Array([0, 0, 0, 0, 0])


func start(run_seed: int) -> void:
	rng.seed = run_seed
	body = Vector2.ZERO
	head = Vector2.ZERO
	tilt = 0.0
	lean_in = 0.0
	turn = 0.0
	nod = 0.0
	gaze = Vector2.ZERO
	eyelid = 0.0
	mouth = 0.0
	rounding = 0.0
	brows = 0.0
	soften = 0.0
	fear = 0.0
	_body_velocity = Vector2.ZERO
	_head_velocity = Vector2.ZERO
	_tilt_velocity = 0.0
	_lean_velocity = 0.0
	_turn_velocity = 0.0
	_nod_velocity = 0.0
	_phase = rng.randf() * TAU
	_next_blink = rng.randf_range(1.2, 3.0)
	_blink_time = -1.0
	_repeat = false
	_next_glance = rng.randf_range(1.4, 2.6)
	_target = Vector2.ZERO
	_fixed = 0.0
	_target_turn = 0.0
	_detail = Vector2.ZERO
	_fixation = 0.4
	_eye_contact = 0.0
	_listening = 0.0
	_fright = 0.0
	_line = ""
	_gestures.clear()
	_voice = 0.0
	_duration = 0.0
	_clock = 0.0
	for i in _restlessness.size():
		_restlessness[i] = rng.randf() * TAU
	_breathe(0.0)


## Events and hits are the journey's outputs and suspension impulses for this step.
func step(dt: float, journey, events: Array, hits: Array) -> void:
	_clock += dt
	_eye_contact = _eye_contact + dt if journey.looking_in_mirror else 0.0
	_listening = maxf(0.0, _listening - dt)
	_fright = maxf(0.0, _fright - dt * 0.95)
	fear = move_toward(fear, 1.0 - journey.power, dt * 0.8)
	for g in hits:
		var f: float = g.strength
		_body_velocity.y -= 55.0 * f
		_head_velocity.y -= 30.0 * f
		_tilt_velocity += 0.5 * f * float(g.side)
		if f > 0.3 and rng.randf() < 0.6:
			_blink()
	for e in events:
		match e.event_name:
			"radio":
				_listening = 2.5
			"honk":
				_startle(0.65)
			"wave":
				_startle(0.7)
			"impact", "crash":
				_startle(1.0)
			"hard_braking":
				_lean_velocity += 0.25
			"blackout":
				_fright = 0.8
				_next_glance = minf(_next_glance, 0.2)
	# Anomaly: he stares without blinking and barely breathes.
	_fixed = journey.child_stare
	_breathe(dt)
	_speak(dt, journey)
	_look(dt, journey)
	_eyelids(dt)
	_inertia(dt, journey.car)


## Damped springs let the torso move with inertia and the head follow.
func _inertia(dt: float, c) -> void:
	var lateral_force: float = clampf(c.lateral_accel, -5.0, 5.0)
	var longitudinal_force: float = clampf(c.longitudinal_accel, -7.0, 4.0)
	# In a right turn the child leans left, also left in the mirror.
	# Braking brings him closer to the mirror.
	var target_body := Vector2(-lateral_force * 1.1, -longitudinal_force * 0.35 + fear * 1.6)
	var target_lean := -longitudinal_force * 0.006 - _fright * 0.042
	var target_tilt := -lateral_force * 0.02
	# Slow, uneven shifts as he settles into the seat.
	var t := _clock
	var drift := Vector2(
		sin(t * 0.37 + _restlessness[0]) * 1.1 + sin(t * 0.83 + _restlessness[1]) * 0.45,
		sin(t * 0.51 + _restlessness[2]) * 0.5
	)
	target_body += drift * (1.25 + fear) * (1.0 - _fixed)
	target_body.x += 2.4 * turn
	var head_tilt := (
		sin(t * 0.49 + _restlessness[3]) * 0.041 + sin(t * 0.83 + _restlessness[4]) * 0.021
	)
	target_tilt += head_tilt * (1.0 - _fixed)
	# He sits up and leans in when he recognizes the driver.
	var attentive := smoothstep(0.06, 0.48, _eye_contact)
	# If the driver holds his gaze, he tilts his head before settling back.
	var hesitation := (
		smoothstep(1.2, 2.1, _eye_contact) * (1.0 - smoothstep(2.6, 4.2, _eye_contact))
	)
	target_lean += attentive * (0.048 - 0.022 * smoothstep(1.1, 2.8, _eye_contact))
	target_lean += 0.065 * _fixed
	target_tilt += attentive * 0.055 + turn * 0.065 - nod * 0.046
	target_tilt -= hesitation * 0.09 * (1.0 - _fixed)
	# While staring he holds his head tilted, as if listening to something.
	target_tilt += 0.12 * _fixed
	_body_velocity += ((target_body - body) * 38.0 - _body_velocity * 7.5) * dt
	body += _body_velocity * dt
	# The head follows with a slight delay and a little sway.
	var drag := (body - target_body) * 0.45 + Vector2(turn * 3.0, nod * 2.5)
	_head_velocity += ((drag - head) * 26.0 - _head_velocity * 4.2) * dt
	head += _head_velocity * dt
	_tilt_velocity += ((target_tilt - tilt) * 22.0 - _tilt_velocity * 4.0) * dt
	tilt += _tilt_velocity * dt
	_lean_velocity += ((target_lean - lean_in) * 30.0 - _lean_velocity * 7.0) * dt
	lean_in += _lean_velocity * dt
	body = body.clamp(Vector2(-6, -7), Vector2(6, 6))
	head = head.clamp(Vector2(-4, -5), Vector2(4, 4))
	tilt = clampf(tilt, -0.135, 0.16)
	lean_in = clampf(lean_in, -0.045, 0.075)


func _startle(f: float) -> void:
	_fright = maxf(_fright, f)
	_body_velocity.y -= 40.0 * f
	_head_velocity += Vector2(rng.randf_range(-12.0, 12.0), -25.0) * f
	_target = Vector2(rng.randf_range(-0.2, 0.2), -0.1)
	_target_turn = 0.0
	_next_glance = 1.2
	_blink()


func _breathe(dt: float) -> void:
	_phase += dt * TAU * (0.27 + 0.18 * fear + 0.028 * sin(_clock * 0.87))
	# Inhaling takes less time than exhaling.
	breath = sin(_phase + 0.24 * sin(_phase)) * (1.0 + 0.35 * fear) * (1.0 - 0.85 * _fixed)


func _blink() -> void:
	if _blink_time < 0.0:
		_blink_time = 0.0


func _eyelids(dt: float) -> void:
	if _fixed > 0.5 and _blink_time < 0.0:
		eyelid = 0.0
		return
	if _blink_time >= 0.0:
		_blink_time += dt
		# A rapid close, a brief pause and a slower reopening.
		var t := _blink_time
		eyelid = smoothstep(0.0, 0.082, t) * (1.0 - smoothstep(0.115, 0.26, t))
		if t >= 0.26:
			eyelid = 0.0
			_blink_time = -1.0
			if _repeat:
				_repeat = false
				_next_blink = 0.12
			else:
				_next_blink = rng.randf_range(2.2, 5.5) * (1.0 - 0.45 * fear)
				_repeat = rng.randf() < 0.18
		return
	_next_blink -= dt
	if _next_blink <= 0.0:
		_blink()


## Watch events outside; otherwise look out the windows or at the driver.
func _look(dt: float, journey) -> void:
	var s: float = journey.car.s
	var target: Vector2
	var target_turn: float
	if _fixed > 0.3 or journey.looking_in_mirror:
		# Hold the driver's gaze in the mirror.
		target = Vector2.ZERO
		target_turn = 0.0
	elif journey.wave.t > -2.6 and journey.wave.t < 2.2 and absf(journey.wave.s - s) < 95.0:
		target = Vector2(-1.0, -0.15)
		target_turn = -0.9
	elif (
		journey.cinema.light_level > 0.3
		and journey.cinema.s - s > -6.0
		and journey.cinema.s - s < 150.0
	):
		target = Vector2(0.95, -0.1)
		target_turn = 0.75
	elif journey.landmarks.has("home") and absf(journey.landmarks.home - s) < 60.0:
		target = Vector2(1.0, 0.0)
		target_turn = 0.85
	elif (
		journey.red_car.active
		and journey.red_car.signal_time > 0.0
		and journey.red_car.s - s < 70.0
		and journey.red_car.s > s
	):
		# Look over the driver's shoulder toward the flashing lights.
		target = Vector2(0.3, 0.35)
		target_turn = 0.15
	elif _listening > 0.0 and _listening < 1.95 and _fright <= 0.0:
		# Dad's voice draws his eyes to the radio, then back to the mirror.
		target = Vector2(0.48, 0.86) if _listening > 0.85 else Vector2.ZERO
		target_turn = target.x * 0.8
	elif _voice < _duration:
		target = Vector2.ZERO
		target_turn = 0.0
	else:
		_free_gaze(dt)
		target = _target
		target_turn = _target_turn
	# Make small adjustments even while looking at the same point.
	_fixation -= dt
	if _fixation <= 0.0:
		_detail = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8))
		_fixation = rng.randf_range(0.4, 1.45)
	var gaze_offset := _detail * (1.0 - _fixed)
	var goal := target + gaze_offset * (0.07 if journey.looking_in_mirror else 0.16)
	gaze = gaze.lerp(goal.limit_length(), 1.0 - exp(-dt * 26.0))
	# The eyes lead. The neck accelerates and slows smoothly.
	var recognizes := (
		smoothstep(0.0, 0.18, _eye_contact) * (1.0 - smoothstep(0.32, 1.2, _eye_contact))
	)
	recognizes *= 1.0 - _fixed
	var emphasis := sin(_voice * 6.2) * 0.13 + mouth * 0.1 if _voice < _duration else 0.0
	var pitch := (
		target.y * 0.92 + gaze_offset.y * 0.14 + emphasis - recognizes * 0.36 + _fright * 0.45
	)
	pitch += sin(_clock * 1.2 + _restlessness[2]) * 0.12 * (1.0 - _fixed)
	target_turn += (
		gaze_offset.x * 0.09 + sin(_clock * 0.8 + _restlessness[0]) * 0.065 * (1.0 - _fixed)
	)
	_turn_velocity += ((target_turn - turn) * 95.0 - _turn_velocity * 16.5) * dt
	_nod_velocity += ((pitch - nod) * 88.0 - _nod_velocity * 15.0) * dt
	turn += _turn_velocity * dt
	nod += _nod_velocity * dt
	var expression := recognizes * 0.68 + fear * 0.78 + _fright * 1.6 + emphasis * 1.9
	brows = lerpf(brows, clampf(expression, -0.25, 1.0), 1.0 - exp(-dt * 9.0))
	# His cheeks relax a beat after he recognizes the driver.
	var relief := smoothstep(0.2, 0.85, _eye_contact) * (1.0 - smoothstep(1.1, 3.0, _eye_contact))
	relief *= (1.0 - _fixed) * (1.0 - maxf(fear, _fright))
	soften = lerpf(soften, relief, 1.0 - exp(-dt * 6.0))


func _free_gaze(dt: float) -> void:
	_next_glance -= dt * (1.0 + 1.5 * fear)
	if _next_glance > 0.0:
		return
	var r := rng.randf()
	if r < 0.3:
		_target = Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.1, 0.1))
		_target_turn = 0.0
	elif r < 0.84:
		var side := -1.0 if r < 0.57 else 1.0
		_target = Vector2(side * 0.9, rng.randf_range(-0.38, 0.25))
		_target_turn = side * rng.randf_range(0.48, 0.77)
	else:
		_target = Vector2(rng.randf_range(-0.3, 0.3), 0.8)
		_target_turn = 0.0
	_next_glance = rng.randf_range(1.55, 3.6)
	if rng.randf() < 0.35:
		_blink()


func _speak(dt: float, journey) -> void:
	var line_text: String = (
		journey.narration if journey.speaker == "NIÑO" and journey.subtitle_time > 0.0 else ""
	)
	if line_text != _line:
		_line = line_text
		_voice = 0.0
		_duration = 0.0
		if not line_text.is_empty():
			_articulate(line_text)
			_duration = journey.voice_duration
			if _duration <= 0.0:
				_duration = minf(journey.subtitle_time - 0.18, _gestures.size() * 0.105)
	_voice += dt
	var gesture := Vector2.ZERO
	if _voice < _duration:
		var index := _voice / _duration * (_gestures.size() - 1)
		var i := int(index)
		gesture = _gestures[i].lerp(_gestures[i + 1], smoothstep(0.0, 1.0, index - i))
	mouth = lerpf(mouth, gesture.x, 1.0 - exp(-dt * 32.0))
	rounding = lerpf(rounding, gesture.y, 1.0 - exp(-dt * 24.0))


## Stretch the gestures to the recording. Vowels shape and open the mouth,
## bilabial consonants close the lips and punctuation adds pauses.
func _articulate(text: String) -> void:
	_gestures = PackedVector2Array([Vector2.ZERO])
	for letter in text.to_lower():
		match letter:
			"a", "á":
				_gestures.append(Vector2(1.0, 0.0))
			"e", "é":
				_gestures.append(Vector2(0.58, -0.45))
			"i", "í":
				_gestures.append(Vector2(0.34, -0.8))
			"o", "ó":
				_gestures.append(Vector2(0.8, 0.82))
			"u", "ú":
				_gestures.append(Vector2(0.46, 1.0))
			"m", "b", "p":
				_gestures.append(Vector2.ZERO)
			".", ",", "…", "!", "?":
				_gestures.append(Vector2.ZERO)
				_gestures.append(Vector2.ZERO)
			_:
				_gestures.append(Vector2(0.15, 0.0))
	_gestures.append(Vector2.ZERO)
