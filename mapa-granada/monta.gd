extends SceneTree
func _init() -> void:
	var de := "/home/claude/granada/bin/"; var n := 0; var t := 0
	for f in DirAccess.get_files_at(de):
		var b := FileAccess.get_file_as_bytes(de + f); var h := b.slice(0, 24).to_int32_array(); var o := 24; var m := ArrayMesh.new()
		var lee := func(k: int) -> PackedByteArray: o += k; return b.slice(o - k, o)
		var p := []; var tam := [h[0] * 12, h[0] * 12, h[0] * 16, h[0] * 4, h[1] * 4, h[2] * 12, h[2] * 12, h[2] * 16, h[2] * 4, h[3] * 4, h[2] * 8, h[4] * 12, h[4] * 12, h[5] * 4]
		for k: int in tam: p.append(b.slice(o, o + k)); o += k
		for s in 3:
			var A := []; A.resize(Mesh.ARRAY_MAX); var fm := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES; var nom: String = ["suelo", "fachada", "pintura"][s]
			if h[s * 2] == 0: continue
			var i0: int = [0, 5, 11][s]; A[Mesh.ARRAY_VERTEX] = p[i0].to_vector3_array(); A[Mesh.ARRAY_NORMAL] = p[i0 + 1].to_vector3_array()
			if s < 2: A[Mesh.ARRAY_COLOR] = p[i0 + 2].to_color_array(); A[Mesh.ARRAY_CUSTOM0] = p[i0 + 3]; A[Mesh.ARRAY_INDEX] = p[i0 + 4].to_int32_array(); fm |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			else: A[Mesh.ARRAY_INDEX] = p[i0 + 2].to_int32_array()
			if s == 1: A[Mesh.ARRAY_TEX_UV] = p[10].to_vector2_array()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, fm); m.surface_set_name(m.get_surface_count() - 1, nom)
		ResourceSaver.save(m, "res://assets/granada/%s.res" % f.get_basename(), ResourceSaver.FLAG_COMPRESS); n += 1
	print("mallas ", n); quit()
