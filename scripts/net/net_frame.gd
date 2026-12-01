class_name NetFrame
extends RefCounted
## Un tick de la partie en ligne, tel que le serveur le diffuse : la commande appliquée à chaque mineur
## (1 octet, voir MinerInput), les joueurs partis à ce tick et, une fois par seconde, une empreinte de
## l'état pour détecter un écart entre la copie du téléphone et le serveur. Une dizaine d'octets.
##
## Octet 0 : drapeaux (1 = départs, 2 = empreinte), puis 1 octet par mineur (ordre des places),
## puis [masque des places parties] si départs, puis [empreinte u32] si empreinte.

const HAS_LEAVES := 1
const HAS_HASH := 2
const HASH_EVERY := 20      ## une empreinte par seconde


## Empreinte courte de l'état (32 bits de GameSimulation.state_hash).
static func short_hash(sim: GameSimulation) -> int:
	return sim.state_hash().substr(0, 8).hex_to_int()


## inputs : {id: MinerInput} appliqués à ce tick ; leaves : ids partis juste avant ce tick.
static func encode(sim: GameSimulation, inputs: Dictionary, leaves: Array, with_hash: bool) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_u8((HAS_LEAVES if not leaves.is_empty() else 0) | (HAS_HASH if with_hash else 0))
	for m in sim.miners:
		var inp: MinerInput = inputs.get(m.id)
		buf.put_u8(inp.encode() & ~32 & 0xFF if inp != null else 0)   # sans le bit « nouvel appui »
	if not leaves.is_empty():
		var mask := 0
		for m in sim.miners:
			if m.id in leaves:
				mask |= 1 << m.slot
		buf.put_u8(mask)
	if with_hash:
		buf.put_u32(short_hash(sim))
	return buf.data_array


## -> {inputs: {id: MinerInput}, leaves: [id], hash: int (-1 si absent)} ; vide si le paquet est abîmé.
static func decode(sim: GameSimulation, data: PackedByteArray) -> Dictionary:
	var n := sim.miners.size()
	if data.size() < 1 + n:
		return {}
	var flags := data[0]
	var inputs := {}
	for i in n:
		inputs[sim.miners[i].id] = MinerInput.decode(data[1 + i])
	var pos := 1 + n
	var leaves := []
	if flags & HAS_LEAVES:
		if data.size() < pos + 1:
			return {}
		var mask := data[pos]
		pos += 1
		for m in sim.miners:
			if mask & (1 << m.slot):
				leaves.append(m.id)
	var h := -1
	if flags & HAS_HASH:
		if data.size() < pos + 4:
			return {}
		h = data.decode_u32(pos)
	return {"inputs": inputs, "leaves": leaves, "hash": h}
