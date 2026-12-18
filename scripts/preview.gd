extends Control

const Cuts = preload("res://scripts/cuts.gd")
var picture: Texture2D
var cuts: Cuts
var show_cuts := true
var frame: StyleBoxFlat


func change(texture: Texture2D, grid: Vector2i, seed_value: int) -> void:
	picture = texture
	cuts = Cuts.new(grid, texture.get_size())
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	cuts.randomize_edges(random)
	queue_redraw()


func _draw() -> void:
	if not picture:
		return
	var ratio := picture.get_size().aspect()
	var area := Vector2(minf(size.x, size.y * ratio), minf(size.y, size.x / ratio)).round()
	var rect := Rect2(((size - area) * 0.5).round(), area)
	draw_style_box(frame, rect.grow(9))
	draw_texture_rect(picture, rect, false)
	if not show_cuts:
		return
	var factor := area / picture.get_size()
	var width := clampf(minf(cuts.cell.x * factor.x, cuts.cell.y * factor.y) / 75.0, 0.5, 1.7)
	for i in cuts.rows * cuts.columns:
		var points := cuts.polygon(i)
		for j in points.size():
			points[j] = rect.position + points[j] * factor
		points.append(points[0])
		draw_set_transform(Vector2(0, width * 0.55))
		draw_polyline(points, Color(1, 0.99, 0.93, 0.45), width * 1.4, true)
		draw_set_transform(Vector2.ZERO)
		draw_polyline(points, Color(0.076, 0.13, 0.1, 0.62), width, true)
