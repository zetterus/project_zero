class_name GameSimulation
extends RefCounted

signal state_changed
signal run_finished(summary: Dictionary)
signal log_message(text: String)
signal effect_slash(origin: Vector2i, target: Vector2i)
signal effect_shot(origin: Vector2i, target: Vector2i)
signal effect_explosion(center: Vector2i, radius: int)
signal effect_damage(pos: Vector2i, amount: int, color: Color)

const MAX_FLOOR := 2

var map: GridMap2D
var fov: FovCalculator
var scheduler: TurnScheduler
var cybernetics: CyberneticsSystem
var rng := RandomNumberGenerator.new()

var actors: Array[ActorEntity] = []
var floor_loot: Dictionary = {} # Vector2i -> Dictionary
var player: ActorEntity
var selected_class_id: String = "kenji"
var skill_ids: Array[String] = []
var skill_cooldowns: Dictionary = {} # skill_id -> int
var current_floor: int = 1
var stims: int = 2
var credits: int = 40
var contract_data: Dictionary = {}
var biome_data: Dictionary = {}
var player_turns: int = 0
var waiting_for_player: bool = false
var game_over: bool = false
var level_cleared: bool = false
var _run_finished_emitted: bool = false
var _next_id: int = 1

# Run statistics
var stats_kills: int = 0
var stats_bosses_killed: int = 0
var stats_turrets_hacked: int = 0
var stats_barrels_exploded: int = 0
var stats_damage_dealt: int = 0
var stats_damage_taken: int = 0
var stats_healing_done: int = 0
var stats_implants_found: int = 0
var stats_chips_found: int = 0
var stats_stims_found: int = 0
var stats_credits_earned: int = 0
var stats_upgrades_done: int = 0
var stats_max_floor: int = 1
var stats_start_msec: int = 0
var stats_end_msec: int = 0
var stats_cause_of_death: String = ""
var _last_attacker_name: String = ""


func start_new_run(class_id: String = "kenji", p_contract: Dictionary = {}, meta: MetaProgress = null) -> void:
	GameData.ensure_loaded()
	selected_class_id = class_id
	contract_data = p_contract if not p_contract.is_empty() else GameData.get_contract_by_id("kuroda_raid")
	biome_data = GameData.get_biome_by_id(str(contract_data.get("biome", "bunker")))
	var cls := GameData.get_class_by_id(class_id)

	rng.randomize()
	cybernetics = CyberneticsSystem.new()
	cybernetics.load_catalogs()
	cybernetics.reset_for_run(rng)

	var bonus_hp := meta.get_bonus_hp() if meta != null else 0
	var bonus_credits := meta.get_bonus_credits() if meta != null else 0
	var bonus_stims := meta.get_bonus_stims() if meta != null else 0

	current_floor = 1
	stims = 2 + bonus_stims
	credits = 40 + bonus_credits
	player_turns = 0
	game_over = false
	level_cleared = false
	_run_finished_emitted = false
	_next_id = 1

	# Reset run stats
	stats_kills = 0
	stats_bosses_killed = 0
	stats_turrets_hacked = 0
	stats_barrels_exploded = 0
	stats_damage_dealt = 0
	stats_damage_taken = 0
	stats_healing_done = 0
	stats_implants_found = 0
	stats_chips_found = 0
	stats_stims_found = 0
	stats_credits_earned = 0
	stats_upgrades_done = 0
	stats_max_floor = 1
	stats_start_msec = Time.get_ticks_msec()
	stats_end_msec = 0
	stats_cause_of_death = ""
	_last_attacker_name = ""

	var p_name: String = cls.get("name", "Фрилансер")
	var p_hp: int = int(cls.get("hp", 65)) + bonus_hp
	var p_spd: int = int(cls.get("speed", 100))
	player = ActorEntity.new(_next_id, p_name, ActorEntity.Kind.PLAYER, Vector2i.ZERO, p_hp, p_spd)
	_next_id += 1
	player.base_armor = int(cls.get("armor", 0))

	var mw: Dictionary = GameData.weapons.get(cls.get("melee_weapon", "katana"), {})
	player.base_melee_damage = int(mw.get("damage", 16))
	player.melee_cost = int(mw.get("cost", 80))
	player.melee_cleave = bool(mw.get("cleave", true))
	player.melee_weapon_name = str(mw.get("name", "Клинок"))

	var rw: Dictionary = GameData.weapons.get(cls.get("ranged_weapon", "smg_pistol"), {})
	player.base_ranged_damage = int(rw.get("damage", 11))
	player.base_ranged_range = int(rw.get("range", 7))
	player.ranged_cost = int(rw.get("cost", 100))
	player.ranged_weapon_name = str(rw.get("name", "Пистолет"))

	skill_ids.clear()
	skill_cooldowns.clear()
	for sid in cls.get("skills", []):
		var s_str := str(sid)
		skill_ids.append(s_str)
		skill_cooldowns[s_str] = 0

	sync_player_cybernetics()

	_generate_floor(current_floor)
	log_message.emit("Контракт: %s | Биом: %s." % [str(contract_data.get("title", "Рейд")), str(biome_data.get("name", "Бункер"))])
	log_message.emit("Мутатор: %s. Зажмите [?] для справки." % str(contract_data.get("mutator_name", "—")))
	_advance_until_player()


