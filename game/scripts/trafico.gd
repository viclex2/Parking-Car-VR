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
var _tic := 0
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
	var w: AudioStreamWAV = (load("res://sonidos/motor_bajo.wav") as AudioStreamWAV).duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = w.data.size() / 2
	var pito: AudioStreamWAV = load("res://sonidos/claxon.wav")
	var W: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ruedas.json"))
	var amb := StandardMaterial3D.new(); amb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; amb.albedo_color = Color(1.25, 0.36, 0.01)
	var caja := BoxMesh.new(); caja.size = Vector3(0.09, 0.06, 0.05); caja.material = amb
	var K: Array = W.keys()
	for k: String in K:
		var n: Node = (load("res://assets/t_%s.glb" % k) as PackedScene).instantiate(); mallas[k] = {}
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var me: ArrayMesh = mi.mesh
			for i in me.get_surface_count(): me.surface_set_material(i, ciudad.mundo.mat_vidrio if me.surface_get_material(i).resource_name.begins_with("vidrio") else ciudad.mundo.mat_opaco)
			mallas[k][String(mi.name).get_slice("_", 1)] = me
		n.free()
	for i in N:
		var k: String = K[i % K.size()]; var n := Node3D.new(); add_child(n); var col: Color = COLS.pick_random()
		var cc := col.linear_to_srgb(); cc.a = col.a
		var carr := []
		for q in [["cuerpo", 0.0, 22.0], ["cuerpo2", 22.0, 60.0]]:
			var x := MeshInstance3D.new(); x.mesh = mallas[k][q[0]]; x.visibility_range_begin = q[1]; x.visibility_range_end = q[2]; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.set_instance_shader_parameter("pintura", cc); n.add_child(x); carr.append(x)
		var lj := MeshInstance3D.new(); lj.mesh = ciudad.mundo.mallas[k]["l3"]; lj.visibility_range_begin = 60.0; lj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; lj.set_instance_shader_parameter("pintura", cc); n.add_child(lj); carr.append(lj)
		var so := MeshInstance3D.new(); so.mesh = ciudad.mundo.mallas[k]["somb"]; so.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; so.visibility_range_end = 48.0; n.add_child(so)
		var bl := MeshInstance3D.new(); bl.mesh = ciudad.mundo.mancha; bl.scale = Vector3(ciudad.mundo.MODELOS[k][1] * 1.45, 1, ciudad.mundo.MODELOS[k][0] * 1.22); bl.position.y = 0.012; bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(bl)
		var rd := []
		for j in 4:
			var r: Array = W[k][j]; var x := MeshInstance3D.new(); x.mesh = mallas[k]["rueda"]; x.position = Vector3(r[0], r[2], -r[1]); x.visibility_range_end = 60.0; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(x); rd.append({"n": x, "p": x.position, "der": r[0] > 0.0, "del": r[1] > 0.0, "r": r[3]})
		var L: float = ciudad.mundo.MODELOS[k][0]; var A: float = ciudad.mundo.MODELOS[k][1]; var it := [Node3D.new(), Node3D.new()]
		for l in 2:
			n.add_child(it[l]); it[l].visible = false; var s := -1.0 if l == 0 else 1.0
			for z in [-L * 0.5 + 0.42, L * 0.5 - 0.16]: var x := MeshInstance3D.new(); x.mesh = caja; x.position = Vector3(s * (A * 0.5 - 0.10), 0.72 if z < 0 else 0.86, z); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; it[l].add_child(x)
		var a := AudioStreamPlayer3D.new(); a.stream = w; a.unit_size = 3.0; a.max_distance = 42.0; a.volume_db = -12.0; a.position.y = 0.6; n.add_child(a); sonidos.append(a)
		var h := AudioStreamPlayer3D.new(); h.stream = pito; h.unit_size = 7.0; h.max_distance = 60.0; h.volume_db = -4.0; n.add_child(h)
		var ej: float = (W[k][0][1] - W[k][1][1]) * 0.5
		bots.append({"k": k, "n": n, "c": 0, "s": 0.0, "v": 0.0, "a": 0.0, "L": L, "W": A, "sig": -1, "sig2": -1, "ant": -1, "rd": rd, "it": it, "carr": carr, "aud": a, "pito": h, "ej": ej, "des": (W[k][0][1] + W[k][1][1]) * 0.5, "giro": 0.0, "freno": 0.0, "esp": 0.0, "susto": 0.0, "cruza": false, "yaw": 0.0, "ganas": randf_range(0.88, 1.08), "tb": randf()})
		cajas.append({"c": Vector2(9999, 9999), "h": Vector2(L * 0.5, A * 0.5), "a": 0.0, "n": 0, "v": Vector2.ZERO, "bot": i})

