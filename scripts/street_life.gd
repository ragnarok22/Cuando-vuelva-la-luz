extends RefCounted
## People and animals along the Malecón. They are scenery only: the
## simulation never sees them, so they cannot block traffic or change a
## route. Each block places its figures from a fixed seed, so every lap
## and every retry shows the same street, and the player can learn it.
##
## Every figure faces local −X: on the seawall that is the sea, on the
## arcade sidewalk it is the road. Heads turn toward the car as it passes,
## but on the seawall only by a glance that never shows a face.
## Between journey.watchers.x and .y the people on the seawall have turned
## around to face the road and stare at the car (an anomaly).

const Road := preload("res://scripts/road.gd")
const CAR_BODY_SHADER := preload("res://shaders/car_body.gdshader")
const LIGHT_SHADER := preload("res://shaders/light.gdshader")
## Top of the seawall coping and the sidewalk, from waterfront.gd.
const WALL_TOP := 1.0
const SIDEWALK := 0.17
## Muted colours: at night people read as silhouettes, a white guayabera
## is the brightest thing they wear.
const SHIRTS := [
	Color(0.44, 0.43, 0.4),
	Color(0.06, 0.08, 0.12),
	Color(0.14, 0.15, 0.16),
	Color(0.2, 0.07, 0.06),
	Color(0.27, 0.25, 0.2),
]
const TROUSERS := [Color(0.04, 0.045, 0.06), Color(0.11, 0.11, 0.12), Color(0.09, 0.075, 0.06)]
const SKIN := [Color(0.2, 0.13, 0.09), Color(0.13, 0.085, 0.06), Color(0.26, 0.18, 0.13)]
const HAIR := Color(0.025, 0.022, 0.02)
## Seconds for heads to turn halfway toward their target.
const HEAD_HALF_LIFE := 0.35

var figures: Array[Dictionary] = []
var _materials := {}
var _lights: Array[ShaderMaterial] = []
var _torso := CylinderMesh.new()
var _head := SphereMesh.new()
var _limb := BoxMesh.new()
var _arm := BoxMesh.new()
var _thigh := BoxMesh.new()


func _init() -> void:
	# Shoulders wider than the waist, flattened front to back.
	_torso.top_radius = 0.23
	_torso.bottom_radius = 0.17
	_torso.height = 0.64
	_torso.radial_segments = 10
	_torso.rings = 1
	_head.radius = 0.115
	_head.height = 0.25
	_head.radial_segments = 10
	_head.rings = 6
	_limb.size = Vector3(0.14, 0.86, 0.15)
	_arm.size = Vector3(0.1, 0.62, 0.1)
	_thigh.size = Vector3(0.46, 0.15, 0.15)


## Build the figures of one block as children of its node, so they are
## culled with the block. Positions are in world space.
func populate(block: Node3D, idx: int, short_trip_stop: float, full_trip_stop: float) -> void:
	# Positions come from one generator and looks from another, so
	# seawall_spots() can repeat the layout without building anything.
	var layout := _layout(idx)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729 * idx + 61
	var base := idx * Road.BLOCK_LENGTH
	# Seawall: people sitting with their backs to the road, couples, anglers.
	for spot in _seawall(layout, base):
		if spot.y < 0.45:
			_sitter(block, rng, spot.x, -6.78)
		elif spot.y < 0.68:
			_sitter(block, rng, spot.x - 0.32, -6.78, 0.16)
			_sitter(block, rng, spot.x + 0.32, -6.8, -0.16)
		else:
			_angler(block, rng, spot.x)
	# Sidewalk: someone smoking by a column, now and then a sleeping dog.
	var s := base + layout.randf_range(6.0, 56.0)
	if layout.randf() < 0.55 and _clear_of_props(s, short_trip_stop, full_trip_stop):
		_smoker(block, rng, s)
	s = base + layout.randf_range(4.0, 58.0)
	if layout.randf() < 0.3 and _clear_of_props(s, short_trip_stop, full_trip_stop):
		_dog(block, rng, s)
	# Neighbours who come out to the doorway when the power goes.
	s = base + layout.randf_range(10.0, 50.0)
	if _clear_of_props(s, short_trip_stop, full_trip_stop):
		_neighbours(block, rng, s)


