extends Node
## Connects the simulation to controls, audio and rendering.
## _physics_process advances the simulation at a fixed rate. _process
## interpolates between the two most recent snapshots for rendering.

const Journey := preload("res://scripts/journey.gd")
const Waterfront := preload("res://scripts/waterfront.gd")
const Cockpit := preload("res://scripts/cockpit.gd")
const HUD := preload("res://scripts/hud.gd")
const Sound := preload("res://scripts/sound.gd")
const Road := preload("res://scripts/road.gd")
const Child := preload("res://scripts/child.gd")
const Anomalies := preload("res://scripts/anomalies.gd")
const VOICE_CLIPS := ["one", "two", "three", "four", "five", "arrival"]
const ACTIONS := {
	"accelerate": [["physical", KEY_W], ["physical", KEY_UP]],
	"brake": [["physical", KEY_S], ["physical", KEY_DOWN]],
	"left": [["physical", KEY_A], ["physical", KEY_LEFT]],
	"right": [["physical", KEY_D], ["physical", KEY_RIGHT]],
	"flash_lights": [["key_code", KEY_SPACE]],
	"wipe": [["key_code", KEY_L]],
	"horn": [["key_code", KEY_H]],
	"mirror": [["key_code", KEY_R], ["mouse", MOUSE_BUTTON_RIGHT]],
	"fullscreen": [["key_code", KEY_F], ["key_code", KEY_F11]],
	"indicators": [["key_code", KEY_V]],
	"mute": [["key_code", KEY_M]],
	"paused": [["key_code", KEY_ESCAPE], ["key_code", KEY_P]],
	"menu": [["key_code", KEY_Q]],
	"short_trip": [["key_code", KEY_T]],
	"confirm": [["key_code", KEY_ENTER], ["key_code", KEY_KP_ENTER]],
	"motion": [["key_code", KEY_N]],
}

var game := Journey.new()
var child := Child.new()
var street := Waterfront.new()
var cockpit := Cockpit.new()
var ui := HUD.new()
var sound := Sound.new()
var voice_player := AudioStreamPlayer.new()
var paused := false
var hud_hidden := false
var muted := false
var reduced_motion := false
var quitting := false
var view := Vector2.ZERO
var mouse := Vector2.ZERO
var mirror_focus := 0.0
var t := 0.0
var voice_delay := -1.0
var voice_index := -1
var vibration := 0.0

# Integrate the suspension springs at the physics rate.
var pitch := 0.0
var pitch_velocity := 0.0
var roll := 0.0
var roll_velocity := 0.0
var bounce := 0.0
var bounce_velocity := 0.0
var head := Vector2.ZERO

var _previous := {}
var _current := {}
var _pending := {}


static func register_actions() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for e in ACTIONS[action]:
			var ev: InputEvent
			match e[0]:
				"physical":
					ev = InputEventKey.new()
					ev.physical_keycode = e[1]
				"key_code":
					ev = InputEventKey.new()
					ev.keycode = e[1]
				"mouse":
					ev = InputEventMouseButton.new()
					ev.button_index = e[1]
			InputMap.action_add_event(action, ev)


func _ready() -> void:
	register_actions()
	get_tree().auto_accept_quit = false
	add_child(voice_player)
	add_child(street)
	add_child(cockpit)
	add_child(sound)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	ui.journey = game
	hud_layer.add_child(ui)
	get_window().focus_exited.connect(_on_focus_lost)
	_current = _snapshot()
	_previous = _current
	_render_frame(0.0, 1.0)


func _on_focus_lost() -> void:
	if game.state == Journey.State.DRIVING:
		_set_paused(true)


func _set_paused(value: bool) -> void:
	paused = value
	sound.pause_audio(value)
	voice_player.stream_paused = value
	ui.paused = paused
	mouse = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN


func start(short_trip: bool) -> void:
	sound.reset_effects()
	voice_player.stop()
	voice_delay = -1.0
	game.start(short_trip)
	child.start(game.run_seed)
	_set_paused(false)
	hud_hidden = false
	t = 0.0
	view = Vector2.ZERO
	mirror_focus = 0.0
	pitch = 0.0
	pitch_velocity = 0.0
	roll = 0.0
	roll_velocity = 0.0
	bounce = 0.0
	bounce_velocity = 0.0
	_pending.clear()
	_current = _snapshot()
	_previous = _current


func title_screen() -> void:
	sound.reset_effects()
	voice_player.stop()
	voice_delay = -1.0
	game = Journey.new()
	ui.journey = game
	paused = false
	ui.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mirror_focus = 0.0
	view = Vector2.ZERO
	mouse = Vector2.ZERO
	t = 0.0
	_current = _snapshot()
	_previous = _current


