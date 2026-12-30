class_name Granada
extends Ciudad
## Granada entera a partir de datos abiertos: calles y edificios de OpenStreetMap y relieve del Instituto Geográfico Nacional.
## Va por teselas de 200 m que se cargan y se sueltan según por dónde se conduce.
const TA := 200.0; const CE := 50.0                        # lado de la tesela y de la celda de detalle
const SITIOS := [["Belicena", -8488, 36], ["Centro", -96, -118], ["Albaicín", 560, 640], ["Alhambra", 1180, -130], ["Estación", -1010, 760], ["Zaidín", 60, -1900], ["Chana", -2350, 1050], ["Cármenes", 1000, -2350], ["Norte", -950, 2300]]
var R_VER := 500.0 if Equipo.movil else 1500.0             # hasta dónde se ve la ciudad
var R_COCHES := 62.0 if Equipo.movil else 125.0; var R_ARBOL := 190.0 if Equipo.movil else 420.0
var ind: Dictionary = {}                                   # tesela -> [posición en el archivo, tamaño, tamaño sin comprimir]
var tes: Dictionary = {}                                   # tesela -> {n: malla, ...}
var datos: Dictionary = {}                                 # tesela -> celdas con plazas, árboles, farolas y choques
var celdas: Dictionary = {}                                # celda -> lo que hay puesto
var pidiendo: Dictionary = {}; var ext: Dictionary = {}; var pidx: Dictionary = {}; var conx: Dictionary = {}; var R_EXT := 115.0 if Equipo.movil else 330.0      # vallas, porches y toldos, sólo de cerca
const R_COPA := 0.44
var _nada := 0; var _cola: Array = []; var _fa: FileAccess; var _ini := 0
var mats: Dictionary = {}; var _celda_yo := Vector2i(99999, 0); var _tz := 0.0
var tableros: Array = []; var semaf: Dictionary = {}; var _car_cel: Dictionary = {}; var horizonte: MeshInstance3D
var listo := false; var _hilo: Thread; var _mult_arb: Dictionary = {}

func montar() -> void:
	base = "granada"; campo = false; grande = true
	d = {"semaforos": [], "carriles": [], "alt": [-10200.0, -4500.0, 4.0, 3601, 2251, -90.0, 410.0], "arbol": [], "farola": []}
	var luz: Texture2D = load("res://assets/granada_luz.png"); var caja := Vector4(-10240, -4156, 14336, 8192)
	for k in ["suelo", "fachada", "pintura"]:
		var m := ShaderMaterial.new(); m.shader = Equipo.sh("granada_" + k); m.set_shader_parameter("luz", luz); m.set_shader_parameter("luz_caja", caja)
		for q in ["c", "n", "a"]: m.set_shader_parameter("pila_" + q, load("res://tex/gr_pila_%s.png" % {"c": "diff", "n": "nor", "a": "arm"}[q]))
		if k == "fachada": m.set_shader_parameter("fach_c", load("res://tex/gr_fach_c.png")); m.set_shader_parameter("fach_n", load("res://tex/gr_fach_n.png"))
		if k == "pintura": m.render_priority = 1
		mats[k] = m
	alturas = FileAccess.get_file_as_bytes("res://assets/granada_alturas.bin").decompress(3601 * 2251 * 2, FileAccess.COMPRESSION_DEFLATE)
	_fa = FileAccess.open("res://assets/granada_datos.bin", FileAccess.READ); var n := _fa.get_32(); var h := _fa.get_buffer(n * 20).to_int32_array(); _ini = 4 + n * 20
	for i in n: ind[Vector2i(h[i * 5], h[i * 5 + 1])] = [h[i * 5 + 2], h[i * 5 + 3], h[i * 5 + 4]]
	trafico = Trafico.new(); trafico.ciudad = self; gente = Gente.new(); gente.ciudad = self
	_red(); add_child(trafico); trafico.preparar(); trafico.poner_luces(mundo.tiempo.luces_trafico)
	add_child(gente); gente.preparar(); trafico.pasos = gente.X
	mundo.tiempo._lamparas["granada"] = {"p": [], "tex": luz, "caja": caja}
	_horizonte(); mundo.arbol(self, Vector3(0, -900, 0), 0.0, 1.0); mundo.farola(self, Vector3(0, -900, 0)); listo = true

func de_noche(n: float) -> void:
	for z: Dictionary in celdas.values():
		for x in z.lej: if x.has_meta("halo"): x.visible = n > 0.1