func is_run_active() -> bool:
	return not game_over and not level_cleared


func sync_player_cybernetics() -> void:
	if player == null or cybernetics == null:
		return
	player.apply_cybernetics(cybernetics.get_total_mods())
	state_changed.emit()


func _generate_floor(floor_num: int) -> void:
	fov = FovCalculator.new()
	scheduler = TurnScheduler.new()
	actors.clear()
	floor_loot.clear()

	var gen := DungeonGenerator.generate_level(26, 20, floor_num, rng, biome_data, contract_data)
	map = gen["map"]
	player.grid_pos = gen["player_spawn"]
	player.energy = TurnScheduler.ACTION_THRESHOLD
	actors.append(player)
	scheduler.add_actor(player)

	var hp_mult := float(contract_data.get("enemy_hp_mult", 1.0))
	var turret_chance := float(biome_data.get("turret_chance", 0.15)) + float(contract_data.get("turret_bonus_chance", 0.0))
	var shooter_chance := float(biome_data.get("shooter_chance", 0.33))
	var turret_dmg_bonus := int(contract_data.get("turret_damage_bonus", 0))

	for ep in gen["enemy_spawns"]:
		var r := rng.randf()
		if r < turret_chance:
			var t_hp := int(round((26 + floor_num * 4) * hp_mult))
			var t := _spawn_actor("Авто-турель", ActorEntity.Kind.TURRET, ep, t_hp, 100)
			t.ranged_damage = 10 + floor_num * 2 + turret_dmg_bonus
			t.armor = 2
		elif r < turret_chance + shooter_chance:
			var s_hp := int(round((24 + floor_num * 5) * hp_mult))
			_spawn_actor("Корп-стрелок", ActorEntity.Kind.CORP_SHOOTER, ep, s_hp, 95)
		else:
			var m_hp := int(round((20 + floor_num * 4) * hp_mult))
			_spawn_actor("Мутант-роевик", ActorEntity.Kind.MUTANT_SWARMER, ep, m_hp, 100)

	var boss_pos: Vector2i = gen["boss_spawn"]
	if boss_pos != Vector2i(-1, -1):
		var boss_spot := _find_nearby_free(boss_pos)
		var b_hp := int(round(85 * hp_mult))
		var boss := _spawn_actor("Кибер-Громила [БОСС]", ActorEntity.Kind.MINI_BOSS, boss_spot, b_hp, 90)
		boss.base_melee_damage = 18
		boss.melee_damage = 18
		boss.base_ranged_damage = 14
		boss.ranged_damage = 14
		boss.armor = 2

	for lp in gen["loot_spawns"]:
		var item := cybernetics.roll_random_loot(rng)
		if not item.is_empty():
			floor_loot[lp] = item

	fov.compute_fov(map, player.grid_pos)


