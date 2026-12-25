extends CanvasLayer
## The cockpit layers keep the dashboard fixed while the rim and hub turn.
## The hands follow the wheel, with separate layers for the mirror and wipers.
## tools/extract_layers.gd generates the layers without changing art/cockpit.png.

const ART := preload("res://art/cockpit.png")
const ART_SIZE := Vector2(1672, 941)
## Rim ellipse centered on the hub: A·dx² + B·dx·dy + C·dy² = 1.
const WHEEL_CENTER := Vector2(616, 950)
const ELLIPSE := Vector3(5.92060167e-6, -2.03534229e-6, 7.79656793e-6)
## Maximum visible steering angle while both hands stay on the rim.
const MAX_WHEEL_TURN := deg_to_rad(26.0)
## Each hand follows the wheel; the forearm stays anchored at the frame edge.
## [layer rectangle, arm anchor, hand center]
const LEFT_ARM := [Rect2(0, 540, 460, 401), Vector2(40, 930), Vector2(300, 610)]
const RIGHT_ARM := [Rect2(790, 600, 430, 341), Vector2(1120, 941), Vector2(930, 670)]
const CELL_SIZE := 18.0
## Child in the mirror: crop from tools/extract_layers.gd, neck and face.
const CHILD_ORIGIN := Vector2(1000, 80)
const CHILD_SIZE := Vector2(252, 186)
const NECK := Vector2(1124, 228)
const FACE := Vector2(1125, 170)
const CHILD_BASE := 262.0
## Speedometer pivot and angles of the painted labels, clockwise from vertical
## in degrees. The dial skips from 30 to 50.
const NEEDLE_PIVOT := Vector2(627.5, 918.0)
const SPEEDOMETER := [
	[0.0, -48.6],
	[10.0, -39.1],
	[20.0, -28.8],
	[30.0, -19.6],
	[50.0, -11.6],
	[60.0, -3.0],
	[70.0, 5.2],
	[80.0, 13.5],
	[90.0, 21.3],
	[100.0, 29.7],
	[110.0, 38.1],
	[120.0, 47.4]
]
const LEFT_PIVOT := Vector2(570, 578)
const RIGHT_PIVOT := Vector2(1636, 590)
const SWEEP_DURATION := 0.94

var cockpit := ShaderMaterial.new()
var parts := ShaderMaterial.new()
var windshield := ShaderMaterial.new()
var canvas := Node2D.new()
var steering_wheel := Node2D.new()
var rim: Polygon2D
var hub: Polygon2D
var left_hand: Polygon2D
var right_hand: Polygon2D
var child_material := ShaderMaterial.new()
var child: Polygon2D
var mirror := Node2D.new()
var left_wiper: Polygon2D
var right_wiper: Polygon2D
var turn := 0.0
var _arms := []
var _child_vertices := PackedVector2Array()
var _child_weights := PackedVector3Array()
var _e := Transform2D.IDENTITY
var _e_inv := Transform2D.IDENTITY
var _wipe_time := -99.0
var _previous_wipe := -99.0
var _last_wiper_time := 99.0
var _splash_event := Vector2(-99.0, 0.0)
var _splash := 0.0
var _clock := 0.0


func make_part(
	parent: Node2D,
	pts: Array,
	origin_point := Vector2.ZERO,
	image_texture: Texture2D = ART,
	layer_material: Material = null
) -> Polygon2D:
	var part := Polygon2D.new()
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for j in range(0, pts.size(), 2):
		var pt := Vector2(pts[j], pts[j + 1])
		points.append(pt - origin_point)
		uv.append(pt)
	part.polygon = points
	part.uv = uv
	part.position = origin_point
	part.material = layer_material if layer_material else cockpit
	part.texture = image_texture
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	part.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	part.antialiased = true
	parent.add_child(part)
	return part


