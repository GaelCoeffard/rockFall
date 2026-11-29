class_name Charge
extends RefCounted
## Charge de dynamite posée sur une case, avec son compte à rebours (CdC §11).

var cell: Vector2i
var timer: int
var owner: int              ## id du mineur qui l'a posée
var placed_tick: int

const SAVED := ["cell", "timer", "owner", "placed_tick"]


func _init(p_cell: Vector2i, p_timer: int, p_owner: int, p_tick: int) -> void:
	cell = p_cell
	timer = p_timer
	owner = p_owner
	placed_tick = p_tick


func encode_state() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	for v in [cell.x, cell.y, timer, owner, placed_tick]:
		buf.put_32(v)
	return buf.data_array
