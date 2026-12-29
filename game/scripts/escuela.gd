class_name Escuela
extends Node3D
## Autoescuela: ejercicios con flechas en el suelo, nota del 0 al 10 y repetición vista desde arriba. Fuera de aquí no se puntúa nada.
const LEC := [
	{"id": "parar", "t": "Arrancar y parar", "s": "Sal suave y para en la caja", "mapa": 1, "tipo": "caja", "par": 45},
	{"id": "frente", "t": "Batería de frente", "s": "Entra de morro en la plaza", "mapa": 0, "tipo": "frente", "par": 45},
	{"id": "atras", "t": "Batería marcha atrás", "s": "Pasa de largo y entra de culo", "mapa": 0, "tipo": "atras", "par": 60},
	{"id": "espiga", "t": "En espiga", "s": "Plazas inclinadas", "mapa": 0, "tipo": "espiga", "par": 45},
	{"id": "linea", "t": "En línea", "s": "Entre dos coches, en la calle", "mapa": 1, "tipo": "linea", "par": 75},
	{"id": "rampa", "t": "Rampa del garaje", "s": "Baja despacio y para abajo", "mapa": 1, "tipo": "rampa", "par": 45},
	{"id": "cuesta", "t": "Arranque en cuesta", "s": "10 % de pendiente, sin irte atrás", "mapa": 7, "tipo": "cuesta", "par": 40},
	{"id": "rotonda", "t": "Rotonda", "s": "Ceda, vuelta y sal con intermitente", "mapa": 3, "tipo": "rotonda", "par": 75},
	{"id": "semaforo", "t": "Semáforos", "s": "Cruza con tráfico y peatones", "mapa": 3, "tipo": "semaforo", "par": 110},
	{"id": "carretera", "t": "Hasta quinta", "s": "Sube marchas y llega a 80", "mapa": 6, "tipo": "carretera", "par": 110}]
var mundo: Node3D; var coche: Coche
var notas: Dictionary = {}                  # id -> mejor nota
var act := -1; var estado := ""             # "", "haciendo", "nota", "repeticion"
var cam: PackedVector2Array; var sen: PackedInt32Array; var i := 0        # camino del eje trasero y sentido de cada punto
var meta_p := Vector2.ZERO; var meta_y := 0.0; var meta_w := 2.5; var meta_l := 5.0
var ini_p := Vector2.ZERO; var ini_y := 0.0; var ini_h := 0.0
var t := 0.0; var nota := 0.0; var motivos: Array = []; var fallos: Dictionary = {}
var graba: Array = []; var t_rep := 0.0; var _tg := 0.0
var _mm: MultiMeshInstance3D; var _caja: MeshInstance3D; var _mat_caja: ShaderMaterial
var _sentido := 0; var _s_antes := 0; var _ref := Vector2.ZERO; var _vmax := 0.0; var _m5 := false; var _interm_ok := false; var _salida := -1; var _lineas: Array = []; var _quieto := 0.0; var _atras := 0.0; var _movido := false; var _exceso := 0.0; var _tras_golpe := 0.0; var _libre_i := 0

func _ready() -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_normal(Vector3.UP)
	for v in [[0, 0, -0.62], [0.42, 0, -0.02], [0, 0, -0.22], [0, 0, -0.62], [0, 0, -0.22], [-0.42, 0, -0.02], [-0.42, 0, 0.20], [-0.42, 0, -0.02], [0, 0, -0.22], [-0.42, 0, 0.20], [0, 0, -0.22], [0, 0, 0.0], [0.42, 0, 0.20], [0, 0, 0.0], [0, 0, -0.22], [0.42, 0, 0.20], [0, 0, -0.22], [0.42, 0, -0.02]]: s.add_vertex(Vector3(v[0], v[1], v[2]))
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/guia.gdshader"); var me := s.commit(); me.surface_set_material(0, mt)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = me; _mm = MultiMeshInstance3D.new(); _mm.multimesh = mm; _mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _mm.layers = 3; add_child(_mm)
	_caja = MeshInstance3D.new(); _caja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _caja.layers = 3; _mat_caja = mt; add_child(_caja); visible = false
	coche.f.calado.connect(func(): _falta("Se te ha calado", 1.0)); coche.f.roce_bordillo.connect(func(_v): _falta("Has rozado el bordillo", 0.75))
	coche.f.golpe.connect(func(v: float): if v > 0.15 and _tras_golpe <= 0.0: _falta("Has tocado algo", 2.0); _tras_golpe = 1.5)