func _make_layer(
	parent: Node2D, layer_name: String, origin_point: Vector2, margin := Rect2(0, 0, 1672, 941)
) -> Polygon2D:
	# Repeat the edge pixels where the arms extend beyond the artwork.
	var r := margin
	return make_part(
		parent,
		[
			r.position.x,
			r.position.y,
			r.end.x,
			r.position.y,
			r.end.x,
			r.end.y,
			r.position.x,
			r.end.y
		],
		origin_point,
		load("res://art/layers/" + layer_name + ".png"),
		parts
	)


func _ready() -> void:
	layer = 1
	cockpit.shader = preload("res://shaders/cockpit.gdshader")
	cockpit.set_shader_parameter("empty_seat", preload("res://art/empty_seat.png"))
	cockpit.set_shader_parameter("original", ART)
	cockpit.set_shader_parameter("layer_index", 0)
	cockpit.set_shader_parameter("axis", NEEDLE_PIVOT)
	parts.shader = cockpit.shader
	parts.set_shader_parameter("layer_index", 1)
	windshield.shader = preload("res://shaders/windshield.gdshader")
	windshield.set_shader_parameter("left_pivot", LEFT_PIVOT)
	windshield.set_shader_parameter("right_pivot", RIGHT_PIVOT)
	windshield.set_shader_parameter("duration", SWEEP_DURATION)
	var water := ColorRect.new()
	water.size = Vector2(1600, 900)
	water.material = windshield
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(water)
	add_child(canvas)
	# The windshield is transparent so the 3D scene shows through.
	make_part(
		canvas,
		[0, 0, 1672, 0, 1672, 941, 0, 941],
		Vector2.ZERO,
		load("res://art/layers/dashboard.png")
	)
	left_wiper = make_part(
		canvas,
		[
			544,
			577,
			552,
			563,
			566,
			553,
			579,
			553,
			590,
			560,
			603,
			568,
			664,
			550,
			705,
			540,
			751,
			533,
			790,
			526,
			872,
			518,
			951,
			511,
			955,
			514,
			948,
			522,
			809,
			548,
			681,
			574,
			634,
			589,
			585,
			583
		],
		LEFT_PIVOT
	)
	right_wiper = make_part(
		canvas,
		[
			1647,
			590,
			1641,
			578,
			1610,
			569,
			1547,
			554,
			1491,
			542,
			1388,
			529,
			1325,
			521,
			1323,
			531,
			1440,
			553,
			1533,
			573,
			1613,
			590,
			1647,
			600
		],
		RIGHT_PIVOT
	)
	canvas.add_child(mirror)
	var mirror_frame := make_part(
		mirror,
		[
			1082,
			27,
			1096,
			82,
			970,
			86,
			922,
			91,
			895,
			97,
			875,
			111,
			862,
			131,
			853,
			160,
			849,
			188,
			850,
			211,
			856,
			232,
			869,
			247,
			888,
			255,
			922,
			260,
			1041,
			264,
			1191,
			265,
			1272,
			262,
			1312,
			259,
			1331,
			253,
			1348,
			241,
			1357,
			225,
			1362,
			201,
			1360,
			167,
			1350,
			132,
			1339,
			114,
			1325,
			102,
			1306,
			95,
			1254,
			88,
			1138,
			82,
			1151,
			30
		]
	)
	mirror_frame.name = "Mirror"
	_build_child()
	canvas.add_child(steering_wheel)
	hub = _make_layer(steering_wheel, "hub", Vector2.ZERO)
	rim = _make_layer(steering_wheel, "rim", Vector2.ZERO)
	left_hand = _build_arm("left_hand", LEFT_ARM)
	right_hand = _build_arm("right_hand", RIGHT_ARM)
	# E maps the unit circle to the rim ellipse: E = Q^(-1/2).
	var q_a := ELLIPSE.x
	var q_b := ELLIPSE.y * 0.5
	var q_c := ELLIPSE.z
	var trace := q_a + q_c
	var diffuse := sqrt(pow((q_a - q_c) * 0.5, 2) + q_b * q_b)
	var l1 := trace * 0.5 + diffuse
	var l2 := trace * 0.5 - diffuse
	var v1 := Vector2(q_b, l1 - q_a).normalized() if absf(q_b) > 1e-12 else Vector2(1, 0)
	var v2 := Vector2(-v1.y, v1.x)
	var rot := Transform2D(v1, v2, Vector2.ZERO)
	var size_factor := Transform2D(
		Vector2(1.0 / sqrt(l1), 0), Vector2(0, 1.0 / sqrt(l2)), Vector2.ZERO
	)
	_e = rot * size_factor * rot.affine_inverse()
	_e_inv = _e.affine_inverse()


