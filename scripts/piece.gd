extends Node2D

var points: PackedVector2Array
var bounds: Rect2
var uv := PackedVector2Array()
var picture: Texture2D
var lifted := false
var edge_width: float


func setup(polygon: PackedVector2Array, texture: Texture2D, size: Vector2, unit: float) -> void:
	points = polygon
	picture = texture
	edge_width = unit * 0.008
	bounds = Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
		uv.append(point / size)


func hit(point: Vector2) -> bool:
	var local := transform.affine_inverse() * point
	return bounds.has_point(local) and Geometry2D.is_point_in_polygon(local, points)


func _draw() -> void:
	var outline := points.duplicate()
	outline.append(points[0])
	var shift := transform.basis_xform_inv(Vector2(0.75, 1.65)) * edge_width
	if lifted:
		shift *= 2.8
	draw_set_transform(shift)
	draw_colored_polygon(points, Color(0.01, 0.065, 0.065, 0.40))
	draw_polyline(outline, Color(0, 0.04, 0.03, 0.19), edge_width * 2.9, true)
	draw_set_transform(Vector2.ZERO)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, picture)
	draw_polyline(outline, Color(0.04, 0.045, 0.015, 0.48), edge_width * 1.9, true)
	draw_polyline(outline, Color("ffda87") if lifted else Color(1, 0.97, 0.85, 0.68), edge_width, true)
