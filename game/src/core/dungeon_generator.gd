class_name DungeonGenerator
extends RefCounted


static func generate_level(
	width: int,
	height: int,
	floor_num: int,
	rng: RandomNumberGenerator,
	biome: Dictionary = {},
	contract: Dictionary = {}
) -> Dictionary:
	var gen_type := str(biome.get("gen_type", "rooms"))
	if gen_type == "caves":
		return _generate_wasteland_caves(width, height, floor_num, rng, biome, contract)
	return _generate_rooms_dungeon(width, height, floor_num, rng, biome, contract)


static func generate_bunker(width: int, height: int, floor_num: int, rng: RandomNumberGenerator) -> Dictionary:
	return _generate_rooms_dungeon(width, height, floor_num, rng, {}, {})


static func _generate_rooms_dungeon(
	width: int,
	height: int,
	floor_num: int,
	rng: RandomNumberGenerator,
	biome: Dictionary,
	contract: Dictionary
) -> Dictionary:
	var map := GridMap2D.new(width, height)
	for y in height:
		for x in width:
			map.set_tile(Vector2i(x, y), GridMap2D.TileType.WALL)

	var rooms: Array[Rect2i] = []
	for _i in 28:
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

	if rooms.size() < 2:
		var r1 := Rect2i(2, 2, 5, 5)
		var r2 := Rect2i(width - 8, height - 8, 5, 5)
		rooms = [r1, r2]
		_carve_room(map, r1)
		_carve_room(map, r2)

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

	var acid_chance := float(contract.get("acid_bonus_chance", 0.0))
	if str(biome.get("id", "bunker")) == "biolab":
		acid_chance += 0.06
	var loot_chance := 0.65 + float(contract.get("loot_bonus_chance", 0.0))

	for i in range(1, rooms.size()):
		var r := rooms[i]
		for _p in rng.randi_range(1, 3):
			var pos := Vector2i(rng.randi_range(r.position.x + 1, r.end.x - 2), rng.randi_range(r.position.y + 1, r.end.y - 2))
			if pos == exit_pos or pos == player_spawn:
				continue
			if map.get_tile(pos) == GridMap2D.TileType.FLOOR:
				if rng.randf() < 0.35:
					map.set_tile(pos, GridMap2D.TileType.BARREL, 10)
				else:
					map.set_tile(pos, GridMap2D.TileType.COVER, 25)
		if acid_chance > 0.0:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var ap := Vector2i(x, y)
					if ap != exit_pos and ap != player_spawn and map.get_tile(ap) == GridMap2D.TileType.FLOOR and rng.randf() < acid_chance:
						map.set_tile(ap, GridMap2D.TileType.ACID)

	var enemy_spawns: Array[Vector2i] = []
	var loot_spawns: Array[Vector2i] = []
	for i in range(1, rooms.size()):
		var r := rooms[i]
		for _e in rng.randi_range(1, 2 + mini(floor_num, 2)):
			var ep := _random_free_floor(map, r, rng, [player_spawn, exit_pos], enemy_spawns)
			if ep != Vector2i(-1, -1):
				enemy_spawns.append(ep)
		if rng.randf() < loot_chance:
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


