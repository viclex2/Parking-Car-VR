class_name Gente
extends Node3D
## Peatones: dan vueltas por las aceras y cruzan por los pasos de cebra cuando es seguro o el semáforo lo permite.
var ciudad: Ciudad
var N := 11 if Equipo.movil else 30
var P: Array = []                 # peatones
var A: Array = []                 # aceras: {p, s, l}
var X: Array = []                 # pasos: {c, d, ext:[[acera, metro],[acera, metro]], sem, pisan, piden}
var _tic := 0
static var _cache: Dictionary = {}; static var _meta: Dictionary = {}
const RUTA := "res://assets/gente/"

static func nombres() -> Array:
	if _meta.is_empty(): _meta = JSON.parse_string(FileAccess.get_file_as_string(RUTA + "gente.json"))
	return _meta.keys()

static func _malla(idx: PackedInt32Array, uv: PackedVector2Array, pos: PackedVector3Array, nor: PackedVector3Array, uv2: PackedVector2Array) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
	if not uv2.is_empty(): a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## mallas y material de una persona (se cargan una vez)
static func persona(n: String) -> Dictionary:
	if _cache.has(n): return _cache[n]
	nombres(); var d: Dictionary = _meta[n]; var b := FileAccess.get_file_as_bytes(RUTA + n + ".bin"); var nv := int(d.n); var nf := int(d.f); var o := 0
	var ip := Image.create_from_data(nv, nf, false, Image.FORMAT_RGBAH, b.slice(o, o + nv * nf * 8)); o += nv * nf * 8
	var inn := Image.create_from_data(nv, nf, false, Image.FORMAT_RGBA8, b.slice(o, o + nv * nf * 4)); o += nv * nf * 4
	var uv := b.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8
	var i0 := b.slice(o, o + int(d.i0) * 4).to_int32_array(); o += int(d.i0) * 4; var i1 := b.slice(o, o + int(d.i1) * 4).to_int32_array()
	var m := ShaderMaterial.new(); m.shader = Equipo.sh("persona"); m.set_shader_parameter("atlas", load(RUTA + n + ".png")); m.set_shader_parameter("pos", ImageTexture.create_from_image(ip)); m.set_shader_parameter("nor", ImageTexture.create_from_image(inn))
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var uv2 := PackedVector2Array(); pos.resize(nv); nor.resize(nv); uv2.resize(nv)
	for i in nv: var c := ip.get_pixel(i, 0); pos[i] = Vector3(c.r, c.g, c.b); nor[i] = Vector3.UP; uv2[i] = Vector2(i, 0)
	var r := {"mat": m, "paso": float(d.paso), "alto": float(d.alto)}
	for q in [["l0", i0], ["l1", i1]]:
		var me := _malla(q[1], uv, pos, nor, uv2); me.surface_set_material(0, m); me.custom_aabb = AABB(Vector3(-0.8, -0.1, -0.9), Vector3(1.6, 2.1, 1.8)); r[q[0]] = me
	_cache[n] = r; return r

## persona sentada: "conductor" (medio cuerpo) o "motorista" (entero). El origen es la cadera.
static func sentado(n: String, tipo: String) -> Mesh:
	var k := n + tipo
	if _cache.has(k): return _cache[k]
	nombres(); var d: Array = _meta[n][tipo]; var b := FileAccess.get_file_as_bytes("%s%s_%s.bin" % [RUTA, n, tipo]); var nv := int(d[0]); var o := 0
	var pos := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12; var nor := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12; var uv := b.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8
	var me := _malla(b.slice(o, o + int(d[1]) * 4).to_int32_array(), uv, pos, nor, PackedVector2Array())
	var m := ShaderMaterial.new(); m.shader = Equipo.sh("persona"); m.set_shader_parameter("atlas", load(RUTA + n + ".png")); m.set_shader_parameter("animado", 0.0); me.surface_set_material(0, m); _cache[k] = me; return me

## centro de la cabeza de una persona sentada (para el casco)
static var _cab: Dictionary = {}
static func cabeza(m: Mesh) -> Vector3:
	if not _cab.has(m):
		var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var y := -9.0; var s := Vector3.ZERO; var n := 0
		for p in v: y = maxf(y, p.y)
		for p in v: if p.y > y - 0.22: s += p; n += 1
		_cab[m] = Vector3(s.x / n, y - 0.125, s.z / n)
	return _cab[m]

