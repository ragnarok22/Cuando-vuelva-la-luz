extends Node3D
# Continuous road with arcades, sidewalks, lampposts and a seawall.
# Distance increases along -Z. The shader uses the same centerline
# coefficients as road.gd. Blocks share materials so a whole circuit
# of lights can change intensity at once.

const Road := preload("res://scripts/road.gd")
const StreetLife := preload("res://scripts/street_life.gd")
const CAR_BODY_SHADER := preload("res://shaders/car_body.gdshader")
const STOREFRONTS := preload("res://art/storefronts.png")
const FOAM_TEXTURE := preload("res://art/cockpit.png")
const BLOCK_COUNT := 23
const MAX_PUDDLES := 16
## Bus stop position on the short and full trips.
const BUS_STOP_SHORT := 120.0
const BUS_STOP_FULL := 176.0

var cam := Camera3D.new()
var asphalt := ShaderMaterial.new()
var night := ShaderMaterial.new()
var fog_material := ShaderMaterial.new()
var wave := ShaderMaterial.new()
var large_wave := ShaderMaterial.new()
var blocks: Array[Node3D] = []
var background: MeshInstance3D
var car_meshes: Array = []
var cinema := Node3D.new()
var cinema_material := ShaderMaterial.new()
var corner := Node3D.new()
var corner_material := ShaderMaterial.new()
var home := Node3D.new()
var home_material := ShaderMaterial.new()
var home_light := ShaderMaterial.new()
var corner_light := ShaderMaterial.new()
var island := Node3D.new()
var cones: Array[MeshInstance3D] = []
var beacon := ShaderMaterial.new()
var bus_stop := Node3D.new()
var bicycle := Node3D.new()
var wave_impact: MeshInstance3D
var life := StreetLife.new()
var _last_t := 0.0
var _p := PackedVector3Array()
var _u := PackedVector2Array()
var _id := PackedVector2Array()
var _i := PackedInt32Array()


func _ready() -> void:
	asphalt.shader = preload("res://shaders/street.gdshader")
	asphalt.set_shader_parameter("stone", preload("res://art/pavement.png"))
	asphalt.set_shader_parameter("arcades", preload("res://art/arcades.png"))
	asphalt.set_shader_parameter("storefronts", STOREFRONTS)
	Road.set_uniforms(asphalt)
	night.shader = preload("res://shaders/sky.gdshader")
	night.set_shader_parameter("sky", preload("res://art/skyline.png"))
	fog_material.shader = preload("res://shaders/light.gdshader")
	wave.shader = preload("res://shaders/waves.gdshader")
	wave.set_shader_parameter("foam", FOAM_TEXTURE)
	large_wave.shader = wave.shader
	large_wave.set_shader_parameter("foam", FOAM_TEXTURE)
	cam.near = 0.14
	cam.far = 550.0
	cam.name = "Driver"
	add_child(cam)
	cam.current = true
	cam.fov = 54.0
	background = _quad(cam, Vector3(0, 0, -398), Vector2(721.1, 405.62), night)
	for idx in range(BLOCK_COUNT):
		_build_block(idx)
	_build_cars()
	_build_facades()
	_build_props()
	wave_impact = _quad(self, Vector3.ZERO, Vector2(16.0, 9.0), large_wave)
	wave_impact.visible = false


func _quad(parent: Node3D, center: Vector3, dimensions: Vector2, mat: Material) -> MeshInstance3D:
	var plane_node := QuadMesh.new()
	plane_node.size = dimensions
	var part := MeshInstance3D.new()
	part.mesh = plane_node
	part.material_override = mat
	part.position = center
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _v(x: float, h: float, z: float) -> Vector3:
	return Road.world(z, x, h)


func _face(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	type: float,
	detail: float = 0.,
	tex := Rect2(0, 0, 1, 1)
) -> void:
	var n := _p.size()
	_p.append_array(PackedVector3Array([a, b, c, d]))
	_u.append_array(
		PackedVector2Array(
			[
				tex.position,
				Vector2(tex.end.x, tex.position.y),
				tex.end,
				Vector2(tex.position.x, tex.end.y)
			]
		)
	)
	for j in 4:
		_id.append(Vector2(type, detail))
	_i.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))