func _toggle_mute() -> void:
	muted = not muted
	sound.set_muted(muted)
	voice_player.volume_db = -80.0 if muted else -1.2
	ui.muted = muted


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		ui.pointer = event.position
		if not paused and game.state == Journey.State.DRIVING:
			mouse = (event.position / Vector2(800, 450) - Vector2.ONE).clamp(
				Vector2(-1, -1), Vector2(1, 1)
			)
		return
	var driving: bool = game.state == Journey.State.DRIVING and not paused
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if ui.AUDIO_BUTTON.has_point(event.position) and not driving:
			_toggle_mute()
		elif driving:
			_pending["flash_lights"] = true
		elif ui.START_BUTTON.has_point(event.position):
			_handle_action("confirm")
		elif ui.SHORT_BUTTON.has_point(event.position):
			_handle_action("short_trip" if game.state == Journey.State.TITLE else "menu")
		return
	if event.is_echo() or not event.is_pressed():
		return
	for action in [
		"mute",
		"fullscreen",
		"motion",
		"paused",
		"menu",
		"short_trip",
		"confirm",
		"indicators",
		"flash_lights",
		"horn",
		"wipe"
	]:
		if event.is_action_pressed(action):
			_handle_action(action)
			return


func _handle_action(action: String) -> void:
	match action:
		"mute":
			_toggle_mute()
			return
		"fullscreen":
			var window := get_window()
			window.mode = (
				Window.MODE_WINDOWED
				if window.mode == Window.MODE_FULLSCREEN
				else Window.MODE_FULLSCREEN
			)
			return
		"motion":
			reduced_motion = not reduced_motion
			ui.reduced_motion = reduced_motion
			return
	if paused:
		if action in ["paused", "confirm"]:
			_set_paused(false)
		elif action == "menu":
			title_screen()
		return
	match game.state:
		Journey.State.TITLE:
			if action in ["confirm", "flash_lights"]:
				start(false)
			elif action == "short_trip":
				start(true)
			elif action == "paused":
				_exit_game()
		Journey.State.DRIVING, Journey.State.TRANSITION, Journey.State.RECOVERING:
			match action:
				"paused":
					_set_paused(true)
				"indicators":
					hud_hidden = not hud_hidden
				"flash_lights", "horn", "wipe":
					_pending[action] = true
		Journey.State.ENDING:
			if action == "confirm":
				start(game.short_trip)
			elif action in ["paused", "menu"]:
				title_screen()


## Continuous axes and pending button presses for this physics step.
func read_controls() -> Dictionary:
	var m := {
		"accelerate": Input.get_action_strength("accelerate"),
		"brake": Input.get_action_strength("brake"),
		"steer": Input.get_action_strength("right") - Input.get_action_strength("left"),
		"mirror": Input.is_action_pressed("mirror"),
		"flash_lights": _pending.get("flash_lights", false),
		"horn": _pending.get("horn", false),
		"wipe": _pending.get("wipe", false),
	}
	_pending.clear()
	return m


func _physics_process(dt: float) -> void:
	if quitting or paused:
		return
	_previous = _current
	var m := read_controls()
	game.step(dt, m)
	child.step(dt, game, game.outputs, game.impulses)
	_update_suspension(dt)
	for output in game.outputs:
		var event_name: String = output.event_name
		if event_name.begins_with("voice"):
			voice_index = int(event_name.right(1))
			voice_delay = 0.34 if voice_index != 5 else 0.65
		else:
			sound.play_effect(event_name, output.strength, output.side)
			if event_name == "engine":
				vibration = 1.0
	game.outputs.clear()
	sound.drive(
		game.car, game.state == Journey.State.DRIVING or game.state == Journey.State.TRANSITION, dt
	)
	_current = _snapshot()


## Acceleration causes pitch, cornering causes roll and potholes cause bounce.
func _update_suspension(dt: float) -> void:
	var c = game.car
	var target_pitch: float = clampf(c.longitudinal_accel * 0.0058, -0.04, 0.02)
	var target_roll: float = clampf(c.lateral_accel * 0.0042, -0.03, 0.03)
	for imp in game.impulses:
		var f: float = imp.strength
		bounce_velocity += 0.55 * f
		pitch_velocity += 0.22 * f * imp.axis
		roll_velocity += 0.26 * f * imp.side
	game.impulses.clear()
	# Underdamped springs take time to settle, as in a heavy car.
	pitch_velocity += ((target_pitch - pitch) * 95.0 - pitch_velocity * 7.0) * dt
	pitch += pitch_velocity * dt
	roll_velocity += ((target_roll - roll) * 80.0 - roll_velocity * 7.5) * dt
	roll += roll_velocity * dt
	bounce_velocity += (-bounce * 210.0 - bounce_velocity * 8.5) * dt
	bounce += bounce_velocity * dt
	# The driver's head lags briefly under acceleration or braking.
	head = head.lerp(Vector2(-c.lateral_accel, c.longitudinal_accel) * 0.6, 1.0 - exp(-dt * 6.0))


