class_name MinimapView
extends Control

var sim: GameSimulation
var map_scale: float = 4.0


func _init() -> void:
	custom_minimum_size = Vector2(160, 160)


func bind_simulation(p_sim: GameSimulation) -> void:
	sim = p_sim
	if sim != null and not sim.state_changed.is_connected(queue_redraw):
		sim.state_changed.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if sim == null or sim.map == null:
		return

	# Background
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0f172a", 0.85))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#334155"), false, 1.5)

	var center := size * 0.5
	var p_pos := sim.player.grid_pos if sim.player != null else Vector2i.ZERO

	# Draw tiles
	for y in sim.map.height:
		for x in sim.map.width:
			var pos := Vector2i(x, y)
			if not sim.fov.explored.get(pos, false):
				continue
			var is_vis: bool = sim.fov.visible.get(pos, false)
			var offset := (Vector2(pos) - Vector2(p_pos)) * map_scale
			var draw_pos := center + offset
			if not Rect2(Vector2.ZERO, size).has_point(draw_pos):
				continue

			var tile := sim.map.get_tile(pos)
			var col := Color("#334155")
			if tile == GridMap2D.TileType.WALL:
				col = Color("#64748b")
			elif tile == GridMap2D.TileType.COVER:
				col = Color("#78350f")
			elif tile == GridMap2D.TileType.BARREL:
				col = Color("#dc2626")
			elif tile == GridMap2D.TileType.EXIT:
				col = Color("#0284c7")
			elif tile == GridMap2D.TileType.MED_STATION:
				col = Color("#16a34a")
			elif tile == GridMap2D.TileType.WORKBENCH:
				col = Color("#d97706")
			elif tile == GridMap2D.TileType.ACID:
				col = Color("#84cc16")
			else:
				col = Color("#1e293b")

			if not is_vis:
				col = col.darkened(0.5)
			draw_rect(Rect2(draw_pos - Vector2(map_scale * 0.5, map_scale * 0.5), Vector2(map_scale, map_scale)), col)

	# Draw actors
	for a in sim.actors:
		if a.is_dead:
			continue
		if a.is_player():
			var offset := (Vector2(a.grid_pos) - Vector2(p_pos)) * map_scale
			draw_circle(center + offset, 3.5, Color("#00f0ff"))
		elif sim.fov.visible.get(a.grid_pos, false):
			var offset := (Vector2(a.grid_pos) - Vector2(p_pos)) * map_scale
			var col := Color("#ef4444")
			if a.kind == ActorEntity.Kind.MUTANT_SWARMER:
				col = Color("#84cc16")
			elif a.kind == ActorEntity.Kind.MINI_BOSS:
				col = Color("#d946ef")
			elif a.kind == ActorEntity.Kind.TURRET:
				col = Color("#38bdf8") if a.is_hacked else Color("#f97316")
			draw_circle(center + offset, 3.0, col)
