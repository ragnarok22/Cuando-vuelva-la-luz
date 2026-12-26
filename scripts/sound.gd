extends Node
## Cockpit mix using the project's Ogg recordings.
## The engine follows rpm and throttle load. Releasing the accelerator
## softens the engine even while coasting. Shifting briefly cuts the sound.
## Tires, water, potholes and scrapes have separate layers. The sea is on
## the left and the arcades are on the right. A limiter on the master bus
## prevents clipping.

const HEADLIGHTS := preload("res://audio/headlights.ogg")
const IMPACT := preload("res://audio/impact.ogg")
const LOOPS := {
	"engine_block": preload("res://audio/engine_block.ogg"),
	"asphalt": preload("res://audio/asphalt.ogg"),
	"windshield": preload("res://audio/windshield.ogg"),
	"surf": preload("res://audio/surf.ogg"),
	"shadow": preload("res://audio/shadow.ogg")
}

## Track name: [stream, volume, bus, min pitch, max pitch, duration (0 = full clip)].
const EVENTS := {
	"flash_lights": [HEADLIGHTS, 0.48, "Master", 0.96, 1.04, 0.0],
	"honk": [preload("res://audio/horn.ogg"), 0.56, "Master", 1.0, 1.0, 0.0],
	"success": [preload("res://audio/success.ogg"), 0.5, "Master", 1.0, 1.0, 0.0],
	"error": [preload("res://audio/error.ogg"), 0.45, "Master", 1.0, 1.0, 0.0],
	"radio": [preload("res://audio/radio.ogg"), 0.51, "Master", 1.0, 1.0, 0.0],
	"impact": [IMPACT, 0.62, "Side", 0.92, 1.05, 0.0],
	"crash": [IMPACT, 0.85, "Side", 0.72, 0.78, 0.0],
	"pothole": [IMPACT, 0.6, "Side", 0.55, 0.66, 0.0],
	"door": [IMPACT, 0.34, "Arcade", 1.25, 1.35, 0.0],
	"blackout": [HEADLIGHTS, 0.42, "Arcade", 0.52, 0.58, 0.0],
	"scrape": [LOOPS.asphalt, 0.55, "Side", 1.8, 2.1, 0.45],
	"scraping": [LOOPS.asphalt, 0.38, "Side", 2.2, 2.5, 0.22],
	"splash_sound": [LOOPS.surf, 0.5, "Side", 1.55, 1.8, 0.7],
	"splash_event": [LOOPS.surf, 0.62, "Sea", 1.15, 1.25, 1.6],
	"wave": [LOOPS.surf, 0.75, "Sea", 0.82, 0.9, 2.6],
	"waves": [LOOPS.surf, 0.4, "Sea", 0.95, 1.0, 2.2],
	"absence": [LOOPS.shadow, 0.5, "Master", 0.8, 0.8, 2.4],
	"ending": [preload("res://audio/ending.ogg"), 0.73, "Master", 1.0, 1.0, 0.0],
	"engine": [preload("res://audio/engine.ogg"), 0.49, "Master", 1.0, 1.0, 0.0],
	"wipers": [preload("res://audio/wipers.ogg"), 0.22, "Master", 0.97, 1.03, 0.0],
	"hard_braking": [LOOPS.asphalt, 0.5, "Master", 1.55, 1.7, 0.8]
}

## Journey events that share another event's sound.
const ALIAS := {"intersection": "success", "memory": "success"}
const CHILD_BUS := &"MirrorChild"
## Engine speed in the engine_block.ogg recording.
const TRACK_RPM := 1020.0

var has_output := true
var _tracks := {}
var _levels := {}
var _stop_times := {}
var _muted := false
var _paused := false
var _startup := 0.0
var _rpm := 720.0
var _engine_load := 0.0
var _rolling := 0.0
var _water := 0.0
var _brake := 0.0
var _running := 0.0
var _cut := 0.0
var _background := 0.0
var _shadow := 0.0
var _splash := 0.0
var _attenuation := 0.0
var _voice_mix := 1.0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _panner: AudioEffectPanner