func _snapshot() -> Dictionary:
	var c = game.car
	var r = game.red_car
	return {
		"world_x": c.world_x,
		"s": c.s,
		"heading": c.heading,
		"steering_wheel": c.steering_wheel,
		"speed": c.speed,
		"red_car_s": r.s,
		"red_car_x": r.x,
		"red_car_heading": r.heading(),
		"pitch": pitch,
		"roll": roll,
		"bounce": bounce,
		"head": head,
		"child_body": child.body,
		"child_head": child.head,
		"child_tilt": child.tilt,
		"child_lean_in": child.lean_in,
		"child_turn": child.turn,
		"child_gaze": child.gaze,
		"child_eyelid": child.eyelid,
		"child_breath": child.breath,
		"child_mouth": child.mouth,
		"child_nod": child.nod,
		"child_brows": child.brows,
		"child_rounding": child.rounding,
		"child_fear": child.fear,
	}


func _process(delta: float) -> void:
	if quitting:
		return
	var dt := minf(0.12, delta)
	var on_road: bool = game.state == Journey.State.DRIVING
	if not paused:
		t += dt
		vibration = move_toward(vibration, 0.0, dt * 1.4)
		var looking_in_mirror: bool = on_road and game.looking_in_mirror
		mirror_focus = lerpf(mirror_focus, float(looking_in_mirror), 1.0 - exp(-dt * 8.0))
		mouse = mouse.move_toward(Vector2.ZERO, dt * 0.62)
		view = view.lerp(mouse if on_road else Vector2.ZERO, 1.0 - exp(-dt * 6.0))
		if game.state == Journey.State.ENDING:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if voice_delay >= 0.0:
			voice_delay -= dt
			if voice_delay < 0.0:
				_play_voice(voice_index)
		_render_frame(dt, Engine.get_physics_interpolation_fraction())
	sound.rain = game.rain / Anomalies.RAIN
	sound.update_mix(
		game.splash, 1.0 - game.power, on_road and not paused, dt, voice_player.playing
	)
	ui.hud_hidden = hud_hidden
	ui.queue_redraw()


func _interpolate(key: String, f: float) -> Variant:
	var a = _previous.get(key, _current[key])
	var b = _current[key]
	if key.ends_with("heading"):
		return a + wrapf(b - a, -PI, PI) * f
	return lerp(a, b, f)


func _render_frame(dt: float, f: float) -> void:
	var p := {}
	for key in _current:
		p[key] = _interpolate(key, f)
	var motion_scale := 0.3 if reduced_motion else 1.0
	p.pitch *= motion_scale
	p.roll = clampf(p.roll * motion_scale, -0.035, 0.035)
	p.bounce *= motion_scale
	p.view = view
	p.zoom = 1.0 + mirror_focus * 0.24
	p.t = t
	street.drive(game, p, dt)
	cockpit.render_frame(game, p, mirror_focus, vibration, motion_scale)
	ui.pulse = t
	var night := 0.0
	match game.state:
		Journey.State.TRANSITION:
			var duration_seconds: float = (
				Journey.TRANSITION_TIME * (0.7 if game.short_trip else 1.0)
			)
			night = (
				smoothstep(0.0, 0.5, game.state_time)
				* (1.0 - smoothstep(duration_seconds - 0.4, duration_seconds, game.state_time))
			)
		Journey.State.RECOVERING:
			night = sin(PI * clampf(game.state_time / Journey.RECOVERY_TIME, 0.0, 1.0)) * 0.96
		Journey.State.DRIVING:
			night = (
				clampf(1.0 - game.state_time * 1.6, 0.0, 1.0)
				if game.lap > 0 or game.mistakes > 0
				else 0.0
			)
	ui.night = night


func _play_voice(index: int) -> void:
	var clip_path: String = "res://voice/" + VOICE_CLIPS[index] + ".ogg"
	if ResourceLoader.exists(clip_path):
		voice_player.stream = load(clip_path)
		voice_player.volume_db = -80.0 if muted else -1.2
		voice_player.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_exit_game()


func _exit_game() -> void:
	if quitting:
		return
	quitting = true
	voice_player.stop()
	sound.stop_all()
	# Give the mixer two cycles to release the Ogg streams before closing the device.
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()
