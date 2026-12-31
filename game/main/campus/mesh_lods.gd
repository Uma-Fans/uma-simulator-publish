## Carry packed ArrayMesh index levels through runtime surface edits.
extends RefCounted


static func split(levels: Array, vertex_count: int, batches: Array[PackedInt32Array]) -> Array[Dictionary]:
	var lods: Array[Dictionary] = []
	var last := PackedInt32Array()
	for batch in batches:
		lods.append({})
		last.append(batch.size())
	if levels.is_empty():
		return lods
	# Whole mesh islands must stay together when parts can move independently.
	var owner := PackedInt32Array()
	owner.resize(vertex_count)
	owner.fill(-1)
	for i in batches.size():
		for index in batches[i]:
			if owner[index] != -1 and owner[index] != i:
				push_warning("Shared island vertex, keeping full detail")
				return lods
			owner[index] = i
	# Serialized ArrayMesh levels alternate projected edge and unsigned
	# index bytes. Read each level once, even in the 74-leaf dormitory.
	for l in range(0, levels.size(), 2):
		var bytes: PackedByteArray = levels[l + 1]
		var indices := PackedInt32Array()
		if vertex_count <= 65536:
			indices.resize(bytes.size() >> 1)
			for i in indices.size():
				indices[i] = bytes.decode_u16(2 * i)
		else:
			indices = bytes.to_int32_array()
		# A vertex-only edit preserves all indices and levels verbatim.
		if batches.size() == 1:
			lods[0][levels[l]] = indices
			continue
		var reduced: Array[PackedInt32Array] = []
		for batch in batches:
			reduced.append(PackedInt32Array())
		for j in range(0, indices.size(), 3):
			var a := indices[j]
			var b := indices[j + 1]
			var c := indices[j + 2]
			var slot := owner[a]
			if slot < 0 or slot != owner[b] or slot != owner[c]:
				push_warning("Mixed island LOD triangle, keeping the last valid level")
				return lods
			reduced[slot].append(a)
			reduced[slot].append(b)
			reduced[slot].append(c)
		for i in reduced.size():
			# Some distant levels discard an entire panel. Keep its previous
			# level instead of leaving a hole in a closed doorway.
			if not reduced[i].is_empty() and reduced[i].size() < last[i]:
				lods[i][levels[l]] = reduced[i]
				last[i] = reduced[i].size()
	return lods