func _find_nearby_free(pos: Vector2i) -> Vector2i:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := pos + Vector2i(dx, dy)
			if map.is_walkable(p) and get_actor_at(p) == null and p != player.grid_pos:
				return p
	return pos


func _spawn_actor(p_name: String, kind: int, pos: Vector2i, hp: int, spd: int) -> ActorEntity:
	var actor := ActorEntity.new(_next_id, p_name, kind, pos, hp, spd)
	_next_id += 1
	actors.append(actor)
	scheduler.add_actor(actor)
	return actor


func get_actor_at(pos: Vector2i) -> ActorEntity:
	for a in actors:
		if not a.is_dead and a.grid_pos == pos:
			return a
	return null


func try_player_move_or_melee(dir: Vector2i) -> void:
	if not waiting_for_player or not is_run_active():
		return
	var target := player.grid_pos + dir
	var occupant := get_actor_at(target)
	if occupant != null and not occupant.is_player():
		_perform_melee_cleave(player, dir)
		player.energy -= player.melee_cost
		_end_player_turn()
		return

	var tile := map.get_tile(target)
	if tile == GridMap2D.TileType.BARREL or tile == GridMap2D.TileType.COVER:
		_damage_tile_at(target, player.melee_damage)
		player.energy -= player.melee_cost
		_end_player_turn()
		return

	if map.is_walkable(target) and occupant == null:
		player.grid_pos = target
		player.energy -= 100
		_check_pickup_loot(target)
		if tile == GridMap2D.TileType.ACID:
			_apply_acid_damage(player)
		elif tile == GridMap2D.TileType.MED_STATION:
			if player.hp < player.max_hp:
				var healed := mini(35, player.max_hp - player.hp)
				player.hp += healed
				stats_healing_done += healed
				map.set_tile(target, GridMap2D.TileType.FLOOR)
				effect_damage.emit(target, healed, Color(0.3, 1.0, 0.5))
				log_message.emit("Мед-станция: восстановлено +%d HP." % healed)
			else:
				log_message.emit("Мед-станция: здоровье уже полное.")
		elif tile == GridMap2D.TileType.WORKBENCH:
			if credits >= 30:
				credits -= 30
				stats_upgrades_done += 1
				player.base_melee_damage += 3
				player.base_ranged_damage += 3
				sync_player_cybernetics()
				map.set_tile(target, GridMap2D.TileType.FLOOR)
				log_message.emit("Верстак (-30 кр.): оружие улучшено (+3 ближ./дальн. урон)!")
			else:
				log_message.emit("Верстак: нужно 30 кредитов для апгрейда (есть %d)." % credits)
		elif tile == GridMap2D.TileType.EXIT:
			if current_floor < MAX_FLOOR:
				current_floor += 1
				stats_max_floor = maxi(stats_max_floor, current_floor)
				log_message.emit("Спуск на Этаж %d! Обнаружен Кибер-Громила." % current_floor)
				_generate_floor(current_floor)
				waiting_for_player = false
				_advance_until_player()
				return
			else:
				level_cleared = true
				waiting_for_player = false
				log_message.emit("ПОБЕДА! Запретная зона зачищена.")
				_emit_run_finished()
		_end_player_turn()


func _check_pickup_loot(pos: Vector2i) -> void:
	if not floor_loot.has(pos):
		return
	var loot: Dictionary = floor_loot[pos]
	floor_loot.erase(pos)
	var item: Dictionary = loot["item"]
	if loot["kind"] == "IMPLANT":
		cybernetics.implant_inventory.append(item)
		stats_implants_found += 1
		log_message.emit("Подобран имплант: %s" % item["name"])
	elif loot["kind"] == "CHIP":
		cybernetics.chip_inventory.append(item)
		stats_chips_found += 1
		log_message.emit("Подобран микрочип: %s" % item["name"])
	elif loot["kind"] == "STIM":
		stims += 1
		stats_stims_found += 1
		log_message.emit("Подобран мед-стимулятор (всего: %d)." % stims)


