class_name Trafico
extends Node3D
## Coches que circulan solos: carriles, distancia de seguridad, semáforos, cedas y rotondas. Ven al jugador como a uno más.
var N := Equipo.bots()
var ciudad: Ciudad
var C: Array = []                 # carriles: {p, s, l, t, v, sig, ...}
var bots: Array = []
var ocup: Array = []              # por carril, bots dentro
var cajas: Array = []             # cajas de choque para la física del jugador
var sonidos: Array = []
var mallas: Dictionary = {}
var medidas: Dictionary = {}
var vidrio: StandardMaterial3D
const PUESTO := {"autobus": [0.72, -3.85, 0.62], "ambulancia": [0.62, -1.15, 0.42], "reparto": [0.50, -0.85, 0.42], "pickup": [0.52, -0.30, 0.36], "monovolumen": [0.55, -0.45, 0.38], "suv": [0.55, -0.05, 0.40], "todoterreno": [0.55, 0.05, 0.40]}   # altura de la cadera, avance y lado del conductor
var _tic := 0; var haces: Array = []; var lluvia := false
const COLS := [Color(0.78, 0.78, 0.77, 0.0), Color(0.42, 0.43, 0.45, 0.6), Color(0.022, 0.023, 0.026, 0.35), Color(0.16, 0.17, 0.185, 0.6), Color(0.40, 0.012, 0.012, 0.25), Color(0.015, 0.06, 0.22, 0.5), Color(0.03, 0.16, 0.36, 0.5), Color(0.30, 0.25, 0.18, 0.5)]