func preparar() -> void:
	for l: Array in ciudad.d.get("aceras", []):
		var p := PackedVector2Array(); for q: Array in l: p.append(Vector2(q[0], -q[1]))
		p.append(p[0]); var s := PackedFloat32Array([0.0]); for i in range(1, p.size()): s.append(s[i - 1] + p[i].distance_to(p[i - 1]))
		A.append({"p": p, "s": s, "l": s[s.size() - 1], "x": []})
	for c: Dictionary in ciudad.d.get("cruces", []):
		var i := X.size(); var e := []
		for q in [c.a, c.b]: var a: Dictionary = A[int(q[0])]; var s: float = a.s[int(q[1])]; e.append([int(q[0]), s]); a.x.append([s, i, e.size() - 1])
		X.append({"c": Vector2(c.c[0], -c.c[1]), "d": Vector2(c.d[0], -c.d[1]), "e": e, "sem": c.sem, "pisan": 0, "piden": 0, "vias": []})
	if A.is_empty(): return
	if ciudad.grande:
		for a in A.size():
			for j in A[a].p.size() - 1:
				var k := Vector2i((A[a].p[j] / 40.0).floor())
				if not _idx.has(k): _idx[k] = []
				_idx[k].append([a, A[a].s[j]])
	var L := nombres(); var lt := 0.0; for a in A: lt += a.l
	for i in N:
		var g := persona(L[i % L.size()]); var n := Node3D.new(); add_child(n); var ms := []
		for q in [["l0", 0.0, Equipo.lejos(16.0)], ["l1", Equipo.lejos(16.0), Equipo.lejos(130.0)]]:
			var x := MeshInstance3D.new(); x.mesh = g[q[0]]; x.visibility_range_begin = q[1]; x.visibility_range_end = q[2]; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q[0] == "l1" or not Equipo.movil else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(x); ms.append(x)
		var es := randf_range(0.94, 1.04); n.scale = Vector3.ONE * es
		var r := randf() * lt; var a := 0
		while r > A[a].l and a < A.size() - 1: r -= A[a].l; a += 1
		P.append({"n": n, "m": ms, "a": a, "s": r, "dir": 1.0 if randf() < 0.5 else -1.0, "v": randf_range(1.05, 1.5), "va": 0.0, "paso": g.paso * es, "fase": randf(), "t": randf(), "lado": randf_range(-0.35, 0.35), "x": -1, "xe": 0, "xs": 0.0, "xl": 0.0, "esp": 0.0, "pausa": 0.0, "salta": 0.0, "ult": -1, "yaw": 0.0, "p": Vector2.ZERO, "pide": false, "aviso": 0.0})

# ------------------------------------------------------------------ mapas grandes: la gente va siempre alrededor de quien conduce
var _idx: Dictionary = {}; var R_GEN := 95.0 if Equipo.movil else 150.0
func _lleva(i: int, cerca := false) -> void:
	var q: Dictionary = P[i]; var FF: Array = ciudad.mundo.fisicas(); var yo: Vector2 = FF[randi() % FF.size()].pos
	for vez in 20:
		var o := yo + Vector2.from_angle(randf() * TAU) * randf_range(12.0 if cerca else R_GEN * 0.5, R_GEN * 0.9); var L: Array = _idx.get(Vector2i((o / 40.0).floor()), [])
		if L.is_empty(): continue
		var e: Array = L.pick_random()
		if q.x >= 0: X[q.x].piden -= 1 if q.pide else 0; X[q.x].pisan -= 0 if q.pide else 1
		q.x = -1; q.pide = false; q.ult = -1; q.a = e[0]; q.s = fposmod(e[1] + randf_range(-8.0, 8.0), A[e[0]].l); q.salta = 0.0; q.p = _en(A[q.a], q.s); q.erase("y"); q.n.position = Vector3(q.p.x, ciudad.alto(q.p) + 0.12, q.p.y); return
func repartir() -> void: for i in mini(P.size(), n_act): _lleva(i, true)
func reciclar() -> void:
	if dirigida: return
	var FF: Array = ciudad.mundo.fisicas()
	for i in mini(P.size(), n_act):
		var d := 1e9
		for f: Fisica in FF: d = minf(d, f.pos.distance_to(P[i].p))
		if d > R_GEN: _lleva(i)

func _en(a: Dictionary, s: float) -> Vector2:
	s = fposmod(s, a.l); var S: PackedFloat32Array = a.s; var i := clampi(S.bsearch(s), 1, S.size() - 1); return (a.p[i - 1] as Vector2).lerp(a.p[i], (s - S[i - 1]) / maxf(0.001, S[i] - S[i - 1]))

