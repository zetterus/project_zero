class_name IsoView
extends Node2D

const TILE_W := 64.0
const TILE_H := 32.0

var sim: GameSimulation
var hovered_tile: Vector2i = Vector2i(-1, -1)
var targeted_actor: ActorEntity = null
var _vfx_lines: Array[Dictionary] = []
var _vfx_rings: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []
var _blood_decals: Array[Vector2i] = []


static func grid_to_iso(pos: Vector2i) -> Vector2:
	var sx := (pos.x - pos.y) * (TILE_W * 0.5)
	var sy := (pos.x + pos.y) * (TILE_H * 0.5)
	return Vector2(sx, sy)


static func iso_to_grid(world_pos: Vector2) -> Vector2i:
	var half_w := TILE_W * 0.5
	var half_h := TILE_H * 0.5
	var gx := (world_pos.x / half_w + world_pos.y / half_h) * 0.5
	var gy := (world_pos.y / half_h - world_pos.x / half_w) * 0.5
	return Vector2i(roundi(gx), roundi(gy))


func bind_simulation(p_sim: GameSimulation) -> void:
	sim = p_sim
	_blood_decals.clear()
	sim.state_changed.connect(queue_redraw)
	sim.effect_slash.connect(_on_slash)
	sim.effect_shot.connect(_on_shot)
	sim.effect_explosion.connect(_on_explosion)
	sim.effect_damage.connect(_on_damage)
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	for i in range(_vfx_lines.size() - 1, -1, -1):
		_vfx_lines[i]["ttl"] -= delta
		if _vfx_lines[i]["ttl"] <= 0.0:
			_vfx_lines.remove_at(i)
		dirty = true
	for i in range(_vfx_rings.size() - 1, -1, -1):
		_vfx_rings[i]["ttl"] -= delta
		if _vfx_rings[i]["ttl"] <= 0.0:
			_vfx_rings.remove_at(i)
		dirty = true
	for i in range(_floating_texts.size() - 1, -1, -1):
		_floating_texts[i]["ttl"] -= delta
		_floating_texts[i]["offset_y"] -= 26.0 * delta
		if _floating_texts[i]["ttl"] <= 0.0:
			_floating_texts.remove_at(i)
		dirty = true
	if dirty:
		queue_redraw()


func _on_slash(origin: Vector2i, target: Vector2i) -> void:
	_vfx_lines.append({
		"from": grid_to_iso(origin) + Vector2(0, -12),
		"to": grid_to_iso(target) + Vector2(0, -12),
		"color": Color(0.0, 0.94, 1.0),
		"width": 5.0,
		"ttl": 0.18,
	})


func _on_shot(origin: Vector2i, target: Vector2i) -> void:
	_vfx_lines.append({
		"from": grid_to_iso(origin) + Vector2(0, -14),
		"to": grid_to_iso(target) + Vector2(0, -14),
		"color": Color(1.0, 0.85, 0.25),
		"width": 2.5,
		"ttl": 0.14,
	})


func _on_explosion(center: Vector2i, radius: int) -> void:
	_vfx_rings.append({
		"pos": grid_to_iso(center),
		"radius": float(radius) * TILE_W * 0.65,
		"color": Color(1.0, 0.35, 0.15, 0.8),
		"ttl": 0.28,
	})


func _on_damage(pos: Vector2i, amount: int, color: Color) -> void:
	var is_heal := color.is_equal_approx(Color(0.3, 1.0, 0.5))
	if not is_heal and not _blood_decals.has(pos):
		_blood_decals.append(pos)
	_floating_texts.append({
		"pos": grid_to_iso(pos) + Vector2(-8, -28),
		"text": ("+%d" if is_heal else "-%d") % amount,
		"color": color,
		"offset_y": 0.0,
		"ttl": 0.65,
	})


