class_name Mano
extends Node3D
## Una mano virtual: postura de los dedos, agarrar, girar y pulsar con el índice.
var lado := 0                     # 0 izquierda, 1 derecha
var ctl: XRController3D
var coche: Coche
var modelo: Node3D
var esq: Skeleton3D
var posturas: Dictionary = {}
var peso := {"cerrada": 0.0, "apunta": 0.0, "pinza": 0.0}
var cogido := ""
var dato: Dictionary = {}
var rel := Transform3D.IDENTITY
var palma_v := Vector3.ZERO
var t_enganche := 0.0
var b_palma := -1; var b_punta := -1
var sobre := ""
var t_toque := 0.0
var armado := true; var armado_b := true
var grip_antes := false
var ajuste: Dictionary = {}        # rotación de cada hueso ya cerrada sobre el objeto
var cad: Array = []               # cadenas de huesos: pulgar, índice, corazón, anular, meñique
var simulada := false             # para pruebas sin gafas
var xf_sim := Transform3D.IDENTITY; var grip_sim := false

func montar() -> void:
	var L := "L" if lado == 0 else "R"
	modelo = (load("res://addons/godot-xr-tools/hands/model/Hand_Nails_%s.gltf" % L) as PackedScene).instantiate()
	modelo.top_level = true
	add_child(modelo)
	esq = modelo.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = modelo.find_children("*", "MeshInstance3D", true, false)[0]
	var s := ShaderMaterial.new(); s.shader = Equipo.sh("piel"); s.set_shader_parameter("tex", load("res://tex/piel.png")); s.set_shader_parameter("nor", load("res://tex/piel_n.png"))
	mi.material_override = s; mi.extra_cull_margin = 0.5
	_manga()
	coche.mat_piel.append(mi)
	for d in [["abierta", "Grip 5"], ["cerrada", "Grip"], ["apunta", "Sign_Point"], ["pinza", "Pinch Flat"]]:
		var a: Animation = load("res://addons/godot-xr-tools/hands/animations/%s/%s.res" % ["left" if lado == 0 else "right", d[1]])
		var q := {}
		for t in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
			var b := esq.find_bone(String(a.track_get_path(t)).get_slice(":", 1))
			if b >= 0: q[b] = a.track_get_key_value(t, 0)
		posturas[d[0]] = q
	for d in [["Thumb", ["Metacarpal", "Proximal", "Distal", "Tip"]], ["Index", 0], ["Middle", 0], ["Ring", 0], ["Little", 0]]:
		var c := []
		for h in (d[1] if d[1] is Array else ["Proximal", "Intermediate", "Distal", "Tip"]): c.append(esq.find_bone("%s_%s_%s" % [d[0], h, L]))
		cad.append(c)
	b_palma = esq.find_bone("Middle_Proximal_" + L); b_punta = esq.find_bone("Index_Tip_" + L)
	_posar(1.0)

func _manga() -> void:
	## manga de sudadera: tapa el corte de la muñeca
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := [[0.030, 0.98, 0.0], [0.006, 1.00, 0.0], [0.001, 1.05, 0.0], [0.002, 1.11, 0.6], [0.008, 1.14, 1.0], [0.045, 1.14, 1.0], [0.050, 1.12, 0.5], [0.055, 1.16, 0.0], [0.065, 1.22, 0.0], [0.080, 1.23, 0.0], [0.100, 1.21, 0.0], [0.120, 1.25, 0.0], [0.140, 1.24, 0.0], [0.160, 1.27, 0.0], [0.172, 1.16, 0.0], [0.177, 0.85, 0.0], [0.178, 0.02, 0.0]]
	var N := 96; var sx := 1.0 if lado == 1 else -1.0
	for i in P.size():
		for j in N + 1:
			var t := TAU * j / N; var r: float = P[i][1] + 0.018 * P[i][2] * cos(t * 32.0) + (0.02 * sin(t * 3.0 + i * 1.7) if P[i][0] > 0.055 else 0.0)
			st.set_smooth_group(0); st.set_uv(Vector2(float(j) / N * 4.0, P[i][0] * 18.0))
			st.add_vertex(Vector3((-0.003 + 0.026 * r * cos(t)) * sx, -0.003 + 0.034 * r * sin(t), P[i][0]))
	for i in P.size() - 1:
		for j in N:
			var a := i * (N + 1) + j; var b := a + N + 1
			for k in ([a, a + 1, b, a + 1, b + 1, b] if sx > 0 else [a, b, a + 1, a + 1, b, b + 1]): st.add_index(k)
	st.generate_normals(); st.generate_tangents()
	var q := MeshInstance3D.new(); q.mesh = st.commit(); q.extra_cull_margin = 0.3
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.27, 0.29, 0.32); m.roughness = 0.95; m.metallic_specular = 0.15; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.normal_enabled = true; m.normal_texture = load("res://tex/tela_n.png"); m.normal_scale = 0.8; m.uv1_scale = Vector3(2.0, 1.0, 1.0); q.material_override = m
	modelo.add_child(q)