## Where the groups on the seawall sit between two distances, for the
## simulation: the "watchers" anomaly turns them toward the road.
static func seawall_spots(from_s: float, to_s: float) -> Array[float]:
	var spots: Array[float] = []
	var first := maxi(0, floori(from_s / Road.BLOCK_LENGTH))
	var last := floori(to_s / Road.BLOCK_LENGTH)
	for idx in range(first, last + 1):
		for spot in _seawall(_layout(idx), idx * Road.BLOCK_LENGTH):
			if spot.x > from_s and spot.x < to_s:
				spots.append(spot.x)
	return spots


static func _layout(idx: int) -> RandomNumberGenerator:
	var layout := RandomNumberGenerator.new()
	layout.seed = 7919 * idx + 2037
	return layout


## (s, kind roll) of each group on one block's seawall.
static func _seawall(layout: RandomNumberGenerator, base: float) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	var s := base + layout.randf_range(2.0, 9.0)
	while s < base + Road.BLOCK_LENGTH - 4.0:
		spots.append(Vector2(s, layout.randf()))
		s += layout.randf_range(11.0, 24.0)
	return spots


func _clear_of_props(s: float, short_trip_stop: float, full_trip_stop: float) -> bool:
	var lamp := fposmod(s - Road.LAMP_OFFSET, Road.LAMP_SPACING)
	if lamp < 2.5 or lamp > Road.LAMP_SPACING - 2.5:
		return false
	return absf(s - short_trip_stop) > 4.0 and absf(s - full_trip_stop) > 4.0


func _root(block: Node3D, s: float, x: float, h: float, kind: String, rng) -> Dictionary:
	var node := Node3D.new()
	node.position = Road.world(s, x, h)
	node.rotation.y = -Road.heading(s)
	block.add_child(node)
	var figure := {
		"node": node,
		"kind": kind,
		"s": s,
		"phase": rng.randf() * TAU,
		"yaw": 0.0,
		"rest": rng.randf_range(-0.25, 0.25),
		"heading": node.rotation.y,
	}
	figures.append(figure)
	return figure


func _sitter(block: Node3D, rng, s: float, x: float, lean := 0.0) -> void:
	var f := _root(block, s, x, WALL_TOP, "sitter", rng)
	var shirt := _mat(SHIRTS[rng.randi() % SHIRTS.size()])
	var trousers := _mat(TROUSERS[rng.randi() % TROUSERS.size()])
	var body := Node3D.new()
	f.node.add_child(body)
	body.rotation.z = -0.08
	body.rotation.x = lean
	f["body"] = body
	_mesh(body, _torso, shirt, Vector3(0, 0.36, 0), Vector3(0.62, 1.0, 1.0))
	for side in [-0.1, 0.1]:
		_mesh(f.node, _thigh, trousers, Vector3(-0.2, 0.06, side))
		_mesh(f.node, _limb, trousers, Vector3(-0.43, -0.34, side), Vector3(1, 0.7, 1))
		_mesh(body, _arm, shirt, Vector3(-0.08, 0.32, side * 2.5), Vector3(1, 0.85, 1))
	f["head"] = _head_node(body, rng, Vector3(0.0, 0.8, 0.0))


func _angler(block: Node3D, rng, s: float) -> void:
	var f := _root(block, s, -6.86, WALL_TOP, "angler", rng)
	var shirt := _mat(SHIRTS[rng.randi() % SHIRTS.size()])
	var trousers := _mat(TROUSERS[rng.randi() % TROUSERS.size()])
	var body := Node3D.new()
	f.node.add_child(body)
	f["body"] = body
	for side in [-0.1, 0.1]:
		_mesh(f.node, _limb, trousers, Vector3(0, 0.43, side))
	_mesh(body, _torso, shirt, Vector3(0, 1.2, 0), Vector3(0.62, 1.0, 1.0))
	_mesh(body, _arm, shirt, Vector3(-0.16, 1.2, 0.2), Vector3(1, 1, 1), Vector3(0, 0, -0.7))
	_mesh(body, _arm, shirt, Vector3(-0.16, 1.2, -0.2), Vector3(1, 1, 1), Vector3(0, 0, -0.6))
	f["head"] = _head_node(body, rng, Vector3(0, 1.65, 0))
	# The rod leans out over the sea; the line drops from its tip.
	var rod := Node3D.new()
	rod.position = Vector3(-0.42, 1.12, 0.02)
	body.add_child(rod)
	f["rod"] = rod
	var pole := CylinderMesh.new()
	pole.top_radius = 0.008
	pole.bottom_radius = 0.022
	pole.height = 3.8
	pole.radial_segments = 5
	var lift := deg_to_rad(38.0)
	var direction := Vector3(-cos(lift), sin(lift), 0)
	_mesh(
		rod,
		pole,
		_mat(Color(0.18, 0.15, 0.12)),
		direction * 1.9,
		Vector3.ONE,
		Vector3(0, 0, PI * 0.5 - lift)
	)
	var line := BoxMesh.new()
	line.size = Vector3(0.012, 3.6, 0.012)
	_mesh(rod, line, _mat(Color(0.42, 0.44, 0.46)), direction * 3.8 + Vector3(0, -1.8, 0))