func _falta(m: String, resta: float) -> void:
	if estado != "haciendo" or t < 0.3: return
	if not fallos.has(m): fallos[m] = [0, 0.0]
	fallos[m][0] += 1; fallos[m][1] += resta

# ------------------------------------------------------------------ preparar un ejercicio
func empezar(n: int) -> void:
	if mundo.red and mundo.red.activa(): coche.avisar("Sal de la partida en red para usar la autoescuela", 6.0); return
	parar(); act = n; var L: Dictionary = LEC[n]
	if mundo.ultima != L.mapa or (L.mapa >= 3) != mundo.en_ciudad: estado = "cargando"; await mundo.pedir_ir(L.mapa, true)
	var oc: float = mundo.ocupacion; mundo.ocupacion = 0.62 if L.tipo == "frente" else 0.80; seed(100 + n * 7); mundo.barajar(); randomize(); mundo.ocupacion = oc; _libre_i = 0
	cam = PackedVector2Array(); sen = PackedInt32Array(); _lineas = []; _salida = -1; ini_h = 0.0; meta_w = 2.5; meta_l = 5.0; var ok := true
	coche.f.colocar(Vector2(900, 900), 0.0, 0.0)
	match L.tipo:
		"caja": _prep_caja()
		"frente", "atras", "espiga", "linea": ok = _prep_plaza(L.tipo)
		"rampa": ok = _prep_rampa()
		"cuesta": _prep_cuesta()
		"rotonda", "semaforo": _prep_ciudad(L.tipo)
		"carretera": _prep_carretera()
	if not ok: act = -1; coche.avisar("Ese ejercicio no cabe con este coche: prueba con otro", 6.0); mundo.recolocar(); return
	reiniciar()

func reiniciar() -> void:
	var f := coche.f; f.colocar(ini_p, ini_y, ini_h); f.mano = 1.0; coche.meter(0); coche.g_volante = 0.0; coche.interm = 0; coche.reset_physics_interpolation()
	if mundo.en_ciudad: mundo.ciudad.trafico.repartir()
	i = 0; t = 0.0; fallos = {}; motivos = []; graba = []; _tg = 0.0; _sentido = 0; _vmax = 0.0; _m5 = false; _interm_ok = false; _quieto = 0.0; _atras = 0.0; _movido = false; _exceso = 0.0; _ref = f.eje_trasero(); _s_antes = 0; estado = "haciendo"; visible = true; coche.aparcado = false
	for l in _lineas: l.hecho = false
	_dibuja_caja(); _flechas(true); _texto_inicial()

func parar() -> void:
	estado = ""; act = -1; visible = false

func _texto_inicial() -> void:
	var s: String = {"caja": "Arranca, mete primera y sigue las flechas azules. Para dentro de la caja verde y pon el freno de mano", "frente": "Sigue las flechas azules hasta la plaza verde", "espiga": "Sigue las flechas azules hasta la plaza verde", "atras": "Avanza por las flechas azules; luego, marcha atrás por las naranjas", "linea": "Ponte junto al coche de delante; luego, marcha atrás por las naranjas", "rampa": "Baja en primera frenando con el motor y para en la caja verde",
		"cuesta": "Pisa embrague, primera, gas, suelta hasta que tire y quita el freno de mano", "rotonda": "Cede el paso, da la vuelta y pon el intermitente derecho para salir", "semaforo": "Sigue las flechas respetando semáforos y peatones", "carretera": "Incorpórate mirando y sube marchas hasta quinta"}[LEC[act].tipo]
	coche.avisar(s, 14.0)

func _recta(a: Vector2, b: Vector2, s := 1) -> void:
	var n := maxi(1, int(a.distance_to(b) / 0.5))
	for k in n + 1: cam.append(a.lerp(b, float(k) / n)); sen.append(s)

