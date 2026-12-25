extends RefCounted
## Shared Malecón geometry for the mesh, lanes, traffic, headlights,
## reflections and collisions. Shaders use the same coefficients.
##
## s measures progress along world −Z. x is the lateral offset from
## the centerline, so a world point is (center(s) + x, h, −s).
## Heading φ points along (sin φ, −cos φ) in XZ, or (sin φ, cos φ)
## in (world_x, s). Positive angles turn toward the arcades.

const AMPLITUDE := Vector3(5.4, 2.0, 2.6)
const FREQUENCY := Vector3(0.013, 0.024, 0.035)
const PHASE := Vector3(0.0, 0.0, 3.6)

## Inner face of the seawall and arcade curb, taken from the mesh.
const SEAWALL := -6.55
const CURB := 7.45
## Solid edge lines and dashed lane dividers painted by street.gdshader.
const WALL_LINE := -4.86
const ARCADE_LINE := 6.79
const LANE_DIVIDERS := [-3.32, 0.32, 3.96]
## Lane centers from the sea to the arcades.
const SEA_LANE := -1.5
const CENTER_LANE := 2.14
const ARCADE_LANE := 5.37
const LANES := [SEA_LANE, CENTER_LANE, ARCADE_LANE]
## Streetlights every 32 m along the arcade sidewalk.
const LAMP_X := 7.76
const LAMP_SPACING := 32.0
const LAMP_OFFSET := 30.0
const BLOCK_LENGTH := 64.0


static func center(s: float) -> float:
	return (
		AMPLITUDE.x * sin(FREQUENCY.x * s + PHASE.x)
		+ AMPLITUDE.y * sin(FREQUENCY.y * s + PHASE.y)
		+ AMPLITUDE.z * sin(FREQUENCY.z * s + PHASE.z)
	)


## Centerline derivative dX/ds.
static func slope(s: float) -> float:
	return (
		AMPLITUDE.x * FREQUENCY.x * cos(FREQUENCY.x * s + PHASE.x)
		+ AMPLITUDE.y * FREQUENCY.y * cos(FREQUENCY.y * s + PHASE.y)
		+ AMPLITUDE.z * FREQUENCY.z * cos(FREQUENCY.z * s + PHASE.z)
	)


static func second_derivative(s: float) -> float:
	return -(
		AMPLITUDE.x * FREQUENCY.x * FREQUENCY.x * sin(FREQUENCY.x * s + PHASE.x)
		+ AMPLITUDE.y * FREQUENCY.y * FREQUENCY.y * sin(FREQUENCY.y * s + PHASE.y)
		+ AMPLITUDE.z * FREQUENCY.z * FREQUENCY.z * sin(FREQUENCY.z * s + PHASE.z)
	)


## Heading of the tangent at s.
static func heading(s: float) -> float:
	return atan(slope(s))


## Signed curvature, positive toward the arcades.
static func curvature(s: float) -> float:
	var p := slope(s)
	return second_derivative(s) / pow(1.0 + p * p, 1.5)


static func world(s: float, x: float, h := 0.0) -> Vector3:
	return Vector3(center(s) + x, h, -s)


## Convert a point (world_x, s) to road coordinates (s, x).
static func local(p: Vector2) -> Vector2:
	return Vector2(p.y, p.x - center(p.y))


static func nearest_lane(x: float) -> int:
	var best := 0
	for i in LANES.size():
		if absf(x - LANES[i]) < absf(x - LANES[best]):
			best = i
	return best


## Pass the same coefficients to shaders without duplicating constants.
static func set_uniforms(material: ShaderMaterial) -> void:
	material.set_shader_parameter("curve_amplitude", AMPLITUDE)
	material.set_shader_parameter("curve_frequency", FREQUENCY)
	material.set_shader_parameter("curve_phase", PHASE)
