class_name GridMap2D
extends RefCounted

enum TileType {
	FLOOR,
	WALL,
	COVER,
	BARREL,
	EXIT,
	MED_STATION,
	WORKBENCH,
	ACID,
}

var width: int
var height: int
var tiles: Array[int] = []
var tile_hp: Dictionary = {} # Vector2i -> int


func _init(w: int, h: int) -> void:
	width = w
	height = h
	tiles.resize(w * h)
	tiles.fill(TileType.FLOOR)


func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < width and pos.y < height


func get_tile(pos: Vector2i) -> int:
	if not in_bounds(pos):
		return TileType.WALL
	return tiles[pos.y * width + pos.x]


func set_tile(pos: Vector2i, type: int, hp: int = 0) -> void:
	if not in_bounds(pos):
		return
	tiles[pos.y * width + pos.x] = type
	if hp > 0:
		tile_hp[pos] = hp
	else:
		tile_hp.erase(pos)


func is_walkable(pos: Vector2i) -> bool:
	var t := get_tile(pos)
	return (
		t == TileType.FLOOR
		or t == TileType.EXIT
		or t == TileType.MED_STATION
		or t == TileType.WORKBENCH
		or t == TileType.ACID
	)


func blocks_sight(pos: Vector2i) -> bool:
	return get_tile(pos) == TileType.WALL


func get_cover_reduction(pos: Vector2i) -> float:
	if get_tile(pos) == TileType.COVER:
		return 0.35
	return 0.0


func damage_tile(pos: Vector2i, amount: int) -> Dictionary:
	var t := get_tile(pos)
	if t != TileType.COVER and t != TileType.BARREL:
		return {"destroyed": false, "exploded": false}
	var current_hp: int = tile_hp.get(pos, 10) - amount
	if current_hp <= 0:
		var was_barrel := (t == TileType.BARREL)
		set_tile(pos, TileType.FLOOR)
		return {"destroyed": true, "exploded": was_barrel}
	tile_hp[pos] = current_hp
	return {"destroyed": false, "exploded": false}


static func create_greybox_bunker() -> GridMap2D:
	var map := GridMap2D.new(18, 14)
	# Perimeter walls
	for x in map.width:
		map.set_tile(Vector2i(x, 0), TileType.WALL)
		map.set_tile(Vector2i(x, map.height - 1), TileType.WALL)
	for y in map.height:
		map.set_tile(Vector2i(0, y), TileType.WALL)
		map.set_tile(Vector2i(map.width - 1, y), TileType.WALL)

	# Interior dividing walls with doorways
	for y in range(1, 10):
		if y != 5 and y != 6:
			map.set_tile(Vector2i(8, y), TileType.WALL)
	for x in range(10, 17):
		if x != 13:
			map.set_tile(Vector2i(x, 7), TileType.WALL)

	# Metal cover crates
	for p in [Vector2i(4, 4), Vector2i(4, 5), Vector2i(6, 9), Vector2i(11, 3), Vector2i(11, 4), Vector2i(13, 10)]:
		map.set_tile(p, TileType.COVER, 25)

	# Explosive barrels
	for p in [Vector2i(5, 6), Vector2i(12, 5), Vector2i(14, 9)]:
		map.set_tile(p, TileType.BARREL, 10)

	# Exit elevator tile
	map.set_tile(Vector2i(15, 2), TileType.EXIT)
	return map