# ------------------------------------------------------------------ la red de carriles, aceras y semáforos
func _red() -> void:
	var f := FileAccess.open("res://assets/granada_red.bin", FileAccess.READ); var tot := f.get_32(); var b := f.get_buffer(f.get_length() - 4).decompress(tot, FileAccess.COMPRESSION_DEFLATE); var nb := b.decode_s32(0); var P := []; var o := 4 + nb * 4
	for i in nb: var k := b.decode_s32(4 + i * 4); P.append(b.slice(o, o + k)); o += k
	var M: PackedInt32Array = P[0].to_int32_array(); var X: PackedVector2Array = P[1].to_vector2_array(); var Z: PackedFloat32Array = P[2].to_float32_array(); var S: PackedInt32Array = P[3].to_int32_array(); var K: PackedInt32Array = P[4].to_int32_array(); var Q: PackedFloat32Array = P[5].to_float32_array(); var V: PackedFloat32Array = P[6].to_float32_array()
	const TI := ["via", "cruce", "entrada", "anillo", "salida"]; const GI := ["recto", "izq", "der"]
	for i in V.size():
		var m := i * 15; var p := X.slice(M[m + 1], M[m + 1] + M[m + 2]); var s := PackedFloat32Array(); s.resize(p.size()); var cj := Rect2(p[0], Vector2.ZERO)
		for j in range(1, p.size()): s[j] = s[j - 1] + p[j].distance_to(p[j - 1]); cj = cj.expand(p[j])
		var c := {"t": TI[M[m]], "p": p, "s": s, "l": s[s.size() - 1], "v": V[i], "sig": Array(S.slice(M[m + 3], M[m + 3] + M[m + 4])), "caja": cj.grow(3.0), "prio": M[m + 9], "pz": []}
		if M[m] == 1: c.g = GI[M[m + 8]]; c.de = M[m + 7]; c.conf = Array(K.slice(M[m + 5], M[m + 5] + M[m + 6]))
		elif M[m] == 2: c.cede = Array(K.slice(M[m + 5], M[m + 5] + M[m + 6]))
		if M[m + 10] >= 0: c.sem = [M[m + 10], 0]; c.fase = M[m + 11]
		if M[m + 12] >= 0: c.z = Z.slice(M[m + 12], M[m + 12] + M[m + 2])
		for j in M[m + 14]: var y := (M[m + 13] + j) * 2; c.pz.append([Q[y], int(Q[y + 1])])
		trafico.C.append(c); trafico.ocup.append([])
		if M[m] == 0 or M[m] == 3:
			var q := Vector2i((p[p.size() / 2] / 100.0).floor()); if not _car_cel.has(q): _car_cel[q] = []
			_car_cel[q].append(i)
	var G: PackedInt32Array = P[7].to_int32_array(); var A: PackedVector2Array = P[8].to_vector2_array(); var W: PackedFloat32Array = P[9].to_float32_array()
	for i in G.size() / 2:
		var p := A.slice(G[i * 2], G[i * 2] + G[i * 2 + 1]); p.append(p[0]); var s := PackedFloat32Array(); s.resize(p.size())
		for j in range(1, p.size()): s[j] = s[j - 1] + p[j].distance_to(p[j - 1])
		gente.A.append({"p": p, "s": s, "l": s[s.size() - 1], "x": []})
	for i in W.size() / 11:
		var w := W.slice(i * 11, i * 11 + 11); var e := [[int(w[4]), w[5]], [int(w[6]), w[7]]]
		for j in 2: gente.A[e[j][0]].x.append([e[j][1], i, j])
		gente.X.append({"c": Vector2(w[0], -w[1]), "d": Vector2(w[2], -w[3]), "e": e, "sem": null if w[8] < 0.0 else [int(w[8]), int(w[9]), int(w[10])], "pisan": 0, "piden": 0, "vias": []})
	var U: PackedFloat32Array = P[10].to_float32_array()
	for i in U.size() / 6: var k := int(U[i * 6 + 4]); d.semaforos.append([U[i * 6], U[i * 6 + 1], U[i * 6 + 2], int(U[i * 6 + 3]), k, 0, U[i * 6 + 5]])
	var T: PackedFloat32Array = P[11].to_float32_array()
	for i in T.size() / 8: tableros.append([Vector2(T[i * 8], T[i * 8 + 1]), Vector2(T[i * 8 + 2], T[i * 8 + 3]), T[i * 8 + 4], T[i * 8 + 5], T[i * 8 + 6], int(T[i * 8 + 7])])