func use_stim() -> void:
	if not waiting_for_player or not is_run_active():
		return
	if stims <= 0:
		log_message.emit("Нет мед-стимуляторов!")
		return
	if player.hp >= player.max_hp:
		log_message.emit("Здоровье уже полное.")
		return
	stims -= 1
	var healed := mini(25, player.max_hp - player.hp)
	player.hp += healed
	stats_healing_done += healed
	player.energy -= 50
	effect_damage.emit(player.grid_pos, healed, Color(0.3, 1.0, 0.5))
	log_message.emit("Применён стимулятор: +%d HP." % healed)
	_end_player_turn()


func try_player_ranged_attack(target: Vector2i) -> void:
	if not waiting_for_player or not is_run_active():
		return
	if target == player.grid_pos:
		return
	if player.grid_pos.distance_to(target) > float(player.ranged_range):
		log_message.emit("Цель слишком далеко (макс. %d)." % player.ranged_range)
		return
	if not FovCalculator.has_line_of_sight(map, player.grid_pos, target):
		log_message.emit("Нет линии огня.")
		return

	_perform_ranged_shot(player, target)
	player.energy -= player.ranged_cost
	_end_player_turn()


func try_use_skill(skill_index: int, target_pos: Vector2i) -> void:
	if not waiting_for_player or not is_run_active():
		return
	if skill_index < 0 or skill_index >= skill_ids.size():
		return
	var sid := skill_ids[skill_index]
	var cd := int(skill_cooldowns.get(sid, 0))
	if cd > 0:
		log_message.emit("Навык на перезарядке (%d ход.)." % cd)
		return
	var sk: Dictionary = GameData.skills.get(sid, {})
	if sk.is_empty():
		return

	var tag := str(sk.get("tag", ""))
	if tag == "buff":
		player.buff_turns = int(sk.get("duration", 3))
		player.buff_armor = int(sk.get("armor_bonus", 0))
		player.buff_speed = int(sk.get("speed_bonus", 0))
		player.buff_damage = int(sk.get("damage_bonus", 0))
		sync_player_cybernetics()
		log_message.emit("Активирован навык: %s!" % sk["name"])
	elif tag == "self_aoe":
		var rad := int(sk.get("radius", 2))
		var dmg := int(sk.get("damage", 20))
		effect_explosion.emit(player.grid_pos, rad)
		for a in actors:
			if not a.is_dead and not a.is_player() and player.grid_pos.distance_to(a.grid_pos) <= float(rad) + 0.5:
				_apply_damage(a, dmg, Color(0.85, 0.4, 1.0))
		log_message.emit("Применён навык: %s!" % sk["name"])
	elif tag == "dash_aoe":
		var max_r := int(sk.get("range", 4))
		if player.grid_pos.distance_to(target_pos) > float(max_r) or not map.is_walkable(target_pos) or get_actor_at(target_pos) != null:
			log_message.emit("Выберите свободную клетку в радиусе %d." % max_r)
			return
		effect_slash.emit(player.grid_pos, target_pos)
		player.grid_pos = target_pos
		if map.get_tile(target_pos) == GridMap2D.TileType.ACID:
			_apply_acid_damage(player)
		if not is_run_active():
			_end_player_turn()
			return
		var dmg := int(sk.get("damage", 22))
		for a in actors:
			if not a.is_dead and not a.is_player() and player.grid_pos.distance_to(a.grid_pos) <= 1.5:
				_apply_damage(a, dmg, Color(0.0, 0.94, 1.0))
		log_message.emit("%s!" % sk["name"])
	elif tag == "aoe_blast":
		var max_r := int(sk.get("range", 6))
		if player.grid_pos.distance_to(target_pos) > float(max_r) or not FovCalculator.has_line_of_sight(map, player.grid_pos, target_pos):
			log_message.emit("Цель вне зоны видимости/дальности (%d)." % max_r)
			return
		effect_shot.emit(player.grid_pos, target_pos)
		_trigger_explosion(target_pos, int(sk.get("radius", 2)), int(sk.get("damage", 18)))
		log_message.emit("%s!" % sk["name"])
	elif tag == "snipe":
		var max_r := int(sk.get("range", 7))
		var target := get_actor_at(target_pos)
		if target == null or target.is_player() or player.grid_pos.distance_to(target_pos) > float(max_r) or not FovCalculator.has_line_of_sight(map, player.grid_pos, target_pos):
			log_message.emit("Нужна видимая цель в радиусе %d." % max_r)
			return
		effect_shot.emit(player.grid_pos, target_pos)
		_apply_damage(target, int(sk.get("damage", 26)), Color(0.9, 0.4, 1.0), true)
		log_message.emit("%s: %s!" % [sk["name"], target.actor_name])

	skill_cooldowns[sid] = int(sk.get("cooldown", 4))
	player.energy -= 100
	_end_player_turn()