static func _ade(y: float) -> Vector2: return Vector2(-sin(y), -cos(y))

func _meta(p: Vector2, y: float, w := 2.5, l := 5.0) -> void: meta_p = p; meta_y = y; meta_w = w; meta_l = l

func _prep_caja() -> void:
	var s: Array = mundo.SALIDAS[1]; ini_p = s[0]; ini_y = s[1]; var d := _ade(ini_y); _recta(ini_p - d * coche.f.EJE_T, ini_p + d * (46.0 - coche.f.EJE_T)); _meta(ini_p + d * 46.0, ini_y, 2.6, 5.6)

func _prep_rampa() -> bool:
	if coche.auto == "camion": return false
	ini_p = Vector2(-40.5, 4.0); ini_y = 0.0; var fin := Vector2(-40.5, -36.0); _recta(ini_p + Vector2(0, coche.f.EJE_T), fin + Vector2(0, coche.f.EJE_T)); _meta(fin, 0.0, 2.6, 5.6); return true

func _prep_cuesta() -> void:
	var q: Dictionary = mundo.ciudad.d.cuesta; ini_p = Vector2(q.x, -q.y); ini_y = float(q.h) - PI / 2; ini_h = coche.f.relieve(ini_p); var d := _ade(ini_y); _recta(ini_p - d * coche.f.EJE_T, ini_p + d * 26.0); _meta(ini_p + d * 27.5, ini_y, 3.0, 5.6)

## recorrido por los carriles de la ciudad: [carril de salida, giros…]
func _prep_ciudad(tipo: String) -> void:
	var C: Array = mundo.ciudad.trafico.C; var ruta: Array = []
	if tipo == "rotonda":
		ruta = [4]; var c: int = C[4].sig[0]; ruta.append(c); c = C[c].sig[0]; var sal := 0
		while sal < 2:                                            # se pasa la primera salida y se coge la segunda
			ruta.append(c)
			if C[c].sig.size() > 1: sal += 1; c = C[c].sig[1] if sal == 2 else C[c].sig[0]
			else: c = C[c].sig[0]
		_salida = c; ruta.append(c); ruta.append(C[c].sig[0])
	else:
		ruta = [11]
		for g in ["recto", "", "", ""]:
			var c: int = ruta[-1]; var op: Array = C[c].sig; var sig: int = op[0]
			for o: int in op: if g != "" and C[o].get("g", "") == g: sig = o
			if C[c].t == "via" and ruta.size() > 3: break
			ruta.append(sig)
	var P := PackedVector2Array(); var ini := 26.0 if tipo == "rotonda" else 34.0
	for k in ruta.size():
		var c: Dictionary = C[ruta[k]]; var a := 0.0; var b: float = c.l
		if k == 0: a = c.l - ini
		if k == ruta.size() - 1: b = minf(c.l, 44.0)
		var s := a
		while s < b: P.append(mundo.ciudad.trafico.punto(ruta[k], s)); s += 0.6
		if c.has("sem") and k < ruta.size() - 1: _lineas.append({"n": P.size() - 1 - 8, "sem": "%d,%d" % [c.sem[0], c.sem[1]], "fase": int(c.fase), "hecho": false})
		if ruta[k] == _salida: _libre_i = P.size()
	cam = P; sen.resize(P.size()); sen.fill(1); var d := (P[1] - P[0]).normalized(); ini_y = atan2(-d.x, -d.y); ini_p = P[0] + d * coche.f.EJE_T
	var e := P[-1]; d = (P[-1] - P[-3]).normalized(); _meta(e, atan2(-d.x, -d.y), 3.2, 5.0)