## vías cercanas, para repartir el tráfico y dibujar el mapa
func vias_cerca(p: Vector2, r: float) -> Array:
	var L := []; var n := int(ceil(r / 100.0)); var c := Vector2i((p / 100.0).floor())
	for i in range(-n, n + 1): for j in range(-n, n + 1): L.append_array(_car_cel.get(c + Vector2i(i, j), []))
	return L

# ------------------------------------------------------------------ altura del suelo
func alto(p: Vector2) -> float:
	var f: Fisica = mundo.coche.f; return f.relieve(p) if f.monte else 0.0

# ------------------------------------------------------------------ teselas
func _tesela(p: Vector2) -> Vector2i: return Vector2i(int(floor(p.x / TA)), int(floor(-p.y / TA)))
func _celda(p: Vector2) -> Vector2i: return Vector2i(int(floor(p.x / CE)), int(floor(p.y / CE)))
static func rutax(t: Vector2i) -> String: return "res://assets/granada/x_%d_%d.res" % [t.x, t.y]
static func ruta(t: Vector2i) -> String: return "res://assets/granada/%d_%d.res" % [t.x, t.y]

## entre qué alturas estorba lo que hay en la calle: no a quien pasa por debajo
func _alza(p: Vector2) -> Vector2: var h := alto(p); return Vector2(h - 3.0, h + 30.0)

func _datos(t: Vector2i) -> void:
	if datos.has(t) or not ind.has(t): return
	var q: Array = ind[t]; _fa.seek(_ini + q[0]); var b := _fa.get_buffer(q[1]).decompress(q[2], FileAccess.COMPRESSION_DEFLATE); var n := b.slice(0, 24).to_int32_array(); var o := 24; var C := {}; var L := []
	for k in [[0, 5], [1, 4], [2, 4], [3, 7], [4, 10], [5, 6]]: var z: int = n[k[0]] * k[1] * 4; L.append(b.slice(o, o + z).to_float32_array()); o += z
	var en := func(x: float, y: float) -> Dictionary:
		var c := Vector2i(int(floor(x / CE)), int(floor(-y / CE)))
		if not C.has(c): C[c] = {"cajas": [], "arb": [], "far": [], "pz": [], "bal": []}
		return C[c]
	var a: PackedFloat32Array = L[0]
	for i in n[0]: var j := i * 5; var pc := Vector2(a[j], -a[j + 1]); en.call(a[j], a[j + 1]).cajas.append({"c": pc, "h": Vector2(a[j + 2], a[j + 3]), "a": -a[j + 4], "n": 0, "z": _alza(pc)})
	a = L[1]
	for i in n[1]: var j := i * 4; en.call(a[j], a[j + 1]).arb.append(Vector4(a[j], a[j + 2], -a[j + 1], a[j + 3]))
	a = L[2]
	for i in n[2]: var j := i * 4; en.call(a[j], a[j + 1]).far.append(Vector4(a[j], a[j + 2], -a[j + 1], a[j + 3]))
	a = L[3]
	for i in n[3]:
		var j := i * 7; var w: float = a[j + 3]; en.call(a[j], a[j + 1]).pz.append({"p": Vector2(a[j], -a[j + 1]), "a": -w, "w": a[j + 4], "l": a[j + 5], "t": ["linea", "bateria", "espiga"][int(a[j + 6])], "h": a[j + 2], "zona": "ciudad", "nivel": 0, "libre": true, "yaw": w - PI / 2})
	a = L[4]
	for i in n[4]: var j := i * 10; en.call((a[j] + a[j + 2]) * 0.5, (a[j + 1] + a[j + 3]) * 0.5).bal.append(a.slice(j, j + 10))
	a = L[5]
	for i in n[5]: var j := i * 6; en.call(a[j], a[j + 1]).cajas.append({"c": Vector2(a[j], -a[j + 1]), "h": Vector2(a[j + 2], 0.15), "a": -a[j + 3], "n": 0, "z": Vector2(a[j + 4], a[j + 5])})
	datos[t] = {"c": C, "m": b.slice(o)}; mundo.coche.f.aceras[t] = datos[t].m