## Rotate in the plane of the steering wheel, accounting for perspective.
func wheel_transform(angle: float) -> Transform2D:
	var r := Transform2D(angle, Vector2.ZERO)
	var m := _e * r * _e_inv
	return Transform2D(0.0, WHEEL_CENTER) * m * Transform2D(0.0, -WHEEL_CENTER)


## Depth in pixels from the plane of the ears. The face in the artwork
## is slightly tilted, with the chin to the right.
func _face_depth(p: Vector2) -> float:
	var d := p - FACE
	d.x -= d.y * 0.13
	var skull := 50.0 * maxf(0.0, 1.0 - (d / Vector2(68, 119)).length_squared())
	var nose := 14.0 * exp(-((d - Vector2(0, 12)) / Vector2(13, 20)).length_squared())
	return skull + nose


## Child mesh: head weight, body weight and depth at each vertex.
func _build_child() -> void:
	child_material.shader = cockpit.shader
	child_material.set_shader_parameter("layer_index", 2)
	var image_texture: Texture2D = load("res://art/layers/child.png")
	child_material.set_shader_parameter("child_texture", image_texture)
	cockpit.set_shader_parameter("child_mask", load("res://art/layers/child_mask.png"))
	var cell := 6.0
	var columns := int(ceil(CHILD_SIZE.x / cell))
	var rows := int(ceil(CHILD_SIZE.y / cell))
	var uv := PackedVector2Array()
	for j in rows + 1:
		for i in columns + 1:
			var p := (
				CHILD_ORIGIN + Vector2(minf(i * cell, CHILD_SIZE.x), minf(j * cell, CHILD_SIZE.y))
			)
			_child_vertices.append(p)
			uv.append(p - CHILD_ORIGIN)
			# The chin turns with the face while the collar follows the torso.
			var chin := 226.0 - 31.0 * smoothstep(8.0, 65.0, absf(p.x - 1129.0))
			var head := 1.0 - smoothstep(chin, chin + 29.0, p.y)
			# Reduce rotation beyond the hairline to keep the mesh from folding.
			head *= 1.0 - smoothstep(80.0, 125.0, absf(p.x - 1118.0))
			# Anchor the torso where the mirror frame hides it.
			var body := 1.0 - smoothstep(233.0, CHILD_BASE + 4.0, p.y)
			_child_weights.append(Vector3(head, body, _face_depth(p)))
	var faces := []
	for j in rows:
		for i in columns:
			var a := j * (columns + 1) + i
			faces.append(PackedInt32Array([a, a + 1, a + columns + 2, a + columns + 1]))
	child = Polygon2D.new()
	child.name = "Child"
	child.polygon = _child_vertices
	child.uv = uv
	child.polygons = faces
	child.texture = image_texture
	child.material = child_material
	child.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mirror.add_child(child)


