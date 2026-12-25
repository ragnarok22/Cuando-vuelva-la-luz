extends SubViewport
## The mirror has its own small 3D stage. The portrait, eye pivots and facial
## shape keys come from art/blender/child.blend, exported as a single glTF.

const MODEL := preload("res://art/child.glb")
const METRES_PER_PIXEL := 0.00125
const FRAME := Vector2i(288, 160)

var body: Node3D
var head: Node3D
var face: MeshInstance3D
var left_eye: MeshInstance3D
var right_eye: MeshInstance3D
var _skin := ShaderMaterial.new()


func _ready() -> void:
	size = FRAME * 2
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME.y * METRES_PER_PIXEL
	camera.position = Vector3(0, -18.5 * METRES_PER_PIXEL, 0.5)
	add_child(camera)
	var model := MODEL.instantiate()
	add_child(model)
	body = model.get_node("Body")
	head = body.get_node("Head")
	face = head.get_node("Face")
	left_eye = head.get_node("EyeLeft")
	right_eye = head.get_node("EyeRight")
	var paint: StandardMaterial3D = face.get_active_material(0)
	_skin.shader = preload("res://shaders/portrait.gdshader")
	_skin.set_shader_parameter("paint", paint.albedo_texture)
	for part in model.find_children("*", "MeshInstance3D"):
		part.material_override = _skin


func pose(p: Dictionary, motion: float, lamp: float, presence: float) -> void:
	# Redraw only on a new pose; the mirror freezes with the game on pause.
	render_target_update_mode = UPDATE_ONCE if presence > 0.0 else UPDATE_DISABLED
	if presence <= 0.0:
		return
	_skin.set_shader_parameter("streetlamp", lamp)
	var breath: float = p.child_breath * motion
	var lean: float = p.child_lean_in * motion
	var tilt: float = p.child_tilt * motion
	var yaw: float = p.child_turn * 0.39 * motion
	var pitch: float = p.child_nod * 0.14 * motion
	var shift: Vector2 = p.child_body * motion
	var offset: Vector2 = p.child_head * motion
	# The shoulders follow a turn more slowly than the neck.
	var shoulders := offset.x * 0.022
	body.position = Vector3(shift.x, -shift.y + 2.0 * breath, 0) * METRES_PER_PIXEL
	body.rotation = Vector3(0, shoulders, -tilt * 0.23)
	body.scale = Vector3.ONE * (1.0 + lean * 0.4)
	head.position = Vector3(offset.x + tilt * 38.0, -offset.y - breath, 0) * METRES_PER_PIXEL
	head.rotation = Vector3(pitch, yaw - shoulders, 0.08 - tilt * 0.77)
	head.scale = Vector3.ONE * (1.0 + lean * 0.6)
	# Keep the visual target stable while the neck catches up to the eyes.
	var gaze: Vector2 = p.child_gaze
	var horizontal := clampf(gaze.x * 0.58 - yaw, -0.31, 0.31)
	var vertical := clampf(gaze.y * 0.32 - pitch, -0.19, 0.24)
	left_eye.rotation = Vector3(vertical, horizontal + 0.018, 0)
	right_eye.rotation = Vector3(vertical, horizontal - 0.018, 0)
	var blink := lerpf(0.23 * maxf(0.0, gaze.y), 1.0, p.child_eyelid)
	face.set("blend_shapes/Blink", blink)
	face.set("blend_shapes/BrowRaise", maxf(0.0, p.child_brows) * (1.0 - blink))
	face.set("blend_shapes/BrowKnit", maxf(p.child_fear * 0.7, -p.child_brows))
	face.set("blend_shapes/Soften", p.child_soften * (1.0 - blink) * 0.8)
	face.set("blend_shapes/JawOpen", minf(1.0, p.child_mouth + p.child_fear * 0.09))
	face.set("blend_shapes/Round", maxf(0.0, p.child_rounding))
	face.set("blend_shapes/Wide", maxf(0.0, -p.child_rounding))