func mano_xf() -> Transform3D:
	## donde está de verdad la mano (la malla) en el mundo
	var off := Transform3D(Basis.IDENTITY, Vector3(-0.03 if lado == 0 else 0.03, -0.05, 0.15))
	if simulada: return coche.global_transform * xf_sim * off
	return ctl.global_transform * off

func _hueso(b: int) -> Transform3D:
	return modelo.global_transform.affine_inverse() * esq.global_transform * esq.get_bone_global_pose(b)

func palma_l() -> Vector3:
	# centro del puño, respecto a la malla: algo por debajo de los nudillos, hacia la palma
	return Vector3((0.028 if lado == 0 else -0.028) * 0.6, -0.020, -0.092)

func _posar(k: float) -> void:
	for b: int in posturas["abierta"]:
		if cogido != "" and ajuste.has(b): esq.set_bone_pose_rotation(b, esq.get_bone_pose_rotation(b).slerp(ajuste[b], k)); continue
		var q: Quaternion = posturas["abierta"][b]
		for n in ["cerrada", "pinza", "apunta"]:
			if peso[n] > 0.001 and posturas[n].has(b): q = q.slerp(posturas[n][b], peso[n])
		esq.set_bone_pose_rotation(b, esq.get_bone_pose_rotation(b).slerp(q, k))

func vibra(a: float, d: float) -> void:
	if ctl and not simulada: ctl.trigger_haptic_pulse("haptic", 0.0, a, d, 0.0)

func activa() -> bool:
	return simulada or (ctl != null and ctl.get_is_active())

func _agarre() -> bool:
	return grip_sim if simulada else ctl.get_float("grip") > (0.35 if grip_antes else 0.55)

func local() -> Transform3D:
	return coche.global_transform.affine_inverse() * mano_xf()

func fisica(dt: float) -> void:
	## se llama antes de mover el coche
	if not activa():
		if cogido != "": _suelta()
		return
	var h := local(); var palma := h * palma_l()
	var xf := Transform3D(h.basis.orthonormalized(), palma)
	var g := _agarre()
	if g and not grip_antes:
		var id := coche.buscar(palma)
		if id == "": id = coche.buscar(palma.lerp(h * _hueso(b_punta).origin, 0.5))
		if id != "":
			cogido = id; dato = {"lado": lado, "xf": xf}; coche.coger(id, dato); vibra(0.35, 0.05)
			var hh := _ajustar(id, h, palma)
			rel = (_marco_aro(palma) if id == "Volante" else coche.m[id].transform).affine_inverse() * hh; t_enganche = 0.0; palma_v = palma
	elif not g and cogido != "": _suelta()
	grip_antes = g
	if cogido != "": dato.xf = xf
	else:
		var s := coche.buscar(palma)
		if s != sobre:
			sobre = s
			if s != "": vibra(0.12, 0.02)
	# dedo índice
	t_toque -= dt
	var punta := h * _hueso(b_punta).origin
	var cerca := false
	if cogido == "":
		var t := coche.tocar_pantalla(punta)
		if t.dentro and t.d < 0.16 and t.d > -0.05:
			cerca = true
			coche.pantalla.dedo = t.uv * coche.pantalla.size
			if t.d < 0.010 and armado and t_toque <= 0.0:
				armado = false; t_toque = 0.18
				if coche.pantalla.tocar(t.uv): vibra(0.5, 0.04)
			elif t.d < 0.018 and not armado: coche.pantalla.mantener(t.uv, dt)
			elif t.d > 0.024 and not armado: armado = true; coche.pantalla.soltar_dedo()
		elif not armado: armado = true; coche.pantalla.soltar_dedo()
		if not cerca and coche.pantalla.get_meta("mano", -1) == lado: coche.pantalla.dedo = Vector2(-1, -1)
		coche.pantalla.set_meta("mano", lado if cerca else coche.pantalla.get_meta("mano", -1))
		var b := coche.boton_en(punta)
		if b == "" : b = "Claxon" if coche.boton_en(palma) == "Claxon" else ""
		if b == "Claxon":
			coche.pulsar(b)
			if armado_b: vibra(0.4, 0.05)
			armado_b = false
		elif b != "":
			if armado_b: armado_b = false; coche.pulsar(b); vibra(0.5, 0.04)
		else: armado_b = true
	var obj := {"cerrada": 1.0 if g else 0.0, "apunta": 1.0 if cerca and not g else 0.0, "pinza": 0.0}
	if cogido in ["Llave", "MandoLuces", "Clima1", "Clima2", "Clima3", "PalancaIzq", "PalancaDer"]: obj.cerrada = 0.35; obj.pinza = 0.8
	elif cogido in ["Volante", "FrenoMano"]: obj.cerrada = 0.92
	elif cogido == "Palanca": obj.cerrada = 0.72
	for n in peso: peso[n] = move_toward(peso[n], obj[n], dt * 9.0)

