extends RefCounted

const Cuts = preload("res://scripts/cuts.gd")
const LIMIT := 30
const LONG_SIDE := 1200.0
# Clockwise quarter-turns in screen space. Integer bases avoid accumulated
# angle error, and determinant +1 keeps the picture face up.
const ROTATIONS := [
	Transform2D.IDENTITY,
	Transform2D(Vector2.DOWN, Vector2.LEFT, Vector2.ZERO),
	Transform2D(Vector2.LEFT, Vector2.UP, Vector2.ZERO),
	Transform2D(Vector2.UP, Vector2.RIGHT, Vector2.ZERO),
]

var cuts: Cuts
var size: Vector2
var grid: Vector2i
var count: int
# Each group shares one rigid transform from the original picture to the table.
var membership: PackedInt32Array
var offsets := {}
var turns := {}
# The setup choice stays fixed even as the player rotates and joins pieces.
var random_rotation := true
var order: Array[int] = []
var elapsed := 0.0
var zoom := 1.0
var center := Vector2.ZERO


func _init(dimensions: Vector2i, pixels: Vector2i) -> void:
	grid = dimensions
	count = grid.x * grid.y
	size = Vector2(pixels) * (LONG_SIDE / pixels[pixels.max_axis_index()])
	cuts = Cuts.new(grid, size)


func deal(rng: RandomNumberGenerator, aspect: float, rotate_on_start := true) -> void:
	random_rotation = rotate_on_start
	cuts.randomize_edges(rng)
	membership.resize(count)
	for i in count:
		order.append(i)
		membership[i] = i
		turns[i] = 0
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp
	if random_rotation:
		_shuffle_turns(rng)
	# The long side can land on either axis. Leave room for tabs and jitter.
	var unit := minf(cuts.cell.x, cuts.cell.y)
	var stride := maxf(cuts.cell.x, cuts.cell.y) + unit * 0.69
	var best := INF
	var width := 1
	for w in range(1, count + 1):
		var h := ceili(float(count) / w)
		var cost := maxf(stride * w / aspect, stride * h) * (1 + 0.25 * (w * h - count) / count)
		if cost < best:
			best = cost
			width = w
	for k in count:
		var id := order[k]
		var slot := Vector2(k % width, floori(float(k) / width))
		if k >= count - count % width:
			slot.x += (width - count % width) * 0.5
		var jitter := Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
		var rotation: Transform2D = ROTATIONS[turns[id]]
		offsets[id] = slot * stride + jitter * unit - rotation * piece_center(id)


func _shuffle_turns(rng: RandomNumberGenerator) -> void:
	# Deal from a shuffled set of turns. Even a two-piece deal is mixed.
	var first := rng.randi_range(0, 3)
	var step := 1 if rng.randi() % 2 else -1
	for i in count:
		turns[order[i]] = posmod(first + i * step, 4)
	# Assign orientations independently of the order of the slots.
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp: int = turns[i]
		turns[i] = turns[j]
		turns[j] = temp


func origin(id: int) -> Vector2:
	return Vector2(id % grid.x, floori(float(id) / grid.x)) * cuts.cell


func piece_center(id: int) -> Vector2:
	return origin(id) + cuts.cell * 0.5


func pose(id: int) -> Transform2D:
	var group := membership[id]
	var transform: Transform2D = ROTATIONS[turns[group]]
	transform.origin = offsets[group]
	return transform


func rotate_group(group: int, pivot: Vector2, steps: int) -> void:
	var delta: Transform2D = ROTATIONS[posmod(steps, 4)]
	offsets[group] = pivot + delta * (offsets[group] - pivot)
	turns[group] = posmod(turns[group] + steps, 4)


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
		turns.erase(target)
		target = _nearest(group, radius)
	# A complete picture assembled sideways is still a win. Show it upright.
	if solved() and turns[group] != 0:
		rotate_group(group, pose(0) * (size * 0.5), -turns[group])
	raise_group(group)
	return true


func _nearest(group: int, radius: float) -> int:
	var target := -1
	for i in count:
		if membership[i] != group:
			continue
		for j in neighbors(i):
			if membership[j] == group or turns[membership[j]] != turns[group]:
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
		"membership": membership, "offsets": offsets, "turns": turns, "order": order,
		"elapsed": elapsed, "zoom": zoom, "center": center, "random_rotation": random_rotation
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
	if not state.get("turns") is Dictionary or state.turns.size() != state.offsets.size():
		return false
	for id in state.offsets:
		if not state.turns.get(id) is int or state.turns[id] < 0 or state.turns[id] > 3:
			return false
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
	turns = state.turns
	# Older saves contain the current angles only. Default to checked for those.
	random_rotation = state.random_rotation if state.get("random_rotation") is bool else true
	order.assign(state.order)
	elapsed = state.elapsed
	zoom = state.zoom
	center = state.center
	return true
