extends SceneTree
## The people along the Malecón: a fixed street the player can learn, and
## the "watchers" anomaly that turns the seawall toward the road.
## godot --headless --path . --script res://tests/street_life.gd

const Journey := preload("res://scripts/journey.gd")
const Road := preload("res://scripts/road.gd")
const TestDriver := preload("res://tests/test_driver.gd")
const StreetLife := preload("res://scripts/street_life.gd")
const DT := 1.0 / 60.0

var failures := 0
var checks := 0


func check(ok: bool, detail_text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", detail_text)


func run_until(journey: Journey, driver, condition: Callable, limit := 400.0) -> void:
	while not condition.call() and journey.clock < limit and journey.state != Journey.State.ENDING:
		journey.step(DT, driver.controls(journey, DT))
		journey.outputs.clear()
		journey.impulses.clear()


func test_layout() -> void:
	# The street is the same on every lap: the figures on the seawall stand
	# where seawall_spots() says, and building it twice gives the same street.
	var layouts := []
	for attempt in 2:
		var life := StreetLife.new()
		for idx in 4:
			var block := Node3D.new()
			life.populate(block, idx, 120.0, 176.0)
			block.free()
		var positions := []
		for f in life.figures:
			positions.append([f.kind, snappedf(f.s, 0.001)])
		layouts.append(positions)
	check(layouts[0] == layouts[1], "the street has the same people on every lap")
	var life := StreetLife.new()
	var blocks := []
	for idx in 4:
		var block := Node3D.new()
		life.populate(block, idx, 120.0, 176.0)
		blocks.append(block)
	var seated: Array[float] = []
	for f in life.figures:
		if f.kind == "sitter" or f.kind == "angler":
			seated.append(f.s)
	var spots := StreetLife.seawall_spots(0.0, 4.0 * Road.BLOCK_LENGTH)
	# A couple sits 0.32 m to either side of its spot.
	var near := func(x: float, list: Array[float]) -> bool:
		return list.any(func(y: float) -> bool: return absf(x - y) < 0.4)
	check(
		(
			spots.size() >= 8
			and spots.all(func(x: float) -> bool: return near.call(x, seated))
			and seated.all(func(x: float) -> bool: return near.call(x, spots))
		),
		"seawall_spots matches the people on the seawall (%d groups)" % spots.size()
	)
	var kinds := {}
	for f in life.figures:
		kinds[f.kind] = true
	check(
		kinds.has_all(["sitter", "angler", "smoker", "neighbours"]),
		"the Malecón has people sitting, fishing, smoking and neighbours (%s)" % str(kinds.keys())
	)
	for block in blocks:
		block.free()


func test_watchers() -> void:
	# The people on the seawall turn around ahead of the car, never in front of
	# the driver, and those far ahead face the sea again once reported.
	var journey := Journey.new()
	journey.start(true)
	journey.lap = 1
	journey._start_lap(0.0)
	journey.anomalies.current = {
		"type": "watchers", "s": 60.0, "state": 0, "t": 0.0, "start_s": 0.0
	}
	var driver := TestDriver.new("cautious")
	driver.spots_anomalies = false
	run_until(journey, driver, func() -> bool: return journey.anomalies.is_active())
	var start: float = journey.car.s
	var before := StreetLife.seawall_spots(0.0, start + 60.0)
	check(
		journey.watchers.x >= start + 60.0 and is_inf(journey.watchers.y),
		(
			"the seawall turns around 60 m or more ahead of the car (from %.1f m, car at %.1f m)"
			% [journey.watchers.x, start]
		)
	)
	check(
		before.all(func(x: float) -> bool: return x < journey.watchers.x),
		"nobody already in view turns around"
	)
	var limit := journey.clock + 12.0
	run_until(journey, driver, func() -> bool: return journey.anomalies.visible(journey), limit)
	check(journey.anomalies.visible(journey), "the turned people come into sight")
	driver.spots_anomalies = true
	run_until(
		journey,
		driver,
		func() -> bool: return journey.anomalies.current.state == journey.anomalies.State.RESOLVED
	)
	check(
		journey.anomalies.current.state == journey.anomalies.State.RESOLVED,
		"flashing at the watchers reports them"
	)
	check(
		journey.watchers.y > journey.car.s + 100.0 and journey.watchers.y < INF,
		"once reported, the people far ahead face the sea again"
	)


func _initialize() -> void:
	test_layout()
	test_watchers()
	print("Street life: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