func player_wait() -> void:
	if not waiting_for_player or not is_run_active():
		return
	player.energy -= 100
	_end_player_turn()


func _end_player_turn() -> void:
	if not is_run_active():
		waiting_for_player = false
		_emit_run_finished()
		state_changed.emit()
		return
	player_turns += 1
	for sid in skill_cooldowns.keys():
		if int(skill_cooldowns[sid]) > 0:
			skill_cooldowns[sid] = int(skill_cooldowns[sid]) - 1
	if player.buff_turns > 0:
		player.buff_turns -= 1
		if player.buff_turns == 0:
			player.buff_armor = 0
			player.buff_speed = 0
			player.buff_damage = 0
			sync_player_cybernetics()
			log_message.emit("Действие боевого усиления закончилось.")
	if player.regen > 0 and player_turns % 3 == 0 and player.hp < player.max_hp:
		var healed := mini(player.regen, player.max_hp - player.hp)
		player.hp += healed
		stats_healing_done += healed
	if cybernetics.get_total_stress() > 100 and player_turns % 4 == 0:
		_last_attacker_name = "Кибер-перегрузка"
		_apply_damage(player, 2, Color(1.0, 0.2, 0.8))
		log_message.emit("Кибер-перегрузка! -2 HP от системного стресса.")

	waiting_for_player = false
	if is_run_active():
		fov.compute_fov(map, player.grid_pos)
	_advance_until_player()


func _advance_until_player() -> void:
	while is_run_active():
		var actor := scheduler.next_ready_actor()
		if actor == null:
			break
		if actor.is_player():
			waiting_for_player = true
			break
		_run_enemy_turn(actor)
	if not is_run_active():
		waiting_for_player = false
		_emit_run_finished()
	state_changed.emit()


func _perform_melee_cleave(attacker: ActorEntity, dir: Vector2i) -> void:
	var primary := attacker.grid_pos + dir
	effect_slash.emit(attacker.grid_pos, primary)

	var cleave_offsets: Array[Vector2i] = [dir]
	if attacker.melee_cleave:
		if dir.x == 0:
			cleave_offsets.append(Vector2i(-1, dir.y))
			cleave_offsets.append(Vector2i(1, dir.y))
		elif dir.y == 0:
			cleave_offsets.append(Vector2i(dir.x, -1))
			cleave_offsets.append(Vector2i(dir.x, 1))
		else:
			cleave_offsets.append(Vector2i(dir.x, 0))
			cleave_offsets.append(Vector2i(0, dir.y))

	for off in cleave_offsets:
		var pos := attacker.grid_pos + off
		var target := get_actor_at(pos)
		if target != null and target != attacker:
			if target.is_player():
				_last_attacker_name = attacker.actor_name
			_apply_damage(target, attacker.melee_damage, Color(1.0, 0.9, 0.3))
			if target.is_dead and attacker.is_player():
				attacker.energy += 30
				log_message.emit("Убийство! +30 энергии.")