func _slab(
	x: float, x2: float, y: float, y2: float, z: float, z2: float, type: float, detail: float
) -> void:
	_face(
		_v(x, y, z2),
		_v(x2, y2, z2),
		_v(x2, y2, z),
		_v(x, y, z),
		type,
		detail,
		Rect2(z * .27, 0, (z2 - z) * .27, .55)
	)


func _facade(
	x: float,
	a: float,
	b: float,
	base_point: float,
	height: float,
	type: float,
	detail: float,
	tex: Rect2
) -> void:
	_face(
		_v(x, height, b),
		_v(x, height, a),
		_v(x, base_point, a),
		_v(x, base_point, b),
		type,
		detail,
		tex
	)


func _assemble(block: Node3D) -> MeshInstance3D:
	var lists := []
	lists.resize(Mesh.ARRAY_MAX)
	lists[Mesh.ARRAY_VERTEX] = _p
	lists[Mesh.ARRAY_TEX_UV] = _u
	lists[Mesh.ARRAY_TEX_UV2] = _id
	lists[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
	_p = PackedVector3Array()
	_u = PackedVector2Array()
	_id = PackedVector2Array()
	_i = PackedInt32Array()
	var part := MeshInstance3D.new()
	part.mesh = m
	part.material_override = asphalt
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.add_child(part)
	return part


func _lamp_post(center: Vector3) -> void:
	var levels := [0., .21, .33, .84, .95, 4.18, 4.29, 4.37, 4.50, 4.82, 4.91, 4.98]
	var radii := [.23, .23, .127, .117, .071, .048, .18, .093, .19, .225, .115, .032]
	for f in range(levels.size() - 1):
		for j in 8:
			var a := Vector3(cos(j * PI / 4), 0, sin(j * PI / 4))
			var b := Vector3(cos((j + 1) * PI / 4), 0, sin((j + 1) * PI / 4))
			var base_point: Vector3 = center + Vector3.UP * levels[f]
			var height: Vector3 = center + Vector3.UP * levels[f + 1]
			_face(
				height + a * radii[f + 1],
				height + b * radii[f + 1],
				base_point + b * radii[f],
				base_point + a * radii[f],
				5. if f in [7, 8] else 4.
			)


func _build_block(idx: int) -> void:
	var block := Node3D.new()
	block.name = "Block%02d" % idx
	add_child(block)
	blocks.append(block)
	var base := idx * Road.BLOCK_LENGTH
	for j in range(16):
		var s := base + j * 4.
		_slab(-6.64, 7.54, 0., 0., s, s + 4., 0., 0.)
		_slab(Road.SEAWALL, Road.SEAWALL, -.1, .96, s, s + 4., 1., 0.)
		_slab(-6.52, -6.52, .91, 1., s, s + 4., 1., .36)
		_slab(-7.18, -6.5, 1., 1., s, s + 4., 1., 1.)
		_slab(Road.CURB, Road.CURB, 0., .17, s, s + 4., 3., 1.)
		_slab(Road.CURB, 12., .17, .17, s, s + 4., 3., 0.)
	for j in 2:
		var s := base + j * Road.LAMP_SPACING
		var pos := _v(Road.LAMP_X, .17, s + Road.LAMP_OFFSET)
		_lamp_post(pos)
		var halo := _quad(block, pos + Vector3(0, 4.59, .24), Vector2(4.6, 4.6), fog_material)
		halo.set_meta("s", s + Road.LAMP_OFFSET)
		var elevation := 14. + fmod(idx * 41. + j * 19., 14.)
		_facade(20., s, s + 32., -.1, elevation, 6., .6, Rect2(0, 0, 13, elevation * .34))
		var water := _quad(block, _v(-9.11, 3.27, s + 15.), Vector2(6.6, 5.3), wave)
		water.rotation.y = .05
	_assemble(block)
	life.populate(block, idx, BUS_STOP_SHORT, BUS_STOP_FULL)
	var uv_x := [0., .217, .405, .597, .801, 1.]
	for j in 10:
		var home_node := (j * 3 + idx * 4 + int(j / 3.)) % 5
		# Only two buildings along the route display the flag.
		if home_node == 3 and not ((idx == 0 and j == 2) or (idx == 9 and j == 5)):
			home_node = 2 if j % 2 == 0 else 4
		var a := base + j * 6.4
		var b := a + 6.4
		var h := 12.5 + fmod(idx * 3.3 + float(home_node) * 2.34, 2.8)
		var x := 10.7 + fmod(j * .231 + idx, .59)
		var r := Rect2(uv_x[home_node], 0, uv_x[home_node + 1] - uv_x[home_node], 1)
		var f := x - .365
		# Recesses, projecting stonework and balconies.
		_facade(x, a, b, .17, h, 2., 0., r)
		_face(_v(x, h, a), _v(x + 1.1, h, a), _v(x + 1.1, .17, a), _v(x, .17, a), 3., .0)
		for floor_y in [.365, .675]:
			var elevation_y: float = h * floor_y + .17
			_slab(f, x, elevation_y, elevation_y, a + .04, b - .04, 3., 0.)
			_facade(
				f, a + .04, b - .04, elevation_y, elevation_y + .092, 3., 0., Rect2(0, 0, 1, .08)
			)
		for col in range(3):
			var z := a + col * 6.4 / 3.
			var width := .385
			var hcol := .17 + h * .226
			var sep := .006 if col == 0 else .0
			_facade(
				x - .26,
				z,
				z + width,
				.17,
				hcol,
				2.,
				0.,
				Rect2(r.end.x - (col / 3. + .061) * r.size.x - sep, .77, r.size.x * .061, .23)
			)
			_face(
				_v(x - .26, hcol, z),
				_v(x + .1, hcol, z),
				_v(x + .1, .17, z),
				_v(x - .26, .17, z),
				3.,
				.13
			)
	_assemble(block)


# Cars: a red Chevrolet with its original rear texture and full-size Ladas.


func _box(st: SurfaceTool, center: Vector3, half_extents: Vector3, taper := 1.0) -> void:
	# Narrow the top face to suggest a rounded roof.
	var c := center
	var a := half_extents
	var t := Vector3(a.x * taper, a.y, a.z)
	var vertices := [
		c + Vector3(-a.x, -a.y, -a.z),
		c + Vector3(a.x, -a.y, -a.z),
		c + Vector3(a.x, -a.y, a.z),
		c + Vector3(-a.x, -a.y, a.z),
		c + Vector3(-t.x, t.y, -t.z),
		c + Vector3(t.x, t.y, -t.z),
		c + Vector3(t.x, t.y, t.z),
		c + Vector3(-t.x, t.y, t.z)
	]
	var faces := [
		[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [3, 0, 4, 7]
	]
	for q in faces:
		var n: Vector3 = (
			(vertices[q[1]] - vertices[q[0]]).cross(vertices[q[2]] - vertices[q[0]]).normalized()
		)
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.add_vertex(vertices[q[k]])


func _car_body(
	color: Color, length: float, width: float, height: float, roof: Vector2
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_height := 0.82 if height > 1.5 else 0.78
	_box(
		st,
		Vector3(0, (0.28 + half_height) * 0.5, 0),
		Vector3(width * 0.5, (half_height - 0.28) * 0.5, length * 0.5),
		0.97
	)
	_box(
		st,
		Vector3(0, (half_height + height) * 0.5, roof.x),
		Vector3(width * 0.42, (height - half_height) * 0.5, roof.y),
		0.86
	)
	var body := MeshInstance3D.new()
	body.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = CAR_BODY_SHADER
	mat.set_shader_parameter("color", color)
	body.material_override = mat
	return body


func _build_car(model: String) -> Dictionary:
	var node := Node3D.new()
	node.name = model.capitalize()
	add_child(node)
	var chevy := model == "chevrolet"
	var length := 4.97 if chevy else 4.1
	var width := 1.9 if chevy else 1.62
	var body := _car_body(
		Color(0.30, 0.05, 0.05) if chevy else Color(0.55, 0.62, 0.66),
		length,
		width,
		1.50 if chevy else 1.42,
		Vector2(0.25, 1.05) if chevy else Vector2(0.1, 0.95)
	)
	node.add_child(body)
	var wheel_material := ShaderMaterial.new()
	wheel_material.shader = CAR_BODY_SHADER
	wheel_material.set_shader_parameter("color", Color(0.03, 0.03, 0.035))
	for i in 4:
		var r := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.35 if chevy else 0.31
		cylinder.bottom_radius = cylinder.top_radius
		cylinder.height = 0.22
		cylinder.radial_segments = 14
		r.mesh = cylinder
		r.material_override = wheel_material
		r.rotation.z = PI * 0.5
		r.position = Vector3(
			(width * 0.5 - 0.1) * (-1 if i % 2 == 0 else 1),
			cylinder.top_radius,
			(length * 0.5 - 0.95) * (1 if i < 2 else -1)
		)
		node.add_child(r)
	var rear: MeshInstance3D = null
	var rear_material := ShaderMaterial.new()
	if chevy:
		# Use the original illustration on the back of the 3D car.
		rear_material.shader = preload("res://shaders/car_rear.gdshader")
		rear_material.set_shader_parameter("car_texture", preload("res://art/car_rear.png"))
		rear = _quad(
			node, Vector3(0, 0.775, length * 0.5 + 0.02), Vector2(2.3, 1.55), rear_material
		)
	var tail_lights := ShaderMaterial.new()
	tail_lights.shader = fog_material.shader
	tail_lights.set_shader_parameter("hue", Vector3(1., .068, .025))
	for side in [-1, 1]:
		_quad(
			node,
			Vector3(side * (0.76 if chevy else 0.62), 0.70 if chevy else 0.72, length * 0.5 + 0.12),
			Vector2(2.1, 2.1),
			tail_lights
		)
	node.visible = false
	return {
		"node": node,
		"body": body,
		"rear": rear_material,
		"tail_lights": tail_lights,
		"model": model,
		"length": length
	}


func _build_cars() -> void:
	# Two Chevrolets: Dad's car and its occasional parked twin.
	car_meshes.append(_build_car("chevrolet"))
	car_meshes.append(_build_car("chevrolet"))
	for i in 3:
		car_meshes.append(_build_car("lada"))


func _storefront(
	node: Node3D, mat: ShaderMaterial, region: Rect2, width: float, height: float
) -> void:
	mat.shader = preload("res://shaders/storefront.gdshader")
	mat.set_shader_parameter("storefronts", STOREFRONTS)
	mat.set_shader_parameter(
		"region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y)
	)
	var plane_node := _quad(node, Vector3(0, height * 0.5 + 0.17, 0), Vector2(width, height), mat)
	plane_node.rotation.y = -PI * 0.5
	node.visible = false
	add_child(node)


func _build_facades() -> void:
	# Use three different storefronts from storefronts.png so the cinema appears only once.
	_storefront(cinema, cinema_material, Rect2(0.497, 0.0, 0.265, 1.0), 9.6, 11.5)
	_storefront(corner, corner_material, Rect2(0.0, 0.0, 0.268, 1.0), 9.2, 11.5)
	_storefront(home, home_material, Rect2(0.762, 0.0, 0.238, 1.0), 8.6, 11.5)
	home_light.shader = fog_material.shader
	home_light.set_shader_parameter("hue", Vector3(1.0, 0.62, 0.25))
	_quad(home, Vector3(0.6, 3.6, 0), Vector2(5.5, 5.5), home_light)
	corner_light.shader = fog_material.shader
	corner_light.set_shader_parameter("hue", Vector3(1.0, 0.55, 0.2))
	_quad(corner, Vector3(0.6, 3.9, 0), Vector2(5.5, 5.5), corner_light)


func _part(
	parent: Node3D, geometry: Mesh, color: Color, pos: Vector3, turn := Vector3.ZERO
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = geometry
	var mat := ShaderMaterial.new()
	mat.shader = CAR_BODY_SHADER
	mat.set_shader_parameter("color", color)
	part.material_override = mat
	part.position = pos
	part.rotation = turn
	parent.add_child(part)
	return part


func _box_mesh(t: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = t
	return b


func _build_props() -> void:
	# Roadwork island with traffic cones and a warning beacon.
	add_child(island)
	island.visible = false
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.17
	cone.height = 0.62
	cone.radial_segments = 10
	for i in 14:
		cones.append(_part(island, cone, Color(0.85, 0.32, 0.05), Vector3.ZERO))
	beacon.shader = fog_material.shader
	beacon.set_shader_parameter("hue", Vector3(1.0, 0.55, 0.05))
	_quad(island, Vector3(0, 1.1, 0), Vector2(1.6, 1.6), beacon)
	# Bus stop on the arcade side of the road.
	add_child(bus_stop)
	var gray := Color(0.32, 0.34, 0.36)
	for dz in [-1.6, 1.6]:
		_part(bus_stop, _box_mesh(Vector3(0.08, 2.3, 0.08)), gray, Vector3(0.0, 1.15 + 0.17, dz))
	_part(bus_stop, _box_mesh(Vector3(1.5, 0.08, 3.8)), gray, Vector3(0.45, 2.35 + 0.17, 0))
	_part(bus_stop, _box_mesh(Vector3(0.4, 0.06, 2.6)), Color(0.4, 0.3, 0.2), Vector3(0.6, 0.62, 0))
	_part(
		bus_stop,
		_box_mesh(Vector3(0.05, 0.5, 0.5)),
		Color(0.75, 0.72, 0.6),
		Vector3(-0.02, 2.0, 1.95)
	)
	# Bicycle leaning against an arcade column.
	add_child(bicycle)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.30
	rim.outer_radius = 0.34
	rim.rings = 18
	rim.ring_segments = 6
	for dz in [-0.52, 0.52]:
		_part(
			bicycle,
			rim,
			Color(0.08, 0.08, 0.09),
			Vector3(0, 0.34 + 0.17, dz),
			Vector3(0, 0, PI * 0.5)
		)
	_part(
		bicycle,
		_box_mesh(Vector3(0.04, 0.04, 1.0)),
		Color(0.45, 0.06, 0.05),
		Vector3(0, 0.72, 0),
		Vector3(0.25, 0, 0)
	)
	_part(
		bicycle,
		_box_mesh(Vector3(0.04, 0.55, 0.04)),
		Color(0.45, 0.06, 0.05),
		Vector3(0, 0.62, -0.18),
		Vector3(0.3, 0, 0)
	)
	_part(
		bicycle, _box_mesh(Vector3(0.5, 0.03, 0.03)), Color(0.6, 0.6, 0.6), Vector3(0, 0.98, 0.42)
	)
	bicycle.rotation.z = 0.12


func _place(node: Node3D, s: float, x: float, h := 0.0, heading := NAN) -> void:
	node.position = Road.world(s, x, h)
	node.rotation.y = -(Road.heading(s) if is_nan(heading) else heading)


## Render the journey. The pose includes the interpolated car and head transforms.
func render_frame(journey, p: Dictionary) -> void:
	var s: float = p.s
	var heading: float = p.heading
	var t: float = p.t
	var look: Vector2 = p.view
	var zoom: float = p.zoom
	var a = journey.car.settings
	var fwd := Vector2(sin(heading), cos(heading))
	var right_axis := Vector2(cos(heading), -sin(heading))
	# Camera = car × driver's eye × head. Only the car moves the headlights.
	var driver_eye: Vector3 = a.driver_eye
	var base: Vector2 = Vector2(p.world_x, s) + right_axis * driver_eye.x + fwd * driver_eye.z
	var head: Vector2 = p.head
	cam.position = Vector3(base.x, driver_eye.y + p.bounce * 0.6 - head.y * 0.004, -base.y)
	cam.rotation = Vector3(-0.030 + p.pitch - look.y * 0.073, -heading - look.x * 0.166, p.roll)
	cam.fov = rad_to_deg(2. * atan(tan(deg_to_rad(27.)) / zoom))
	# Compensate for camera yaw, pitch and roll to keep the sky distant.
	background.scale = Vector3.ONE / zoom
	background.rotation.z = -p.roll
	night.set_shader_parameter("turn", look.x * .166 + heading - .073)
	night.set_shader_parameter("pitch_offset", look.y * .073 - p.pitch)
	night.set_shader_parameter("zoom", zoom)
	night.set_shader_parameter("clock", t)
	night.set_shader_parameter("moon", journey.moon)
	night.set_shader_parameter("era", journey.era)
	night.set_shader_parameter("progress_s", s)
	night.set_shader_parameter("lightning_level", p.get("flashes", 1.0))
	for idx in blocks.size():
		blocks[idx].visible = idx * 64. + 66. > s and idx * 64. < s + 286.
	# Project the headlights from the front of the car along its heading.
	var nose_angle: Vector2 = Vector2(p.world_x, s) + fwd * (a.length * 0.5)
	asphalt.set_shader_parameter("headlight_position", nose_angle)
	asphalt.set_shader_parameter("headlight_direction", fwd)
	asphalt.set_shader_parameter("km", s)
	asphalt.set_shader_parameter("era", journey.era)
	asphalt.set_shader_parameter("streetlights", journey.power)
	asphalt.set_shader_parameter("blackout", journey.blackout)
	asphalt.set_shader_parameter("high_beam_intensity", journey.high_beams)
	asphalt.set_shader_parameter("clock", t)
	fog_material.set_shader_parameter("brightness", journey.power)
	fog_material.set_shader_parameter("blackout", journey.blackout)
	wave.set_shader_parameter("clock", t)
	_update_cars(journey, p)
	_update_puddles(journey, s)
	_update_landmarks(journey, t)
	life.update(journey, t, clampf(t - _last_t, 0.0, 0.1), cam.position, _light.bind(journey))
	_last_t = t
	# The large wave breaks against the seawall in view of the driver.
	wave_impact.visible = (
		journey.wave.t > -2.5 and journey.wave.t < 2.4 and absf(journey.wave.s - s) < 120.0
	)
	if wave_impact.visible:
		wave_impact.position = Road.world(journey.wave.s, -8.4, 4.2)
		wave_impact.rotation.y = -Road.heading(journey.wave.s) + PI * 0.5 - 0.35
		large_wave.set_shader_parameter("clock", 0.0)
		large_wave.set_shader_parameter(
			"fixed_phase", clampf((journey.wave.t + 2.5) / 4.9, 0.0, 1.0)
		)
		large_wave.set_shader_parameter("strength", 0.6 + 0.6 * journey.wave.strength)


func _update_cars(journey, p: Dictionary) -> void:
	var entries := []
	if journey.red_car.active:
		entries.append([journey.red_car, p.red_car_s, p.red_car_x, p.red_car_heading])
	for o in journey.others:
		if o.active:
			entries.append([o, o.s, o.x, o.heading()])
	var chevys := car_meshes.filter(func(a: Dictionary) -> bool: return a.model == "chevrolet")
	var available := car_meshes.filter(func(a: Dictionary) -> bool: return a.model != "chevrolet")
	for car_mesh in car_meshes:
		car_mesh.node.visible = false
	var red_car_position := Vector2(-999, -999)
	var red_car_light := 0.0
	for item in entries:
		var c = item[0]
		var car_mesh: Dictionary
		if c.model == "chevrolet" and chevys.size() > 0:
			car_mesh = chevys.pop_front()
		elif c.model != "chevrolet" and available.size() > 0:
			car_mesh = available.pop_front()
		else:
			continue
		var s: float = item[1]
		var x: float = item[2]
		if absf(s - p.s) > 300.0:
			continue
		car_mesh.node.visible = true
		car_mesh.node.position = Road.world(s, x, 0.0)
		car_mesh.node.rotation.y = -item[3]
		var light_level: float = c.tail_light()
		car_mesh.tail_lights.set_shader_parameter("brightness", 0.25 + light_level * 1.1)
		if car_mesh.rear:
			car_mesh.rear.set_shader_parameter("visibility", 1.0)
			car_mesh.rear.set_shader_parameter("light_level", journey.high_beams)
			car_mesh.rear.set_shader_parameter("brake_pressure", light_level)
		if c == journey.red_car:
			red_car_position = Vector2(Road.center(s) + x, s)
			red_car_light = light_level
		for child_node in car_mesh.node.get_children():
			if (
				child_node is MeshInstance3D
				and child_node.material_override is ShaderMaterial
				and child_node.material_override.shader == CAR_BODY_SHADER
			):
				_light(child_node.material_override, journey)
	asphalt.set_shader_parameter("car_visible", 1.0 if red_car_position.y > -900.0 else 0.0)
	asphalt.set_shader_parameter("car", red_car_position)
	asphalt.set_shader_parameter("brake_pressure", red_car_light)


func _light(mat: ShaderMaterial, journey) -> void:
	mat.set_shader_parameter("streetlights", journey.power)
	mat.set_shader_parameter("high_beam_intensity", journey.high_beams)
	mat.set_shader_parameter(
		"headlight_position", asphalt.get_shader_parameter("headlight_position")
	)
	mat.set_shader_parameter(
		"headlight_direction", asphalt.get_shader_parameter("headlight_direction")
	)
	mat.set_shader_parameter("blackout", journey.blackout)


func _update_puddles(journey, s: float) -> void:
	# Nearby potholes and puddles use the same (s, x) coordinates as collisions.
	var zones := []
	for b in journey.potholes:
		zones.append(Vector4(b.s, b.x, b.rs, -b.rx))
	var nearby: Array = journey.puddles.duplicate()
	nearby.sort_custom(func(a, b): return absf(a.s - s) < absf(b.s - s))
	for puddle in nearby:
		if zones.size() >= MAX_PUDDLES:
			break
		zones.append(Vector4(puddle.s, puddle.x, puddle.rs, puddle.rx))
	var entries := PackedVector4Array()
	for z in zones:
		entries.append(z)
	while entries.size() < MAX_PUDDLES:
		entries.append(Vector4(-9999, 0, 1, 1))
	asphalt.set_shader_parameter("zones", entries)


func _update_landmarks(journey, t: float) -> void:
	cinema.visible = journey.cinema.s > 0.0 and absf(journey.cinema.s - journey.car.s) < 300.0
	if cinema.visible:
		_place(cinema, journey.cinema.s, 10.0)
		var flicker: float = (
			journey.cinema.flicker * (0.5 + 0.5 * signf(sin(t * 7.3) + sin(t * 2.1) * 0.8))
		)
		cinema_material.set_shader_parameter(
			"light_level",
			clampf(
				journey.cinema.light_level * (1.0 - journey.cinema.flicker * 0.5) + flicker * 0.6,
				0.0,
				1.0
			)
		)
		cinema_material.set_shader_parameter("era", journey.era)
	_light_facade(cinema_material, journey)
	var e: float = journey.landmarks.get("corner", -1.0)
	corner.visible = e > 0.0
	bicycle.visible = e > 0.0
	if corner.visible:
		_place(corner, e, 10.0)
		_place(bicycle, e + 4.0, 9.85)
		corner_material.set_shader_parameter("light_level", journey.corner_light)
		corner_light.set_shader_parameter("brightness", journey.corner_light)
		_light_facade(corner_material, journey)
	var k: float = journey.landmarks.get("home", -1.0)
	home.visible = k > 0.0
	if home.visible:
		_place(home, k, 10.0)
		home_material.set_shader_parameter("light_level", journey.home_light)
		home_light.set_shader_parameter("brightness", journey.home_light * 1.4)
		_light_facade(home_material, journey)
	# The bus stop is a fixed landmark.
	var sp := BUS_STOP_FULL if not journey.short_trip else BUS_STOP_SHORT
	bus_stop.visible = absf(sp - journey.car.s) < 260.0
	_place(bus_stop, sp, 8.55)
	for child_node in bus_stop.get_children():
		_light(child_node.material_override, journey)
	for child_node in bicycle.get_children():
		_light(child_node.material_override, journey)
	island.visible = journey.islands.size() > 0
	if island.visible:
		var i: Dictionary = journey.islands[0]
		_place(island, i.s - i.length * 0.5 - 1.0, i.x)
		for n in cones.size():
			var sc: float = i.s - i.length * 0.5 + n * i.length / (cones.size() - 1)
			cones[n].position = Road.world(sc, i.x, 0.31) - island.position
			cones[n].position = cones[n].position.rotated(Vector3.UP, -island.rotation.y)
			_light(cones[n].material_override, journey)
		beacon.set_shader_parameter("brightness", float(fmod(t * 1.4, 1.0) < 0.5))


func _light_facade(mat: ShaderMaterial, journey) -> void:
	mat.set_shader_parameter("streetlights", journey.power)
	mat.set_shader_parameter("high_beam_intensity", journey.high_beams)
	mat.set_shader_parameter(
		"headlight_position", asphalt.get_shader_parameter("headlight_position")
	)
	mat.set_shader_parameter(
		"headlight_direction", asphalt.get_shader_parameter("headlight_direction")
	)
