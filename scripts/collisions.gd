extends RefCounted
## Contacts between the Chevrolet, the seawall, the curb and other bodies.
## Use zero restitution: separate the car, reduce its speed and align it
## with the surface to prevent repeated bouncing.

const Road := preload("res://scripts/road.gd")
const Vehicle := preload("res://scripts/vehicle.gd")


## Resolve road edges. Return {} or {type, side, strength, obstacle}.
static func resolve_edges(c: Vehicle, dt: float) -> Dictionary:
	var minimum := INF
	var maximum := -INF
	for p in c.corners():
		var x := p.x - Road.center(p.y)
		minimum = minf(minimum, x)
		maximum = maxf(maximum, x)
	var side := 0
	var penetration := 0.0
	if minimum < Road.SEAWALL:
		side = -1
		penetration = Road.SEAWALL - minimum
	elif maximum > Road.CURB:
		side = 1
		penetration = maximum - Road.CURB
	if side == 0:
		return {}
	c.world_x -= side * penetration
	var tangent := Road.heading(c.s)
	var angle := wrapf(c.course - tangent, -PI, PI)
	# Normal velocity is positive when approaching the surface.
	var normal := c.speed * sin(angle) * side
	var impact := maxf(0.0, normal)
	var type := "scrape"
	if impact >= c.settings.crash_threshold:
		type = "crash"
	elif impact >= c.settings.scrape_threshold:
		type = "impact"
	if normal > 0.0:
		# Keep tangential velocity and steer the nose away from the surface.
		c.speed *= cos(angle)
		c.course = tangent
		var nose_angle := wrapf(c.heading - tangent, -PI, PI)
		if nose_angle * side > 0.0:
			c.heading = tangent + nose_angle * 0.35
	# Apply friction for the duration of the contact.
	c.speed = maxf(0.0, c.speed - (2.4 + 1.5 * impact) * dt - impact * 0.12)
	return {
		"type": type,
		"side": side,
		"strength": clampf(impact / c.settings.crash_threshold, 0.15, 1.0),
		"obstacle": "seawall" if side < 0 else "curb"
	}


## Minimum translation vector that separates oriented rectangle A from B.
## Return Vector2.ZERO if they do not overlap.
static func separation(
	ca: Vector2, fa: Vector2, ea: Vector2, cb: Vector2, fb: Vector2, eb: Vector2
) -> Vector2:
	var axes := [fa, Vector2(fa.y, -fa.x), fb, Vector2(fb.y, -fb.x)]
	var best := INF
	var best_axis := Vector2.ZERO
	var d := ca - cb
	for axis in axes:
		var ra := _projected_radius(axis, fa, ea)
		var rb := _projected_radius(axis, fb, eb)
		var dist := d.dot(axis)
		var gap := ra + rb - absf(dist)
		if gap <= 0.0:
			return Vector2.ZERO
		if gap < best:
			best = gap
			best_axis = axis * (1.0 if dist >= 0.0 else -1.0)
	return best_axis * best


static func _projected_radius(axis: Vector2, f: Vector2, e: Vector2) -> float:
	var r := Vector2(f.y, -f.x)
	return absf(axis.dot(f)) * e.x + absf(axis.dot(r)) * e.y


## Body data: {center, forward, half_extents, velocity, movable}.
static func body(c: Vehicle, o: Dictionary, dt: float) -> Dictionary:
	var half_extents := Vector2(c.settings.length * 0.5, c.settings.width * 0.5)
	var mtv := separation(
		c.position(), c.forward(), half_extents, o.center, o.forward, o.half_extents
	)
	if mtv == Vector2.ZERO:
		return {}
	var n := mtv.normalized()
	var own_velocity := Vector2(sin(c.course), cos(c.course)) * c.speed
	var other_velocity: Vector2 = o.get("velocity", Vector2.ZERO)
	var closing_speed := -(own_velocity - other_velocity).dot(n)
	var share := 0.75 if o.get("movable", false) else 1.0
	c.world_x += mtv.x * share
	c.s += mtv.y * share
	var impact := maxf(0.0, closing_speed)
	var type := "scrape"
	if impact >= c.settings.crash_threshold:
		type = "crash"
	elif impact >= c.settings.scrape_threshold:
		type = "impact"
	if closing_speed > 0.0:
		var result := own_velocity + n * closing_speed
		c.speed = maxf(0.0, result.dot(c.forward()))
	c.speed = maxf(0.0, c.speed - (1.8 + impact) * dt)
	var side := signi(int(signf(-n.dot(c.right()))))
	return {
		"type": type,
		"side": side,
		"strength": clampf(impact / c.settings.crash_threshold, 0.15, 1.0),
		"obstacle": o.get("id", "body"),
		"push": mtv * (1.0 - share),
		"closing_speed": impact
	}