func _perform_ranged_shot(shooter: ActorEntity, target_pos: Vector2i) -> void:
	effect_shot.emit(shooter.grid_pos, target_pos)
	var line := FovCalculator.get_line(shooter.grid_pos, target_pos)
	var cover_mult := 1.0
	for i in range(1, line.size() - 1):
		cover_mult -= map.get_cover_reduction(line[i])
	cover_mult = maxf(0.35, cover_mult)

	var target := get_actor_at(target_pos)
	if target != null:
		if target.is_player():
			_last_attacker_name = shooter.actor_name
		var dmg := int(round(float(shooter.ranged_damage) * cover_mult))
		_apply_damage(target, dmg, Color(0.3, 0.9, 1.0))
	else:
		_damage_tile_at(target_pos, shooter.ranged_damage)


func _apply_damage(target: ActorEntity, amount: int, color: Color, ignore_armor: bool = false) -> void:
	if target.is_dead:
		return
	var final_dmg := amount if ignore_armor else maxi(1, amount - target.armor)
	target.hp -= final_dmg
	if target.is_player():
		stats_damage_taken += final_dmg
	else:
		stats_damage_dealt += final_dmg
	effect_damage.emit(target.grid_pos, final_dmg, color)
	if target.hp <= 0:
		target.hp = 0
		target.is_dead = true
		scheduler.remove_actor(target)
		log_message.emit("%s уничтожен." % target.actor_name)
		if not target.is_player():
			stats_kills += 1
			if target.kind == ActorEntity.Kind.MINI_BOSS:
				stats_bosses_killed += 1
			var cr := rng.randi_range(8, 16)
			credits += cr
			stats_credits_earned += cr
			if rng.randf() < 0.4 and not floor_loot.has(target.grid_pos):
				var drop := cybernetics.roll_random_loot(rng)
				if not drop.is_empty():
					floor_loot[target.grid_pos] = drop
		else:
			game_over = true
			waiting_for_player = false
			stats_cause_of_death = _last_attacker_name if _last_attacker_name != "" else "Неизвестная причина"
			log_message.emit("ВЫ ПОГИБЛИ (%s)." % stats_cause_of_death)


func _damage_tile_at(pos: Vector2i, amount: int) -> void:
	var res := map.damage_tile(pos, amount)
	if res["exploded"]:
		stats_barrels_exploded += 1
		_trigger_explosion(pos, 2, 24)


func _trigger_explosion(center: Vector2i, radius: int, damage: int) -> void:
	effect_explosion.emit(center, radius)
	log_message.emit("ВЗРЫВ бочки!")
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var p := Vector2i(x, y)
			if center.distance_to(p) <= float(radius) + 0.5:
				var actor := get_actor_at(p)
				if actor != null:
					if actor.is_player():
						_last_attacker_name = "Взрыв"
					_apply_damage(actor, damage, Color(1.0, 0.35, 0.2))
				if p != center and map.get_tile(p) == GridMap2D.TileType.BARREL:
					_damage_tile_at(p, 999)
				elif map.get_tile(p) == GridMap2D.TileType.COVER:
					_damage_tile_at(p, damage)


func try_hack_target(target_pos: Vector2i) -> void:
	if not waiting_for_player or not is_run_active():
		return
	var target := get_actor_at(target_pos)
	if target == null or target.kind != ActorEntity.Kind.TURRET or target.is_hacked:
		log_message.emit("Выберите вражескую турель в зоне видимости (клавиша V).")
		return
	if not fov.visible.get(target_pos, false):
		log_message.emit("Турель вне поля зрения.")
		return
	target.is_hacked = true
	target.actor_name = "Турель [ВЗЛОМАНА]"
	stats_turrets_hacked += 1
	log_message.emit("Турель перехвачена! Теперь она стреляет по врагам.")
	player.energy -= 80
	_end_player_turn()