func _pon_tesela(t: Vector2i, m: ArrayMesh) -> void:
	var x := MeshInstance3D.new(); x.mesh = m; x.position = Vector3((t.x + 0.5) * TA, 0, -(t.y + 0.5) * TA); x.layers = 1
	for i in m.get_surface_count(): x.set_surface_override_material(i, mats[m.surface_get_name(i)])
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; add_child(x); tes[t] = {"n": x}

func _pon_extra(t: Vector2i, m: ArrayMesh) -> void:
	var x := MeshInstance3D.new(); x.mesh = m; x.position = Vector3((t.x + 0.5) * TA, 0, -(t.y + 0.5) * TA); x.set_surface_override_material(0, mats.suelo)
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Equipo.movil else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; add_child(x); ext[t] = x

func _process(dt: float) -> void:
	if not visible or not listo: return
	t_sem += dt; _tz -= dt; var p: Vector2 = mundo.coche.f.pos
	for t: Vector2i in pidiendo.keys():
		var e := ResourceLoader.load_threaded_get_status(ruta(t))
		if e == ResourceLoader.THREAD_LOAD_LOADED: _pon_tesela(t, ResourceLoader.load_threaded_get(ruta(t))); pidiendo.erase(t)
		elif e != ResourceLoader.THREAD_LOAD_IN_PROGRESS: pidiendo.erase(t)
	for t: Vector2i in pidx.keys():
		var e := ResourceLoader.load_threaded_get_status(rutax(t))
		if e == ResourceLoader.THREAD_LOAD_LOADED: _pon_extra(t, ResourceLoader.load_threaded_get(rutax(t))); pidx.erase(t)
		elif e != ResourceLoader.THREAD_LOAD_IN_PROGRESS: pidx.erase(t)
	if _tz <= 0.0: _tz = 0.25; _revisa(p)
	var hasta := Time.get_ticks_usec() + (1500 if Equipo.movil else 2500)
	while not _cola.is_empty() and Time.get_ticks_usec() < hasta: var f: Callable = _cola.pop_front(); f.call()
	for k: int in semaf:
		for f in 2:
			var e := estado("%d,0" % k, f); var L: Array = luces["%d,0" % k][f]
			for i in 3: (L[i] as StandardMaterial3D).emission_energy_multiplier = 4.5 if i == e else 0.0
	RenderingServer.global_shader_parameter_set("base_suelo", mundo.coche.f.alto)

func _d2(t: Vector2i, p: Vector2) -> float:
	var c := Vector2((t.x + 0.5) * TA, -(t.y + 0.5) * TA); var q := (p - c).abs() - Vector2(TA, TA) * 0.5; return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()

func _revisa(p: Vector2, todo := false) -> void:
	var c := _tesela(p); var n := int(ceil(R_VER / TA)); var falta := []
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var t := c + Vector2i(i, j); if not ind.has(t) or tes.has(t) or pidiendo.has(t): continue
			var q := _d2(t, p); if q < R_VER: falta.append([q, t])
	falta.sort_custom(func(a, b): return a[0] < b[0])
	for q: Array in falta:
		var t: Vector2i = q[1]
		if todo and q[0] < 320.0: _pon_tesela(t, load(ruta(t)))
		elif pidiendo.size() < (4 if Equipo.movil else 10): ResourceLoader.load_threaded_request(ruta(t), "", false, ResourceLoader.CACHE_MODE_IGNORE); pidiendo[t] = true
	var nx := int(ceil(R_EXT / TA))
	for i in range(-nx, nx + 1):
		for j in range(-nx, nx + 1):
			var t := c + Vector2i(i, j); if not ind.has(t) or ext.has(t) or pidx.has(t) or _d2(t, p) > R_EXT: continue
			if not conx.has(t): conx[t] = ResourceLoader.exists(rutax(t))
			if not conx[t]: continue
			if todo: _pon_extra(t, load(rutax(t)))
			else: ResourceLoader.load_threaded_request(rutax(t), "", false, ResourceLoader.CACHE_MODE_IGNORE); pidx[t] = true
	for t: Vector2i in ext.keys(): if _d2(t, p) > R_EXT + 70.0: ext[t].queue_free(); ext.erase(t)
	for t: Vector2i in tes.keys(): if _d2(t, p) > R_VER + 160.0: tes[t].n.queue_free(); tes.erase(t)
	for i in range(-3, 4): for j in range(-3, 4): var t := c + Vector2i(i, j); if _d2(t, p) < R_ARBOL + 60.0: _datos(t)
	for t: Vector2i in datos.keys(): if _d2(t, p) > R_ARBOL + 260.0: datos.erase(t); mundo.coche.f.aceras.erase(t)
	_celdas(p, todo); _semaf_cerca(p); trafico.reciclar(); gente.reciclar()
	mundo.coche.f.tableros = tableros.filter(func(q: Array): return p.distance_squared_to(q[0]) < 14400.0)