func repartir() -> void:
	## coloca los coches repartidos, lejos del jugador
	for o: Array in ocup: o.clear()
	var L := []; for i in C.size(): if C[i].t == "via": L.append(i)
	L.shuffle(); var j := 0; var yo: Vector2 = ciudad.mundo.coche.f.pos
	for b: Dictionary in bots:
		for vez in 60:
			var c: int = L[j % L.size()]; j += 1; var s: float = randf_range(6.0, maxf(7.0, C[c].l - 12.0)); var ok := punto(c, s).distance_to(yo) > 22.0
			for i: int in ocup[c]: if absf(bots[i].s - s) < 13.0: ok = false
			if ok: b.c = c; b.s = s; break
		b.v = 4.0; b.a = 0.0; b.sig = -1; b.sig2 = -1; b.ant = -1; b.esp = 0.0; b.susto = 0.0; b.cruza = false
		ocup[b.c].append(bots.find(b)); _elige(b); _poner(b, 0.0)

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

func _physics_process(dt: float) -> void:
	_tic += 1
	for i in bots.size():
		var b: Dictionary = bots[i]
		if (i + _tic) % 3 == 0: _pensar(i, b, dt * 3.0)
		b.v = maxf(0.0, b.v + b.a * dt)
		if b.susto > 0.0: b.susto -= dt; b.v = 0.0
		b.s += b.v * dt
		while b.s > C[b.c].l:
			ocup[b.c].erase(i); b.s -= C[b.c].l; b.ant = b.c; b.c = b.sig; b.sig = b.sig2; b.sig2 = _otro(b.sig); ocup[b.c].append(i); b.cruza = false
		_poner(b, dt)
		var c: Dictionary = cajas[i]; var f := Vector2(-sin(b.yaw), -cos(b.yaw)); c.c = Vector2(b.n.position.x, b.n.position.z); c.a = atan2(f.y, f.x); c.v = f * b.v

func _hueco(i: int, b: Dictionary) -> Array:
	## [distancia libre, velocidad del de delante]
	var mejor := 60.0; var vel := 0.0; var off := 0.0
	var L := [b.c, b.sig, b.sig2]
	for k in 3:
		var c: int = L[k]
		for j: int in ocup[c]:
			if j == i: continue
			var o: Dictionary = bots[j]; var g: float = off + o.s - b.s - (b.L + o.L) * 0.5
			if off + o.s > b.s and g < mejor: mejor = g; vel = o.v
		off += C[c].l
		if off - b.s > 50.0: break
	# coches que ya no están en mi carril pero siguen estorbando, y el jugador
	var f: Fisica = ciudad.mundo.coche.f; var yo: Vector2 = f.pos; var mio := Vector2(b.n.position.x, b.n.position.z)
	if yo.distance_to(mio) < 48.0:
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
	var c: Dictionary = C[b.c]; var vmax: float = c.v * b.ganas
	# frena antes de un tramo más lento
	var falta: float = c.l - b.s
	vmax = minf(vmax, sqrt(pow(C[b.sig].v * b.ganas, 2.0) + 2.0 * 1.7 * maxf(0.0, falta)))
	vmax = minf(vmax, sqrt(pow(C[b.sig2].v * b.ganas, 2.0) + 2.0 * 1.7 * maxf(0.0, falta + C[b.sig].l)))
	var h := _hueco(i, b); var g: float = h[0]; var dv: float = b.v - h[1]
	# ¿hay que pararse en la línea?
	if not b.cruza and C[b.sig].t in ["cruce", "entrada"]:
		var linea: float = falta - b.L * 0.5 - 0.5
		if linea < 32.0:
			if linea < -1.5: b.cruza = true
			elif _paso(i, b, linea):
				if linea < 1.2: b.cruza = true
			elif linea > -1.2 or b.v < 1.0:
				if linea < g: g = maxf(linea, 0.0); dv = b.v; b.linea = true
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
	b.tb = fmod(b.tb + dt * 1.4, 1.0)
	b.it[0].visible = (gi == -1 or b.susto > 0.0) and b.tb < 0.5; b.it[1].visible = (gi == 1 or b.susto > 0.0) and b.tb < 0.5