func _smoker(block: Node3D, rng, s: float) -> void:
	var f := _root(block, s, 9.95, SIDEWALK, "smoker", rng)
	var shirt := _mat(SHIRTS[rng.randi() % SHIRTS.size()])
	var trousers := _mat(TROUSERS[rng.randi() % TROUSERS.size()])
	var body := Node3D.new()
	f.node.add_child(body)
	body.rotation.z = 0.06
	f["body"] = body
	for side in [-0.1, 0.1]:
		_mesh(f.node, _limb, trousers, Vector3(0, 0.43, side))
	_mesh(body, _torso, shirt, Vector3(0, 1.2, 0), Vector3(0.62, 1.0, 1.0))
	_mesh(body, _arm, shirt, Vector3(0, 1.18, 0.25))
	var arm := Node3D.new()
	arm.position = Vector3(0, 1.48, -0.25)
	body.add_child(arm)
	_mesh(arm, _arm, shirt, Vector3(0, -0.3, 0))
	f["arm"] = arm
	f["head"] = _head_node(body, rng, Vector3(0, 1.65, 0))
	var ember := ShaderMaterial.new()
	ember.shader = LIGHT_SHADER
	ember.set_shader_parameter("hue", Vector3(1.0, 0.32, 0.06))
	var glow := QuadMesh.new()
	glow.size = Vector2(0.34, 0.34)
	var spark := MeshInstance3D.new()
	spark.mesh = glow
	spark.material_override = ember
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.position = Vector3(-0.06, -0.55, 0)
	spark.rotation.y = PI * 0.5
	arm.add_child(spark)
	f["ember"] = ember


func _dog(block: Node3D, rng, s: float) -> void:
	var f := _root(block, s, 8.4, SIDEWALK, "dog", rng)
	f.node.rotation.y += rng.randf_range(-0.6, 0.6)
	f.heading = f.node.rotation.y
	var coat := _mat([Color(0.32, 0.24, 0.15), Color(0.12, 0.1, 0.09)][rng.randi() % 2])
	var torso := BoxMesh.new()
	torso.size = Vector3(0.32, 0.24, 0.66)
	_mesh(f.node, torso, coat, Vector3(0, 0.12, 0))
	var head := Node3D.new()
	head.position = Vector3(-0.08, 0.12, -0.36)
	f.node.add_child(head)
	var muzzle := BoxMesh.new()
	muzzle.size = Vector3(0.17, 0.15, 0.26)
	_mesh(head, muzzle, coat, Vector3(-0.02, 0.0, -0.1))
	f["head"] = head


func _neighbours(block: Node3D, rng, s: float) -> void:
	var f := _root(block, s, 9.6, SIDEWALK, "neighbours", rng)
	f.node.visible = false
	var chair := BoxMesh.new()
	chair.size = Vector3(0.42, 0.45, 0.42)
	var wood := _mat(Color(0.22, 0.15, 0.09))
	var heads := []
	# Darker than anyone under a streetlight: only the candle behind lights them.
	for side in [-0.45, 0.45]:
		var shirt := _mat(SHIRTS[rng.randi() % SHIRTS.size()].darkened(0.6))
		var trousers := _mat(TROUSERS[rng.randi() % TROUSERS.size()].darkened(0.5))
		_mesh(f.node, chair, wood, Vector3(0.05, 0.225, side))
		var body := Node3D.new()
		body.position = Vector3(0.05, 0.45, side)
		body.rotation.z = 0.12
		f.node.add_child(body)
		_mesh(body, _torso, shirt, Vector3(0, 0.36, 0), Vector3(0.62, 1.0, 1.0))
		for leg in [-0.1, 0.1]:
			_mesh(f.node, _thigh, trousers, Vector3(-0.17, 0.5, side + leg))
			_mesh(f.node, _limb, trousers, Vector3(-0.38, 0.22, side + leg), Vector3(1, 0.5, 1))
		heads.append(_head_node(body, rng, Vector3(0, 0.8, 0), 0.6))
	f["head"] = heads[0]
	f["second_head"] = heads[1]
	# A candle in the doorway behind them turns them into silhouettes.
	var candle := ShaderMaterial.new()
	candle.shader = LIGHT_SHADER
	candle.set_shader_parameter("hue", Vector3(1.0, 0.5, 0.16))
	var glow := QuadMesh.new()
	glow.size = Vector2(3.2, 3.2)
	var light := MeshInstance3D.new()
	light.mesh = glow
	light.material_override = candle
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.position = Vector3(0.75, 0.75, 0)
	light.rotation.y = PI * 0.5
	f.node.add_child(light)
	f["candle"] = candle
	_lights.append(candle)


