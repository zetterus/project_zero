class_name DungeonGenerator
extends RefCounted


static func generate_bunker(width: int, height: int, floor_num: int, rng: RandomNumberGenerator) -> Dictionary:
	var map := GridMap2D.new(width, height)
	# Fill all with WALL first
	for y in height:
		for x in width:
			map.set_tile(Vector2i(x, y), GridMap2D.TileType.WALL)

	var rooms: Array[Rect2i] = []
	var attempts := 28
	for _i in attempts:
		var rw := rng.randi_range(4, 7)
		var rh := rng.randi_range(4, 6)
		var rx := rng.randi_range(1, width - rw - 2)
		var ry := rng.randi_range(1, height - rh - 2)
		var rect := Rect2i(rx, ry, rw, rh)

		var overlaps := false
		for other in rooms:
			if rect.grow(1).intersects(other):
				overlaps = true
				break
		if not overlaps:
			rooms.append(rect)
			_carve_room(map, rect)

	# Ensure at least 2 rooms
	if rooms.size() < 2:
		var r1 := Rect2i(2, 2, 5, 5)
		var r2 := Rect2i(width - 8, height - 8, 5, 5)
		rooms = [r1, r2]
		_carve_room(map, r1)
		_carve_room(map, r2)

	# Connect rooms with L-shaped corridors
	for i in range(1, rooms.size()):
		var a := rooms[i - 1].get_center()
		var b := rooms[i].get_center()
		if rng.randf() < 0.5:
			_carve_h_tunnel(map, a.x, b.x, a.y)
			_carve_v_tunnel(map, a.y, b.y, b.x)
		else:
			_carve_v_tunnel(map, a.y, b.y, a.x)
			_carve_h_tunnel(map, a.x, b.x, b.y)

	var player_spawn := rooms[0].get_center()
	var exit_pos := rooms[rooms.size() - 1].get_center()
	map.set_tile(exit_pos, GridMap2D.TileType.EXIT)

	# Place 1 Med-Station and 1 Workbench in middle rooms (if available)
	if rooms.size() >= 3:
		@warning_ignore("integer_division")
		var med_idx := rooms.size() / 2
		var med_pos := rooms[med_idx].get_center()
		if med_pos != player_spawn and med_pos != exit_pos:
			map.set_tile(med_pos, GridMap2D.TileType.MED_STATION)
	if rooms.size() >= 4:
		var wb_pos := rooms[1].get_center()
		if wb_pos != player_spawn and wb_pos != exit_pos and map.get_tile(wb_pos) == GridMap2D.TileType.FLOOR:
			map.set_tile(wb_pos, GridMap2D.TileType.WORKBENCH)

	# Place cover crates & explosive barrels in non-spawn rooms
	for i in range(1, rooms.size()):
		var r := rooms[i]
		var prop_count := rng.randi_range(1, 3)
		for _p in prop_count:
			var px := rng.randi_range(r.position.x + 1, r.end.x - 2)
			var py := rng.randi_range(r.position.y + 1, r.end.y - 2)
			var pos := Vector2i(px, py)
			if pos == exit_pos or pos == player_spawn:
				continue
			if map.get_tile(pos) == GridMap2D.TileType.FLOOR:
				if rng.randf() < 0.35:
					map.set_tile(pos, GridMap2D.TileType.BARREL, 10)
				else:
					map.set_tile(pos, GridMap2D.TileType.COVER, 25)

	# Collect enemy and loot spawn positions
	var enemy_spawns: Array[Vector2i] = []
	var loot_spawns: Array[Vector2i] = []
	for i in range(1, rooms.size()):
		var r := rooms[i]
		var enemies_in_room := rng.randi_range(1, 2 + mini(floor_num, 2))
		for _e in enemies_in_room:
			var ep := _random_free_floor(map, r, rng, [player_spawn, exit_pos], enemy_spawns)
			if ep != Vector2i(-1, -1):
				enemy_spawns.append(ep)
		if rng.randf() < 0.65:
			var lp := _random_free_floor(map, r, rng, [player_spawn, exit_pos], loot_spawns)
			if lp != Vector2i(-1, -1):
				loot_spawns.append(lp)

	return {
		"map": map,
		"player_spawn": player_spawn,
		"exit_pos": exit_pos,
		"enemy_spawns": enemy_spawns,
		"loot_spawns": loot_spawns,
		"boss_spawn": exit_pos if floor_num >= 2 else Vector2i(-1, -1),
	}


static func _carve_room(map: GridMap2D, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			map.set_tile(Vector2i(x, y), GridMap2D.TileType.FLOOR)


static func _carve_h_tunnel(map: GridMap2D, x1: int, x2: int, y: int) -> void:
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		map.set_tile(Vector2i(x, y), GridMap2D.TileType.FLOOR)


static func _carve_v_tunnel(map: GridMap2D, y1: int, y2: int, x: int) -> void:
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		map.set_tile(Vector2i(x, y), GridMap2D.TileType.FLOOR)


static func _random_free_floor(map: GridMap2D, rect: Rect2i, rng: RandomNumberGenerator, avoid: Array, existing: Array) -> Vector2i:
	for _try in 12:
		var p := Vector2i(rng.randi_range(rect.position.x, rect.end.x - 1), rng.randi_range(rect.position.y, rect.end.y - 1))
		if map.get_tile(p) == GridMap2D.TileType.FLOOR and not avoid.has(p) and not existing.has(p):
			return p
	return Vector2i(-1, -1)