func preparar() -> void:
	for c: Dictionary in ciudad.d.carriles:
		var P := PackedVector2Array(); for q: Array in c.p: P.append(Vector2(q[0], -q[1]))
		var S := PackedFloat32Array([0.0]); for i in range(1, P.size()): S.append(S[i - 1] + P[i].distance_to(P[i - 1]))
		var x := c.duplicate(); x.p = P; x.s = S; x.l = S[S.size() - 1]
		var cj := Rect2(P[0], Vector2.ZERO)
		for q in P: cj = cj.expand(q)
		x.caja = cj.grow(3.0)
		var sg := []; for i in c.sig: sg.append(int(i))
		x.sig = sg
		for k in ["conf", "cede"]:
			if c.has(k): var L := []; for i in c[k]: L.append(int(i)); x[k] = L
		C.append(x); ocup.append([])
	# motores de verdad distintos: tres de gasolina y uno diésel para lo grande
	var mots := []; for q in [["kona", 1000.0], ["kamiq", 1900.0], ["swift", 1500.0], ["cla", 1400.0], ["camion", 1200.0]]: var mo := Motores.cerca(q[0], q[1]); mots.append([float(mo[0]), Motores.bucle(mo[1])])
	var pito: AudioStreamWAV = load("res://sonidos/claxon.wav")
	var W: Dictionary = {}; var FL: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/flota.json"))
	for k: String in FL: W[k] = FL[k].ruedas.map(func(q): return [q[0], q[1], FL[k].r, FL[k].r])
	var amb := StandardMaterial3D.new(); amb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; amb.albedo_color = Color(1.25, 0.36, 0.01)
	var caja := BoxMesh.new(); caja.size = Vector3(0.09, 0.06, 0.05); caja.material = amb
	var haz := PlaneMesh.new(); haz.size = Vector2(6.0, 11.0); var mh := ShaderMaterial.new(); mh.shader = Equipo.sh("halo"); mh.set_shader_parameter("suelo", 1.0); mh.set_shader_parameter("color", Vector3(0.34, 0.31, 0.25)); haz.material = mh
	var K: Array = ["autobus", "hatch", "taxi", "suv", "compacto", "reparto", "sedan", "familiar", "scooter", "todoterreno", "ambulancia", "monovolumen", "cupe", "pickup"]
	if ciudad.campo: K.erase("scooter")
	var gen := Gente.nombres(); var casco := SphereMesh.new(); casco.radius = 0.145; casco.height = 0.30; casco.radial_segments = 16; casco.rings = 8
	vidrio = StandardMaterial3D.new(); vidrio.albedo_color = Color(0.02, 0.025, 0.03, 0.58); vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; vidrio.roughness = 0.04; vidrio.metallic_specular = 0.7
	for k: String in K:
		var n: Node = (load("res://assets/t_%s.glb" % k) as PackedScene).instantiate(); mallas[k] = {}
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var me: ArrayMesh = mi.mesh
			for i in me.get_surface_count(): me.surface_set_material(i, (vidrio if mi.name.ends_with("cuerpo") else ciudad.mundo.mat_vidrio) if me.surface_get_material(i).resource_name.begins_with("vidrio") else ciudad.mundo.mat_opaco[k])
			mallas[k][String(mi.name).get_slice("_", 1)] = me
		n.free()
	for i in N:
		var k: String = K[i % K.size()]; var n := Node3D.new(); add_child(n); var col: Color = COLS[(i * 5 + 2) % COLS.size()]
		var cc := col.linear_to_srgb(); cc.a = col.a
		var carr := []
		for q in [["cuerpo", 0.0, 22.0], ["cuerpo2", 22.0, 60.0]]:
			var x := MeshInstance3D.new(); x.mesh = mallas[k][q[0]]; x.visibility_range_begin = q[1]; x.visibility_range_end = q[2]; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.set_instance_shader_parameter("pintura", cc); n.add_child(x); carr.append(x)
		var lj := MeshInstance3D.new(); lj.mesh = ciudad.mundo.mallas[k]["l3"]; lj.visibility_range_begin = 60.0; lj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; lj.set_instance_shader_parameter("pintura", cc); n.add_child(lj); carr.append(lj)
		var so := MeshInstance3D.new(); so.mesh = ciudad.mundo.mallas[k]["somb"]; so.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; so.visibility_range_end = 48.0; n.add_child(so)
		var bl := MeshInstance3D.new(); bl.mesh = ciudad.mundo.mancha; bl.scale = Vector3(ciudad.mundo.MODELOS[k][1] * 1.45, 1, ciudad.mundo.MODELOS[k][0] * 1.22); bl.position.y = 0.012; bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(bl)
		var hz := MeshInstance3D.new(); hz.mesh = haz; hz.position = Vector3(0, 0.03, -ciudad.mundo.MODELOS[k][0] * 0.5 - 5.2); hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hz.visibility_range_end = Equipo.lejos(80.0); hz.visible = false; n.add_child(hz); haces.append(hz)
		var rd := []
		# quien conduce
		var pq := MeshInstance3D.new(); var quien: String = gen[randi() % gen.size()]; pq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pq.visibility_range_end = 22.0 if k != "scooter" else 70.0; n.add_child(pq)
		if k == "scooter":
			pq.mesh = Gente.sentado(quien, "motorista"); pq.position = Vector3(0, 0.90, 0.36)
			var cs := MeshInstance3D.new(); cs.mesh = casco; cs.material_override = StandardMaterial3D.new(); cs.material_override.albedo_color = [Color(0.75, 0.75, 0.74), Color(0.03, 0.03, 0.035), Color(0.5, 0.03, 0.02), Color(0.02, 0.10, 0.35)].pick_random(); cs.material_override.roughness = 0.15; cs.position = pq.position + Gente.cabeza(pq.mesh); cs.visibility_range_end = 70.0; n.add_child(cs)
		else:
			var pu: Array = PUESTO.get(k, [0.0, 0.10, 0.36]); if pu[0] == 0.0: pu = [ciudad.mundo.MODELOS_ALTO[k] - 0.98, pu[1], pu[2]]
			pq.mesh = Gente.sentado(quien, "conductor"); pq.position = Vector3(-pu[2], pu[0], pu[1])
			if randf() < 0.35 and k != "autobus": var pa := MeshInstance3D.new(); pa.mesh = Gente.sentado(gen[randi() % gen.size()], "conductor"); pa.position = Vector3(pu[2], pu[0], pu[1] + 0.08); pa.visibility_range_end = 22.0; pa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(pa)
		for j in (4 if k != "scooter" else 0):
			var r: Array = W[k][j]; var x := MeshInstance3D.new(); x.mesh = mallas[k]["rueda"]; x.position = Vector3(r[0], r[2], -r[1]); x.visibility_range_end = 60.0; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(x); rd.append({"n": x, "p": x.position, "der": r[0] > 0.0, "del": r[1] > 0.0, "r": r[3]})
		var L: float = ciudad.mundo.MODELOS[k][0]; var A: float = ciudad.mundo.MODELOS[k][1]; var it := [Node3D.new(), Node3D.new()]
		for l in 2:
			n.add_child(it[l]); it[l].visible = false; var s := -1.0 if l == 0 else 1.0
			for z in [-L * 0.5 + 0.42, L * 0.5 - 0.16]: var x := MeshInstance3D.new(); x.mesh = caja; x.position = Vector3(s * (A * 0.5 - 0.10), 0.72 if z < 0 else 0.86, z); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; it[l].add_child(x)
		var mo: Array = mots[4 if k in ["autobus", "ambulancia", "reparto", "pickup"] else (2 if k == "scooter" else randi() % 4)]; var a := AudioStreamPlayer3D.new(); a.stream = mo[1]; a.unit_size = 3.0; a.max_distance = 42.0; a.volume_db = -12.0; a.position.y = 0.6; n.add_child(a); sonidos.append(a)
		var h := AudioStreamPlayer3D.new(); h.stream = pito; h.unit_size = 7.0; h.max_distance = 60.0; h.volume_db = -4.0; n.add_child(h)
		var ej: float = (W[k][0][1] - W[k][1][1]) * 0.5
		bots.append({"k": k, "n": n, "c": 0, "s": 0.0, "v": 0.0, "a": 0.0, "L": L, "W": A, "sig": -1, "sig2": -1, "ant": -1, "rd": rd, "it": it, "carr": carr, "aud": a, "fuera": false, "mr": 1.0 / float(mo[0]), "rv": 850.0, "pito": h, "ej": ej, "des": (W[k][0][1] + W[k][1][1]) * 0.5, "giro": 0.0, "freno": 0.0, "esp": 0.0, "susto": 0.0, "cruza": false, "gi": 0, "yaw": 0.0, "ganas": randf_range(0.88, 1.08), "tb": randf()})
		cajas.append({"c": Vector2(9999, 9999), "h": Vector2(L * 0.5, A * 0.5), "a": 0.0, "n": 0, "v": Vector2.ZERO, "bot": i})