# ------------------------------------------------------------------ celdas de 50 m: árboles, farolas, coches aparcados y choques
func _celdas(p: Vector2, todo: bool) -> void:
	var c := _celda(p); var n := int(ceil(R_ARBOL / CE)) + 1
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var k := c + Vector2i(i, j); var dq := ((Vector2(k) + Vector2(0.5, 0.5)) * CE - p).length() - 25.0; if dq > R_ARBOL: continue
			var t := Vector2i(int(floor(k.x * CE / TA)), int(floor(-(k.y + 1) * CE / TA))); if not datos.has(t): continue
			var D: Dictionary = datos[t].c.get(k, {})
			if D.is_empty(): continue
			if not celdas.has(k): celdas[k] = {"d": D, "lej": _lejos_celda(D), "cer": null, "coches": null, "cajas": []}
			var z: Dictionary = celdas[k]
			if dq < (45.0 if not Equipo.movil else 28.0) and z.cer == null: z.cer = []; _cerca_celda(z)
			if dq < R_COCHES and z.coches == null: z.coches = []; _aparca(k, z, todo)
	for k: Vector2i in celdas.keys():
		var z: Dictionary = celdas[k]; var dq := ((Vector2(k) + Vector2(0.5, 0.5)) * CE - p).length() - 25.0
		if dq > 70.0 and z.cer != null: for x in z.cer: x.queue_free()
		if dq > 70.0: z.cer = null; for x in z.lej: if x.has_meta("arb"): x.visibility_range_begin = 0.0
		if dq > R_COCHES + 40.0 and z.coches != null: for x in z.coches: if is_instance_valid(x): x.queue_free()
		if dq > R_COCHES + 40.0: z.coches = null; z.cajas = []
		if dq > R_ARBOL + 60.0: for x in z.lej: x.queue_free()
		if dq > R_ARBOL + 60.0: celdas.erase(k)
	if c != _celda_yo or todo: _celda_yo = c; _choques()

func _choques() -> void:
	var L := []; plazas = []
	for i in range(-1, 2):
		for j in range(-1, 2):
			var z: Dictionary = celdas.get(_celda_yo + Vector2i(i, j), {})
			if not z.is_empty(): L.append_array(z.d.cajas); L.append_array(z.cajas)
	for i in range(-2, 3): for j in range(-2, 3): var z: Dictionary = celdas.get(_celda_yo + Vector2i(i, j), {}); if not z.is_empty(): plazas.append_array(z.d.pz)
	for s: Array in d.semaforos: var q := Vector2(s[0], -s[1]); if q.distance_squared_to(mundo.coche.f.pos) < 4900.0: L.append({"c": q, "h": Vector2(0.08, 0.08), "a": 0.0, "n": 0, "z": _alza(q)})
	var F := []
	for i in range(-1, 2):
		for j in range(-1, 2):
			var z: Dictionary = celdas.get(_celda_yo + Vector2i(i, j), {})
			if not z.is_empty(): for a: Vector4 in z.d.far: F.append(Vector3(a.x, a.y + 4.0, a.z))
	mundo.tiempo._lamparas["granada"].p = F; mundo.coche.f.cajas = L; mundo.coche.f.actualizar_cercanas()

