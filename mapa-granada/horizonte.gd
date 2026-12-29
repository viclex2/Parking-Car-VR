extends SceneTree
func _init() -> void:
	var b := FileAccess.get_file_as_bytes("/home/claude/granada/hor.bin"); var n := b.decode_s32(0); var m := b.decode_s32(4); var A := []; A.resize(Mesh.ARRAY_MAX); var o := 8
	A[Mesh.ARRAY_VERTEX] = b.slice(o, o + n * 12).to_vector3_array(); o += n * 12; A[Mesh.ARRAY_NORMAL] = b.slice(o, o + n * 12).to_vector3_array(); o += n * 12; A[Mesh.ARRAY_COLOR] = b.slice(o, o + n * 16).to_color_array(); o += n * 16; A[Mesh.ARRAY_INDEX] = b.slice(o, o + m * 4).to_int32_array()
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); ResourceSaver.save(me, "res://assets/granada/horizonte.res", ResourceSaver.FLAG_COMPRESS); quit()