func poner_luces(si: bool) -> void:
	for h: Node3D in haces: h.visible = si
	for b: Dictionary in bots: for q: MeshInstance3D in b.carr: q.set_instance_shader_parameter("faros", 1.0 if si else 0.0)
	lluvia = ciudad.mundo.tiempo.clima == 2

func repartir() -> void:
	## coloca los coches repartidos, lejos del jugador
	for o: Array in ocup: o.clear()
	if ciudad.grande:
		for i in bots.size():
			_aparta(i)
			if i < n_act: _lleva(i, true)
		return
	var L := []; for i in C.size(): if C[i].t == "via": L.append(i)
	L.shuffle(); var j := 0; var yo: Vector2 = ciudad.mundo.coche.f.pos
	for b: Dictionary in bots:
		if bots.find(b) >= n_act: continue
		for vez in 60:
			var c: int = L[j % L.size()]; j += 1; var s: float = randf_range(6.0, maxf(7.0, C[c].l - 12.0)); var ok := punto(c, s).distance_to(yo) > 22.0
			for i: int in ocup[c]: if absf(bots[i].s - s) < 13.0: ok = false
			if ok: b.c = c; b.s = s; break
		b.v = 4.0; b.a = 0.0; b.sig = -1; b.sig2 = -1; b.ant = -1; b.esp = 0.0; b.susto = 0.0; b.cruza = false
		ocup[b.c].append(bots.find(b)); _elige(b); _poner(b, 0.0)

# ------------------------------------------------------------------ mapas grandes: el tráfico va siempre alrededor de quien conduce
var R_TRAF := 175.0 if Equipo.movil else 290.0
## sin sitio cerca (barrios sin tráfico): fuera del mapa hasta que lo haya
func _aparta(i: int) -> void:
	var b: Dictionary = bots[i]; ocup[b.c].erase(i); b.fuera = true; b.v = 0.0; b.n.visible = false; b.n.position = Vector3(99999, 0, 99999); cajas[i].c = Vector2(99999, 99999)

func _lleva(i: int, cerca := false) -> bool:
	var b: Dictionary = bots[i]; var FF: Array = ciudad.mundo.fisicas(); var yo: Vector2 = FF[randi() % FF.size()].pos; var L: Array = ciudad.vias_cerca(yo, R_TRAF)
	if L.is_empty(): return false
	for vez in 24:
		var c: int = L.pick_random(); var x: Dictionary = C[c]; if x.t != "via" or x.l < 4.0: continue
		if b.k == "autobus" and x.prio < 4: continue
		if x.prio <= 2 and randf() < 0.45: continue                    # más coches en las calles principales
		var s := randf_range(1.0, x.l - 1.0); var p := punto(c, s); var d := 1e9
		for f: Fisica in FF: d = minf(d, f.pos.distance_to(p))
		if d < (24.0 if cerca else R_TRAF * 0.42) or d > R_TRAF * 0.92: continue
		var ok := true
		for j in bots.size(): if j != i and j < n_act and Vector2(bots[j].n.position.x, bots[j].n.position.z).distance_squared_to(p) < 200.0: ok = false; break
		if not ok: continue
		ocup[b.c].erase(i); b.fuera = false; b.n.visible = true; b.c = c; b.s = s; b.v = minf(x.v * 0.6, 8.0); b.a = 0.0; b.sig = -1; b.sig2 = -1; b.ant = -1; b.esp = 0.0; b.susto = 0.0; b.cruza = false; b.err = 0.0; ocup[c].append(i); _elige(b); _poner(b, 0.0); b.n.reset_physics_interpolation(); return true
	return false