## The torso breathes and sways; the head pivots at the neck.
func _pose_child(p: Dictionary, motion_scale: float) -> void:
	var body: Vector2 = p.child_body * motion_scale
	var head: Vector2 = p.child_head * motion_scale
	var tilt: float = p.child_tilt * motion_scale
	var lean_in: float = p.child_lean_in * motion_scale
	var breath: float = p.child_breath * motion_scale
	var turn: float = p.child_turn * motion_scale
	var nod: float = p.child_nod * motion_scale
	var orientation := Basis(Vector3.UP, turn * 0.34) * Basis(Vector3.RIGHT, -nod * 0.19)
	var rot := Transform2D(tilt, Vector2.ZERO)
	var nape := NECK + body + head - Vector2(0, breath * 1.35)
	var points := PackedVector2Array()
	points.resize(_child_vertices.size())
	for i in _child_vertices.size():
		var b := _child_vertices[i]
		var w := _child_weights[i]
		# The chest rises and expands before the head finishes turning.
		var chest := Vector2((b.x - NECK.x) * 0.012, -2.65) * breath
		var body_point := b + (body + chest) * w.y
		# Orthographic projection: the nose travels farther than the ears.
		var local := b - FACE
		var r := orientation * Vector3(local.x, local.y, w.z)
		var face := FACE + Vector2(r.x, r.y)
		var head_point := nape + rot * (face - NECK) * (1.0 + lean_in)
		points[i] = body_point.lerp(head_point, w.x)
	child.polygon = points
	child_material.set_shader_parameter("turn", turn)
	child_material.set_shader_parameter("gaze", p.child_gaze)
	child_material.set_shader_parameter("eyelid", p.child_eyelid)
	child_material.set_shader_parameter("brows", p.child_brows)
	child_material.set_shader_parameter("fear", p.child_fear)
	child_material.set_shader_parameter("mouth", p.child_mouth)
	child_material.set_shader_parameter("rounding", p.child_rounding)


## Arm mesh: weight 0 at the edge of the frame, 1 at the hand.
func _build_arm(layer_name: String, data: Array) -> Polygon2D:
	var r: Rect2 = data[0]
	var anchor: Vector2 = data[1]
	var hand: Vector2 = data[2]
	var axis := hand - anchor
	var columns := int(ceil(r.size.x / CELL_SIZE))
	var rows := int(ceil(r.size.y / CELL_SIZE))
	var base := PackedVector2Array()
	var weights := PackedFloat32Array()
	for j in rows + 1:
		for i in columns + 1:
			var p := (
				r.position + Vector2(minf(i * CELL_SIZE, r.size.x), minf(j * CELL_SIZE, r.size.y))
			)
			base.append(p)
			var u := (p - anchor).dot(axis) / axis.length_squared()
			weights.append(smoothstep(0.3, 0.85, u))
	var faces := []
	for j in rows:
		for i in columns:
			var a := j * (columns + 1) + i
			faces.append(PackedInt32Array([a, a + 1, a + columns + 2, a + columns + 1]))
	var part := Polygon2D.new()
	part.polygon = base
	part.uv = base
	part.polygons = faces
	part.texture = load("res://art/layers/" + layer_name + ".png")
	part.material = parts
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	canvas.add_child(part)
	_arms.append([part, base, weights])
	return part


## Rotate the hand with the rim and bend the forearm back to its anchor.
func _bend_arm(arm: Array, wheel_transform_matrix: Transform2D) -> void:
	var base: PackedVector2Array = arm[1]
	var weights: PackedFloat32Array = arm[2]
	var points := PackedVector2Array()
	points.resize(base.size())
	for i in base.size():
		points[i] = base[i].lerp(wheel_transform_matrix * base[i], weights[i])
	arm[0].polygon = points


static func needle_angle(kmh: float) -> float:
	var clamped_speed := clampf(kmh, 0.0, 120.0)
	for i in range(SPEEDOMETER.size() - 1):
		var a: Array = SPEEDOMETER[i]
		var b: Array = SPEEDOMETER[i + 1]
		if clamped_speed <= b[0]:
			return deg_to_rad(lerpf(a[1], b[1], (clamped_speed - a[0]) / (b[0] - a[0])))
	return deg_to_rad(SPEEDOMETER[SPEEDOMETER.size() - 1][1])