func _mm(me: Mesh, T: Array, fin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = T.size()
	for i in T.size(): mm.set_instance_transform(i, T[i])
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = fin; add_child(q); return q

func _tr_arbol(a: Vector4) -> Transform3D:
	var h := fposmod(a.x * 0.37 + a.z * 0.71, 1.0); var t := int(a.w); var ra := (a.w - t) * 10.0; var e: float = [1.15 + h * 0.45, 1.0 + h * 0.7, 0.9, 0.55 + h * 0.2][t]; if ra > 0.5: e = clampf(ra * R_COPA, 0.4, 2.3)
	return Transform3D(Basis(Vector3.UP, a.x * 1.7 + a.z).scaled(Vector3(e, e * (1.0 + h * 0.15), e)), Vector3(a.x, a.y, a.z))

func _lejos_celda(D: Dictionary) -> Array:
	var L := []
	if not D.arb.is_empty():
		var T: Array = D.arb.map(_tr_arbol)
		for n in ["hojas_l2", "tronco_l2"]: var q := _mm(mundo._arb[n], T, R_ARBOL + 60.0 if n == "hojas_l2" else R_ARBOL * 0.4); q.set_meta("arb", 1); L.append(q)
	if not D.far.is_empty():
		L.append(_mm(mundo._far, D.far.map(func(a: Vector4): return Transform3D(Basis(Vector3.UP, a.w).scaled(Vector3.ONE * 1.15), Vector3(a.x, a.y, a.z))), Equipo.lejos(150.0)))
		var h := _mm(_quad(), D.far.map(func(a: Vector4): return Transform3D(Basis().scaled(Vector3.ONE * 2.6), Vector3(a.x, a.y + 4.0, a.z))), 260.0); h.material_override = mundo.tiempo._mat_halo; h.visible = mundo.tiempo.noche > 0.1; h.set_meta("halo", 1); L.append(h)
	return L
var _qm: QuadMesh
func _quad() -> QuadMesh:
	if _qm == null: _qm = QuadMesh.new(); _qm.size = Vector2(1, 1)
	return _qm

## balcones con volumen: el hueco va pintado en la fachada y aquí se le añade la losa y la baranda
const COL_BAL := {0: [3, 1, 1, 3, 1, 1, 3, 1], 3: [3, 1, 2, 3, 1, 1, 3, 2], 4: [6, 1, 1, 6, 1, 2, 6, 1], 5: [4, 4, 4, 4, 4, 4, 4, 4], 6: [4, 0, 5, 4, 0, 4, 5, 0], 7: [5, 4, 5, 4, 5, 0, 5, 4], 9: [1, 3, 0, 1, 3, 0, 2, 3], 11: [3, 3, 1, 3, 3, 2, 3, 1], 16: [17, 22, 17, 22, 17, 22, 17, 22], 17: [17, 17, 17, 17, 17, 17, 17, 17], 18: [21, 22, 17, 22, 17, 22, 17, 22], 19: [17, 17, 22, 17, 17, 22, 17, 17], 20: [1, 17, 1, 2, 17, 1, 2, 17], 21: [20, 1, 22, 20, 1, 22, 20, 1], 22: [20, 20, 1, 21, 20, 1, 20, 2]}
const BALCON := {3: 1, 4: 0, 17: 0, 20: 1, 21: 0}       # hueco -> baranda de hierro (0) o de obra (1)
var _bal: Array = []
func _baranda(ancho: float, fondo: float, alto_: float, hierro: bool) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_smooth_group(-1)
	var caja := func(c: Vector3, t: Vector3, col: Color) -> void:
		s.set_color(col); var h := t * 0.5
		for e in [[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)], [Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)], [Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)]]:
			var n: Vector3 = e[0]; var u: Vector3 = e[1]; var w: Vector3 = e[2]; s.set_normal(n)
			for q in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]: s.add_vertex(c + (n + w * q[0] + u * q[1]) * h)
	caja.call(Vector3(0, -0.07, fondo * 0.5), Vector3(ancho, 0.14, fondo), Color(0.50, 0.48, 0.44))
	var m := Color(0.025, 0.027, 0.027) if hierro else Color(0.55, 0.55, 0.53); var g := 0.03 if hierro else 0.045
	for y in ([alto_, 0.08] if hierro else [alto_]):
		caja.call(Vector3(0, y, fondo - 0.03), Vector3(ancho, g, g), m)
		for x in [-1.0, 1.0]: caja.call(Vector3(x * (ancho * 0.5 - 0.02), y, fondo * 0.5), Vector3(g, g, fondo), m)
	if hierro:
		var k := int(ancho / (0.13 if not Equipo.movil else 0.24))
		for i in k + 1: caja.call(Vector3(-ancho * 0.5 + 0.02 + i * (ancho - 0.04) / k, alto_ * 0.5, fondo - 0.03), Vector3(0.016, alto_, 0.016), m)
		if not Equipo.movil: for x in [-1.0, 1.0]: for i in 3: caja.call(Vector3(x * (ancho * 0.5 - 0.02), alto_ * 0.5, fondo * (0.2 + i * 0.25)), Vector3(0.016, alto_, 0.016), m)
	else: caja.call(Vector3(0, alto_ * 0.46, fondo - 0.04), Vector3(ancho, alto_ * 0.86, 0.05), Color(0.44, 0.42, 0.38)); for x in [-1.0, 1.0]: caja.call(Vector3(x * (ancho * 0.5 - 0.03), alto_ * 0.46, fondo * 0.5), Vector3(0.05, alto_ * 0.86, fondo), Color(0.44, 0.42, 0.38))
	var me := s.commit(); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.roughness = 0.7; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; me.surface_set_material(0, mt); return me