func _run_enemy_turn(enemy: ActorEntity) -> void:
	if enemy.kind == ActorEntity.Kind.TURRET:
		if enemy.is_hacked:
			var best_t: ActorEntity = null
			var best_d := 999.0
			for a in actors:
				if a.is_dead or a.is_player() or a.is_hacked:
					continue
				var d := enemy.grid_pos.distance_to(a.grid_pos)
				if d <= float(enemy.ranged_range) and d < best_d and FovCalculator.has_line_of_sight(map, enemy.grid_pos, a.grid_pos):
					best_d = d
					best_t = a
			if best_t != null:
				_perform_ranged_shot(enemy, best_t.grid_pos)
		else:
			var d_p := enemy.grid_pos.distance_to(player.grid_pos)
			if d_p <= float(enemy.ranged_range) and FovCalculator.has_line_of_sight(map, enemy.grid_pos, player.grid_pos):
				_perform_ranged_shot(enemy, player.grid_pos)
		enemy.energy -= 100
		return

	var dist := enemy.grid_pos.distance_to(player.grid_pos)
	var sees_player := FovCalculator.has_line_of_sight(map, enemy.grid_pos, player.grid_pos) and dist <= 9.0

	if not sees_player:
		enemy.energy -= 100
		return

	if (enemy.kind == ActorEntity.Kind.CORP_SHOOTER or enemy.kind == ActorEntity.Kind.MINI_BOSS) and dist <= float(enemy.ranged_range) and dist > 1.5:
		_perform_ranged_shot(enemy, player.grid_pos)
		enemy.energy -= 100
		return

	if dist <= 1.5:
		_last_attacker_name = enemy.actor_name
		_apply_damage(player, enemy.melee_damage, Color(1.0, 0.2, 0.3))
		enemy.energy -= 100
		return

	var step := Vector2i(signi(player.grid_pos.x - enemy.grid_pos.x), signi(player.grid_pos.y - enemy.grid_pos.y))
	var candidates: Array[Vector2i] = [step, Vector2i(step.x, 0), Vector2i(0, step.y)]
	for c in candidates:
		if c == Vector2i.ZERO:
			continue
		var next_pos := enemy.grid_pos + c
		if map.is_walkable(next_pos) and get_actor_at(next_pos) == null:
			enemy.grid_pos = next_pos
			if map.get_tile(next_pos) == GridMap2D.TileType.ACID:
				_apply_acid_damage(enemy)
			break
	enemy.energy -= 100


func _apply_acid_damage(actor: ActorEntity) -> void:
	if actor.is_dead:
		return
	if actor.is_player():
		_last_attacker_name = "Кислотная лужа"
		log_message.emit("Кислотный ожог!")
	else:
		log_message.emit("%s получает кислотный ожог." % actor.actor_name)
	_apply_damage(actor, 4, Color(0.65, 1.0, 0.2))


func build_run_summary() -> Dictionary:
	var end_ms := stats_end_msec if stats_end_msec > 0 else Time.get_ticks_msec()
	var elapsed_sec := maxf(0.0, float(end_ms - stats_start_msec) / 1000.0)
	var contract_reward := int(contract_data.get("reward_data", 25))
	var meta_earned := stats_kills * 2 + stats_bosses_killed * 15
	if level_cleared:
		meta_earned += contract_reward
	return {
		"victory": level_cleared,
		"class_name": player.actor_name if player != null else "Фрилансер",
		"contract_title": str(contract_data.get("title", "Рейд")),
		"biome_name": str(biome_data.get("name", "Бункер")),
		"mutator_name": str(contract_data.get("mutator_name", "—")),
		"cause_of_death": stats_cause_of_death,
		"max_floor": stats_max_floor,
		"turns": player_turns,
		"elapsed_sec": elapsed_sec,
		"kills": stats_kills,
		"bosses_killed": stats_bosses_killed,
		"turrets_hacked": stats_turrets_hacked,
		"barrels_exploded": stats_barrels_exploded,
		"damage_dealt": stats_damage_dealt,
		"damage_taken": stats_damage_taken,
		"healing_done": stats_healing_done,
		"implants_found": stats_implants_found,
		"chips_found": stats_chips_found,
		"stims_found": stats_stims_found,
		"credits_earned": stats_credits_earned,
		"upgrades_done": stats_upgrades_done,
		"meta_data_earned": meta_earned,
	}


func _emit_run_finished() -> void:
	if _run_finished_emitted:
		return
	_run_finished_emitted = true
	stats_end_msec = Time.get_ticks_msec()
	run_finished.emit(build_run_summary())
