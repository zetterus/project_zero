extends Node2D

var sim: GameSimulation
var input_config: InputConfig
var iso_view: IsoView
var camera: Camera2D
var hud: GreyboxHud
var body_screen: BodyScreen
var class_select: ClassSelectScreen
var help_overlay: HelpOverlay
var debug_panel: DebugPanel
var current_class_id: String = "kenji"
var targeted_actor: ActorEntity = null
var _current_theme: Theme


func _ready() -> void:
	_current_theme = UiTheme.build_theme()
	get_tree().root.theme = _current_theme
	input_config = InputConfig.new()

	iso_view = IsoView.new()
	add_child(iso_view)

	camera = Camera2D.new()
	camera.enabled = true
	camera.zoom = Vector2(1.25, 1.25)
	add_child(camera)

	hud = GreyboxHud.new()
	add_child(hud)
	hud.bind_input_config(input_config)

	body_screen = BodyScreen.new()
	add_child(body_screen)
	hud.body_screen_requested.connect(body_screen.toggle)
	hud.skill_bar.stim_requested.connect(func(): sim.use_stim())
	hud.skill_bar.skill_requested.connect(_use_skill_by_index)
	hud.class_select_requested.connect(_open_class_select)

	class_select = ClassSelectScreen.new()
	add_child(class_select)
	class_select.class_chosen.connect(_on_class_chosen)

	help_overlay = HelpOverlay.new()
	add_child(help_overlay)
	help_overlay.bind_input_config(input_config)
	hud.help_held.connect(func(held: bool): help_overlay.visible = held)

	debug_panel = DebugPanel.new()
	add_child(debug_panel)
	debug_panel.bind_input_config(input_config)
	debug_panel.bindings_changed.connect(_on_bindings_changed)
	debug_panel.theme_changed.connect(_apply_theme_to_all)

	_apply_theme_to_all(_current_theme)
	_start_new_run(current_class_id)


func _apply_theme_to_all(new_theme: Theme) -> void:
	_current_theme = new_theme
	UiTheme.apply_to_canvas_layer(hud, new_theme)
	UiTheme.apply_to_canvas_layer(body_screen, new_theme)
	UiTheme.apply_to_canvas_layer(class_select, new_theme)
	UiTheme.apply_to_canvas_layer(help_overlay, new_theme)
	UiTheme.apply_to_canvas_layer(debug_panel, new_theme)


func _on_bindings_changed() -> void:
	hud.refresh_key_labels()
	help_overlay.refresh()


func _open_class_select() -> void:
	class_select.visible = true


func _on_class_chosen(class_id: String) -> void:
	current_class_id = class_id
	_start_new_run(class_id)


func _start_new_run(class_id: String = "kenji") -> void:
	targeted_actor = null
	sim = GameSimulation.new()
	sim.log_message.connect(hud.append_log)
	sim.state_changed.connect(_on_state_changed)
	iso_view.bind_simulation(sim)
	sim.start_new_run(class_id)
	body_screen.bind_simulation(sim)
	hud.update_stats(sim)
	_center_camera()


func _on_state_changed() -> void:
	_validate_target()
	hud.update_stats(sim)
	_center_camera()


