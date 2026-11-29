class_name Creature
extends RefCounted
## Créature souterraine (CdC §12) : comportement simple, prévisible et exploitable.

var kind: int               ## Cell.Creature
var cell: Vector2i
var from_cell: Vector2i
var dir: int = Cell.Dir.LEFT
var move_tick: int = -1000
var cooldown: int = 0
var alive := true

const SAVED := ["kind", "cell", "from_cell", "dir", "move_tick", "cooldown", "alive"]


func _init(p_kind: int, p_cell: Vector2i) -> void:
	kind = p_kind
	cell = p_cell
	from_cell = p_cell


func encode_state() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	for v in [kind, cell.x, cell.y, dir, move_tick, cooldown, int(alive)]:
		buf.put_32(v)
	return buf.data_array