## ¿se puede empezar a cruzar?
func _libre(x: Dictionary, largo: float, espera: float) -> bool:
	if x.sem != null: return ciudad.estado("%d,%d" % [x.sem[0], x.sem[1]], int(x.sem[2])) == 0 and ciudad.falta_verde("%d,%d" % [x.sem[0], x.sem[1]], int(x.sem[2])) > largo / 1.25 + 0.5
	for b: Dictionary in ciudad.trafico.bots:
		var p := Vector2(b.n.position.x, b.n.position.z); var r: Vector2 = x.c - p
		if r.length_squared() > 1600.0: continue
		var f := Vector2(-sin(b.yaw), -cos(b.yaw)); var d := r.dot(f)
		if absf(r.dot(Vector2(-f.y, f.x))) < 5.0 and d > -4.0 and d < 4.0 + b.L * 0.5 + b.v * 2.6 and b.v > 0.5: return false
	for c: Fisica in ciudad.mundo.fisicas():
		var r: Vector2 = x.c - c.pos; var d := r.dot(c.adelante() * (1.0 if c.v >= 0.0 else -1.0))
		if r.length() < 45.0 and absf(r.dot(c.derecha())) < 6.0 and d > -3.0 and d < 5.0 + absf(c.v) * 2.8 and absf(c.v) > 0.6: return false
	return true

# ------------------------------------------------------------------ partidas en red
var dirigida := false; var n_act := 99
func activos(n: int) -> void:
	n_act = n
	for i in P.size(): P[i].n.visible = i < n
	if not dirigida:
		for i in range(n, P.size()):
			var q: Dictionary = P[i]
			if q.x >= 0: X[q.x].piden -= 1 if q.pide else 0; X[q.x].pisan -= 0 if q.pide else 1; q.x = -1; q.pide = false
func empaquetar() -> PackedByteArray:
	var n := mini(P.size(), n_act); var o := PackedByteArray(); o.resize(n * 10)
	for i in n: var q: Dictionary = P[i]; var k := i * 10; o.encode_s32(k, int(q.p.x * 100.0)); o.encode_s32(k + 4, int(q.p.y * 100.0)); o.encode_u8(k + 8, int(fposmod(q.yaw, TAU) / TAU * 255.0)); o.encode_u8(k + 9, int(clampf(q.va * 60.0, 0, 255)))
	return o
func recibir(o: PackedByteArray) -> void:
	for i in mini(P.size(), o.size() / 10): var q: Dictionary = P[i]; var k := i * 10; q.des = Vector2(o.decode_s32(k), o.decode_s32(k + 4)) / 100.0; q.des_y = o.decode_u8(k + 8) / 255.0 * TAU; q.des_v = o.decode_u8(k + 9) / 60.0
func _sigue(dt: float) -> void:
	var ojo: Vector3 = ciudad.mundo.coche.position; var yo: Fisica = ciudad.mundo.coche.f
	for i in mini(P.size(), n_act):
		var q: Dictionary = P[i]
		if not q.has("des"): continue
		q.yaw = lerp_angle(q.yaw, q.des_y, minf(1.0, dt * 6.0)); q.va = lerpf(q.va, q.des_v, minf(1.0, dt * 6.0)); q.des += Vector2(-sin(q.des_y), -cos(q.des_y)) * q.des_v * dt; q.p = q.des if q.p.distance_to(q.des) > 4.0 else (q.p as Vector2).lerp(q.des, minf(1.0, dt * 5.0)); _coloca(q, q.p, dt, ojo, yo)

func _coloca(q: Dictionary, pos: Vector2, dt: float, ojo: Vector3, yo: Fisica) -> void:
	var n: Node3D = q.n; var d2 := Vector2(ojo.x, ojo.z).distance_squared_to(pos); var y := yo.suelo(pos, INF if not ciudad.grande else ciudad.alto(pos)) if d2 < 3600.0 and yo.ciudad else (0.14 if not ciudad.grande else ciudad.alto(pos) + 0.12); q.y = lerpf(q.get("y", y), y, minf(1.0, dt * 9.0)); var es := n.scale.x
	n.transform = Transform3D(Basis(Vector3.UP, q.yaw).scaled(Vector3.ONE * es), Vector3(pos.x, q.y, pos.y))
	q.fase = fposmod(q.fase + q.va * dt / q.paso, 1.0); q.t = fposmod(q.t + dt / 6.0, 1.0); var an := smoothstep(0.08, 0.5, q.va)
	for m: MeshInstance3D in q.m: m.set_instance_shader_parameter("fase", q.fase); m.set_instance_shader_parameter("andar", an); m.set_instance_shader_parameter("t_quieto", q.t)