func reciclar() -> void:
	if dirigido: return
	var FF: Array = ciudad.mundo.fisicas()
	for i in mini(bots.size(), n_act):
		var b: Dictionary = bots[i]; var p := Vector2(b.n.position.x, b.n.position.z); var d := 1e9
		for f: Fisica in FF: d = minf(d, f.pos.distance_to(p))
		if (d > R_TRAF or b.esp > 40.0 and d > 45.0) and not _lleva(i) and d > R_TRAF and not b.fuera: _aparta(i)

func punto(c: int, s: float) -> Vector2:
	var S: PackedFloat32Array = C[c].s; var P: PackedVector2Array = C[c].p
	if s <= 0.0: return P[0] + (P[0] - P[1]).normalized() * -s
	if s >= C[c].l: return P[P.size() - 1] + (P[P.size() - 1] - P[P.size() - 2]).normalized() * (s - C[c].l)
	var i := S.bsearch(s); i = clampi(i, 1, P.size() - 1)
	return P[i - 1].lerp(P[i], (s - S[i - 1]) / maxf(0.001, S[i] - S[i - 1]))

func _elige(b: Dictionary) -> void:
	if b.sig < 0: b.sig = _otro(b.c)
	b.sig2 = _otro(b.sig)
func _otro(c: int) -> int:
	var L: Array = C[c].sig
	if L.size() == 1: return L[0]
	# en las rotondas sale más a menudo de lo que sigue dando vueltas
	if C[c].t == "anillo": return L[1] if randf() < 0.52 else L[0]
	return L.pick_random()

## punto a una distancia x por delante (o por detrás) del coche, siguiendo su ruta
func _ruta(b: Dictionary, x: float) -> Vector2:
	var s: float = b.s + x
	if s < 0.0: return punto(b.ant, C[b.ant].l + s) if b.ant >= 0 else punto(b.c, s)
	if s <= C[b.c].l: return punto(b.c, s)
	s -= C[b.c].l
	if s <= C[b.sig].l: return punto(b.sig, s)
	return punto(b.sig2, s - C[b.sig].l)

# ------------------------------------------------------------------ partidas en red
var dirigido := false; var n_act := 99       # dirigido: los mueve el anfitrión y aquí sólo se siguen
func activos(n: int) -> void:
	n_act = n
	for i in bots.size():
		var b: Dictionary = bots[i]; var si := i < n; var est: bool = b.n.visible
		if si == est: continue
		b.n.visible = si; b.aud.stream_paused = not si
		if si: ocup[b.c].append(i)
		else: ocup[b.c].erase(i); cajas[i].c = Vector2(9999, 9999); b.n.position = Vector3(9999, 0, 9999)

func empaquetar() -> PackedByteArray:
	var n := mini(bots.size(), n_act); var o := PackedByteArray(); o.resize(n * 13)
	for i in n:
		var b: Dictionary = bots[i]; var k := i * 13; o.encode_u16(k, b.c); o.encode_u16(k + 2, b.sig); o.encode_u16(k + 4, b.sig2); o.encode_u16(k + 6, b.ant if b.ant >= 0 else 65535); o.encode_u16(k + 8, int(clampf(b.s * 200.0, 0, 65535))); o.encode_u16(k + 10, int(b.v * 1000.0)); o.encode_u8(k + 12, int(b.freno) | (2 if b.gi == -1 else 0) | (4 if b.gi == 1 else 0) | (8 if b.susto > 0.0 else 0))
	return o
func recibir(o: PackedByteArray) -> void:
	for i in mini(bots.size(), o.size() / 13):
		var b: Dictionary = bots[i]; var k := i * 13; var c := o.decode_u16(k); var s := o.decode_u16(k + 8) / 200.0; var v := o.decode_u16(k + 10) / 1000.0; var l := o.decode_u8(k + 12)
		if c >= C.size(): continue
		var err: float = s - b.s
		if c != b.c:
			# mismo sitio visto desde el carril anterior o el siguiente
			err = C[b.c].l - b.s + s if c == b.sig else (-(C[c].l - s) - b.s if c == b.ant else 99.0)
			ocup[b.c].erase(i); ocup[c].append(i); b.s = s - err; b.c = c
			if b.s < 0.0 and o.decode_u16(k + 6) == 65535: b.s = 0.0
		if absf(err) > 7.0: b.s = s; err = 0.0
		b.ant = o.decode_u16(k + 6) if o.decode_u16(k + 6) < C.size() else -1; b.sig = o.decode_u16(k + 2); b.sig2 = o.decode_u16(k + 4); b.a = clampf((v - b.v) * 4.0, -8.0, 3.0); b.v = v; b.err = err; b.freno = float(l & 1); b.gi = -1 if l & 2 else (1 if l & 4 else 0); b.susto = 1.0 if l & 8 else 0.0