func _ready() -> void:
	# Skip decoding without an audio device unless recording a movie.
	if AudioServer.has_method("get_driver_name") and not OS.has_feature("movie"):
		has_output = AudioServer.call("get_driver_name") != "Dummy"
	_rng.seed = 2037
	_setup_buses()
	for track_name in LOOPS:
		var bus := "Sea" if track_name == "surf" else "Master"
		var track := _create_player(track_name, LOOPS[track_name], true, bus)
		if has_output:
			track.play()
	# Reuse the asphalt track at a higher pitch for tires braking on wet pavement.
	var hiss := _create_player("hiss", LOOPS["asphalt"], true, "Master")
	hiss.pitch_scale = 1.45
	if has_output:
		hiss.play()
	for track_name in EVENTS:
		var data: Array = EVENTS[track_name]
		_create_player(track_name, data[0], false, data[2])
		_set_level(track_name, data[1])


func _setup_buses() -> void:
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.6
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, limit)
	for data in [["Sea", -0.7], ["Arcade", 0.6], ["Side", 0.0]]:
		var track_name: String = data[0]
		var index := AudioServer.get_bus_index(track_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, track_name)
			AudioServer.set_bus_send(index, "Master")
			var panner := AudioEffectPanner.new()
			panner.pan = data[1]
			AudioServer.add_bus_effect(index, panner)
		if track_name == "Side":
			_panner = AudioServer.get_bus_effect(index, 0)
	_setup_child_bus()
	_sync_child_bus()


## Keep the words centered, with two quiet reflections on opposite sides.
func _setup_child_bus() -> void:
	if AudioServer.get_bus_index(CHILD_BUS) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, CHILD_BUS)
	AudioServer.set_bus_send(index, "Master")
	var echo := AudioEffectDelay.new()
	echo.tap1_delay_ms = 96.0
	echo.tap1_level_db = -16.0
	echo.tap1_pan = -0.55
	echo.tap2_delay_ms = 183.0
	echo.tap2_level_db = -20.0
	echo.tap2_pan = 0.55
	AudioServer.add_bus_effect(index, echo)
	var reverb := AudioEffectReverb.new()
	reverb.predelay_msec = 38.0
	reverb.predelay_feedback = 0.12
	reverb.room_size = 0.76
	reverb.damping = 0.58
	reverb.wet = 0.26
	AudioServer.add_bus_effect(index, reverb)


func _sync_child_bus() -> void:
	# Muting the player alone would leave the reverb tail audible.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(CHILD_BUS), _muted or _paused)


func _create_player(
	track_name: String, audio_stream: AudioStreamOggVorbis, looping: bool, bus: String
) -> AudioStreamPlayer:
	var track := AudioStreamPlayer.new()
	track.name = track_name.capitalize()
	# One-shot effects need their own non-looping copy of any shared ambient stream.
	var clip: AudioStreamOggVorbis = audio_stream if looping else audio_stream.duplicate()
	clip.loop = looping
	track.stream = clip
	track.bus = bus
	track.volume_db = -80.0
	add_child(track)
	_tracks[track_name] = track
	_levels[track_name] = 0.0
	return track


func _set_level(track_name: String, amplitude: float) -> void:
	_levels[track_name] = amplitude
	var track: AudioStreamPlayer = _tracks[track_name]
	track.volume_db = -80.0 if _muted else linear_to_db(maxf(0.0001, amplitude))


## Update engine and tire sounds from the car's physics state each tick.
func drive(car, active: bool, dt: float) -> void:
	var step := maxf(0.0, dt)
	_running = lerpf(_running, float(active), 1.0 - exp(-4.0 * step))
	_rpm = lerpf(_rpm, car.rpm if active else 0.0, 1.0 - exp(-14.0 * step))
	var target_load: float = car.pedal if car.shift_timer <= 0.0 else 0.0
	_engine_load = lerpf(_engine_load, target_load, 1.0 - exp(-9.0 * step))
	_cut = 1.0 if car.shift_timer > 0.0 else maxf(0.0, _cut - step * 5.0)
	_rolling = lerpf(_rolling, clampf(car.speed / 18.0, 0.0, 1.0), 1.0 - exp(-6.0 * step))
	_water = lerpf(
		_water, clampf(maxf(car.left_water, car.right_water), 0.0, 1.0), 1.0 - exp(-8.0 * step)
	)
	var braking_now: float = (
		car.brake_pressure * clampf(car.speed / 6.0, 0.0, 1.0) if active else 0.0
	)
	_brake = lerpf(_brake, braking_now, 1.0 - exp(-12.0 * step))
	_panner.pan = lerpf(_panner.pan, 0.0, 1.0 - exp(-1.5 * step))