func render_frame(
	journey, p: Dictionary, mirror_focus: float, vibration: float, motion_scale: float
) -> void:
	var t: float = p.t
	_clock = t
	var s: float = p.s
	var gaze: Vector2 = p.view
	var scale_factor := 1.012 + mirror_focus * 0.45
	var center := Vector2(836, 470.5).lerp(Vector2(1092, 326), mirror_focus)
	var pos := Vector2(800, 450) - center * scale_factor - gaze * Vector2(28, 14)
	# The head lags under acceleration and braking; potholes cause an immediate bounce.
	var head: Vector2 = p.head
	var shake := Vector2(head.x * 3.0, -head.y * 2.2 + p.bounce * 260.0) * motion_scale
	shake += (
		Vector2(0, sin(t * 31.0) * 0.18)
		* float(journey.state == 1)
		* minf(1.0, journey.car.rpm / 2000.0)
		* motion_scale
	)
	pos += shake.clamp(Vector2(-14, -10), Vector2(14, 10))
	pos.y = minf(pos.y, -2.0)
	canvas.position = pos
	canvas.scale = Vector2.ONE * scale_factor
	# Hold the wheel at the steering angle while the input is held.
	turn = clampf(float(p.steering_wheel), -1.0, 1.0) * MAX_WHEEL_TURN
	var wheel_transform_matrix := wheel_transform(turn)
	steering_wheel.transform = wheel_transform_matrix
	for arm in _arms:
		_bend_arm(arm, wheel_transform_matrix)
	mirror.position = (
		Vector2(sin(t * 47.0), cos(t * 39.0) * 0.6) * vibration * 2.2
		+ Vector2(0, p.bounce * 90.0) * motion_scale
	)
	mirror.rotation = sin(t * 43.0) * vibration * 0.006
	# Drive the wipers from the simulation clock.
	var wiper_time: float = journey.wiper_time
	if wiper_time < _last_wiper_time:
		_previous_wipe = _wipe_time
		_wipe_time = t - wiper_time
	_last_wiper_time = wiper_time
	var angle := sin(PI * clampf((t - _wipe_time) / SWEEP_DURATION, 0.0, 1.0))
	left_wiper.rotation = -1.72 * angle
	right_wiper.rotation = 1.73 * angle
	if journey.splash > _splash + 0.05:
		_splash_event = Vector2(t, journey.splash)
	_splash = journey.splash
	# Passing streetlights also appear in the mirror.
	var streetlamp: float = journey.power
	var lamp_glow: float = streetlamp * exp(-pow((fposmod(s + 18., 32.) - 16.) / 5.65, 2.))
	if s + 18.0 > journey.blackout.x and s - 14.0 < journey.blackout.y:
		lamp_glow = 0.0
	for mat in [cockpit, parts]:
		mat.set_shader_parameter("lamp_glow", lamp_glow)
		mat.set_shader_parameter("streetlights", streetlamp)
		mat.set_shader_parameter("flash", smoothstep(0.0, 0.55, journey.high_beams))
		mat.set_shader_parameter("elapsed", t)
	cockpit.set_shader_parameter("presence", journey.child_presence)
	_pose_child(p, 0.6 + 0.4 * motion_scale)
	for key in ["lamp_glow", "streetlights", "flash", "elapsed"]:
		child_material.set_shader_parameter(key, cockpit.get_shader_parameter(key))
	child_material.set_shader_parameter("presence", journey.child_presence)
	child_material.set_shader_parameter("mirror", mirror_focus)
	cockpit.set_shader_parameter(
		"needle", needle_angle(110.0 if journey.faulty_needle else journey.car.kmh())
	)
	cockpit.set_shader_parameter("mirror", mirror_focus)
	cockpit.set_shader_parameter("progress_s", s)
	cockpit.set_shader_parameter("blackout", journey.blackout)
	cockpit.set_shader_parameter("alarm", float(journey.hint_time > 0.0) * 0.3)
	windshield.set_shader_parameter(
		"highlights", lamp_glow + smoothstep(0.0, 0.55, journey.high_beams)
	)
	windshield.set_shader_parameter("elapsed", t)
	windshield.set_shader_parameter("layer_position", canvas.position)
	windshield.set_shader_parameter("scale_factor", scale_factor)
	windshield.set_shader_parameter("wipe_time", _wipe_time)
	windshield.set_shader_parameter("previous_wipe", _previous_wipe)
	windshield.set_shader_parameter(
		"rain", journey.rain * (0.85 + 0.3 * minf(1.0, journey.car.speed / 14.0))
	)
	windshield.set_shader_parameter("splash_event", _splash_event)
