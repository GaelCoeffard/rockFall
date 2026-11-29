class_name Pathfinder
extends RefCounted
## Recherche de chemin pondérée sur la grille (CdC §14) : Dijkstra depuis la case du bot vers toutes
## les cases (un A* sans heuristique, qui sert à comparer plusieurs cibles en un seul calcul).
## Les coûts sont fournis par case ; -1 = infranchissable. Tas binaire maison, entiers uniquement.

const INF := 1 << 30

var dist := PackedInt32Array()
var prev := PackedInt32Array()
var width := 0


## costs : coût pour ENTRER dans chaque case (index y * width + x), -1 si interdit.
func run(costs: PackedInt32Array, p_width: int, start: Vector2i) -> void:
	width = p_width
	var n := costs.size()
	dist.resize(n)
	dist.fill(INF)
	prev.resize(n)
	prev.fill(-1)
	var s := start.y * width + start.x
	dist[s] = 0
	var heap: Array[int] = [s]   # éléments : (distance << 16) | index
	@warning_ignore("integer_division")
	var height := n / width
	while not heap.is_empty():
		var top := _pop(heap)
		var d := top >> 16
		var i := top & 0xFFFF
		if d > dist[i]:
			continue
		var x := i % width
		@warning_ignore("integer_division")
		var y := i / width
		for k in 4:
			var nx := x + (1 if k == 1 else (-1 if k == 3 else 0))
			var ny := y + (1 if k == 2 else (-1 if k == 0 else 0))
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var j := ny * width + nx
			var c := costs[j]
			if c < 0:
				continue
			var nd := d + c
			if nd < dist[j]:
				dist[j] = nd
				prev[j] = i
				_push(heap, (nd << 16) | j)


func reachable(c: Vector2i) -> bool:
	return dist[c.y * width + c.x] < INF


func distance(c: Vector2i) -> int:
	return dist[c.y * width + c.x]


## Chemin de la case de départ (exclue) jusqu'à target (incluse).
func path_to(target: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var i := target.y * width + target.x
	if dist[i] >= INF:
		return out
	while prev[i] != -1:
		@warning_ignore("integer_division")
		out.push_front(Vector2i(i % width, i / width))
		i = prev[i]
	return out


static func _push(heap: Array[int], v: int) -> void:
	heap.append(v)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if heap[p] <= heap[i]:
			break
		var t := heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


static func _pop(heap: Array[int]) -> int:
	var top := heap[0]
	var last: int = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	var n := heap.size()
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and heap[l] < heap[m]:
			m = l
		if r < n and heap[r] < heap[m]:
			m = r
		if m == i:
			break
		var t := heap[m]
		heap[m] = heap[i]
		heap[i] = t
		i = m
	return top
