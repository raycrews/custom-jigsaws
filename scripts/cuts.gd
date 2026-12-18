extends RefCounted

# Horizontal edges run left to right, vertical edges run top to bottom.
# Both pieces read the very same curve, in opposite directions.
var rows: int
var columns: int
var cell: Vector2
var horizontal: Array[Vector3] = []
var vertical: Array[Vector3] = []


func _init(grid: Vector2i, image_size: Vector2) -> void:
	columns = grid.x
	rows = grid.y
	cell = image_size / Vector2(grid)


func randomize_edges(rng: RandomNumberGenerator) -> void:
	for i in (rows - 1) * columns:
		horizontal.append(_descriptor(rng))
	for i in (columns - 1) * rows:
		vertical.append(_descriptor(rng))


func _descriptor(rng: RandomNumberGenerator) -> Vector3:
	var direction := -1.0 if rng.randi() % 2 else 1.0
	return Vector3(rng.randf_range(0.42, 0.58), direction * rng.randf_range(0.90, 1.08),
			rng.randf_range(-0.045, 0.045))


func _curve(start: Vector2, span: Vector2, shape: Vector3) -> PackedVector2Array:
	var edge := PackedVector2Array([start])
	var unit := minf(cell.x, cell.y)
	var side := span.normalized() * unit
	var out := side.orthogonal() * shape.y
	var center := start + span * shape.x
	var bend := shape.z
	# Four cubic segments form a narrow neck and a rounded cap.
	var controls := [
		center - side * 0.26 + out * bend,
		center - side * 0.038 - out * 0.06,
		center - side * 0.076 + out * 0.046,
		center - side * 0.174 + out * 0.205,
		center - side * 0.063 + out * 0.23,
		center + side * bend + out * 0.23,
		center + side * 0.088 + out * 0.23,
		center + side * 0.167 + out * 0.166,
		center + side * 0.076 + out * 0.046,
		center + side * 0.022 - out * 0.06,
		center + side * 0.27 - out * bend,
		start + span
	]
	for k in range(0, 12, 3):
		var p := edge[-1]
		for step in range(1, 9):
			edge.append(p.bezier_interpolate(controls[k], controls[k + 1],
					controls[k + 2], step / 8.0))
	return edge


func _edge(x: int, y: int, across: bool) -> PackedVector2Array:
	var start := Vector2(x, y) * cell
	var span := Vector2(cell.x, 0) if across else Vector2(0, cell.y)
	if (across and y in [0, rows]) or (not across and x in [0, columns]):
		return PackedVector2Array([start, start + span])
	var shape := horizontal[(y - 1) * columns + x] if across else vertical[y * (columns - 1) + x - 1]
	return _curve(start, span, shape)


func polygon(id: int) -> PackedVector2Array:
	var x := id % columns
	var y := floori(float(id) / columns)
	var bottom := _edge(x, y + 1, true)
	var left := _edge(x, y, false)
	bottom.reverse()
	left.reverse()
	var points := PackedVector2Array()
	for edge: PackedVector2Array in [_edge(x, y, true), _edge(x + 1, y, false), bottom, left]:
		points.append_array(edge.slice(0, -1))
	return points


func valid() -> bool:
	if horizontal.size() != (rows - 1) * columns or vertical.size() != rows * (columns - 1):
		return false
	for v in horizontal + vertical:
		if not v.is_finite() or absf(v.x - 0.5) > 0.09 or absf(v.z) > 0.05:
			return false
		if absf(v.y) < 0.89 or absf(v.y) > 1.09:
			return false
	return true
