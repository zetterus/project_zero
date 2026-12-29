class_name GameSimulation
extends RefCounted

signal state_changed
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
var player_turns: int = 0
var waiting_for_player: bool = false
var game_over: bool = false
var level_cleared: bool = false
var _next_id: int = 1


func start_new_run(class_id: String = "kenji", p_contract: Dictionary = {}) -> void:
	GameData.ensure_loaded()
	selected_class_id = class_id
	contract_data = p_contract
	var cls := GameData.get_class_by_id(class_id)

	rng.randomize()
	cybernetics = CyberneticsSystem.new()
	cybernetics.load_catalogs()
	cybernetics.reset_for_run(rng)

	current_floor = 1
	stims = 2
	credits = 40
	player_turns = 0
	game_over = false
	level_cleared = false
	_next_id = 1

	var p_name: String = cls.get("name", "Фрилансер")
	var p_hp: int = int(cls.get("hp", 65))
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
	log_message.emit("Высадка (%s). [I] — импланты, [Tab] — цель, [F] — выстрел, [1/2] — навыки." % p_name)
	_advance_until_player()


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

	var gen := DungeonGenerator.generate_bunker(26, 20, floor_num, rng)
	map = gen["map"]
	player.grid_pos = gen["player_spawn"]
	player.energy = TurnScheduler.ACTION_THRESHOLD
	actors.append(player)
	scheduler.add_actor(player)

	for ep in gen["enemy_spawns"]:
		var r := rng.randf()
		if r < 0.52:
			_spawn_actor("Мутант-роевик", ActorEntity.Kind.MUTANT_SWARMER, ep, 20 + floor_num * 4, 100)
		elif r < 0.85:
			_spawn_actor("Корп-стрелок", ActorEntity.Kind.CORP_SHOOTER, ep, 24 + floor_num * 5, 95)
		else:
			var t := _spawn_actor("Авто-турель", ActorEntity.Kind.TURRET, ep, 26 + floor_num * 4, 100)
			t.ranged_damage = 10 + floor_num * 2
			t.armor = 2

	var boss_pos: Vector2i = gen["boss_spawn"]
	if boss_pos != Vector2i(-1, -1):
		var boss_spot := _find_nearby_free(boss_pos)
		var boss := _spawn_actor("Кибер-Громила [БОСС]", ActorEntity.Kind.MINI_BOSS, boss_spot, 85, 90)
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
	if not waiting_for_player or game_over or level_cleared:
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
		if tile == GridMap2D.TileType.MED_STATION:
			if player.hp < player.max_hp:
				var healed := mini(35, player.max_hp - player.hp)
				player.hp += healed
				map.set_tile(target, GridMap2D.TileType.FLOOR)
				effect_damage.emit(target, healed, Color(0.3, 1.0, 0.5))
				log_message.emit("Мед-станция: восстановлено +%d HP." % healed)
			else:
				log_message.emit("Мед-станция: здоровье уже полное.")
		elif tile == GridMap2D.TileType.WORKBENCH:
			if credits >= 30:
				credits -= 30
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
				log_message.emit("Спуск на Этаж %d! Обнаружен Кибер-Громила." % current_floor)
				_generate_floor(current_floor)
				waiting_for_player = false
				_advance_until_player()
				return
			else:
				level_cleared = true
				log_message.emit("ПОБЕДА! Запретная зона зачищена.")
		_end_player_turn()


func _check_pickup_loot(pos: Vector2i) -> void:
	if not floor_loot.has(pos):
		return
	var loot: Dictionary = floor_loot[pos]
	floor_loot.erase(pos)
	var item: Dictionary = loot["item"]
	if loot["kind"] == "IMPLANT":
		cybernetics.implant_inventory.append(item)
		log_message.emit("Подобран имплант: %s" % item["name"])
	elif loot["kind"] == "CHIP":
		cybernetics.chip_inventory.append(item)
		log_message.emit("Подобран микрочип: %s" % item["name"])
	elif loot["kind"] == "STIM":
		stims += 1
		log_message.emit("Подобран мед-стимулятор (всего: %d)." % stims)


func use_stim() -> void:
	if not waiting_for_player or game_over or level_cleared:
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
	player.energy -= 50
	effect_damage.emit(player.grid_pos, healed, Color(0.3, 1.0, 0.5))
	log_message.emit("Применён стимулятор: +%d HP." % healed)
	_end_player_turn()


func try_player_ranged_attack(target: Vector2i) -> void:
	if not waiting_for_player or game_over or level_cleared:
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
	if not waiting_for_player or game_over or level_cleared:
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
	if not waiting_for_player or game_over or level_cleared:
		return
	player.energy -= 100
	_end_player_turn()


func _end_player_turn() -> void:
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
		player.hp = mini(player.max_hp, player.hp + player.regen)
	if cybernetics.get_total_stress() > 100 and player_turns % 4 == 0:
		_apply_damage(player, 2, Color(1.0, 0.2, 0.8))
		log_message.emit("Кибер-перегрузка! -2 HP от системного стресса.")

	waiting_for_player = false
	fov.compute_fov(map, player.grid_pos)
	_advance_until_player()


func _advance_until_player() -> void:
	while not game_over and not level_cleared:
		var actor := scheduler.next_ready_actor()
		if actor == null:
			break
		if actor.is_player():
			waiting_for_player = true
			break
		_run_enemy_turn(actor)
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
		var dmg := int(round(float(shooter.ranged_damage) * cover_mult))
		_apply_damage(target, dmg, Color(0.3, 0.9, 1.0))
	else:
		_damage_tile_at(target_pos, shooter.ranged_damage)


func _apply_damage(target: ActorEntity, amount: int, color: Color, ignore_armor: bool = false) -> void:
	var final_dmg := amount if ignore_armor else maxi(1, amount - target.armor)
	target.hp -= final_dmg
	effect_damage.emit(target.grid_pos, final_dmg, color)
	if target.hp <= 0:
		target.hp = 0
		target.is_dead = true
		scheduler.remove_actor(target)
		log_message.emit("%s уничтожен." % target.actor_name)
		if not target.is_player():
			var cr := rng.randi_range(8, 16)
			credits += cr
		if not target.is_player() and rng.randf() < 0.4 and not floor_loot.has(target.grid_pos):
			var drop := cybernetics.roll_random_loot(rng)
			if not drop.is_empty():
				floor_loot[target.grid_pos] = drop
		if target.is_player():
			game_over = true
			log_message.emit("ВЫ ПОГИБЛИ. Нажмите R для нового забега.")


func _damage_tile_at(pos: Vector2i, amount: int) -> void:
	var res := map.damage_tile(pos, amount)
	if res["exploded"]:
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
					_apply_damage(actor, damage, Color(1.0, 0.35, 0.2))
				if p != center and map.get_tile(p) == GridMap2D.TileType.BARREL:
					_damage_tile_at(p, 999)
				elif map.get_tile(p) == GridMap2D.TileType.COVER:
					_damage_tile_at(p, damage)


func try_hack_target(target_pos: Vector2i) -> void:
	if not waiting_for_player or game_over or level_cleared:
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
	log_message.emit("Турель перехвачена! Теперь она стреляет по врагам.")
	player.energy -= 80
	_end_player_turn()


func _run_enemy_turn(enemy: ActorEntity) -> void:
	if enemy.kind == ActorEntity.Kind.TURRET:
		if enemy.is_hacked:
			# Hacked turret shoots nearest enemy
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
			break
	enemy.energy -= 100