func _physics_process(dt: float) -> void:
	_tic += 1
	for i in bots.size():
		var b: Dictionary = bots[i]
		if i >= n_act or b.get("fuera", false): continue
		if dirigido:
			var e: float = b.get("err", 0.0) * minf(1.0, dt * 6.0); b.err = b.get("err", 0.0) - e; b.s += b.v * dt + e
			while b.s > C[b.c].l and b.sig >= 0: ocup[b.c].erase(i); b.s -= C[b.c].l; b.ant = b.c; b.c = b.sig; b.sig = b.sig2; b.sig2 = _otro(b.sig); ocup[b.c].append(i)
			_poner(b, dt); b.tb = fmod(b.tb + dt * 1.4, 1.0); var gi: int = b.gi; b.it[0].visible = (gi == -1 or b.susto > 0.0) and b.tb < 0.5; b.it[1].visible = (gi == 1 or b.susto > 0.0) and b.tb < 0.5
			var q: Dictionary = cajas[i]; var u := Vector2(-sin(b.yaw), -cos(b.yaw)); q.c = Vector2(b.n.position.x, b.n.position.z); q.a = atan2(u.y, u.x); q.v = u * b.v; if ciudad.grande: q.z = Vector2(b.n.position.y, b.n.position.y + 1.6)
			continue
		if (i + _tic) % 3 == 0: _pensar(i, b, dt * 3.0)
		b.v = maxf(0.0, b.v + b.a * dt)
		if b.susto > 0.0: b.susto -= dt; b.v = 0.0
		b.s += b.v * dt
		while b.s > C[b.c].l:
			ocup[b.c].erase(i); b.s -= C[b.c].l; b.ant = b.c; b.c = b.sig; b.sig = b.sig2; b.sig2 = _otro(b.sig); ocup[b.c].append(i); b.cruza = false
		_poner(b, dt)
		var c: Dictionary = cajas[i]; var f := Vector2(-sin(b.yaw), -cos(b.yaw)); c.c = Vector2(b.n.position.x, b.n.position.z); c.a = atan2(f.y, f.x); c.v = f * b.v
		if ciudad.grande: c.z = Vector2(b.n.position.y, b.n.position.y + 1.6)

func _hueco(i: int, b: Dictionary) -> Array:
	## [distancia libre, velocidad del de delante]
	var mejor := 60.0 if not ciudad.campo else 400.0; var vel := 0.0; var off := 0.0
	var L := [b.c, b.sig, b.sig2]
	for k in 3:
		var c: int = L[k]
		for j: int in ocup[c]:
			if j == i: continue
			var o: Dictionary = bots[j]; var g: float = off + o.s - b.s - (b.L + o.L) * 0.5
			if off + o.s > b.s and g < mejor: mejor = g; vel = o.v
		for z: int in _hermanos(c):                                    # el de delante ha tomado otra salida pero aún asoma en la mía
			for j: int in ocup[z]:
				var o: Dictionary = bots[j]; var g: float = off + o.s - b.s - (b.L + o.L) * 0.5
				if j != i and o.s - o.L * 0.5 < 6.8 and off + o.s > b.s and g < mejor: mejor = maxf(g, 0.0); vel = o.v
		off += C[c].l
		if off - b.s > (50.0 if not ciudad.campo else 130.0): break
	# coches que ya no están en mi carril pero siguen estorbando, y el jugador
	var mio := Vector2(b.n.position.x, b.n.position.z)
	for f: Fisica in ciudad.mundo.fisicas():
		var yo: Vector2 = f.pos
		if yo.distance_to(mio) >= 48.0 + b.v * 1.6 or absf(f.alto - b.n.position.y) > 3.0 and ciudad.grande and C[b.c].has("z"): continue
		var fy := f.adelante(); var x: float = b.L * 0.5 - 0.6; var lim := minf(mejor + b.L, 9.0 + b.v * 3.4)
		while x < lim:
			var q := _ruta(b, x) - yo; var u := absf(q.dot(fy)) - (f.LARGO_DEL + f.LARGO_TRAS) * 0.5; var w := absf(q.x * fy.y - q.y * fy.x) - f.ANCHO
			if maxf(u, w) < b.W * 0.5 + 0.22:
				var g: float = x - b.L * 0.5
				if g < mejor: mejor = g; var dr := (_ruta(b, x + 0.5) - _ruta(b, x)).normalized(); vel = maxf(0.0, (fy * f.v).dot(dr)); b.tapa = true
				break
			x += 1.1
	return [mejor, vel]

