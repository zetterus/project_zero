class_name ActorEntity
extends RefCounted

enum Kind {
	PLAYER,
	MUTANT_SWARMER,
	CORP_SHOOTER,
	MINI_BOSS,
	TURRET,
}

var id: int
var actor_name: String
var kind: int
var grid_pos: Vector2i
var hp: int
var base_max_hp: int
var max_hp: int
var base_speed: int = 100
var speed: int = 100
var energy: int = 0
var base_melee_damage: int = 12
var melee_damage: int = 12
var base_ranged_damage: int = 10
var ranged_damage: int = 10
var base_ranged_range: int = 7
var ranged_range: int = 7
var base_armor: int = 0
var armor: int = 0
var regen: int = 0
var buff_turns: int = 0
var buff_armor: int = 0
var buff_speed: int = 0
var buff_damage: int = 0
var melee_cost: int = 80
var ranged_cost: int = 100
var melee_cleave: bool = true
var melee_weapon_name: String = "Клинок"
var ranged_weapon_name: String = "Пистолет"
var is_hacked: bool = false
var is_dead: bool = false


func _init(p_id: int, p_name: String, p_kind: int, p_pos: Vector2i, p_hp: int, p_speed: int = 100) -> void:
	id = p_id
	actor_name = p_name
	kind = p_kind
	grid_pos = p_pos
	hp = p_hp
	base_max_hp = p_hp
	max_hp = p_hp
	base_speed = p_speed
	speed = p_speed


func apply_cybernetics(mods: Dictionary) -> void:
	var old_max := max_hp
	max_hp = maxi(10, base_max_hp + int(mods.get("max_hp", 0)))
	if max_hp > old_max:
		hp += (max_hp - old_max)
	hp = mini(hp, max_hp)
	speed = maxi(40, base_speed + int(mods.get("speed", 0)) + buff_speed)
	melee_damage = maxi(1, base_melee_damage + int(mods.get("melee_damage", 0)) + buff_damage)
	ranged_damage = maxi(1, base_ranged_damage + int(mods.get("ranged_damage", 0)) + buff_damage)
	ranged_range = maxi(2, base_ranged_range + int(mods.get("ranged_range", 0)))
	armor = maxi(0, base_armor + int(mods.get("armor", 0)) + buff_armor)
	regen = maxi(0, int(mods.get("regen", 0)))


func is_player() -> bool:
	return kind == Kind.PLAYER