func _draw() -> void:
	if sim == null or sim.map == null:
		return

	# Draw floor tiles and blood decals in isometric painter's order (x + y)
	for sum_xy in range(0, sim.map.width + sim.map.height - 1):
		for x in range(sim.map.width):
			var y := sum_xy - x
			if y < 0 or y >= sim.map.height:
				continue
			var pos := Vector2i(x, y)
			if not sim.fov.explored.get(pos, false):
				continue
			var is_vis: bool = sim.fov.visible.get(pos, false)
			_draw_floor_tile(pos, is_vis)

	# Draw hovered tile outline
	if sim.map.in_bounds(hovered_tile) and sim.fov.explored.get(hovered_tile, false):
		var pts := _diamond_points(grid_to_iso(hovered_tile))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.0, 0.94, 1.0, 0.85), 2.0)

	# Draw keyboard Tab-target reticle and line of fire (only while run is active)
	if sim.is_run_active() and targeted_actor != null and not targeted_actor.is_dead and sim.fov.visible.get(targeted_actor.grid_pos, false):
		var t_iso := grid_to_iso(targeted_actor.grid_pos)
		var p_iso := grid_to_iso(sim.player.grid_pos)
		var has_los := FovCalculator.has_line_of_sight(sim.map, sim.player.grid_pos, targeted_actor.grid_pos)
		var in_range := sim.player.grid_pos.distance_to(targeted_actor.grid_pos) <= float(sim.player.ranged_range)
		var ret_col := Color(1.0, 0.3, 0.2, 0.95) if (has_los and in_range) else Color(1.0, 0.75, 0.2, 0.65)
		draw_dashed_line(p_iso + Vector2(0, -14), t_iso + Vector2(0, -14), ret_col, 1.5, 6.0)
		var r_pts := _diamond_points(t_iso)
		r_pts.append(r_pts[0])
		draw_polyline(r_pts, ret_col, 2.5)
		draw_circle(t_iso + Vector2(0, -16), 14.0, ret_col, false, 1.5)

	# Draw 2.5D objects and actors sorted by (x + y)
	for sum_xy in range(0, sim.map.width + sim.map.height - 1):
		for x in range(sim.map.width):
			var y := sum_xy - x
			if y < 0 or y >= sim.map.height:
				continue
			var pos := Vector2i(x, y)
			if not sim.fov.explored.get(pos, false):
				continue
			var is_vis: bool = sim.fov.visible.get(pos, false)
			_draw_tile_object(pos, is_vis)
			if is_vis and sim.floor_loot.has(pos):
				_draw_loot_item(pos, sim.floor_loot[pos])
			if is_vis:
				var actor := sim.get_actor_at(pos)
				if actor != null:
					_draw_actor(actor)

	# Draw VFX
	for l in _vfx_lines:
		draw_line(l["from"], l["to"], l["color"], l["width"])
	for r in _vfx_rings:
		draw_circle(r["pos"], r["radius"] * (1.0 - r["ttl"]), r["color"])
	var font := ThemeDB.fallback_font
	for ft in _floating_texts:
		draw_string(font, ft["pos"] + Vector2(0, ft["offset_y"]), ft["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ft["color"])


func _diamond_points(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0, -TILE_H * 0.5),
		center + Vector2(TILE_W * 0.5, 0),
		center + Vector2(0, TILE_H * 0.5),
		center + Vector2(-TILE_W * 0.5, 0),
	])


func _draw_floor_tile(pos: Vector2i, is_vis: bool) -> void:
	var c := grid_to_iso(pos)
	var pts := _diamond_points(c)
	var tile := sim.map.get_tile(pos)
	var b := sim.biome_data
	var fa := Color(str(b.get("floor_a", "#1f242d")))
	var fb := Color(str(b.get("floor_b", "#1a1e26")))
	var fill := fa if (pos.x + pos.y) % 2 == 0 else fb
	if tile == GridMap2D.TileType.EXIT:
		fill = Color("#0c4a6e")
	elif tile == GridMap2D.TileType.MED_STATION:
		fill = Color("#14532d")
	elif tile == GridMap2D.TileType.WORKBENCH:
		fill = Color("#78350f")
	elif tile == GridMap2D.TileType.ACID:
		fill = Color(str(b.get("acid", "#4d7c0f")))
	if not is_vis:
		fill = fill.darkened(0.55)
	draw_colored_polygon(pts, fill)

	var grid_line := pts.duplicate()
	grid_line.append(pts[0])
	draw_polyline(grid_line, Color(1, 1, 1, 0.08 if is_vis else 0.03), 1.0)

	if _blood_decals.has(pos):
		draw_circle(c + Vector2(0, 1), 6.0, Color("#6b141a") if is_vis else Color("#3a0b0e"))