## Forma del objeto en su propio sistema: [[a, b, radio], ...] y si se coge con la yema (pinza)
func _forma(id: String) -> Dictionary:
	var ag := coche.agarre_de(id)
	match id:
		"Palanca": return {"c": [[Vector3(0, 0.150, 0), Vector3(0, 0.150, 0), 0.0255], [Vector3(0, 0.05, 0), Vector3(0, 0.135, 0), 0.008]], "eje": false, "pinza": false}
		"FrenoMano": return {"c": [[ag * 0.30, ag * 1.10, 0.0160]], "eje": true, "pinza": false}
		"PalancaIzq", "PalancaDer": return {"c": [[ag * 0.15, ag * 1.05, 0.0105]], "eje": true, "pinza": false}
		"Llave": return {"c": [[Vector3(0, 0.030, 0), Vector3(0, 0.062, 0), 0.0100]], "eje": false, "pinza": true}
		"MandoLuces": return {"c": [[Vector3(0, 0.004, 0), Vector3(0, 0.012, 0), 0.0180]], "eje": false, "pinza": true}
		"Clima1", "Clima2", "Clima3": return {"c": [[Vector3(0, 0.004, 0), Vector3(0, 0.014, 0), 0.0195]], "eje": false, "pinza": true}
		"EspejoInt": return {"c": [[Vector3(-0.10, -0.012, 0), Vector3(0.10, -0.012, 0), 0.020]], "eje": true, "pinza": false}
		"ParasolIzq", "ParasolDer": return {"c": [[Vector3(-0.14, 0, 0.13), Vector3(0.14, 0, 0.13), 0.009]], "eje": true, "pinza": false}
	return {}

