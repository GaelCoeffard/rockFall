class_name DetRng
extends RefCounted
## Générateur pseudo-aléatoire déterministe (xorshift32), identique sur tous les appareils.
## La simulation ne doit jamais utiliser randi() ni randf() : seulement ce générateur, initialisé
## par la graine de la partie.

const MASK_32 := 0xFFFFFFFF

var state: int = 1


func _init(seed_value: int = 1) -> void:
	state = seed_value & MASK_32
	if state == 0:
		state = 0x9E3779B9   # xorshift ne doit jamais partir de 0


## Entier non signé sur 32 bits.
func next_u32() -> int:
	var x := state
	x ^= (x << 13) & MASK_32
	x ^= x >> 17
	x ^= (x << 5) & MASK_32
	state = x & MASK_32
	return state


## Entier dans [0, n[.
func range_int(n: int) -> int:
	return 0 if n <= 0 else next_u32() % n