func _prep_carretera() -> void:
	var E: Array = mundo.ciudad.d.eje; var n := E.size(); var mejor := 0; var md := 1e9; var des := Vector2(-60.0, 160.0)
	for k in n: var d := Vector2(E[k][0], -E[k][1]).distance_to(des); if d < md: md = d; mejor = k
	# por el carril derecho en el sentido del trazado, un kilómetro largo
	var P := PackedVector2Array()
	for k in 260:
		var a := Vector2(E[(mejor + 6 + k) % n][0], -E[(mejor + 6 + k) % n][1]); var b := Vector2(E[(mejor + 7 + k) % n][0], -E[(mejor + 7 + k) % n][1]); var d := (b - a).normalized(); var r := Vector2(-d.y, d.x)
		for j in 6: P.append(a.lerp(b, j / 6.0) + r * 1.85)
	cam = P; sen.resize(P.size()); sen.fill(1); var d := (P[3] - P[0]).normalized(); ini_y = atan2(-d.x, -d.y); ini_p = P[0] + d * coche.f.EJE_T + Vector2(-d.y, d.x) * 2.6; ini_h = coche.f.relieve(ini_p); _meta(P[-1], ini_y, 4.0, 1.0)

# --- plazas: se busca una maniobra que quepa de verdad con el coche elegido
func _cabe(p: Vector2, y: float, m: float) -> bool:
	var f := coche.f; var fw := _ade(y); var c := p + fw * (f.LARGO_DEL - f.LARGO_TRAS) * 0.5; var h := Vector2((f.LARGO_DEL + f.LARGO_TRAS) * 0.5 + m, f.ANCHO + m); var a := atan2(fw.y, fw.x)
	for q: Dictionary in _cerca: if Fisica.obb(c, h, a, q.c, q.h, q.a): return false
	var r := Vector2(-fw.y, fw.x)
	for w: Vector2 in f.RUEDAS: if f.suelo(p + r * w.x + fw * w.y) > 0.05: return false
	return true
var _cerca: Array = []

## tramos = [[metros, curvatura con signo]…] saliendo de la plaza; g = +1 si sale hacia delante. Devuelve poses del centro o [].
func _sale(p: Vector2, y: float, g: float, tramos: Array, m: float) -> Array:
	var f := coche.f; var r := p - _ade(y) * f.EJE_T; var out := [[r, y]]; var ds := 0.25
	for q: Array in tramos:
		var n := maxi(1, int(round(q[0] / ds))); var h: float = q[0] / n
		for k in n:
			y += q[1] * h * 0.5; r += _ade(y) * g * h; y += q[1] * h * 0.5; out.append([r, y])
			if not _cabe(r + _ade(y) * f.EJE_T, y, m if out.size() > 6 else 0.02): return []
	return out

func _prep_plaza(tipo: String) -> bool:
	var f := coche.f; var L := []; var zona := "calle" if tipo == "linea" else "super"; var tt: String = {"frente": "bateria", "atras": "bateria"}.get(tipo, tipo); f._piso = 0.0
	for b: Dictionary in mundo.plazas: if b.zona == zona and b.t == tt and b.libre: L.append(b)
	for margen in [0.30, 0.20, 0.12, 0.05]:
		for b: Dictionary in L:
			_cerca = []
			for q: Dictionary in f.cajas: if q.n == 0 and q.c.distance_to(b.p) < 22.0: _cerca.append(q)
			var yf: float = b.yaw + (PI if tipo == "atras" else 0.0); var fw := _ade(yf); var c: Vector2 = b.p - fw * (f.LARGO_DEL - f.LARGO_TRAS) * 0.5
			if tipo == "linea":
				for R in [4.5, 5.0, 5.6]:
					for gr in [34, 38, 42, 46, 50]:
						for s0 in [0.0, 0.25]:
							var an := deg_to_rad(gr); var s := _sale(c - fw * 0.25, yf, 1.0, [[maxf(s0, 0.05), 0.0], [R * an, 1.0 / R], [R * an, -1.0 / R], [1.0, 0.0]], margen)
							if s.is_empty() or (s[-1][0] - s[0][0]).dot(Vector2(-fw.y, fw.x)) > -2.15: continue
							return _monta(s, 9.0, true, c, yf, b)
			else:
				var g := 1.0 if tipo == "atras" else -1.0
				for ya: float in [PI / 2, -PI / 2]:
					var giro := wrapf(ya - yf, -PI, PI)
					if absf(giro) > 1.75: continue
					for R in [5.6, 5.0, 4.6, 4.2]:
						for s1 in [2.2, 2.8, 3.4, 4.0, 4.6, 5.2]:
							for ab in ([0.0] if tipo != "frente" else [0.0, 0.30, 0.50]):          # de frente ayuda abrirse antes hacia el otro lado
								var s := _sale(c, yf, g, [[s1, 0.0], [R * (absf(giro) + ab), signf(giro) / R], [R * ab * 1.2, -signf(giro) / (R * 1.2)], [1.0, 0.0]], margen)
								if s.is_empty(): continue
								if _monta(s, 8.0, tipo == "atras", c, yf, b): return true
	return false

