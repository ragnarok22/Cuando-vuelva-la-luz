extends SceneTree
## Drive using the engine's actual main loop and print the final position.
## The result should match at --fixed-fps 30, 60 and 120.
## godot --headless --path . --fixed-fps 30 --script res://tests/frame_rate.gd

const SEQUENCE := [
	[0, "accelerate", true],
	[240, "left", true],
	[270, "left", false],
	[360, "right", true],
	[384, "right", false],
	[480, "accelerate", false],
	[480, "brake", true]
]

var scene
var step := 0
var k := 0


func _initialize() -> void:
	scene = load("res://waterfront.tscn").instantiate()
	root.add_child(scene)
	physics_frame.connect(_physics)
	_start.call_deferred()


func _start() -> void:
	scene._handle_action("short_trip")


func _physics() -> void:
	if scene.game.state != 1:
		return
	while k < SEQUENCE.size() and SEQUENCE[k][0] <= step:
		if SEQUENCE[k][2]:
			Input.action_press(SEQUENCE[k][1])
		else:
			Input.action_release(SEQUENCE[k][1])
		k += 1
	step += 1
	if step == 600:
		var c = scene.game.car
		print(
			(
				"FRAME_RATE fps=%d steps=%d X=%.4f s=%.4f heading=%.5f v=%.4f"
				% [Engine.get_frames_per_second(), step, c.world_x, c.s, c.heading, c.speed]
			)
		)
		scene.voice_player.stop()
		scene.sound.stop_all()
		quit()
