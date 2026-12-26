extends SceneTree
## Integration with the actual game scene: keys, pause, mute, head movement,
## headlights, frame rate, ending, replay and voice clips.
## godot --headless --path . --script res://tests/integration.gd

const TestDriver := preload("res://tests/test_driver.gd")
const STEP := 1.0 / 60.0

var scene
var checks := 0
var failures := 0
var _remainder := 0.0


func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL: ", text)
		failures += 1


func press_key(code: Key) -> void:
	for pressed_key in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed_key
		scene._input(ev)


func hold(action: String, value: bool) -> void:
	if value:
		Input.action_press(action)
	else:
		Input.action_release(action)


func release_all() -> void:
	for a in ["accelerate", "brake", "left", "right", "mirror"]:
		Input.action_release(a)


## One frame of duration dt: run the required physics steps, then render.
func frame(dt: float) -> void:
	_remainder += dt
	while _remainder >= STEP - 1e-9:
		scene._physics_process(STEP)
		_remainder -= STEP
	scene._process(dt)


func seconds(s: float, fps := 60.0) -> void:
	for i in int(round(s * fps)):
		frame(1.0 / fps)


func _initialize() -> void:
	check_game.call_deferred()


func new_scene() -> void:
	if scene:
		scene.free()
	scene = load("res://waterfront.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.set_process(false)
	scene.set_physics_process(false)
	_remainder = 0.0


func check_game() -> void:
	new_scene()
	var journey = scene.game
	check(journey.state == 0, "title_screen")
	check(journey.VOICE_CLIPS.size() == journey.RADIO.size(), "one clip per radio subtitle")
	var clips: Array = journey.VOICE_CLIPS.duplicate()
	for id in journey.Dialogue.DRIVER:
		clips.append("driver/" + id)
	for clip in clips:
		var voice = load("res://voice/" + clip + ".ogg")
		check(
			(
				voice is AudioStreamOggVorbis
				and not voice.loop
				and voice.get_length() > 0.
				and voice.get_length() < 5.
			),
			"voice clip: " + clip
		)
	# Verify the input map.
	for action in scene.ACTIONS:
		check(
			(
				InputMap.has_action(action)
				and InputMap.action_get_events(action).size() == scene.ACTIONS[action].size()
			),
			"input action: " + action
		)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	check(InputMap.event_is_action(ev, "accelerate"), "physical W key accelerates")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	check(InputMap.event_is_action(click, "mirror"), "right-click focuses on the mirror")

	press_key(KEY_T)
	journey = scene.game
	check(
		journey.short_trip and journey.state == 1,
		"T starts a short trip with the new driving model"
	)
	# The child keeps moving in the mirror even when the car is stopped.
	var child = scene.cockpit.child
	check(
		child.own_world_3d and child.get_parent() == scene.cockpit.mirror,
		"the mirror has its own 3D scene"
	)
	var before: Transform3D = child.head.global_transform
	var eyelid := 0.0
	var turns: Array[String] = []
	var driver_mouth := 0.0
	var child_mouth := 0.0
	for i in 60 * 10:
		frame(1.0 / 60.0)
		eyelid = maxf(eyelid, child.face.get("blend_shapes/Blink"))
		if turns.is_empty() or turns.back() != journey.speaker:
			turns.append(journey.speaker)
			if journey.speaker == "TÚ":
				check_opening_question()
			elif journey.speaker == "NIÑO":
				check(
					(
						scene.voice_player.bus == scene.sound.CHILD_BUS
						and scene.voice_player.stream.resource_path == "res://voice/child/way.ogg"
						and journey.narration == journey.Dialogue.CHILD.way
						and journey.voice_duration == scene.voice_player.stream.get_length()
					),
					"Nino's opening reply uses the mirror bus and the recorded duration"
				)

		if journey.speaker == "TÚ":
			driver_mouth = maxf(driver_mouth, scene.child.mouth)
		elif journey.speaker == "NIÑO":
			child_mouth = maxf(child_mouth, scene.child.mouth)
	check(turns == ["RADIO   /   630 AM", "TÚ", "NIÑO"], "radio, driver and child take turns")
	check(driver_mouth < 0.01 and child_mouth > 0.3, "only the child's reply moves his mouth")
	check(child.head.global_transform != before, "the child moves while the car is stationary")
	check(eyelid > 0.9, "the child blinks on screen")
	hold("mirror", true)
	seconds(1.0)
	check(child.face.get("blend_shapes/Soften") > 0.4, "eye contact changes his expression")
	hold("mirror", false)
	press_key(KEY_M)
	check(
		scene.muted and scene.ui.muted and scene.voice_player.volume_db <= -80.0, "audio disabled"
	)
	press_key(KEY_M)
	check(not scene.muted and scene.voice_player.volume_db > -2.0, "audio enabled")
	# After ten seconds without input the car is still stopped.
	var s0: float = journey.car.s
	seconds(10.0)
	check(
		journey.car.s == s0 and journey.car.speed == 0.0,
		"the car stays still for 10 s without input"
	)
	# W accelerates; releasing it lets the car coast.
	hold("accelerate", true)
	seconds(3.0)
	var v1: float = journey.car.speed
	check(v1 > 3.0, "W moves the car (%.1f m/s)" % v1)
	check(
		scene.cockpit.cockpit.get_shader_parameter("needle") > deg_to_rad(-45.0),
		"the needle responds"
	)
	hold("accelerate", false)
	seconds(1.0)
	check(
		journey.car.speed < v1 and journey.car.speed > 0.5,
		"releasing W lets the car coast and slow down"
	)
	# The wheel turns and holds its angle while the steering key is down.
	hold("right", true)
	seconds(0.6)
	check(scene.cockpit.turn > deg_to_rad(10.0), "the steering wheel turns right on screen")
	hold("right", false)
	seconds(1.2)
	check(absf(scene.cockpit.turn) < deg_to_rad(3.0), "the wheel returns to center")
	hold("brake", true)
	seconds(2.5)
	check(journey.car.speed == 0.0, "S stops the car")
	seconds(1.0)
	check(journey.car.speed == 0.0, "S holds the car still without reversing")
	hold("brake", false)
	press_key(KEY_L)
	seconds(0.1)
	check(journey.wiper_time < 0.2, "L wipes the windshield")
	press_key(KEY_V)
	check(scene.hud_hidden, "V hides the HUD")
	press_key(KEY_V)
	press_key(KEY_N)
	check(scene.reduced_motion and scene.ui.reduced_motion, "N reduces motion")
	press_key(KEY_N)
	# Head movement leaves the car's path and headlights unchanged.
	var motion_event := InputEventMouseMotion.new()
	motion_event.relative = Vector2(420, -160)
	scene._input(motion_event)
	hold("accelerate", true)
	seconds(1.0)
	check(scene.view.length() > 0.05, "the mouse moves the driver's head")
	var headlight: Vector2 = scene.street.asphalt.get_shader_parameter("headlight_direction")
	check(
		headlight.distance_to(journey.car.forward()) < 0.02,
		"the headlights stay aligned with the car during head movement"
	)
	hold("accelerate", false)
	# Pausing freezes the simulation.
	press_key(KEY_ESCAPE)
	var clock: float = journey.clock
	var pos: Vector2 = journey.car.position()
	seconds(1.0)
	check(
		scene.paused and journey.clock == clock and journey.car.position() == pos,
		"Esc pauses the journey"
	)
	press_key(KEY_ESCAPE)
	check(not scene.paused, "Esc resumes the journey")

	test_child_bus()
	test_frame_rate()
	test_playthrough()
	print("Integration: ", checks, " checks, ", failures, " failures")
	scene.free()
	scene = null
	quit(1 if failures else 0)


func test_child_bus() -> void:
	new_scene()
	var index := AudioServer.get_bus_index(scene.sound.CHILD_BUS)
	check(index >= 0, "the mirror has a dedicated voice bus")
	if index < 0:
		return
	check(
		(
			AudioServer.get_bus_effect_count(index) == 2
			and AudioServer.get_bus_effect(index, 0) is AudioEffectDelay
			and AudioServer.get_bus_effect(index, 1) is AudioEffectReverb
		),
		"reloading the scene keeps one echo and one reverb"
	)
	# Exercise the audio route with a nonverbal cue, independent of recorded lines.
	scene.game.outputs.append(
		{"event_name": "voice", "speaker": "NIÑO", "clip": scene.sound.HEADLIGHTS, "delay": 0.0}
	)
	frame(STEP)
	check(scene.voice_player.bus == scene.sound.CHILD_BUS, "the child uses the ghost effect")
	press_key(KEY_M)
	check(AudioServer.is_bus_mute(index), "mute silences the echo")
	press_key(KEY_M)
	press_key(KEY_T)
	frame(STEP)
	check(scene.voice_player.bus == &"Master", "the radio bypasses the ghost effect")
	press_key(KEY_ESCAPE)
	check(AudioServer.is_bus_mute(index), "pause silences the echo")
	press_key(KEY_ESCAPE)
	check(not AudioServer.is_bus_mute(index), "resume restores the effect")


func check_opening_question() -> void:
	var journey = scene.game
	check(scene.voice_player.bus == &"Master", "the driver bypasses the ghost effect")
	check(
		(
			scene.voice_player.stream.resource_path == "res://voice/driver/destination.ogg"
			and journey.narration == journey.Dialogue.DRIVER.destination
		),
		"the opening question plays the driver's recording"
	)
	press_key(KEY_M)
	check(scene.voice_player.volume_db <= -80.0, "mute during the question")
	press_key(KEY_M)
	press_key(KEY_ESCAPE)
	var remaining: float = journey.subtitle_time
	seconds(0.3)
	check(journey.subtitle_time == remaining, "pause holds the current line")
	press_key(KEY_ESCAPE)


## Replay the same inputs at 30, 60 and 120 frames per second.
func test_frame_rate() -> void:
	var results := []
	for fps in [30.0, 60.0, 120.0]:
		new_scene()
		press_key(KEY_T)
		release_all()
		var sequence := [
			[0.0, "accelerate", true],
			[4.0, "left", true],
			[4.5, "left", false],
			[6.0, "right", true],
			[6.4, "right", false],
			[8.0, "accelerate", false],
			[8.0, "brake", true]
		]
		var t := 0.0
		var dt: float = 1.0 / fps
		var k := 0
		while t < 10.0 - 1e-6:
			while k < sequence.size() and sequence[k][0] <= t + 1e-6:
				hold(sequence[k][1], sequence[k][2])
				k += 1
			frame(dt)
			t += dt
		release_all()
		var c = scene.game.car
		results.append([c.position(), c.heading, c.speed])
	var same: bool = (
		results[0][0].distance_to(results[1][0]) < 0.25
		and results[2][0].distance_to(results[1][0]) < 0.25
	)
	check(same, "driving matches at 30/60/120 FPS (%s)" % str(results))


## Complete a short trip using keyboard inputs from the test driver.
func test_playthrough() -> void:
	new_scene()
	press_key(KEY_T)
	var journey = scene.game
	var driver := TestDriver.new("cautious")
	var steps := 0
	while journey.state != 4 and steps < 60 * 300:
		var inputs: Dictionary = driver.controls(journey, STEP)
		hold("accelerate", inputs.accelerate > 0.5)
		hold("brake", inputs.brake > 0.5)
		hold("left", inputs.steer < -0.5)
		hold("right", inputs.steer > 0.5)
		hold("mirror", inputs.mirror)
		if inputs.flash_lights:
			press_key(KEY_SPACE)
		if inputs.horn:
			press_key(KEY_H)
		if inputs.wipe:
			press_key(KEY_L)
		scene._physics_process(STEP)
		steps += 1
		if steps % 2 == 0:
			scene._process(STEP * 2.0)
	release_all()
	check(
		journey.state == 4, "short trip completed using the keyboard (%s)" % journey.time_string()
	)
	check(journey.story_events.history.size() == 15, "all 15 story events played")
	check(
		journey.mistakes == 0 and journey.retries == 0,
		"careful driving avoids crashes and repeated laps"
	)
	seconds(1.5)
	check(
		(
			scene.voice_player.stream != null
			and scene.voice_player.stream.resource_path == "res://voice/arrival.ogg"
			and journey.narration == journey.RADIO[5]
		),
		"voice and subtitle play on arrival"
	)
	scene.voice_player.stop()
	scene.sound.stop_all()
	press_key(KEY_ENTER)
	journey = scene.game
	check(
		journey.state == 1 and journey.lap == 0 and journey.mistakes == 0 and journey.short_trip,
		"Enter replays the journey"
	)
	# With W alone the car crashes, recovers at a safe point and keeps moving.
	hold("accelerate", true)
	var recovered := false
	# Passing a landmark no longer resets the car. Allow time for a crash (about 55 s).
	for i in 60 * 90:
		frame(1.0 / 60.0)
		if journey.mistakes > 0 and journey.state == 1:
			recovered = true
			break
	hold("accelerate", false)
	check(recovered, "driving resumes after a crash")
	press_key(KEY_ESCAPE)
	press_key(KEY_Q)
	check(scene.game.state == 0, "Q returns to the menu")
	press_key(KEY_ENTER)
	check(
		not scene.game.short_trip and scene.game.lap_length() == 1080.0,
		"Enter starts the full journey"
	)
	scene._on_focus_lost()
	check(scene.paused, "losing focus pauses the game")
	scene.voice_player.stop()
	scene.sound.stop_all()
