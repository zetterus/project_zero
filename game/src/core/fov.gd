class_name FovCalculator
extends RefCounted

var visible: Dictionary = {}  # Vector2i -> bool
var explored: Dictionary = {} # Vector2i -> bool


func compute_fov(map: GridMap2D, origin: Vector2i, radius: int = 8) -> void:
	visible.clear()
	visible[origin] = true
	explored[origin] = true

	var min_x := maxi(0, origin.x - radius)
	var max_x := mini(map.width - 1, origin.x + radius)
	var min_y := maxi(0, origin.y - radius)
	var max_y := mini(map.height - 1, origin.y + radius)

	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var target := Vector2i(x, y)
			if origin.distance_to(target) > float(radius) + 0.5:
				continue
			var line := get_line(origin, target)
			for i in range(1, line.size()):
				var cell := line[i]
				visible[cell] = true
				explored[cell] = true
				if map.blocks_sight(cell):
					break


static func get_line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var x0 := a.x
	var y0 := a.y
	var x1 := b.x
	var y1 := b.y

	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy

	while true:
		result.append(Vector2i(x0, y0))
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy
	return result


static func has_line_of_sight(map: GridMap2D, a: Vector2i, b: Vector2i) -> bool:
	var line := get_line(a, b)
	for i in range(1, line.size() - 1):
		if map.blocks_sight(line[i]):
			return false
	return true
