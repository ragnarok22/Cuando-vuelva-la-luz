extends SceneTree
## Split art/cockpit.png into layers so the steering wheel can turn independently
## of the dashboard. Leave the source intact and write these files to art/layers/:
##   dashboard.png    Fixed background with a transparent windshield.
##                    Fill the wheel, hands and painted needle from nearby
##                    pixels using a multiresolution pyramid.
##   rim.png          Ivory rim visible between the hands.
##   hub.png          Chrome hub and horizontal spokes.
##   left_hand.png    Left hand, wristwatch and forearm.
##   right_hand.png   Right hand and forearm.
##   child.png        Soft-edged cutout of the child in the mirror.
##   child_mask.png   Area revealed as the child moves.
## Print the fitted rim ellipse for scripts/cockpit.gd.
##
## Usage: godot --headless --path . --script res://tools/extract_layers.gd

const W := 1672
const H := 941

# Outlines in pixels of the source artwork.
const LEFT_HAND := [
	0,
	786,
	75,
	778,
	82,
	756,
	100,
	708,
	145,
	706,
	150,
	686,
	165,
	656,
	175,
	626,
	190,
	613,
	220,
	588,
	260,
	566,
	300,
	557,
	330,
	556,
	360,
	566,
	390,
	581,
	405,
	591,
	418,
	612,
	432,
	640,
	447,
	662,
	444,
	686,
	420,
	699,
	380,
	714,
	325,
	742,
	280,
	764,
	258,
	782,
	253,
	802,
	226,
	802,
	222,
	846,
	210,
	901,
	200,
	941,
	0,
	941
]
const RIGHT_HAND := [
	847,
	628,
	880,
	617,
	910,
	620,
	950,
	632,
	985,
	655,
	1015,
	673,
	1032,
	693,
	1039,
	726,
	1050,
	771,
	1062,
	811,
	1085,
	841,
	1125,
	873,
	1170,
	911,
	1205,
	941,
	945,
	941,
	935,
	901,
	925,
	871,
	905,
	846,
	875,
	823,
	840,
	794,
	815,
	766,
	804,
	741,
	807,
	713,
	819,
	701,
	840,
	693,
	849,
	671,
	845,
	646
]
const RIM := [
	368,
	604,
	450,
	577,
	500,
	567,
	600,
	564,
	700,
	579,
	785,
	609,
	842,
	639,
	878,
	680,
	864,
	733,
	826,
	712,
	776,
	674,
	700,
	639,
	600,
	626,
	500,
	634,
	450,
	644,
	373,
	676
]
const HUB := [
	228,
	852,
	470,
	846,
	512,
	836,
	560,
	831,
	620,
	829,
	690,
	833,
	742,
	841,
	978,
	851,
	978,
	941,
	228,
	941
]
const NEEDLE := [546, 706, 554, 706, 598, 815, 587, 815]
# Opaque cockpit areas: frame, dashboard and gap under the left hand.
const FRAME := [
	0,
	0,
	1672,
	0,
	1672,
	68,
	1392,
	55,
	1177,
	49,
	948,
	44,
	774,
	44,
	565,
	53,
	414,
	62,
	320,
	73,
	272,
	89,
	236,
	114,
	209,
	148,
	184,
	201,
	166,
	250,
	153,
	296,
	129,
	390,
	111,
	494,
	99,
	576,
	92,
	628,
	91,
	660,
	95,
	673,
	106,
	681,
	129,
	678,
	159,
	671,
	265,
	652,
	274,
	941,
	0,
	941
]
const DASHBOARD := [
	390,
	941,
	394,
	606,
	430,
	591,
	545,
	574,
	658,
	563,
	759,
	556,
	948,
	551,
	1145,
	548,
	1335,
	554,
	1474,
	565,
	1598,
	582,
	1672,
	593,
	1672,
	941
]
const MASK := [262, 653, 396, 605, 392, 941, 272, 941]
# Outline of the child's hair, face, neck and shoulders in the mirror.
const CHILD := [
	1010,
	262,
	1013,
	252,
	1022,
	240,
	1033,
	232,
	1055,
	225,
	1075,
	215,
	1083,
	208,
	1079,
	203,
	1075,
	193,
	1067,
	194,
	1060,
	189,
	1052,
	174,
	1047,
	161,
	1036,
	154,
	1030,
	139,
	1028,
	120,
	1033,
	103,
	1045,
	92,
	1056,
	82,
	1168,
	82,
	1196,
	98,
	1202,
	104,
	1198,
	111,
	1204,
	119,
	1203,
	134,
	1193,
	144,
	1192,
	162,
	1187,
	172,
	1181,
	181,
	1174,
	181,
	1172,
	190,
	1166,
	204,
	1173,
	213,
	1184,
	219,
	1200,
	223,
	1221,
	231,
	1234,
	241,
	1241,
	252,
	1246,
	262
]
## Crop bounds for the child layers in the original artwork.
const CHILD_ORIGIN := Vector2i(1000, 80)
const CHILD_SIZE := Vector2i(252, 186)