func _physics_process(dt: float) -> void:
	if dirigida: _sigue(dt); return
	_tic += 1; var ojo: Vector3 = ciudad.mundo.coche.position; var yo: Fisica = ciudad.mundo.coche.f; var FF: Array = ciudad.mundo.fisicas()
	for i in mini(P.size(), n_act):
		var q: Dictionary = P[i]; var a: Dictionary = A[q.a]; var quiere: float = q.v; var mira := Vector2.ZERO; var pos: Vector2
		if q.pausa > 0.0: q.pausa -= dt; quiere = 0.0
		if q.x < 0:                                                   # por la acera
			q.s = fposmod(q.s + q.dir * q.va * dt, a.l)
			for z: Array in a.x:
				if z[1] == q.ult or absf(wrapf(q.s - float(z[0]), -a.l * 0.5, a.l * 0.5)) > 0.25: continue
				q.ult = z[1]
				if randf() < 0.55: q.x = z[1]; q.xe = z[2]; q.xs = 0.0; q.esp = 0.0; q.pide = true; X[q.x].piden += 1
				break
			if q.x < 0 and randf() < dt * 0.004: q.pausa = randf_range(3.0, 9.0)
			var p0 := _en(a, q.s); var p1 := _en(a, q.s + q.dir * 0.8); mira = p1 - p0; pos = p0 + Vector2(-mira.y, mira.x).normalized() * q.lado
		else:                                                         # cruzando o esperando en el bordillo
			var x: Dictionary = X[q.x]; var e0: Array = x.e[q.xe]; var e1: Array = x.e[1 - q.xe]; var p0 := _en(A[e0[0]], e0[1]); var p1 := _en(A[e1[0]], e1[1]); q.xl = p0.distance_to(p1); mira = p1 - p0
			var u := mira.normalized(); var borde := 1.25
			if q.pide:
				q.esp += dt
				if q.xs < borde: quiere = minf(quiere, (borde - q.xs) * 2.0)
				else: quiere = 0.0
				if q.xs > borde - 0.15 and (i + _tic) % 12 == 0 and _libre(x, q.xl, q.esp): q.pide = false; x.piden -= 1; x.pisan += 1; q.esp = 0.0
			else: quiere = q.v * 1.12
			q.xs += q.va * dt; pos = p0 + u * q.xs + Vector2(-u.y, u.x) * q.lado
			if q.xs >= q.xl - 0.05 and not q.pide:
				x.pisan -= 1; q.a = e1[0]; q.s = e1[1]; q.x = -1; q.dir = 1.0 if randf() < 0.5 else -1.0; q.lado = randf_range(-0.35, 0.35)
		# nunca se deja atropellar: si el coche viene encima, se para; si ya está encima, se aparta
		var cer := yo
		if FF.size() > 1:
			for o: Fisica in FF: if o.pos.distance_squared_to(pos) < cer.pos.distance_squared_to(pos): cer = o
		var K := cer.caja_coche(cer.pos, cer.yaw); var r: Vector2 = pos - K[0]; var fw := cer.adelante(); var al := r.dot(fw); var la := r.dot(cer.derecha())
		if absf(al) < K[1].x + 1.6 + maxf(0.0, cer.v * signf(al)) * 1.1 and absf(la) < K[1].y + 1.3 and absf(cer.v) > 0.3: quiere = 0.0
		if absf(al) < K[1].x + 0.45 and absf(la) < K[1].y + 0.45:
			var sg := signf(la) if la != 0.0 else 1.0; q.salta = move_toward(q.salta, sg * (K[1].y + 0.6 - absf(la) + absf(q.salta)), dt * 5.0)
			if q.aviso <= 0.0 and cer == yo: q.aviso = 4.0; ciudad.mundo.peaton_casi()
		else: q.salta = move_toward(q.salta, 0.0, dt * 0.8)
		q.aviso -= dt; pos += cer.derecha() * q.salta
		q.va = move_toward(q.va, quiere, dt * (2.5 if quiere > q.va else 6.0)); q.p = pos
		var n: Node3D = q.n; var d2 := n.position.distance_squared_to(ojo)
		if d2 > 22000.0 and (i + _tic) % 6 != 0: continue
		if mira.length_squared() > 0.0001: q.yaw = lerp_angle(q.yaw, atan2(-mira.x, -mira.y), minf(1.0, dt * 7.0))
		_coloca(q, pos, dt, ojo, yo)