func _balcones(z: Dictionary) -> void:
	if z.d.bal.is_empty(): return
	if _bal.is_empty(): _bal = [_baranda(1.75, 0.42, 1.0, true), _baranda(2.7, 0.95, 1.02, false)]
	var T := [[], []]
	for w: PackedFloat32Array in z.d.bal:
		var a := Vector2(w[0], -w[1]); var b := Vector2(w[2], -w[3]); var u := (b - a).normalized(); var n := Vector2(-u.y, u.x); var B := Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(n.x, 0, n.y)); var L: Array = COL_BAL[int(w[8])]; var nb := int(w[6]); var pa := a.distance_to(b) / nb
		for i in nb:
			var k: int = L[(i + int(w[9])) & 7]; if not BALCON.has(k): continue
			for p in range(1, int(w[7])): var q := a + u * (i + 0.5) * pa; T[BALCON[k]].append(Transform3D(B * Basis.from_scale(Vector3(pa / 3.0, 1, 1)), Vector3(q.x, w[4] + (p + 0.02) * w[5], q.y)))
	for i in 2: if not T[i].is_empty(): z.cer.append(_mm(_bal[i], T[i], 0.0))

## de cerca, los árboles con más detalle y su sombra
func _cerca_celda(z: Dictionary) -> void:
	_balcones(z)
	if z.d.arb.is_empty(): return
	var T: Array = z.d.arb.map(_tr_arbol); var q := "l1" if Equipo.movil or T.size() > 14 else "l0"
	for k in ["hojas_", "tronco_"]:
		var x := _mm(mundo._arb[k + q], T, 0.0); if not Equipo.movil: x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		z.cer.append(x)
	for x in z.lej: if x.has_meta("arb"): x.visibility_range_begin = 9999.0

## los aparcados salen siempre igual en cada celda; así en red todos ven lo mismo
func _aparca(k: Vector2i, z: Dictionary, ya: bool) -> void:
	if z.d.pz.is_empty(): return
	var r := RandomNumberGenerator.new(); r.seed = hash(k) + _sem; var peso := []; for c in mundo.COLORES: for i in c[2]: peso.append(c)
	var yo: Vector2 = mundo.coche.f.pos; var oc := lerpf(0.62, 0.90, clampf((mundo.ocupacion - 0.6) / 0.34, 0.0, 1.0)); if Equipo.movil: oc *= 0.85
	for b: Dictionary in z.d.pz:
		b.libre = r.randf() > oc; var m: String = ["compacto", "compacto", "hatch", "hatch", "hatch", "sedan", "sedan", "familiar", "familiar", "suv", "suv", "todoterreno", "monovolumen", "cupe", "pickup", "reparto", "taxi"][r.randi() % 17]; var co: Array = peso[r.randi() % peso.size()]; var g := r.randf(); var y0 := r.randf_range(-0.022, 0.022); var ax := r.randf_range(-0.2, 0.7); var ay := r.randf_range(-0.10, 0.10)
		if b.p.distance_to(yo) < 4.5: b.libre = true
		if b.libre: continue
		if b.l < 5.3 and mundo.MODELOS[m][0] > b.l - 0.4: m = "hatch"
		var D: Array = mundo.MODELOS[m]; var y: float = b.yaw + y0; if b.t == "bateria" and g < 0.42: y += PI
		var f := Vector2(-sin(b.yaw), -cos(b.yaw)); var rr := Vector2(cos(b.yaw), -sin(b.yaw)); var p: Vector2 = b.p + f * clampf((b.l - D[0]) * 0.5 * ax, -0.25, 0.35) + rr * ay
		z.cajas.append({"c": p, "h": Vector2(D[0] * 0.5, D[1] * 0.5), "a": atan2(-cos(y), -sin(y)), "n": 0, "z": _alza(p)})
		var hace := func() -> void:
			if z.coches == null: return
			var u: Vector2 = Vector2(-sin(y), -cos(y)) * D[0] * 0.3; var v: Vector2 = Vector2(cos(y), -sin(y)) * D[1] * 0.4; var h0 := alto(p + u); var h1 := alto(p - u); var e0 := alto(p + v); var e1 := alto(p - v)
			var x := Node3D.new(); x.transform = Transform3D(Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, atan2(h0 - h1, D[0] * 0.6)) * Basis(Vector3.BACK, atan2(e0 - e1, D[1] * 0.8)), Vector3(p.x, (h0 + h1) * 0.5, p.y)); var cc: Color = (co[0] as Color).linear_to_srgb(); cc.a = co[1]
			mundo._vestir(x, m, cc, 1, true); add_child(x); z.coches.append(x)
			var s := MeshInstance3D.new(); s.mesh = mundo.mancha; s.scale = Vector3(D[1] * 1.45, 1, D[0] * 1.22); s.position.y = 0.02; s.visibility_range_end = Equipo.lejos(60.0); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.add_child(s)
		if ya and b.p.distance_to(yo) < 60.0: hace.call()
		else: _cola.append(hace)
	if absi(k.x - _celda_yo.x) < 2 and absi(k.y - _celda_yo.y) < 2: _choques()

