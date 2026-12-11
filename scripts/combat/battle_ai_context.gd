class_name BattleAiContext
extends RefCounted
## Shared per enemy-phase hints for light monster teamwork (phase B).
## Cleared at the start of each enemy turn package.

## Party member id currently focused by the pack (empty = unset).
var focus_id: String = ""
## Foe uids already reserved for a heal this phase → other supports skip them.
var heal_reserved: Dictionary = {}


func clear() -> void:
	focus_id = ""
	heal_reserved.clear()


func reserve_focus(member_id: String) -> void:
	if focus_id != "":
		return
	var id := str(member_id)
	if id == "":
		return
	focus_id = id


func reserve_heal(foe_uid: String) -> void:
	var uid := str(foe_uid)
	if uid == "":
		return
	heal_reserved[uid] = true


func is_heal_reserved(foe_uid: String) -> bool:
	return bool(heal_reserved.get(str(foe_uid), false))


func to_dict() -> Dictionary:
	return {
		"focus_id": focus_id,
		"heal_reserved": heal_reserved.duplicate(true),
	}