var img: Image


func _initialize() -> void:
	img = Image.load_from_file("res://art/cockpit.png")
	img.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/layers"))
	var left_side := _polygon(LEFT_HAND)
	var right_side := _polygon(RIGHT_HAND)
	var rim := _polygon(RIM)
	var hub := _polygon(HUB)
	var needle := _polygon(NEEDLE)
	# Isolate the red needle without affecting the gold numerals.
	for i in needle.size():
		if needle[i]:
			var c := img.get_pixel(i % W, i / W)
			if not (c.r > c.g * 2.0 and c.r > 0.25):
				needle[i] = 0
	needle = _dilate(needle, 1)
	# Select the warm, light ivory of the rim and exclude the dashboard and glass.
	for i in rim.size():
		if rim[i]:
			var c := img.get_pixel(i % W, i / W)
			if not (c.get_luminance() > 0.24 and c.r >= c.b * 0.98):
				rim[i] = 0
	rim = _close_mask(rim, 2)
	# Keep the ivory on the rim wherever it touches the hands.
	for i in left_side.size():
		if left_side[i] and rim[i]:
			left_side[i] = 0
	for i in right_side.size():
		if right_side[i] and rim[i]:
			right_side[i] = 0
	for i in hub.size():
		if hub[i] and (left_side[i] or right_side[i]):
			hub[i] = 0
	# Leave the turquoise dashboard visible between the fingers.
	for i in right_side.size():
		if right_side[i] or (left_side[i] and i % W > 300 and i / W < 700):
			var c := img.get_pixel(i % W, i / W)
			if c.b > c.r * 1.04 and c.g > c.r:
				right_side[i] = 0
				left_side[i] = 0
	# Near the rim and dashboard, move only the skin pixels with the hand.
	for i in left_side.size():
		var x := i % W
		var y := i / W
		var near_left := x > 330 and y < 720
		var near_right := y < 760 or x < 830
		if (left_side[i] and near_left) or (right_side[i] and near_right):
			var c := img.get_pixel(x, y)
			var skin := c.r > c.b * 1.12 and c.r >= c.g * 0.98
			if not skin:
				left_side[i] = 0
				right_side[i] = 0
	left_side = _erode(_dilate(left_side, 2), 2)
	right_side = _erode(_dilate(right_side, 2), 2)
	_save_layer(left_side, "left_hand", 1.2)
	_save_layer(right_side, "right_hand", 1.2)
	_save_layer(rim, "rim", 1.0)
	_save_layer(hub, "hub", 1.0)
	# Fill behind the moving parts and make the windshield transparent.
	var hole := PackedByteArray()
	hole.resize(W * H)
	for i in hole.size():
		hole[i] = 1 if (left_side[i] or right_side[i] or rim[i] or hub[i]) else 0
	hole = _dilate(hole, 7)
	# Keep the needle margin small to preserve the painted 30.
	for i in hole.size():
		if needle[i]:
			hole[i] = 1
	var opaque := _polygon(FRAME)
	var dashboard := _polygon(DASHBOARD)
	var under_hand := _polygon(MASK)
	# Use only cockpit colors for the fill, excluding the painted glass.
	var unknown := hole.duplicate()
	for i in unknown.size():
		if not (opaque[i] or dashboard[i] or under_hand[i]):
			unknown[i] = 1
	var background := _peel(hole, unknown)
	for i in opaque.size():
		var o := opaque[i] or dashboard[i] or under_hand[i]
		var c := background.get_pixel(i % W, i / W)
		c.a = 1.0 if o else 0.0
		background.set_pixel(i % W, i / W, c)
	# Restore the gold strokes of the 30 that crossed the painted needle.
	for y in range(712, 742):
		for x in range(543, 574):
			var o := img.get_pixel(x, y)
			if o.r > 0.3 and o.r < o.g * 1.75 and o.g > o.b * 1.3:
				var f := background.get_pixel(x, y)
				var k := clampf((o.get_luminance() - 0.18) * 4.0, 0.0, 1.0)
				background.set_pixel(x, y, f.lerp(o, k))
	background.save_png("res://art/layers/dashboard.png")
	_fit_ellipse(rim)
	_extract_child()
	print("Layers saved to art/layers/")
	quit()