func _pensar(i: int, b: Dictionary, dt: float) -> void:
	b.tapa = false
	var c: Dictionary = C[b.c]; var vmax: float = c.v * b.ganas * (0.82 if lluvia else 1.0)
	# frena antes de un tramo más lento
	var falta: float = c.l - b.s
	vmax = minf(vmax, sqrt(pow(C[b.sig].v * b.ganas, 2.0) + 2.0 * 1.7 * maxf(0.0, falta)))
	vmax = minf(vmax, sqrt(pow(C[b.sig2].v * b.ganas, 2.0) + 2.0 * 1.7 * maxf(0.0, falta + C[b.sig].l)))
	var h := _hueco(i, b); var g: float = h[0]; var dv: float = b.v - h[1]
	# ¿hay que pararse en la línea?
	if not b.cruza and C[b.sig].t in ["cruce", "entrada"]:
		var linea: float = falta - b.L * 0.5 - 5.0          # antes del paso de cebra
		if linea < 32.0:
			if linea < -1.5: b.cruza = true
			elif _paso(i, b, linea):
				if linea < 1.2: b.cruza = true
			elif linea > -1.2 or b.v < 1.0:
				if linea < g: g = maxf(linea, 0.0); dv = b.v; b.linea = true
	if not pasos.is_empty():
		var z := _cebra(b)
		if z < g: g = z; dv = b.v
	# modelo de conductor: acelera hacia su velocidad y guarda distancia
	var s0 := 1.9; var T := 1.25; var am := 1.8; var bm := 2.4
	var quiere := s0 + maxf(0.0, b.v * T + b.v * dv / (2.0 * sqrt(am * bm)))
	var a := am * (1.0 - pow(b.v / maxf(vmax, 0.5), 4.0) - pow(quiere / maxf(g, 0.15), 2.0))
	b.a = clampf(a, -8.5, am)
	if g < 0.6: b.a = -9.0
	b.freno = 1.0 if b.a < -0.55 or b.v < 0.15 else 0.0
	b.esp = b.esp + dt if b.v < 0.3 else 0.0
	if b.tapa and b.esp > 7.0 and not b.pito.playing and randf() < 0.02: b.pito.play()
	# intermitentes
	var gi := 0
	for q: int in ([b.c, b.sig] if falta < 28.0 else [b.c]):
		var x: Dictionary = C[q]
		if x.t == "cruce" and x.g != "recto": gi = -1 if x.g == "izq" else 1
		elif x.t == "salida": gi = 1
		elif x.t == "anillo" and C[b.sig].t == "salida": gi = 1
	b.gi = gi; b.tb = fmod(b.tb + dt * 1.4, 1.0)
	b.it[0].visible = (gi == -1 or b.susto > 0.0) and b.tb < 0.5; b.it[1].visible = (gi == 1 or b.susto > 0.0) and b.tb < 0.5

## apunta en cada carril los pasos de cebra que pisa
var pasos: Array = []
func enlazar_pasos(X: Array) -> void:
	pasos = X
	for c: Dictionary in C:
		c.pz = []
		for i in X.size():
			var md := 9.0; var ms := 0.0
			for k in range(1, c.p.size()):
				var q := Geometry2D.get_closest_point_to_segment(X[i].c, c.p[k - 1], c.p[k]); var d: float = q.distance_to(X[i].c)
				if d < md: md = d; ms = c.s[k - 1] + q.distance_to(c.p[k - 1])
			if md < 2.6 and absf((c.p[-1] - c.p[0]).normalized().dot(X[i].d)) > 0.35: c.pz.append([ms, i])

## distancia hasta el paso de cebra ocupado más cercano, o INF
func _cebra(b: Dictionary) -> float:
	var off := 0.0
	for c: int in [b.c, b.sig]:
		for z: Array in C[c].pz:
			var x: Dictionary = pasos[z[1]]; var d: float = off + z[0] - b.s - b.L * 0.5 - 2.1
			if d < -1.0 or d > 34.0: continue
			if x.pisan > 0 or x.piden > 0 and x.sem == null and d > b.v * b.v / 7.0: return maxf(d, 0.0)
		off += C[c].l
	return INF