## Coloca la mano sobre el objeto (alineada con él) y cierra cada dedo hasta que toca. Todo en el sistema del coche.
func _ajustar(id: String, h: Transform3D, palma: Vector3) -> Transform3D:
	ajuste = {}
	var sx := -1.0 if lado == 0 else 1.0
	var F := {}; var marco: Transform3D = coche.m[id].transform; var q := palma; var eje := Vector3.ZERO; var r := 0.017; var aro := id == "Volante"
	if aro:
		marco = coche.base["Volante"]; q = coche.punto_aro(palma) - coche.eje_volante() * 0.004
		eje = coche.eje_volante().cross(q - coche.centro_volante()).normalized()
	else:
		F = _forma(id)
		if F.is_empty(): var g := h; g.origin += coche.asideros()[id][0] - palma; return g
		var c: Array = F.c[0]; var a := marco * (c[0] as Vector3); var b := marco * (c[1] as Vector3); r = c[2]
		q = Geometry3D.get_closest_point_to_segment(palma, a, b) if a.distance_to(b) > 0.02 else a
		if F.eje: eje = (b - a).normalized()
	var B := h.basis.orthonormalized()
	if eje != Vector3.ZERO:
		var y := B.y; var e := eje if y.dot(eje) >= 0.0 else -eje; var an := y.angle_to(e)
		if an > 0.01 and an < deg_to_rad(80.0): B = Basis(y.cross(e).normalized(), an) * B
	var hueco := Vector3(-0.044 * sx, 0.030, -0.116) if not aro and F.pinza else Vector3(-(0.0125 + r) * sx, -0.006, -0.068 - r * 0.25)
	var hh := Transform3D(B, q - B * hueco)
	# --- dedos: se cierran a la vez y cada falange se para cuando toca
	var inv := marco.affine_inverse() * hh                       # de la mano al objeto
	var dist := func(p: Vector3) -> float:
		var l := inv * p
		if aro: return Vector2(Vector2(l.x, l.z).length() - coche.ARO, l.y).length() - r
		var d := 1.0
		for c: Array in F.c: d = minf(d, l.distance_to(Geometry3D.get_closest_point_to_segment(l, c[0], c[1]) if c[0] != c[1] else c[0]) - float(c[2]))
		return d
	var base_mano := modelo.global_transform.affine_inverse() * esq.global_transform
	for i in cad.size():
		var c: Array = cad[i]; var t := [0.0, 0.0, 0.0]; var libre := 0
		var raiz: Transform3D = base_mano * esq.get_bone_global_pose(esq.get_bone_parent(c[0]))
		var tope: float = 1.0 if i > 0 else 0.95
		if not aro and F.pinza and i > 2: t = [0.75, 0.75, 0.75]; libre = 3        # anular y meñique recogidos
		for paso in 34:
			if libre > 2: break
			var ant := t.duplicate()
			for j in range(libre, 3): t[j] = minf(tope, t[j] + (0.032 if j == 0 else 0.040))
			var P := _falanges(raiz, c, t); var toca := -1
			for j in 3:
				for u in [0.45, 0.95]:
					if dist.call((P[j] as Vector3).lerp(P[j + 1], u)) < [0.0088, 0.0080, 0.0068][j]: toca = j; break
				if toca >= 0: break
			if toca >= 0 and toca >= libre - 1:
				for j in range(libre, 3): t[j] = ant[j]
				libre = maxi(libre + 1, toca + 1)
			if t[2] >= tope: break
		for j in 3: ajuste[c[j]] = _rot(c[j], t[j])
	return hh

func _rot(b: int, t: float) -> Quaternion:
	var a: Quaternion = posturas["abierta"].get(b, Quaternion.IDENTITY); return a.slerp(posturas["cerrada"].get(b, a), t)

func _falanges(raiz: Transform3D, c: Array, t: Array) -> Array:
	var x := raiz; var P := []
	for j in 4:
		x = x * Transform3D(Basis(_rot(c[j], t[j]) if j < 3 else Quaternion.IDENTITY), esq.get_bone_pose_position(c[j])); P.append(x.origin)
	return P

func _marco_aro(p: Vector3) -> Transform3D:
	## sistema de referencia pegado al punto del aro donde está la mano
	var l: Vector3 = coche.base["Volante"].affine_inverse() * p
	return coche.base["Volante"] * Transform3D(Basis(Vector3.UP, atan2(-l.z, l.x)), Vector3.ZERO)

func _suelta() -> void:
	coche.soltar(cogido, dato); cogido = ""; ajuste = {}

func _process(dt: float) -> void:
	if modelo == null: return
	modelo.visible = activa()
	if not modelo.visible: return
	_posar(1.0 - exp(-dt * 25.0))
	var libre := mano_xf()
	if cogido != "":
		t_enganche = minf(1.0, t_enganche + dt * 10.0)
		var fija: Transform3D
		if cogido == "Volante":
			# la mano va siempre por el aro, justo donde está la tuya
			palma_v = palma_v.lerp(coche.global_transform.affine_inverse() * libre * palma_l(), 1.0 - exp(-dt / 0.03))
			fija = coche.global_transform * _marco_aro(palma_v) * rel
		else: fija = coche.global_transform * coche.m[cogido].transform * rel
		modelo.global_transform = libre.interpolate_with(fija.orthonormalized(), t_enganche)
	else:
		t_enganche = maxf(0.0, t_enganche - dt * 8.0)
		modelo.global_transform = modelo.global_transform.orthonormalized().interpolate_with(libre, 1.0 if t_enganche <= 0.0 else 0.5)