func update_mix(splash: float, darkness: float, delta: float, speaking: bool) -> void:
	var step := maxf(0.0, delta)
	_clock += step
	_shadow = lerpf(_shadow, clampf(darkness, 0.0, 1.0), 1.0 - exp(-2.0 * step))
	_splash = lerpf(_splash, clampf(splash, 0.0, 1.0), 1.0 - exp(-3.0 * step))
	_background = minf(1.0, _background + step * 1.8)
	_startup = maxf(0.0, _startup - step)
	_attenuation *= exp(-1.9 * step)
	for track_name in _stop_times:
		if _clock >= _stop_times[track_name]:
			_tracks[track_name].stop()
	for track_name in _stop_times.keys():
		if not _tracks[track_name].playing:
			_stop_times.erase(track_name)

	# The V8 recording runs at about 1,020 rpm. Match its pitch to engine speed.
	var engine: AudioStreamPlayer = _tracks["engine_block"]
	var tires: AudioStreamPlayer = _tracks["asphalt"]
	engine.pitch_scale = clampf(_rpm / TRACK_RPM, 0.6, 2.4)
	tires.pitch_scale = 0.62 + 0.62 * _rolling - 0.12 * _water
	var input_level := 1.0 - smoothstep(0.4, 1.36, _startup)
	# Leave room for speech while keeping gameplay cues audible.
	var pace := 25.0 if speaking else 3.5
	_voice_mix = lerpf(_voice_mix, 0.5 if speaking else 1.0, 1.0 - exp(-pace * step))
	for track_name in ["engine", "radio", "ending"]:
		_set_level(track_name, EVENTS[track_name][1] * _voice_mix)
	var ambience := _voice_mix * _background * (0.56 + 0.44 * _running) * (1.0 - _attenuation)
	var traction := _voice_mix * _running * (1.0 - _attenuation * 0.6) * input_level
	# Keep idle audible, raise volume under load and dip it during shifts.
	var thrust := 0.16 + 0.1 * clampf((_rpm - 700.0) / 1600.0, 0.0, 1.0) + 0.14 * _engine_load
	_set_level("engine_block", thrust * (1.0 - 0.55 * _cut) * traction)
	# Tires hiss more as water builds up under the wheels.
	_set_level("asphalt", (0.2 * sqrt(_rolling) + 0.12 * _water * sqrt(_rolling)) * traction)
	_set_level("hiss", 0.3 * _brake * sqrt(_rolling) * traction)
	_set_level("windshield", (0.16 + 0.07 * _rolling + 0.1 * _splash) * ambience)
	_set_level("surf", (0.2 + 0.1 * _shadow) * ambience)
	_set_level("shadow", 0.27 * _shadow * ambience)


func play_effect(track_name: String, strength := 1.0, side := 0.0) -> void:
	var key: String = ALIAS.get(track_name, track_name)
	if not EVENTS.has(key):
		return
	var data: Array = EVENTS[key]
	var track: AudioStreamPlayer = _tracks[key]
	if track.playing and track.get_playback_position() < 0.09:
		return
	var f := clampf(strength, 0.0, 1.5)
	match key:
		"engine":
			_startup = 2.28
		"success", "error", "honk", "radio":
			_attenuation = 0.43
		"crash":
			_attenuation = 0.5
		"ending":
			_attenuation = 0.73
	if data[2] == "Side":
		_panner.pan = clampf(side, -1.0, 1.0) * 0.8
	var base: float = data[1]
	if (
		key
		in [
			"impact",
			"pothole",
			"scrape",
			"scraping",
			"splash_sound",
			"splash_event",
			"wave",
			"waves",
			"door",
			"blackout"
		]
	):
		base *= clampf(0.35 + 0.65 * f, 0.2, 1.2)
	_set_level(key, base)
	track.pitch_scale = _rng.randf_range(data[3], data[4])
	if data[5] > 0.0:
		_stop_times[key] = _clock + float(data[5])
	else:
		_stop_times.erase(key)
	if not _muted and has_output:
		track.play()


func set_muted(value: bool) -> void:
	_muted = value
	_sync_child_bus()
	for track_name in _tracks:
		_set_level(track_name, _levels[track_name])


func stop_all() -> void:
	for track_name in _tracks:
		var track: AudioStreamPlayer = _tracks[track_name]
		track.stop()


func pause_audio(paused: bool) -> void:
	_paused = paused
	_sync_child_bus()
	for track_name in _tracks:
		_tracks[track_name].stream_paused = paused


func reset_effects() -> void:
	for track_name in EVENTS:
		_tracks[track_name].stop()
	_stop_times.clear()
	_startup = 0.0