## ¿puedo entrar en el cruce o en la rotonda?
func _paso(i: int, b: Dictionary, linea: float) -> bool:
	var c: Dictionary = C[b.c]; var x: Dictionary = C[b.sig]; var f: Fisica = ciudad.mundo.coche.f
	if c.has("sem"):
		var e := ciudad.estado("%d,%d" % [c.sem[0], c.sem[1]], int(c.fase))
		if e == 0: return false
		if e == 1 and b.v * b.v / (2.0 * 3.2) < linea: return false
	# no bloquear el cruce si la salida está llena
	var sal: int = b.sig2 if x.t == "cruce" else -1
	if sal >= 0:
		for j: int in ocup[sal]: if bots[j].s - bots[j].L * 0.5 < b.L + 2.2 and bots[j].v < 1.5: return false
	if linea > 14.0 and not c.has("sem"): return linea > 20.0
	if x.t == "entrada":
		var n := 0
		for q: int in x.cede:
			for j: int in ocup[q]:
				var o: Dictionary = bots[j]
				if q == x.cede[0] or C[q].l - o.s < 9.5: return false
				n += 1
			for p: Vector2 in C[q].p: if p.distance_to(f.pos) < 2.8 and (absf(f.v) > 0.6 or q == x.cede[0]): return false
		return true
	var prisa := 1.0 if b.esp < 14.0 else 0.35                       # quien lleva mucho esperando se conforma con menos hueco
	for q: int in x.conf:
		var y: Dictionary = C[q]
		for j: int in ocup[q]: return false                             # ya hay alguien cruzando por ahí
		if not _manda(q, b.sig, b.c): continue
		var o_c: int = int(y.de)
		if c.has("sem") and ciudad.estado("%d,%d" % [C[o_c].sem[0], C[o_c].sem[1]], int(C[o_c].fase)) == 0: continue
		for j: int in ocup[o_c]:
			var o: Dictionary = bots[j]
			if o.sig != q: continue
			var falta: float = C[o_c].l - o.s
			if falta < 5.0 + o.v * 3.6 * prisa and (o.v > 0.8 or falta < 7.0): return false
		# el jugador viene por ese carril
		if _jugador_en(o_c, f) < 6.0 + absf(f.v) * 3.6 * prisa and absf(f.v) > 0.8: return false
	# el jugador está en medio del cruce
	for p: Vector2 in x.p: if p.distance_to(f.pos) < 3.0: return false
	return true

func _jugador_en(c: int, f: Fisica) -> float:
	## metros que le faltan al jugador para acabar el carril c, o infinito si no va por él
	var P: PackedVector2Array = C[c].p; var S: PackedFloat32Array = C[c].s; var mejor := 1e9; var r := 1e9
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
	var m: Vector2 = (p0 + p1) * 0.5 - d * b.des; var n: Node3D = b.n
	var cab := clampf(-b.a * 0.004, -0.02, 0.03); b.cab = lerpf(b.get("cab", 0.0), cab, minf(1.0, dt * 5.0))
	n.transform = Transform3D(Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, -b.cab), Vector3(m.x, 0.0, m.y))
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
	b.aud.pitch_scale = 0.95 + b.v * 0.085; b.aud.volume_db = -15.0 + b.v * 0.5

func golpeado(i: int) -> void:
	var b: Dictionary = bots[i]
	if b.susto <= 0.0: b.pito.play()
	b.susto = 3.0; b.v = 0.0