func _draw_tile_object(pos: Vector2i, is_vis: bool) -> void:
	var tile := sim.map.get_tile(pos)
	if tile == GridMap2D.TileType.FLOOR or tile == GridMap2D.TileType.EXIT:
		return
	var c := grid_to_iso(pos)
	var dim := 1.0 if is_vis else 0.45

	var b := sim.biome_data
	if tile == GridMap2D.TileType.WALL:
		_draw_iso_box(
			c,
			28.0,
			Color(str(b.get("wall_left", "#3a404d"))) * dim,
			Color(str(b.get("wall_right", "#292d36"))) * dim,
			Color(str(b.get("wall_top", "#4b5263"))) * dim
		)
	elif tile == GridMap2D.TileType.COVER:
		_draw_iso_box(
			c,
			13.0,
			Color(str(b.get("cover_left", "#57463b"))) * dim,
			Color(str(b.get("cover_right", "#3e3129"))) * dim,
			Color(str(b.get("cover_top", "#6f5b4e"))) * dim
		)
	elif tile == GridMap2D.TileType.BARREL:
		_draw_iso_box(c, 14.0, Color("#b91c1c") * dim, Color("#7f1d1d") * dim, Color("#ef4444") * dim)


func _draw_iso_box(base: Vector2, h: float, left_col: Color, right_col: Color, top_col: Color) -> void:
	var hw := TILE_W * 0.46
	var hh := TILE_H * 0.46
	var b_n := base + Vector2(0, -hh)
	var b_e := base + Vector2(hw, 0)
	var b_s := base + Vector2(0, hh)
	var b_w := base + Vector2(-hw, 0)
	var up := Vector2(0, -h)

	draw_colored_polygon(PackedVector2Array([b_w, b_s, b_s + up, b_w + up]), left_col)
	draw_colored_polygon(PackedVector2Array([b_s, b_e, b_e + up, b_s + up]), right_col)
	draw_colored_polygon(PackedVector2Array([b_n + up, b_e + up, b_s + up, b_w + up]), top_col)


func _draw_loot_item(pos: Vector2i, loot: Dictionary) -> void:
	var c := grid_to_iso(pos)
	var kind := str(loot.get("kind", ""))
	var col := Color("#4ade80") if kind == "STIM" else (Color("#fbbf24") if kind == "IMPLANT" else Color("#38bdf8"))
	draw_rect(Rect2(c.x - 6, c.y - 6, 12, 8), col)
	draw_rect(Rect2(c.x - 6, c.y - 6, 12, 8), Color.WHITE, false, 1.0)


func _draw_actor(actor: ActorEntity) -> void:
	var c := grid_to_iso(actor.grid_pos)
	var body_col := Color("#00f0ff")
	var scale_mult := 1.0
	if actor.kind == ActorEntity.Kind.MUTANT_SWARMER:
		body_col = Color("#7cff00")
	elif actor.kind == ActorEntity.Kind.CORP_SHOOTER:
		body_col = Color("#ff2a55")
	elif actor.kind == ActorEntity.Kind.MINI_BOSS:
		body_col = Color("#d946ef")
		scale_mult = 1.35
	elif actor.kind == ActorEntity.Kind.TURRET:
		body_col = Color("#38bdf8") if actor.is_hacked else Color("#f97316")

	# Shadow
	draw_circle(c + Vector2(0, 2), 9.0 * scale_mult, Color(0, 0, 0, 0.45))
	# Body capsule
	var w := 14.0 * scale_mult
	var h := 22.0 * scale_mult
	draw_rect(Rect2(c.x - w * 0.5, c.y - h - 2, w, h), body_col.darkened(0.2))
	draw_circle(c + Vector2(0, -h - 2), 7.0 * scale_mult, body_col)
	# HP bar above head
	var hp_ratio := clampf(float(actor.hp) / float(actor.max_hp), 0.0, 1.0)
	draw_rect(Rect2(c.x - 12 * scale_mult, c.y - h - 14, 24 * scale_mult, 4), Color(0.1, 0.1, 0.1, 0.85))
	draw_rect(Rect2(c.x - 12 * scale_mult, c.y - h - 14, 24.0 * scale_mult * hp_ratio, 4), body_col)