func _head_node(parent: Node3D, rng, pos: Vector3, shade := 0.0) -> Node3D:
	var head := Node3D.new()
	head.position = pos
	parent.add_child(head)
	var skin: Color = SKIN[rng.randi() % SKIN.size()]
	_mesh(head, _head, _mat(skin.darkened(shade)), Vector3.ZERO, Vector3(1, 1.12, 0.92))
	# Dark hair over the back and crown: from the road you see the back
	# of their heads, unless they turn around.
	_mesh(head, _head, _mat(HAIR), Vector3(0.028, 0.022, 0), Vector3(1.02, 1.1, 0.97))
	return head


func _mat(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = CAR_BODY_SHADER
		mat.set_shader_parameter("color", color)
		_materials[key] = mat
	return _materials[key]


func _mesh(
	parent: Node3D,
	geometry: Mesh,
	mat: Material,
	pos: Vector3,
	size := Vector3.ONE,
	turn := Vector3.ZERO
) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = mat
	part.position = pos
	part.scale = size
	part.rotation = turn
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## Light the shared materials and animate the figures near the car.
## light_material copies the street lighting onto a material.
func update(journey, t: float, dt: float, eye: Vector3, light_material: Callable) -> void:
	for mat in _materials.values():
		light_material.call(mat)
	var dark: bool = journey.power < 0.5
	var flame := 0.8 + 0.12 * sin(t * 11.0) * sin(t * 6.3) + 0.08 * sin(t * 23.0)
	for candle in _lights:
		candle.set_shader_parameter("brightness", flame * 0.85)
	var follow := 1.0 - pow(0.5, dt / HEAD_HALF_LIFE)
	for f in figures:
		var node: Node3D = f.node
		if f.kind == "neighbours":
			node.visible = dark
		if not node.is_visible_in_tree():
			continue
		var phase: float = f.phase
		var rest: float = f.rest
		var on_wall: bool = f.kind == "sitter" or f.kind == "angler"
		var turned: bool = on_wall and f.s > journey.watchers.x and f.s < journey.watchers.y
		node.rotation.y = f.heading + (PI if turned else 0.0)
		if f.has("rod"):
			f.rod.visible = not turned
		# Turn toward the car while it is close, then look back at the sea.
		var head: Node3D = f.head
		var local := node.to_local(eye) - head.position
		var gap := local.length()
		var interest := 1.0 if turned else 1.0 - smoothstep(14.0, 30.0, gap)
		var target := rest + 0.18 * sin(t * 0.13 + phase)
		if interest > 0.0:
			# On the seawall nobody shows their face unless they have turned
			# around: a glance toward the engine, never toward the driver.
			var reach := 0.3 if on_wall and not turned else 1.35
			var toward := clampf(atan2(local.z, -local.x), -reach, reach)
			target = lerpf(target, toward, interest)
		f.yaw = lerpf(f.yaw, target, follow)
		head.rotation.y = f.yaw
		match f.kind:
			"sitter":
				f.body.rotation.y = 0.0 if turned else 0.05 * sin(t * 0.5 + phase)
			"angler":
				f.rod.rotation.z = 0.05 * sin(t * 1.3 + phase) + 0.02 * sin(t * 3.1 + phase)
			"smoker":
				# A drag every few seconds brightens the ember at his mouth.
				var cycle := fposmod(t + phase * 2.0, 9.0)
				var raised := smoothstep(0.0, 0.6, cycle) * (1.0 - smoothstep(2.6, 3.3, cycle))
				f.arm.rotation.z = -2.0 * raised
				var drag := smoothstep(1.0, 1.6, cycle) * (1.0 - smoothstep(2.0, 2.8, cycle))
				f.ember.set_shader_parameter("brightness", 0.35 + 0.9 * drag)
			"dog":
				head.rotation.x = 0.35 * interest
			"neighbours":
				f.second_head.rotation.y = lerpf(f.second_head.rotation.y, f.yaw * 0.8, follow)