static func _generate_wasteland_caves(
	width: int,
	height: int,
	floor_num: int,
	rng: RandomNumberGenerator,
	_biome: Dictionary,
	contract: Dictionary
) -> Dictionary:
	var map := GridMap2D.new(width, height)
	# Random initial fill
	for y in height:
		for x in width:
			if x == 0 or y == 0 or x == width - 1 or y == height - 1:
				map.set_tile(Vector2i(x, y), GridMap2D.TileType.WALL)
			else:
				map.set_tile(Vector2i(x, y), GridMap2D.TileType.WALL if rng.randf() < 0.42 else GridMap2D.TileType.FLOOR)

	# Cellular automata smoothing passes
	for _pass in 4:
		var next_tiles: Array[int] = []
		next_tiles.resize(width * height)
		for y in height:
			for x in width:
				if x == 0 or y == 0 or x == width - 1 or y == height - 1:
					next_tiles[y * width + x] = GridMap2D.TileType.WALL
					continue
				var walls := 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						if map.get_tile(Vector2i(x + dx, y + dy)) == GridMap2D.TileType.WALL:
							walls += 1
				next_tiles[y * width + x] = GridMap2D.TileType.WALL if walls >= 5 else GridMap2D.TileType.FLOOR
		map.tiles = next_tiles

	# Carve safe spawn/exit pockets and connect them via guaranteed corridor
	var player_spawn := Vector2i(3, 3)
	var exit_pos := Vector2i(width - 4, height - 4)
	_carve_room(map, Rect2i(player_spawn.x - 1, player_spawn.y - 1, 3, 3))
	_carve_room(map, Rect2i(exit_pos.x - 1, exit_pos.y - 1, 3, 3))
	_carve_h_tunnel(map, player_spawn.x, exit_pos.x, player_spawn.y)
	_carve_v_tunnel(map, player_spawn.y, exit_pos.y, exit_pos.x)
	map.set_tile(exit_pos, GridMap2D.TileType.EXIT)

	# Flood fill from player_spawn to collect reachable floor tiles
	var reachable: Array[Vector2i] = _collect_reachable_floor(map, player_spawn)
	# Place Med-Station and Workbench on reachable tiles
	@warning_ignore("integer_division")
	var mid_idx := reachable.size() / 2 if reachable.size() > 6 else -1
	if mid_idx > 0:
		var mp := reachable[mid_idx]
		if mp != player_spawn and mp != exit_pos:
			map.set_tile(mp, GridMap2D.TileType.MED_STATION)
	if reachable.size() > 10:
		@warning_ignore("integer_division")
		var wb_p := reachable[reachable.size() / 3]
		if wb_p != player_spawn and wb_p != exit_pos and map.get_tile(wb_p) == GridMap2D.TileType.FLOOR:
			map.set_tile(wb_p, GridMap2D.TileType.WORKBENCH)

	var acid_chance := 0.06 + float(contract.get("acid_bonus_chance", 0.0))
	var loot_target := 4 + (2 if float(contract.get("loot_bonus_chance", 0.0)) > 0.0 else 0)
	var enemy_target := 6 + floor_num * 2

	for p in reachable:
		if p == player_spawn or p == exit_pos or p.distance_to(player_spawn) < 2.5:
			continue
		if map.get_tile(p) != GridMap2D.TileType.FLOOR:
			continue
		var r := rng.randf()
		if r < acid_chance:
			map.set_tile(p, GridMap2D.TileType.ACID)
		elif r < acid_chance + 0.03:
			map.set_tile(p, GridMap2D.TileType.BARREL, 10)
		elif r < acid_chance + 0.08:
			map.set_tile(p, GridMap2D.TileType.COVER, 25)

	var candidates: Array[Vector2i] = []
	for p in reachable:
		if p != player_spawn and p != exit_pos and p.distance_to(player_spawn) >= 4.0:
			if map.get_tile(p) == GridMap2D.TileType.FLOOR or map.get_tile(p) == GridMap2D.TileType.ACID:
				candidates.append(p)
	candidates.shuffle()

	var enemy_spawns: Array[Vector2i] = []
	var loot_spawns: Array[Vector2i] = []
	for p in candidates:
		if enemy_spawns.size() < enemy_target:
			enemy_spawns.append(p)
		elif loot_spawns.size() < loot_target:
			loot_spawns.append(p)
		else:
			break

	return {
		"map": map,
		"player_spawn": player_spawn,
		"exit_pos": exit_pos,
		"enemy_spawns": enemy_spawns,
		"loot_spawns": loot_spawns,
		"boss_spawn": exit_pos if floor_num >= 2 else Vector2i(-1, -1),
	}


static func _collect_reachable_floor(map: GridMap2D, start: Vector2i) -> Array[Vector2i]:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var out: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		out.append(cur)
		for d in dirs:
			var np := cur + d
			if not visited.has(np) and map.in_bounds(np) and map.is_walkable(np):
				visited[np] = true
				queue.append(np)
	return out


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
