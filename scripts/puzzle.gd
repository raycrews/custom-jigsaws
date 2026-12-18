extends RefCounted

const Cuts = preload("res://scripts/cuts.gd")
const LIMIT := 30
const LONG_SIDE := 1200.0

var cuts: Cuts
var size: Vector2
var grid: Vector2i
var count: int
# The translation from a piece's solved position is identical across its group.
var membership: PackedInt32Array
var offsets := {}
var order: Array[int] = []
var elapsed := 0.0
var zoom := 1.0
var center := Vector2.ZERO


func _init(dimensions: Vector2i, pixels: Vector2i) -> void:
	grid = dimensions
	count = grid.x * grid.y
	size = Vector2(pixels) * (LONG_SIDE / pixels[pixels.max_axis_index()])
	cuts = Cuts.new(grid, size)


func deal(rng: RandomNumberGenerator, aspect: float) -> void:
	cuts.randomize_edges(rng)
	membership.resize(count)
	for i in count:
		order.append(i)
		membership[i] = i
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp
	# Fit rectangular cells to the table with room for both tabs and jitter.
	var stride := cuts.cell + Vector2.ONE * cuts.cell[cuts.cell.min_axis_index()] * 0.69
	var best := INF
	var width := 1
	for w in range(1, count + 1):
		var h := ceili(float(count) / w)
		var cost := maxf(stride.x * w / aspect, stride.y * h) * (1 + 0.25 * (w * h - count) / count)
		if cost < best:
			best = cost
			width = w
	for k in count:
		var id := order[k]
		var slot := Vector2(k % width, floori(float(k) / width))
		if k >= count - count % width:
			slot.x += (width - count % width) * 0.5
		var jitter := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))
		offsets[id] = (slot + jitter) * stride - origin(id)


func origin(id: int) -> Vector2:
	return Vector2(id % grid.x, floori(float(id) / grid.x)) * cuts.cell


func neighbors(id: int) -> Array[int]:
	var result: Array[int] = []
	if id % grid.x > 0:
		result.append(id - 1)
	if id % grid.x < grid.x - 1:
		result.append(id + 1)
	if id >= grid.x:
		result.append(id - grid.x)
	if id + grid.x < count:
		result.append(id + grid.x)
	return result


func offset(id: int) -> Vector2:
	return offsets[membership[id]]


func raise_group(group: int) -> void:
	var rest: Array[int] = []
	var front: Array[int] = []
	for id in order:
		if membership[id] == group:
			front.append(id)
		else:
			rest.append(id)
	rest.append_array(front)
	order = rest


func drop(group: int, radius: float) -> bool:
	# Only true grid neighbors compete. The closest one stays exactly still.
	var target := _nearest(group, radius)
	if target < 0:
		return false
	offsets[group] = offsets[target]
	while target >= 0:
		for i in count:
			if membership[i] == target:
				membership[i] = group
		offsets.erase(target)
		target = _nearest(group, radius)
	raise_group(group)
	return true


func _nearest(group: int, radius: float) -> int:
	var target := -1
	for i in count:
		if membership[i] != group:
			continue
		for j in neighbors(i):
			if membership[j] == group:
				continue
			var distance := offset(i).distance_to(offset(j))
			if distance <= radius:
				radius = distance
				target = membership[j]
	return target


func solved() -> bool:
	return offsets.size() == 1


func snapshot() -> Dictionary:
	return {
		"grid": grid, "horizontal": cuts.horizontal, "vertical": cuts.vertical,
		"membership": membership, "offsets": offsets, "order": order,
		"elapsed": elapsed, "zoom": zoom, "center": center
	}


func restore(state: Dictionary) -> bool:
	if not state.get("membership") is PackedInt32Array or not state.get("offsets") is Dictionary:
		return false
	if not state.get("order") is Array or not state.get("center") is Vector2:
		return false
	if not state.get("horizontal") is Array or not state.get("vertical") is Array:
		return false
	if not state.get("elapsed") is float or not state.get("zoom") is float:
		return false
	if not is_finite(state.elapsed) or state.elapsed < 0 or not state.center.is_finite():
		return false
	if not is_finite(state.zoom) or state.zoom <= 0 or state.zoom > 10000:
		return false
	if state.membership.size() != count or state.order.size() != count:
		return false
	var seen := {}
	for id in state.order:
		if not id is int or id < 0 or id >= count or seen.has(id):
			return false
		seen[id] = true
	for id in state.membership:
		if not state.offsets.get(id) is Vector2 or not state.offsets[id].is_finite():
			return false
		if id < 0 or id >= count or state.membership[id] != id:
			return false
	for id in state.offsets:
		if not id is int or id < 0 or id >= count or state.membership[id] != id:
			return false
	for item in state.horizontal + state.vertical:
		if not item is Vector3:
			return false
	cuts.horizontal.assign(state.horizontal)
	cuts.vertical.assign(state.vertical)
	if not cuts.valid():
		return false
	membership = state.membership
	offsets = state.offsets
	order.assign(state.order)
	elapsed = state.elapsed
	zoom = state.zoom
	center = state.center
	return true
