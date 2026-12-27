class_name TurnScheduler
extends RefCounted

const ACTION_THRESHOLD := 100

var actors: Array[ActorEntity] = []


func add_actor(actor: ActorEntity) -> void:
	if not actors.has(actor):
		actors.append(actor)


func remove_actor(actor: ActorEntity) -> void:
	actors.erase(actor)


func next_ready_actor() -> ActorEntity:
	if actors.is_empty():
		return null

	var guard := 0
	while guard < 500:
		guard += 1
		var best: ActorEntity = null
		for a in actors:
			if a.is_dead:
				continue
			if a.energy >= ACTION_THRESHOLD:
				if best == null or a.energy > best.energy:
					best = a
		if best != null:
			return best
		for a in actors:
			if not a.is_dead:
				a.energy += a.speed
	return null
