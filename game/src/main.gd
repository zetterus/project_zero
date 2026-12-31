extends Node2D

var sim: GameSimulation
var meta: MetaProgress
var input_config: InputConfig
var iso_view: IsoView
var camera: Camera2D
var hud: GreyboxHud
var body_screen: BodyScreen
var hub_screen: HubScreen
var run_summary: RunSummaryScreen
var help_overlay: HelpOverlay
var debug_panel: DebugPanel
var current_class_id: String = "kenji"
var current_contract: Dictionary = {}
var targeted_actor: ActorEntity = null
var _current_theme: Theme


func _ready() -> void:
	GameData.ensure_loaded()
	_current_theme = UiTheme.build_theme()
	get_tree().root.theme = _current_theme
	input_config = InputConfig.new()
	meta = MetaProgress.new()
	current_contract = GameData.get_contract_by_id("kuroda_raid")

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
	hud.skill_bar.stim_requested.connect(func():
		if sim != null and sim.is_run_active():
			sim.use_stim()
	)
	hud.skill_bar.skill_requested.connect(_use_skill_by_index)
	hud.class_select_requested.connect(_open_hub)

	hub_screen = HubScreen.new()
	add_child(hub_screen)
	hub_screen.bind_meta(meta)
	hub_screen.launch_run_requested.connect(_on_launch_run)

	run_summary = RunSummaryScreen.new()
	add_child(run_summary)
	run_summary.return_to_hub_requested.connect(_open_hub)
	run_summary.retry_run_requested.connect(func(): _start_new_run(current_class_id, current_contract))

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
	_start_new_run(current_class_id, current_contract)
	hub_screen.visible = true


func _apply_theme_to_all(new_theme: Theme) -> void:
	_current_theme = new_theme
	UiTheme.apply_to_canvas_layer(hud, new_theme)
	UiTheme.apply_to_canvas_layer(body_screen, new_theme)
	UiTheme.apply_to_canvas_layer(hub_screen, new_theme)
	UiTheme.apply_to_canvas_layer(run_summary, new_theme)
	UiTheme.apply_to_canvas_layer(help_overlay, new_theme)
	UiTheme.apply_to_canvas_layer(debug_panel, new_theme)


func _on_bindings_changed() -> void:
	hud.refresh_key_labels()
	help_overlay.refresh()


func _open_hub() -> void:
	_set_target(null)
	body_screen.visible = false
	run_summary.visible = false
	hub_screen.refresh()
	hub_screen.visible = true


func _on_launch_run(class_id: String, contract: Dictionary) -> void:
	current_class_id = class_id
	current_contract = contract
	_start_new_run(class_id, contract)


func _start_new_run(class_id: String = "kenji", contract: Dictionary = {}) -> void:
	_set_target(null)
	run_summary.visible = false
	body_screen.visible = false
	sim = GameSimulation.new()
	sim.log_message.connect(hud.append_log)
	sim.state_changed.connect(_on_state_changed)
	sim.run_finished.connect(_on_run_finished)
	iso_view.bind_simulation(sim)
	sim.start_new_run(class_id, contract, meta)
	body_screen.bind_simulation(sim)
	hud.update_stats(sim)
	_center_camera()


func _on_run_finished(summary: Dictionary) -> void:
	_set_target(null)
	body_screen.visible = false
	meta.record_run_result(summary)
	hub_screen.refresh()
	run_summary.show_summary(summary)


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

		# Always allow F12 / ~ to toggle DebugPanel (open AND close)
		if event.pressed and not event.echo and (key == KEY_F12 or key == KEY_QUOTELEFT):
			debug_panel.toggle()
			get_viewport().set_input_as_handled()
			return

		# Hold '?' to show HelpOverlay
		if not event.echo:
			if InputConfig.is_help_key(event):
				help_overlay.visible = event.pressed
				get_viewport().set_input_as_handled()
				return
			if not event.pressed and help_overlay.visible and (key == KEY_SLASH or key == KEY_7 or event.keycode == KEY_QUESTION):
				help_overlay.visible = false
				get_viewport().set_input_as_handled()
				return

		# Toggle Cyber-Doc / Implants (only during active run)
		var early_action := input_config.get_action_for_key(key)
		if event.pressed and not event.echo and early_action == "implants" and sim.is_run_active() and not hub_screen.visible and not run_summary.visible and not debug_panel.visible:
			body_screen.toggle()
			get_viewport().set_input_as_handled()
			return

	# Allow R on summary screen to restart quickly
	if run_summary.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var rkey := InputConfig.normalize_event_key(event)
			if input_config.get_action_for_key(rkey) == "class_select":
				_start_new_run(current_class_id, current_contract)
				get_viewport().set_input_as_handled()
		return

	# Block gameplay input while modal overlays are visible
	if hub_screen.visible or body_screen.visible or debug_panel.visible:
		if body_screen.visible and event is InputEventKey and event.pressed and not event.echo and InputConfig.normalize_event_key(event) == KEY_ESCAPE:
			body_screen.toggle()
			get_viewport().set_input_as_handled()
		return

	# Block all combat/targeting/movement input when the run has ended (dead or victory)
	if sim == null or not sim.is_run_active():
		_set_target(null)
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
				_open_hub()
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
	if sim == null or not sim.is_run_active():
		_set_target(null)
		return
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
	if sim == null or not sim.is_run_active():
		return
	_validate_target()
	if targeted_actor == null:
		var enemies := _get_visible_enemies_sorted()
		if enemies.is_empty():
			hud.append_log("Нет видимых целей для выстрела.")
			return
		_set_target(enemies[0])
	sim.try_player_ranged_attack(targeted_actor.grid_pos)


func _validate_target() -> void:
	if sim == null or not sim.is_run_active():
		_set_target(null)
		return
	if targeted_actor != null and (targeted_actor.is_dead or not sim.fov.visible.get(targeted_actor.grid_pos, false)):
		_set_target(null)


func _set_target(actor: ActorEntity) -> void:
	targeted_actor = actor
	if iso_view != null:
		iso_view.targeted_actor = actor
		iso_view.queue_redraw()


func _use_skill_by_index(idx: int) -> void:
	if sim == null or not sim.is_run_active():
		return
	_validate_target()
	var target_pos := targeted_actor.grid_pos if targeted_actor != null else iso_view.hovered_tile
	if not sim.map.in_bounds(target_pos):
		target_pos = sim.player.grid_pos
	sim.try_use_skill(idx, target_pos)


func _hack_target() -> void:
	if sim == null or not sim.is_run_active():
		return
	_validate_target()
	var target_pos := targeted_actor.grid_pos if targeted_actor != null else iso_view.hovered_tile
	sim.try_hack_target(target_pos)