## ¿puedo entrar en el cruce o en la rotonda?
func _paso(i: int, b: Dictionary, linea: float) -> bool:
	var c: Dictionary = C[b.c]; var x: Dictionary = C[b.sig]; var FF: Array = ciudad.mundo.fisicas()
	if c.has("sem"):
		var e := ciudad.estado("%d,%d" % [c.sem[0], c.sem[1]], int(c.fase))
		if e == 0: return false
		if e == 1 and b.v * b.v / (2.0 * 3.2) < linea: return false
	if x.t == "cruce" and x.conf.is_empty() and not c.has("sem"): return true
	# no bloquear el cruce si la salida está llena
	var sal: int = b.sig2 if x.t == "cruce" else -1
	if sal >= 0:
		for j: int in ocup[sal]: if bots[j].s - bots[j].L * 0.5 < b.L + 2.2 and bots[j].v < 1.5: return false
	if linea > 14.0 and not c.has("sem"): return linea > 20.0
	if x.t == "entrada":
		# quien ya rueda por la rotonda pasa primero: se mira hacia atrás por el anillo hasta 24 m
		var q: int = x.cede[0]; var lejos := 0.0; var tope: float = (24.0 if b.esp < 14.0 else 18.0) + b.L * 0.65
		while lejos < tope:
			for j: int in ocup[q]:
				var o: Dictionary = bots[j]
				if lejos > 0.0 and C[o.sig].t == "salida": continue
				if lejos + C[q].l - o.s < tope + C[x.cede[0]].l: return false
			_hermanos(q); var en: int = _ent.get(q, -1)
			if en >= 0 and en != b.sig: for j: int in ocup[en]: if lejos + C[q].l + C[en].l - bots[j].s < tope + C[x.cede[0]].l: return false
			lejos += C[q].l; q = _antes(q)
			if q < 0 or q == x.cede[0]: break
		for r: int in x.cede:
			for f: Fisica in FF: for p: Vector2 in C[r].p: if p.distance_to(f.pos) < 2.8 and (not ciudad.grande or absf(ciudad.alto(p) - f.alto) < 3.5) and (absf(f.v) > 0.6 or r == x.cede[0]): return false
		return true
	var prisa := 1.0 if b.esp < 14.0 else 0.6                       # quien lleva mucho esperando se conforma con menos hueco
	for q: int in x.conf:
		var y: Dictionary = C[q]
		for j: int in ocup[q]: return false                             # ya hay alguien cruzando por ahí
		var o_c: int = int(y.de)
		for j: int in ocup[o_c]: if j != i and bots[j].sig == q and bots[j].cruza and bots[j].v > 0.3: return false
		if not _manda(q, b.sig, b.c): continue
		if c.has("sem") and ciudad.estado("%d,%d" % [C[o_c].sem[0], C[o_c].sem[1]], int(C[o_c].fase)) == 0: continue
		for j: int in ocup[o_c]:
			var o: Dictionary = bots[j]
			if o.sig != q: continue
			var falta: float = C[o_c].l - o.s
			if o.cruza and o.v > 0.3: return false                       # ya ha arrancado
			if falta < 7.0 + o.v * 4.4 * prisa and (o.v > 0.8 or falta < 7.0): return false
		# el jugador viene por ese carril
		for f: Fisica in FF: if _jugador_en(o_c, f) < 6.0 + absf(f.v) * 3.6 * prisa and absf(f.v) > 0.8: return false
	# el jugador está en medio del cruce
	for f: Fisica in FF:
		if x.has("z") and absf(x.z[0] - f.alto) > 3.0 or not x.has("z") and ciudad.grande and absf(ciudad.alto(x.p[0]) - f.alto) > 3.5: continue
		for p: Vector2 in x.p: if p.distance_to(f.pos) < 3.0: return false
	return true

var _her: Dictionary = {}; var _ent: Dictionary = {}
## carriles que nacen del mismo sitio que c
func _hermanos(c: int) -> Array:
	if _her.is_empty():
		for k in C.size(): _her[k] = []
		for k in C.size():
			if C[k].t == "entrada": _ent[C[k].sig[0]] = k
			for x: int in C[k].sig: for y: int in C[k].sig: if x != y and not _her[x].has(y): _her[x].append(y)
	return _her[c]

var _prev: Dictionary = {}
func _antes(c: int) -> int:
	## tramo de rotonda que desemboca en c
	if _prev.is_empty():
		for k in C.size(): if C[k].t == "anillo": for z: int in C[k].sig: if C[z].t == "anillo": _prev[z] = k
	return _prev.get(c, -1)

func _jugador_en(c: int, f: Fisica) -> float:
	## metros que le faltan al jugador para acabar el carril c, o infinito si no va por él
	var P: PackedVector2Array = C[c].p; var S: PackedFloat32Array = C[c].s; var mejor := 1e9; var r := 1e9
	if C[c].has("z") and absf(C[c].z[-1] - f.alto) > 3.5: return 1e9
	for k in range(maxi(0, P.size() - 12), P.size()):
		var q := P[k].distance_to(f.pos)
		if q < mejor: mejor = q; r = C[c].l - S[k]
	if mejor > 2.6: return 1e9
	return r if f.adelante().dot((P[P.size() - 1] - P[P.size() - 2]).normalized()) > 0.6 else 1e9