## `s` son las poses saliendo de la plaza: al revés son la entrada. Delante se añade una recta de aproximación.
func _monta(s: Array, recta: float, atras: bool, c: Vector2, yf: float, b: Dictionary) -> bool:
	var f := coche.f; var u: Array = s[-1]; var fw := _ade(u[1]); var largo := recta
	while largo > 2.0 and not _cabe(u[0] - fw * largo + fw * f.EJE_T, u[1], 0.15): largo -= 0.5
	if largo <= 2.0: return false
	for k in int(largo): if not _cabe(u[0] - fw * k + fw * f.EJE_T, u[1], 0.10): return false
	cam = PackedVector2Array(); sen = PackedInt32Array(); _recta(u[0] - fw * largo, u[0])
	for k in range(s.size() - 1, -1, -2): cam.append(s[k][0]); sen.append(-1 if atras else 1)
	ini_p = u[0] - fw * largo + fw * f.EJE_T; ini_y = u[1]; _meta(b.p, yf, b.w, b.l); return true

# ------------------------------------------------------------------ guías en el suelo
func _alto(p: Vector2) -> float:
	var f := coche.f
	if f.ciudad: return f.suelo(p)
	return Fisica.perfil_rampa(p.y) if p.x < -37.4 and p.x > -43.6 and p.y < -2.0 and p.y > -44.0 else 0.0

func _flechas(todo := false) -> void:
	var mm := _mm.multimesh; var P := []; var k := i; var largo := 30.0 if LEC[act].tipo != "carretera" else 70.0; var ac := 1.4; var hecho := 0.0
	while k < cam.size() - 1 and hecho < largo:
		var d := cam[k].distance_to(cam[k + 1]); ac += d; hecho += d
		if ac >= (2.1 if cam.size() < 400 else 4.2) and d > 0.01:
			ac = 0.0; var u := (cam[k + 1] - cam[k]) / d; P.append([cam[k], u, sen[k]])
		if k + 1 < sen.size() and sen[k] != sen[k + 1]: ac = 1.4; hecho = maxf(hecho, largo - 12.0)
		k += 1
	mm.instance_count = P.size()
	for j in P.size():
		var p: Vector2 = P[j][0]; var u: Vector2 = P[j][1]; var h0 := _alto(p); var h1 := _alto(p + u * 0.6); var z := Vector3(-u.x, h0 - h1, -u.y).normalized() if absf(h1 - h0) < 0.2 else Vector3(-u.x, 0, -u.y); z = Vector3(-u.x, (h0 - h1) / 0.6 if absf(h1 - h0) < 0.12 else 0.0, -u.y).normalized(); var x := Vector3.UP.cross(z).normalized()
		mm.set_instance_transform(j, Transform3D(Basis(x, z.cross(x), z), Vector3(p.x, h0 + 0.035, p.y))); var c := Color(0.10, 0.55, 1.0) if P[j][2] > 0 else Color(1.0, 0.42, 0.04); c.a = 1.0 - 0.6 * float(j) / maxf(1.0, P.size()); mm.set_instance_color(j, c)