func _polygon(entries: Array) -> PackedByteArray:
	var pts := PackedVector2Array()
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for j in range(0, entries.size(), 2):
		var p := Vector2(entries[j], entries[j + 1])
		pts.append(p)
		minimum = minimum.min(p)
		maximum = maximum.max(p)
	var m := PackedByteArray()
	m.resize(W * H)
	for y in range(maxi(0, int(minimum.y)), mini(H, int(maximum.y) + 1)):
		for x in range(maxi(0, int(minimum.x)), mini(W, int(maximum.x) + 1)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				m[y * W + x] = 1
	return m


func _dilate(m: PackedByteArray, r: int) -> PackedByteArray:
	var output := m.duplicate()
	for y in H:
		for x in W:
			if m[y * W + x]:
				continue
			var lean_in := false
			for dy in range(-r, r + 1):
				var yy := y + dy
				if yy < 0 or yy >= H:
					continue
				for dx in range(-r, r + 1):
					var xx := x + dx
					if xx >= 0 and xx < W and m[yy * W + xx]:
						lean_in = true
						break
				if lean_in:
					break
			if lean_in:
				output[y * W + x] = 1
	return output


func _erode(m: PackedByteArray, r: int) -> PackedByteArray:
	var inv := PackedByteArray()
	inv.resize(m.size())
	for i in m.size():
		inv[i] = 0 if m[i] else 1
	inv = _dilate(inv, r)
	for i in m.size():
		inv[i] = 0 if inv[i] else 1
	return inv


func _close_mask(m: PackedByteArray, r: int) -> PackedByteArray:
	return _erode(_dilate(m, r), r)


## Soften the RGBA layer edges by averaging the mask into alpha.
## Crop the child and the exposed area to their bounding rectangle.
func _extract_child() -> void:
	var m := _polygon(CHILD)
	var alpha := _smooth(m, 1)
	var hole := _smooth(_dilate(m, 6), 3)
	var layer := Image.create(CHILD_SIZE.x, CHILD_SIZE.y, false, Image.FORMAT_RGBA8)
	var zone := Image.create(CHILD_SIZE.x, CHILD_SIZE.y, false, Image.FORMAT_L8)
	for y in CHILD_SIZE.y:
		for x in CHILD_SIZE.x:
			var i := (y + CHILD_ORIGIN.y) * W + x + CHILD_ORIGIN.x
			# Extend the hair and shirt under the frame so the chrome stays in place
			# as the child leans or bounces.
			var row := clampi(y, 14, 173)
			var c := img.get_pixel(x + CHILD_ORIGIN.x, row + CHILD_ORIGIN.y)
			c.a = alpha[i]
			layer.set_pixel(x, y, c)
			zone.set_pixel(x, y, Color(hole[i], hole[i], hole[i]))
	layer.save_png("res://art/layers/child.png")
	zone.save_png("res://art/layers/child_mask.png")


## Convert a binary mask to values in [0, 1] with a separable box blur.
func _smooth(m: PackedByteArray, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(W * H)
	var output := PackedFloat32Array()
	output.resize(W * H)
	for y in H:
		for x in W:
			var s := 0.0
			for dx in range(-r, r + 1):
				s += m[y * W + clampi(x + dx, 0, W - 1)]
			tmp[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var s := 0.0
			for dy in range(-r, r + 1):
				s += tmp[clampi(y + dy, 0, H - 1) * W + x]
			output[y * W + x] = s / (2 * r + 1)
	return output


func _save_layer(m: PackedByteArray, layer_name: String, radius: float) -> void:
	var r := int(ceil(radius))
	var layer := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var total := PackedFloat32Array()
	total.resize(W * H)
	# Apply a separable blur to the mask.
	var tmp := PackedFloat32Array()
	tmp.resize(W * H)
	for y in H:
		for x in W:
			var s := 0.0
			for dx in range(-r, r + 1):
				var xx := clampi(x + dx, 0, W - 1)
				s += m[y * W + xx]
			tmp[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var s := 0.0
			for dy in range(-r, r + 1):
				var yy := clampi(y + dy, 0, H - 1)
				s += tmp[yy * W + x]
			total[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var a := total[y * W + x]
			if a <= 0.001:
				continue
			var c := img.get_pixel(x, y)
			c.a = clampf(a * 1.15, 0.0, 1.0) if m[y * W + x] else a * 0.85
			layer.set_pixel(x, y, c)
	layer.save_png("res://art/layers/" + layer_name + ".png")


## Fill one ring at a time. Average the known neighbors of each pixel to
## propagate colors inward without blending distant regions. Exclude the
## windshield glass from the samples. The pyramid fill remains in place
## where the rings cannot reach, such as holes surrounded by glass.
func _peel(hole: PackedByteArray, unknown: PackedByteArray) -> Image:
	var base := _fill(unknown)
	var col := PackedColorArray()
	col.resize(W * H)
	# 0 = known, 1 = missing, 2 = glass (neither sampled nor filled).
	var state := PackedByteArray()
	state.resize(W * H)
	for i in W * H:
		col[i] = img.get_pixel(i % W, i / W)
		if hole[i]:
			state[i] = 1
		elif unknown[i]:
			state[i] = 2
	var neighbors := [
		Vector3i(-1, 0, 10),
		Vector3i(1, 0, 10),
		Vector3i(0, -1, 10),
		Vector3i(0, 1, 10),
		Vector3i(-1, -1, 7),
		Vector3i(1, -1, 7),
		Vector3i(-1, 1, 7),
		Vector3i(1, 1, 7)
	]
	var front := PackedInt32Array()
	for i in W * H:
		if state[i] == 1 and _touches(state, i, 0):
			front.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	while front.size() > 0:
		var new_pixels := PackedColorArray()
		new_pixels.resize(front.size())
		for k in front.size():
			var i := front[k]
			var x := i % W
			var y := i / W
			var total := Color(0, 0, 0, 0)
			var weight := 0.0
			for d in neighbors:
				var xx: int = x + d.x
				var yy: int = y + d.y
				if xx < 0 or yy < 0 or xx >= W or yy >= H:
					continue
				var j := yy * W + xx
				if state[j] == 0:
					var c := col[j]
					total += Color(c.r, c.g, c.b, 0.0) * float(d.z)
					weight += d.z
			var g := rng.randf_range(-0.008, 0.008)
			new_pixels[k] = Color(
				total.r / weight + g, total.g / weight + g, total.b / weight + g, 1.0
			)
		for k in front.size():
			col[front[k]] = new_pixels[k]
			state[front[k]] = 0
		var next_layer := PackedInt32Array()
		var seen := {}
		for i in front:
			var x := i % W
			var y := i / W
			for d in neighbors:
				var xx: int = x + d.x
				var yy: int = y + d.y
				if xx < 0 or yy < 0 or xx >= W or yy >= H:
					continue
				var j := yy * W + xx
				if state[j] == 1 and not seen.has(j):
					seen[j] = true
					next_layer.append(j)
		front = next_layer
	for i in W * H:
		if state[i] == 1:
			col[i] = base.get_pixel(i % W, i / W)
	# Smooth streaks only inside the filled region.
	for missed in 3:
		var prior := col.duplicate()
		for i in W * H:
			if not hole[i]:
				continue
			var x := i % W
			var y := i / W
			var total := Color(0, 0, 0, 0)
			var n := 0.0
			for dy in range(-4, 5, 2):
				for dx in range(-4, 5, 2):
					var xx := x + dx
					var yy := y + dy
					if (
						xx < 0
						or yy < 0
						or xx >= W
						or yy >= H
						or unknown[yy * W + xx] and not hole[yy * W + xx]
					):
						continue
					total += prior[yy * W + xx]
					n += 1.0
			if n > 0.0:
				col[i] = total / n
	var random2 := RandomNumberGenerator.new()
	random2.seed = 58
	var output := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for i in W * H:
		var c := col[i]
		if hole[i]:
			var g := random2.randf_range(-0.012, 0.012)
			c = Color(c.r + g, c.g + g, c.b + g, 1.0)
		output.set_pixel(i % W, i / W, c)
	return output


func _touches(state: PackedByteArray, i: int, value: int) -> bool:
	var x := i % W
	var y := i / W
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var xx := x + dx
			var yy := y + dy
			if xx >= 0 and yy >= 0 and xx < W and yy < H and state[yy * W + xx] == value:
				return true
	return false


## Build a pyramid by averaging known pixels at each smaller resolution.
## Fill missing pixels from the next coarser level on the way back up.
func _fill(hole: PackedByteArray) -> Image:
	var levels := []
	var w := W
	var h := H
	var col := PackedColorArray()
	col.resize(W * H)
	var weight := PackedFloat32Array()
	weight.resize(W * H)
	for i in W * H:
		var c := img.get_pixel(i % W, i / W)
		var k := 0.0 if hole[i] else 1.0
		col[i] = Color(c.r * k, c.g * k, c.b * k, 1.0)
		weight[i] = k
	levels.append([w, h, col, weight])
	while w > 1 or h > 1:
		var nw := maxi(1, (w + 1) / 2)
		var nh := maxi(1, (h + 1) / 2)
		var nc := PackedColorArray()
		nc.resize(nw * nh)
		var np := PackedFloat32Array()
		np.resize(nw * nh)
		for y in nh:
			for x in nw:
				var sc := Color(0, 0, 0, 0)
				var sp := 0.0
				for dy in 2:
					for dx in 2:
						var xx := mini(x * 2 + dx, w - 1)
						var yy := mini(y * 2 + dy, h - 1)
						var c: Color = col[yy * w + xx]
						var p: float = weight[yy * w + xx]
						sc += Color(c.r, c.g, c.b, 0.0)
						sp += p
				np[y * nw + x] = sp
				nc[y * nw + x] = Color(sc.r, sc.g, sc.b, 1.0)
		w = nw
		h = nh
		col = nc
		weight = np
		levels.append([w, h, col, weight])
	# Normalize the coarsest level and fill progressively finer levels.
	var top: Array = levels[levels.size() - 1]
	var normal := PackedColorArray()
	normal.resize(top[0] * top[1])
	for i in normal.size():
		var p: float = top[3][i]
		var c: Color = top[2][i]
		normal[i] = Color(c.r / maxf(p, 1e-5), c.g / maxf(p, 1e-5), c.b / maxf(p, 1e-5), 1.0)
	for n in range(levels.size() - 2, -1, -1):
		var level: Array = levels[n]
		var nw: int = level[0]
		var nh: int = level[1]
		var gw: int = levels[n + 1][0]
		var gh: int = levels[n + 1][1]
		var next_layer := PackedColorArray()
		next_layer.resize(nw * nh)
		for y in nh:
			for x in nw:
				var i := y * nw + x
				var p: float = level[3][i]
				var c: Color = level[2][i]
				# Bilinear sample from the coarser level.
				var gx := clampf((x + 0.5) / 2.0 - 0.5, 0.0, gw - 1.0)
				var gy := clampf((y + 0.5) / 2.0 - 0.5, 0.0, gh - 1.0)
				var x0 := int(gx)
				var y0 := int(gy)
				var x1 := mini(x0 + 1, gw - 1)
				var y1 := mini(y0 + 1, gh - 1)
				var fx := gx - x0
				var fy := gy - y0
				var g: Color = normal[y0 * gw + x0].lerp(normal[y0 * gw + x1], fx).lerp(
					normal[y1 * gw + x0].lerp(normal[y1 * gw + x1], fx), fy
				)
				var mean := Color(
					c.r / maxf(p, 1e-5), c.g / maxf(p, 1e-5), c.b / maxf(p, 1e-5), 1.0
				)
				# Known fraction of the cell: each cell at level n represents 4^n pixels.
				var k := clampf(p / pow(4.0, n), 0.0, 1.0)
				next_layer[i] = mean.lerp(g, 1.0 - k) if p > 0.0 else g
		normal = next_layer
	var output := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for i in W * H:
		output.set_pixel(i % W, i / W, normal[i])
	return output


## Rim ellipse centered on the hub: A·dx² + B·dx·dy + C·dy² = 1.
func _fit_ellipse(rim: PackedByteArray) -> void:
	var points := []
	for x in range(395, 846, 6):
		var ys := []
		for y in range(540, 760):
			if rim[y * W + x]:
				ys.append(y)
		if ys.size() > 8:
			points.append(Vector2(x, (ys[0] + ys[ys.size() - 1]) * 0.5))
	var best := INF
	var result := []
	for cx in [616]:
		for cy in [950]:
			# Solve the 3×3 least squares system.
			var m := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
			var b := [0.0, 0.0, 0.0]
			for p in points:
				var dx: float = p.x - cx
				var dy: float = p.y - cy
				var f := [dx * dx, dx * dy, dy * dy]
				for i in 3:
					b[i] += f[i]
					for j in 3:
						m[i][j] += f[i] * f[j]
			var solution := _solve(m, b)
			if (
				solution.is_empty()
				or solution[0] <= 0.0
				or solution[2] <= 0.0
				or solution[0] * solution[2] - solution[1] * solution[1] * 0.25 <= 0.0
			):
				continue
			var error := 0.0
			for p in points:
				var dx: float = p.x - cx
				var dy: float = p.y - cy
				var q: float = solution[0] * dx * dx + solution[1] * dx * dy + solution[2] * dy * dy
				error += pow(sqrt(q) - 1.0, 2)
			if error < best:
				best = error
				result = [cx, cy, solution[0], solution[1], solution[2]]
	print("Rim points: ", points.size())
	if result.is_empty():
		print("ELLIPSE fit failed")
		return
	print(
		"ELLIPSE center=(",
		result[0],
		", ",
		result[1],
		") A=",
		result[2],
		" B=",
		result[3],
		" C=",
		result[4],
		" error=",
		best
	)


func _solve(m: Array, b: Array) -> Array:
	var a := []
	for i in 3:
		a.append([m[i][0], m[i][1], m[i][2], b[i]])
	for c in 3:
		var piv := c
		for r in range(c + 1, 3):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-30:
			return []
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		for r in 3:
			if r == c:
				continue
			var f: float = a[r][c] / a[c][c]
			for k in range(c, 4):
				a[r][k] -= f * a[c][k]
	return [a[0][3] / a[0][0], a[1][3] / a[1][1], a[2][3] / a[2][2]]