var _sem := 0
func barajar() -> void:
	_sem = randi() % 100000 if mundo.red == null or mundo.red.modo == 0 else mundo.red._semilla
	for z: Dictionary in celdas.values():
		if z.coches != null: for x in z.coches: if is_instance_valid(x): x.queue_free()
		z.coches = null; z.cajas = []
	_cola.clear(); _revisa(mundo.coche.f.pos, true); trafico.repartir(); gente.repartir()

# ------------------------------------------------------------------ semáforos cercanos
func _semaf_cerca(p: Vector2) -> void:
	for s: Array in d.semaforos:
		var k := int(s[4]); if semaf.has(k) or Vector2(s[0], -s[1]).distance_squared_to(p) > 48400.0: continue
		semaf[k] = []; luces["%d,0" % k] = [_tres(), _tres()]
		for q: Array in d.semaforos: if int(q[4]) == k: semaf[k].append(poste(q, luces["%d,0" % k][int(q[3])], q[6] + 0.12))
	for k: int in semaf.keys():
		if Vector2(semaf[k][0].position.x, semaf[k][0].position.z).distance_squared_to(p) > 90000.0:
			for n in semaf[k]: n.queue_free()
			semaf.erase(k); luces.erase("%d,0" % k)

# ------------------------------------------------------------------ Sierra Nevada y los montes de alrededor
func _horizonte() -> void:
	if not ResourceLoader.exists("res://assets/granada/horizonte.res"): return
	horizonte = MeshInstance3D.new(); horizonte.mesh = load("res://assets/granada/horizonte.res"); var m := ShaderMaterial.new(); m.shader = Equipo.sh("horizonte"); m.set_shader_parameter("cerca", R_VER * 0.86); m.set_shader_parameter("lejos", R_VER * 1.12); horizonte.material_override = m
	horizonte.custom_aabb = AABB(Vector3(-60000, -5000, -60000), Vector3(120000, 10000, 120000)); horizonte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(horizonte)

func activar(si: bool) -> void:
	visible = si; process_mode = Node.PROCESS_MODE_INHERIT if si else Node.PROCESS_MODE_DISABLED
	var f: Fisica = mundo.coche.f; f.ciudad = si; f.moviles = trafico.cajas if si else []; f.monte = si
	if si:
		f.alturas = alturas; f.alt_o = Vector2(-10200.0, -4500.0); f.alt_e = 4.0; f.alt_w = 3601; f.alt_h = 2251; f.alt_z0 = -90.0; f.alt_z1 = 410.0
	else:
		f.tableros = []; f.aceras.clear(); datos.clear(); RenderingServer.global_shader_parameter_set("base_suelo", 0.0)
		for t in tes: tes[t].n.queue_free()
		for t in ext: ext[t].queue_free()
		ext.clear()
		for z: Dictionary in celdas.values(): for x in z.lej + (z.cer if z.cer else []) + (z.coches if z.coches else []): if is_instance_valid(x): x.queue_free()
		tes.clear(); celdas.clear(); _cola.clear(); _celda_yo = Vector2i(99999, 0)
	for q in trafico.sonidos: if si and not q.playing: q.play()