func _manda(q: int, yo: int, mi: int) -> bool:
	## ¿tiene preferencia el conector q sobre el mío?
	var a: Dictionary = C[q]; var b: Dictionary = C[yo]; var pa := int(C[int(a.de)].get("prio", 1)); var pb := int(C[mi].get("prio", 1))
	if pa != pb: return pa > pb
	var ra: int = {"recto": 2, "der": 2, "izq": 0}[a.g]; var rb: int = {"recto": 2, "der": 2, "izq": 0}[b.g]
	if ra != rb: return ra > rb
	return q < yo

func _poner(b: Dictionary, dt: float) -> void:
	var p1 := _ruta(b, b.ej + b.des); var p0 := _ruta(b, -b.ej + b.des); var d := p1 - p0
	if d.length() < 0.1: return
	d = d.normalized(); var y := atan2(-d.x, -d.y); var gy := wrapf(y - b.yaw, -PI, PI); b.yaw = y
	var m: Vector2 = (p0 + p1) * 0.5 - d * b.des; var n: Node3D = b.n; var h0 := 0.0; var cu := 0.0
	if ciudad.campo or ciudad.grande: var a0 := _alt(b, p0, -b.ej + b.des); var a1 := _alt(b, p1, b.ej + b.des); h0 = (a0 + a1) * 0.5 - (a1 - a0) / maxf(p0.distance_to(p1), 0.1) * b.des; cu = atan2(a1 - a0, b.ej * 2.0)
	var cab := clampf(-b.a * 0.004, -0.02, 0.03); b.cab = lerpf(b.get("cab", 0.0), cab, minf(1.0, dt * 5.0))
	if b.k == "scooter": b.lad = lerpf(b.get("lad", 0.0), clampf(gy / maxf(dt, 0.001) * b.v / 9.8, -0.55, 0.55), minf(1.0, dt * 5.0))      # la moto se tumba en las curvas
	n.transform = Transform3D(Basis(Vector3.UP, y) * Basis(Vector3.BACK, b.get("lad", 0.0)) * Basis(Vector3.RIGHT, cu - b.cab), Vector3(m.x, h0, m.y))
	b.giro = wrapf(b.giro - b.v / 0.32 * dt, -PI, PI)
	var ojo: Vector3 = ciudad.mundo.coche.position
	var cerca := n.position.distance_squared_to(ojo) < 1600.0
	if cerca:
		var dirr := clampf(gy / maxf(dt, 0.001) * b.ej * 2.0 / maxf(b.v, 1.0), -0.6, 0.6) if dt > 0.0 else 0.0
		b.dir = lerpf(b.get("dir", 0.0), dirr, minf(1.0, dt * 8.0))
		for r: Dictionary in b.rd:
			(r.n as Node3D).transform = Transform3D(Basis(Vector3.UP, (b.dir if r.del else 0.0) + (PI if r.der else 0.0)) * Basis(Vector3.RIGHT, -b.giro if r.der else b.giro), r.p)
	if b.get("fr", -1.0) != b.freno:
		b.fr = b.freno
		for q: MeshInstance3D in b.carr: q.set_instance_shader_parameter("freno", b.freno)
	b.rv = lerpf(b.rv, _vueltas(b.v), 0.12); b.aud.pitch_scale = clampf(b.rv * b.mr, 0.3, 3.0); b.aud.volume_db = -14.0 + b.v * 0.35 + clampf(b.a, 0.0, 2.0) * 2.0

## altura de la calzada; en los puentes, la del tablero
func _alt(b: Dictionary, p: Vector2, x: float) -> float:
	var h := ciudad.alto(p); var c: Dictionary = C[b.c]
	if not c.has("z"): return h
	var S: PackedFloat32Array = c.s; var s := clampf(b.s + x, 0.0, c.l); var i := clampi(S.bsearch(s), 1, S.size() - 1); return lerpf(c.z[i - 1], c.z[i], (s - S[i - 1]) / maxf(0.001, S[i] - S[i - 1]))

func golpeado(i: int) -> void:
	var b: Dictionary = bots[i]
	if b.susto <= 0.0: b.pito.play()
	b.susto = 3.0; b.v = 0.0

## revoluciones que llevaría un coche cambiando de marcha a esa velocidad
func _vueltas(v: float) -> float:
	var a := 0.0
	for h: float in [4.5, 8.5, 13.0, 19.0, 40.0]:
		if v < h: return lerpf(850.0 if a == 0.0 else 1450.0, 2500.0, (v - a) / (h - a))
		a = h
	return 2500.0