func _dibuja_caja() -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_normal(Vector3.UP); s.set_color(Color(0.08, 0.95, 0.40, 1.0)); var u := _ade(meta_y); var r := Vector2(-u.y, u.x); var a := meta_w * 0.5 - 0.06; var b := meta_l * 0.5 - 0.06; var g := 0.10
	var v := func(x: float, y: float): var p := meta_p + r * x + u * y; s.add_vertex(Vector3(p.x, _alto(p) + 0.03, p.y))
	for q in [[-a, -b, a, -b + g], [-a, b - g, a, b], [-a, -b, -a + g, b], [a - g, -b, a, b]]:
		for k in 6: var t0: float = lerpf(q[1], q[3], k / 6.0); var t1: float = lerpf(q[1], q[3], (k + 1) / 6.0); v.call(q[0], t0); v.call(q[0], t1); v.call(q[2], t1); v.call(q[0], t0); v.call(q[2], t1); v.call(q[2], t0)
	_caja.mesh = s.commit(); _caja.mesh.surface_set_material(0, _mat_caja); _caja.visible = LEC[act].tipo != "carretera"

# ------------------------------------------------------------------ durante el ejercicio
func _physics_process(dt: float) -> void:
	if estado != "haciendo": return
	var f := coche.f; var L: Dictionary = LEC[act]; _tras_golpe -= dt
	if absf(f.v) > 0.2: _movido = true
	if _movido: t += dt
	_tg -= dt
	if _tg <= 0.0 and _movido and graba.size() < 3600: _tg = 0.1; graba.append([f.pos, f.yaw, f.v])
	# avance por el camino, sin saltarse los cambios de sentido
	var r := f.eje_trasero(); var antes := i; var mejor := i; var md := r.distance_to(cam[i])
	for k in range(i, mini(i + 26, cam.size())):
		if sen[k] != sen[i]:
			if r.distance_to(cam[k]) < 1.3 and signf(f.v) == sen[k]: mejor = k
			break
		var d := r.distance_to(cam[k]); if d < md: md = d; mejor = k
	i = mejor
	if i != antes: _flechas()
	if sen[i] != sen[antes]: coche.avisar("Ahora marcha atrás, por las flechas naranjas" if sen[i] < 0 else "Hacia delante otra vez", 5.0)
	elif i + 3 < cam.size() and sen[mini(i + 3, sen.size() - 1)] < 0 and sen[i] > 0 and _sentido >= 0 and _s_antes == 0: _s_antes = 1; coche.avisar("Para aquí y mete la marcha atrás", 6.0)
	# maniobras: cada cambio de sentido
	if absf(f.v) > 0.12:
		var s := int(signf(f.v))
		if _sentido != 0 and s != _sentido: fallos["_giros"] = [fallos.get("_giros", [0])[0] + 1, 0.0]
		_sentido = s
	_vmax = maxf(_vmax, absf(f.v)); _m5 = _m5 or (f.marcha == 5 or f.modo == Fisica.Modo.AUTOMATICO and f._auto_marcha == 5)
	match L.tipo:
		"cuesta": _atras = minf(_atras, (f.pos - ini_p).dot(_ade(ini_y)))
		"rotonda", "semaforo":
			if _salida >= 0 and coche.interm == 1 and i > _libre_i - 34 and i < _libre_i + 8: _interm_ok = true
			for l: Dictionary in _lineas:
				if not l.hecho and i >= l.n: l.hecho = true; if mundo.ciudad.estado(l.sem, l.fase) == 0: _falta("Te has saltado un semáforo en rojo", 4.0); coche.avisar("¡Estaba en rojo!", 4.0)
			if absf(f.v) > 55.0 / 3.6: _exceso += dt
	if _hecho(L, dt): _acaba(L)