func _center_camera() -> void:
	if sim != null and sim.player != null:
		camera.position = IsoView.grid_to_iso(sim.player.grid_pos)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and debug_panel != null and debug_panel.visible and debug_panel.is_rebinding:
		if debug_panel.handle_rebind_event(event):
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := InputConfig.normalize_event_key(event)

		# 2. Always allow F12 / ~ to toggle DebugPanel (open AND close)
		if event.pressed and not event.echo and (key == KEY_F12 or key == KEY_QUOTELEFT):
			debug_panel.toggle()
			get_viewport().set_input_as_handled()
			return

		# 3. Hold '?' to show HelpOverlay (layout-independent via unicode + physical slash)
		if not event.echo:
			if InputConfig.is_help_key(event):
				help_overlay.visible = event.pressed
				get_viewport().set_input_as_handled()
				return
			if not event.pressed and help_overlay.visible and (key == KEY_SLASH or key == KEY_7 or event.keycode == KEY_QUESTION):
				help_overlay.visible = false
				get_viewport().set_input_as_handled()
				return

		# 4. Toggle Cyber-Doc / Implants
		var early_action := input_config.get_action_for_key(key)
		if event.pressed and not event.echo and early_action == "implants" and not class_select.visible and not debug_panel.visible:
			body_screen.toggle()
			get_viewport().set_input_as_handled()
			return

	# Block gameplay input while modal overlays are visible
	if class_select.visible or body_screen.visible or debug_panel.visible:
		if body_screen.visible and event is InputEventKey and event.pressed and not event.echo and InputConfig.normalize_event_key(event) == KEY_ESCAPE:
			body_screen.toggle()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var world_pos := iso_view.get_local_mouse_position()
		var tile := IsoView.iso_to_grid(world_pos)
		if tile != iso_view.hovered_tile:
			iso_view.hovered_tile = tile
			iso_view.queue_redraw()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var tile := IsoView.iso_to_grid(iso_view.get_local_mouse_position())
		if sim.map.in_bounds(tile):
			var delta := tile - sim.player.grid_pos
			if absi(delta.x) <= 1 and absi(delta.y) <= 1 and delta != Vector2i.ZERO:
				sim.try_player_move_or_melee(delta)
			else:
				sim.try_player_ranged_attack(tile)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key := InputConfig.normalize_event_key(event)
		if key == KEY_ESCAPE:
			_set_target(null)
			return
		var action := input_config.get_action_for_key(key)
		if action == "":
			return
		if InputConfig.MOVE_DIRS.has(action):
			sim.try_player_move_or_melee(InputConfig.MOVE_DIRS[action])
			get_viewport().set_input_as_handled()
			return
		match action:
			"wait":
				sim.player_wait()
			"skill_1":
				_use_skill_by_index(0)
			"skill_2":
				_use_skill_by_index(1)
			"stim":
				sim.use_stim()
			"target":
				_cycle_target()
			"fire":
				_fire_at_target()
			"hack":
				_hack_target()
			"class_select":
				_open_class_select()
		get_viewport().set_input_as_handled()


func _get_visible_enemies_sorted() -> Array[ActorEntity]:
	var list: Array[ActorEntity] = []
	for a in sim.actors:
		if a.is_dead or a.is_player():
			continue
		if sim.fov.visible.get(a.grid_pos, false):
			list.append(a)
	list.sort_custom(func(a: ActorEntity, b: ActorEntity) -> bool:
		return sim.player.grid_pos.distance_squared_to(a.grid_pos) < sim.player.grid_pos.distance_squared_to(b.grid_pos)
	)
	return list


func _cycle_target() -> void:
	var enemies := _get_visible_enemies_sorted()
	if enemies.is_empty():
		_set_target(null)
		hud.append_log("Нет видимых целей.")
		return
	if targeted_actor == null or not enemies.has(targeted_actor):
		_set_target(enemies[0])
	else:
		var idx := (enemies.find(targeted_actor) + 1) % enemies.size()
		_set_target(enemies[idx])
	hud.append_log("Цель: %s (HP %d/%d)" % [targeted_actor.actor_name, targeted_actor.hp, targeted_actor.max_hp])


func _fire_at_target() -> void:
	_validate_target()
	if targeted_actor == null:
		var enemies := _get_visible_enemies_sorted()
		if enemies.is_empty():
			hud.append_log("Нет видимых целей для выстрела.")
			return
		_set_target(enemies[0])
	sim.try_player_ranged_attack(targeted_actor.grid_pos)


func _validate_target() -> void:
	if targeted_actor != null and (targeted_actor.is_dead or not sim.fov.visible.get(targeted_actor.grid_pos, false)):
		_set_target(null)


func _set_target(actor: ActorEntity) -> void:
	targeted_actor = actor
	iso_view.targeted_actor = actor
	iso_view.queue_redraw()


func _use_skill_by_index(idx: int) -> void:
	_validate_target()
	var target_pos := targeted_actor.grid_pos if targeted_actor != null else iso_view.hovered_tile
	if not sim.map.in_bounds(target_pos):
		target_pos = sim.player.grid_pos
	sim.try_use_skill(idx, target_pos)


func _hack_target() -> void:
	_validate_target()
	var target_pos := targeted_actor.grid_pos if targeted_actor != null else iso_view.hovered_tile
	sim.try_hack_target(target_pos)