func _hecho(L: Dictionary, dt: float) -> bool:
	var f := coche.f
	if L.tipo == "carretera": return i >= cam.size() - 8
	var u := _ade(meta_y); var c := f.mundo(Vector2(0, (f.LARGO_DEL - f.LARGO_TRAS) * 0.5)); var d := c - meta_p; var lat := absf(d.dot(Vector2(-u.y, u.x))); var lon := absf(d.dot(u)); var an := absf(wrapf(f.yaw - meta_y, -PI, PI)); var tl := 0.75; var ta := 0.62; var ts := 0.17
	if L.tipo in ["rotonda", "semaforo", "cuesta", "caja", "rampa"]: tl = 1.5; ta = 0.95; ts = 0.22
	elif L.tipo == "linea": tl = maxf(0.4, (meta_l - f.LARGO_DEL - f.LARGO_TRAS) * 0.5 + 0.35); ta = 0.42; ts = 0.21
	var dentro: bool = lat < ta and lon < tl and an < ts and absf(f.v) < 0.03 and _movido
	_quieto = _quieto + dt if dentro else 0.0
	if dentro and f.mano < 0.4 and _quieto > 0.6 and coche.t_aviso <= 0.5: coche.avisar("Perfecto: pon el freno de mano para acabar", 4.0)
	return dentro and f.mano > 0.5 and _quieto > 0.4

func _acaba(L: Dictionary) -> void:
	var f := coche.f; var esperados: int = {"atras": 1, "linea": 2}.get(L.tipo, 0); var g: int = fallos.get("_giros", [0])[0]; fallos.erase("_giros")
	if g > esperados and L.tipo != "carretera": fallos["Maniobras de más"] = [g - esperados, minf(2.5, (g - esperados) * 0.5)]
	var u := _ade(meta_y); var c := f.mundo(Vector2(0, (f.LARGO_DEL - f.LARGO_TRAS) * 0.5)) - meta_p; var lat := absf(c.dot(Vector2(-u.y, u.x))); var an := rad_to_deg(absf(wrapf(f.yaw - meta_y, -PI, PI)))
	if L.tipo in ["frente", "atras", "espiga", "linea"]:
		if an > 2.5: fallos["Torcido: %.0f°" % an] = [1, minf(1.5, (an - 2.5) * 0.35)]
		if lat > 0.18: fallos["Descentrado: %d cm" % int(lat * 100)] = [1, minf(1.5, (lat - 0.18) * 5.0)]
	if L.tipo == "cuesta" and _atras < -0.25: fallos["Te has ido atrás %d cm" % int(-_atras * 100)] = [1, minf(4.0, -_atras * 3.0)]
	if L.tipo == "rotonda" and not _interm_ok: fallos["Faltó el intermitente derecho al salir"] = [1, 1.0]
	if _exceso > 1.0: fallos["Muy deprisa: más de 50"] = [1, minf(2.0, _exceso * 0.3)]
	if L.tipo == "carretera":
		if not _m5: fallos["No has llegado a quinta"] = [1, 3.0]
		if _vmax * 3.6 < 78.0: fallos["Velocidad máxima: %d km/h" % int(_vmax * 3.6)] = [1, minf(3.0, (78.0 - _vmax * 3.6) * 0.1)]
	if t > L.par: fallos["Has tardado %d s" % int(t)] = [1, minf(1.5, (t - L.par) * 0.02)]
	nota = 10.0; motivos = []
	for k: String in fallos: nota -= fallos[k][1]; motivos.append([k + ("" if fallos[k][0] < 2 else "  ×%d" % fallos[k][0]), fallos[k][1]])
	motivos.sort_custom(func(a, b): return a[1] > b[1]); nota = clampf(snappedf(nota, 0.1), 0.0, 10.0); estado = "nota"; visible = false; t_rep = 0.0
	if nota > notas.get(L.id, -1.0): notas[L.id] = nota
	mundo.guardar(); coche.suena("bien", -8.0); coche.avisar("%s: %s. Nota %.1f" % [L.t, "¡aprobado!" if nota >= 5.0 else "hay que repetir", nota], 9.0); coche.pantalla.pag = coche.pantalla.PAG.find("Autoescuela")

func _process(dt: float) -> void:
	if estado == "repeticion": t_rep += dt * 2.0; if t_rep > graba.size() * 0.1 + 1.5: t_rep = 0.0

## pose de la repetición en un instante
func pose(s: float) -> Array:
	var x := clampf(s * 10.0, 0.0, graba.size() - 1.001); var k := int(x); var a: Array = graba[k]; var b: Array = graba[mini(k + 1, graba.size() - 1)]
	return [(a[0] as Vector2).lerp(b[0], x - k), lerp_angle(a[1], b[1], x - k), a[2]]
