class_name Fisica
extends RefCounted
## Física propia del coche: motor, embrague, cambio, frenos, bordillos y choques.
## Plano (x, z) de Godot. El punto de referencia es el centro del eje trasero.

# medidas del coche: las pone `ficha()` al elegir uno
var BATALLA := 2.611
var EJE_T := 1.307          # del origen del modelo al eje trasero
var RUEDA := 0.328
var MASA := 1240.0
var VIA := 0.784
var LARGO_DEL := 2.205      # del origen al morro
var LARGO_TRAS := 2.205
var ANCHO := 0.90
var FINAL := 4.05
var GIRO_MAX := 0.62        # rad de rueda con el volante a tope
var CORTE := 7500.0         # tope de vueltas (los diésel cortan antes)
var FUERZA := 1.0           # par del motor respecto a un 1.0 turbo
var BLANDO := 1.0           # suspensión: más = más balanceo
var TRACCION := 0           # 0 delantera, 1 trasera
const REL := {-1: -3.58, 0: 0.0, 1: 3.42, 2: 1.81, 3: 1.28, 4: 0.98, 5: 0.77}
const INERCIA := 0.17
var mu := 1.02              # agarre: 1.02 en seco, 0.72 lloviendo
const G := 9.81

func ficha(d: Dictionary) -> void:
	BATALLA = d.batalla; EJE_T = d.eje_t; RUEDA = d.rueda; VIA = d.via; LARGO_DEL = d.largo_del; LARGO_TRAS = d.largo_tras; ANCHO = d.ancho
	var k: Dictionary = d.fis; MASA = k.masa; FINAL = k.final; GIRO_MAX = k.giro; FUERZA = k.par; BLANDO = k.susp; CORTE = k.get("corte", 7500.0); TRACCION = 1 if k.par > 2.0 else 0
	RUEDAS = [Vector2(-VIA, BATALLA - EJE_T), Vector2(VIA, BATALLA - EJE_T), Vector2(-VIA, -EJE_T), Vector2(VIA, -EJE_T)]

enum Modo {MANUAL, SIN_EMBRAGUE, AUTOMATICO}

var modo: int = Modo.SIN_EMBRAGUE
var pos := Vector2.ZERO       # origen del coche (x, z)
var yaw := 0.0
var alto := 0.0
var cabeceo := 0.0
var balanceo := 0.0
var v := 0.0                  # m/s, positivo hacia delante
var rpm := 0.0
var encendido := false
var contacto := false
var arrancando := false
var t_arranque := 0.0
var gas := 0.0
var freno := 0.0
var embrague := 0.0           # 1 = pisado
var mano := 1.0               # freno de mano 0..1
var marcha := 0
var direccion := 0.0          # -1..1 (positivo = izquierda)
var agarre := 0.0             # cuánto está acoplado el embrague (0..1)
var patina := 0.0
var par_motor := 0.0
var cambiando := false
# dinámica
var vl := 0.0                 # velocidad lateral en el centro de gravedad (m/s, + = izquierda)
var giro := 0.0               # velocidad de guiñada (rad/s, + = izquierda)
var presion := 0.0            # presión de freno con el retardo del servo
var abs_on := false; var _t_abs := 0.0
var chirrido := 0.0           # cuánto resbalan las ruedas (0..1)
var ax := 0.0; var ay := 0.0  # aceleraciones filtradas
var _vc := 0.0; var _vb := 0.0; var _va := 0.0     # velocidades de cabeceo, balanceo y altura
var _pend := 0.0; var _incl := 0.0                 # inclinación del suelo bajo el coche
var _cab := 0.0; var _bal := 0.0; var _sus := 0.0  # movimiento de la suspensión
var hundido := [0.0, 0.0, 0.0, 0.0]                # recorrido de cada rueda respecto a la carrocería
var moviles: Array = []       # coches del tráfico: {c, h, a, n, v}
var ciudad := false
var aceras: Dictionary = {}; var tableros: Array = []      # Granada: qué está a ras de calzada (medio metro) y puentes cercanos
var monte := false             # mapa con relieve: alturas de 16 bits, un punto por metro
var alt_z0 := 0.0; var alt_z1 := 0.0
var alturas: PackedByteArray; var alt_w := 0; var alt_h := 0; var alt_o := Vector2.ZERO; var alt_e := 0.125
var RUEDAS: Array = [Vector2(-0.784, 1.304), Vector2(0.784, 1.304), Vector2(-0.784, -1.307), Vector2(0.784, -1.307)]

# mapa
var cajas: Array = []         # {c:Vector2, h:Vector2, a:float, n:int}
var bordillos: Array = []     # Rect2 (acera)
var cercanas: Array = []
var _t_cerca := 0.0

var n_piso := 0
var ult_choque: Dictionary = {}
signal calado
signal arrancado
signal golpe(fuerza: float)
signal toca_a(quien: Dictionary)
signal roce_bordillo(fuerza: float)

func adelante() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))

func derecha() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))

func eje_trasero() -> Vector2:
	return pos - adelante() * EJE_T

func en_garaje() -> bool:
	return _piso < -1.6 and not ciudad

func mundo(local: Vector2) -> Vector2:
	# local.x = derecha, local.y = adelante
	return pos + derecha() * local.x + adelante() * local.y

# ---------------------------------------------------------------- terreno
static func perfil_rampa(z: float) -> float:
	var t := -z - 2.0
	if t <= 0.0: return 0.0
	if t < 4.0: return -0.06 * t
	if t < 24.0: return -(0.24 + 0.14 * (t - 4.0))
	if t < 28.0: return -(3.04 + 0.06 * (t - 24.0))
	return -3.28

## altura del terreno en el mapa con cuestas, interpolada entre los cuatro puntos vecinos
func relieve(p: Vector2) -> float:
	var x := clampf((p.x - alt_o.x) / alt_e, 0.0, alt_w - 1.001); var y := clampf((p.y - alt_o.y) / alt_e, 0.0, alt_h - 1.001); var ix := int(x); var iy := int(y); var i := (iy * alt_w + ix) * 2; var j := i + alt_w * 2
	x -= ix; y -= iy
	return alt_z0 + (alt_z1 - alt_z0) / 65535.0 * lerpf(lerpf(alturas.decode_u16(i), alturas.decode_u16(i + 2), x), lerpf(alturas.decode_u16(j), alturas.decode_u16(j + 2), x), y)

func suelo(p: Vector2, ref := INF) -> float:
	if monte:
		var h := relieve(p)
		if not aceras.is_empty():
			var t := Vector2i(int(floor(p.x / 200.0)), int(floor(-p.y / 200.0))); var m: Variant = aceras.get(t)
			if m != null: var ix := clampi(int((p.x - t.x * 200.0) * 2.0), 0, 399); var iy := clampi(int((-p.y - t.y * 200.0) * 2.0), 0, 399); if (m[iy * 50 + (ix >> 3)] >> (ix & 7)) & 1 == 0: h += 0.12
		if tableros.is_empty(): return h
		# puentes (0), calle hundida a cielo abierto (1, ahí no hay terreno) y tapada (2): se pisa lo más alto que no quede por encima
		var tope := (alto if ref == INF else ref) + 1.0; var mejor := -INF; var otro := INF; var hay := true; var pz := 0.0; var pw := 0.0
		for q: Array in tableros:
			var c := Geometry2D.get_closest_point_to_segment(p, q[0], q[1]); var d2 := c.distance_squared_to(p); if d2 > q[4] * q[4]: continue
			var ab: Vector2 = q[1] - q[0]; var la := maxf(0.01, ab.length())
			if q[5] == 0: var x: float = (p - q[0]).dot(ab) / la; if x < -0.5 or x > la + 0.5: continue      # un puente no sigue más allá de su extremo
			var z: float = lerpf(q[2], q[3], c.distance_to(q[0]) / la)
			if q[5] > 0:
				var w := 1.0 / pow(0.35 + sqrt(d2), 4.0); pz += z * w; pw += w
				if q[5] == 1: hay = false
			elif z <= tope: mejor = maxf(mejor, z)
			else: otro = minf(otro, z)
		if pw > 0.0:
			pz /= pw
			if pz <= tope: mejor = maxf(mejor, pz)
			else: otro = minf(otro, pz)
		if hay:
			if h <= tope: mejor = maxf(mejor, h)
			else: otro = minf(otro, h)
		return mejor if mejor > -INF else otro
	if ciudad:
		var ix := int((p.x - alt_o.x) / alt_e); var iy := int((p.y - alt_o.y) / alt_e)
		return 0.0 if ix < 0 or iy < 0 or ix >= alt_w or iy >= alt_h else alturas[iy * alt_w + ix] * 0.14 / 255.0
	if _piso < -1.0 and p.y < -29.9:
		return -3.28
	if p.x < -37.4 and p.x > -43.6 and p.y < -2.0 and p.y > -30.05:
		return perfil_rampa(p.y)
	if _piso < -1.0:
		return -3.28
	for r: Rect2 in bordillos:
		if r.has_point(p):
			return 0.14
	return 0.0

func nivel() -> int:
	if ciudad: return 0
	if _piso < -3.0: return 1
	if _piso < -0.05: return 2
	return 0

# ---------------------------------------------------------------- choques
## separación mínima entre dos cajas: [hacia fuera de la 2, profundidad] o [] si no se tocan
static func choque(c1: Vector2, h1: Vector2, a1: float, c2: Vector2, h2: Vector2, a2: float) -> Array:
	var u1 := Vector2(cos(a1), sin(a1)); var w1 := Vector2(-u1.y, u1.x); var u2 := Vector2(cos(a2), sin(a2)); var w2 := Vector2(-u2.y, u2.x)
	var d := c1 - c2; var mejor := 1e9; var eje := Vector2.ZERO
	for e: Vector2 in [u1, w1, u2, w2]:
		var r: float = absf(e.dot(u1)) * h1.x + absf(e.dot(w1)) * h1.y + absf(e.dot(u2)) * h2.x + absf(e.dot(w2)) * h2.y
		var q := e.dot(d); var pr := r - absf(q)
		if pr <= 0.0: return []
		if pr < mejor: mejor = pr; eje = e if q >= 0.0 else -e
	return [eje, mejor]

static func obb(c1: Vector2, h1: Vector2, a1: float, c2: Vector2, h2: Vector2, a2: float) -> bool:
	var u1 := Vector2(cos(a1), sin(a1)); var w1 := Vector2(-u1.y, u1.x)
	var u2 := Vector2(cos(a2), sin(a2)); var w2 := Vector2(-u2.y, u2.x)
	var d := c2 - c1
	for e: Vector2 in [u1, w1, u2, w2]:
		var r: float = absf(e.dot(u1)) * h1.x + absf(e.dot(w1)) * h1.y + absf(e.dot(u2)) * h2.x + absf(e.dot(w2)) * h2.y
		if absf(e.dot(d)) > r: return false
	return true

func caja_coche(p: Vector2, y: float) -> Array:
	var f := Vector2(-sin(y), -cos(y))
	return [p + f * (LARGO_DEL - LARGO_TRAS) * 0.5, Vector2((LARGO_DEL + LARGO_TRAS) * 0.5, ANCHO), atan2(f.y, f.x)]

func actualizar_cercanas() -> void:
	cercanas.clear()
	var n := nivel()
	for c: Dictionary in cajas:
		if c.n != 2 and n != 2 and c.n != n: continue
		if n == 2 and c.n == 0 and pos.y < -8.0 : continue
		if n == 2 and c.n == 1 and pos.y > -20.0: continue
		var h: Vector2 = c.h
		if absf(c.c.x - pos.x) < 14.0 + h.x + h.y and absf(c.c.y - pos.y) < 14.0 + h.x + h.y:
			cercanas.append(c)

## lo que está a otra altura (encima o debajo de un puente) no estorba
func otra_altura(c: Dictionary) -> bool: return c.has("z") and (alto + 1.35 < c.z.x or alto + 0.3 > c.z.y)

func choca(p: Vector2, y: float) -> bool:
	var k := caja_coche(p, y)
	for c: Dictionary in cercanas:
		if not otra_altura(c) and obb(k[0], k[1], k[2], c.c, c.h, c.a): return true
	for c: Dictionary in moviles:
		if not otra_altura(c) and obb(k[0], k[1], k[2], c.c, c.h, c.a): return true
	return false

func escalon(p: Vector2, y: float) -> bool:
	## ¿alguna rueda sube un bordillo entre la posición actual y p?
	var f := Vector2(-sin(y), -cos(y)); var r := Vector2(cos(y), -sin(y))
	for w: Vector2 in RUEDAS:
		var a := mundo(w); var b := p + r * w.x + f * w.y
		if suelo(b) - suelo(a) > 0.08: return true
	return false

func distancia(origen: Vector2, dir: Vector2, maximo: float) -> float:
	## rayo 2D contra las cajas cercanas y los bordillos
	var mejor := maximo
	for c: Dictionary in cercanas + moviles:
		if otra_altura(c): continue
		var u := Vector2(cos(c.a), sin(c.a)); var w := Vector2(-u.y, u.x)
		var o: Vector2 = origen - c.c
		var ox := o.dot(u); var oy := o.dot(w); var dx := dir.dot(u); var dy := dir.dot(w)
		var t0 := 0.0; var t1 := mejor
		if absf(dx) < 1e-6:
			if absf(ox) > c.h.x: continue
		else:
			var a: float = (-c.h.x - ox) / dx; var b: float = (c.h.x - ox) / dx
			t0 = maxf(t0, minf(a, b)); t1 = minf(t1, maxf(a, b))
		if absf(dy) < 1e-6:
			if absf(oy) > c.h.y: continue
		else:
			var a: float = (-c.h.y - oy) / dy; var b: float = (c.h.y - oy) / dy
			t0 = maxf(t0, minf(a, b)); t1 = minf(t1, maxf(a, b))
		if t0 <= t1 and t0 < mejor: mejor = t0
	return mejor

# ---------------------------------------------------------------- motor
func par_max(r: float) -> float:
	return FUERZA * _curva_par(r) * (1.0 - smoothstep(CORTE - 350.0, CORTE + 100.0, r))

static func _curva_par(r: float) -> float:
	# curva parecida a la de un 1.0 turbo de gasolina
	if r < 700.0: return 75.0 * r / 700.0
	if r < 1900.0: return lerpf(88.0, 172.0, (r - 700.0) / 1200.0)
	if r < 4200.0: return 172.0
	if r < 5800.0: return lerpf(172.0, 118.0, (r - 4200.0) / 1600.0)
	return maxf(0.0, 118.0 - (r - 5800.0) * 0.16)

func relacion() -> float:
	if modo == Modo.AUTOMATICO and marcha > 0:
		return REL[_auto_marcha] * FINAL
	return REL[marcha] * FINAL

var _auto_marcha := 1

func _calcular_agarre() -> float:
	if modo == Modo.MANUAL:
		return (1.0 - smoothstep(0.14, 0.80, embrague)) if embrague > 0.0 else 1.0
	if marcha == 0 or cambiando: return 0.0
	var wr := absf(v) / RUEDA * absf(relacion()) * 9.549
	if wr > 1150.0 and gas > 0.02: return 1.0
	if wr > 950.0: return 0.8
	if gas > 0.02: return clampf((rpm - 1000.0) / 900.0, 0.0, 0.85)
	return 0.072 if freno < 0.04 and mano < 0.3 else 0.0   # avanza muy despacio al soltar el freno

static func ritmo_embrague(e: float, obj: float) -> float:
	if obj > e: return 9.0
	return 0.52 if e < 0.80 and e > 0.10 else 3.0

func parar_motor() -> void:
	encendido = false

func paso(dt: float) -> void:
	_t_cerca -= dt
	if _t_cerca <= 0.0:
		_t_cerca = 0.25
		actualizar_cercanas()
	if arrancando and contacto and not encendido:
		t_arranque += dt
		if t_arranque > 0.75 and rpm > 180.0:
			encendido = true
			rpm = maxf(rpm, 900.0)
			arrancado.emit()
	else:
		t_arranque = 0.0
	if not contacto: encendido = false
	if modo == Modo.AUTOMATICO and marcha > 0:
		var g = absf(v) / RUEDA * REL[_auto_marcha] * FINAL * 9.549
		if g > (2600.0 + gas * 2200.0) * minf(1.0, CORTE / 6200.0) and _auto_marcha < 5: _auto_marcha += 1
		elif g < 1150.0 and _auto_marcha > 1: _auto_marcha -= 1
	elif marcha != 1:
		_auto_marcha = 1
	agarre = _calcular_agarre()
	var n := 8
	var h := dt / n
	var pend := sin(_pend)
	presion = move_toward(presion, freno, dt * (9.0 if freno > presion else 14.0))
	abs_on = false; var v0 := v; chirrido = maxf(0.0, chirrido - dt * 5.0)
	for i in n: _sub(h, pend)
	ax = lerpf(ax, (v - v0) / dt + G * pend, 1.0 - exp(-dt * 22.0)); ay = lerpf(ay, giro * v, 1.0 - exp(-dt * 14.0))
	if encendido and rpm < 380.0:
		encendido = false
		calado.emit()
	_mover(dt)

func _sub(h: float, pend: float) -> void:
	var w := rpm / 9.549
	var T := 0.0
	if encendido:
		var g := gas
		if modo != Modo.MANUAL and cambiando: g *= 0.15
		T = par_max(rpm) * (1.0 - pow(1.0 - g, 2.2))
		var ral := clampf((875.0 - rpm) * 0.75, 0.0, 105.0) * maxf(1.0, FUERZA * 0.6)
		T = maxf(T, 0.0) + ral * (1.0 - g)
	elif arrancando and contacto:
		T = clampf((290.0 - rpm) * 1.1, 0.0, 95.0)
	T -= (6.0 + 0.032 * w) * signf(w) if w > 0.5 else 0.0
	par_motor = T
	var Gr := relacion()
	var F := 0.0
	var Tc := 0.0
	if Gr != 0.0 and agarre > 0.001:
		var wc := v / RUEDA * Gr
		var Iv := MASA * RUEDA * RUEDA / (Gr * Gr)
		var igual := (w + T / INERCIA * h - wc) / h * (INERCIA * Iv / (INERCIA + Iv))
		var cap := (agarre * agarre * agarre * 250.0 if modo == Modo.MANUAL else agarre * 230.0) * maxf(1.0, FUERZA)
		Tc = clampf(igual, -cap, cap)
		patina = absf(w - wc) * 9.549
		F = Tc * Gr / RUEDA * 0.93
	else:
		patina = 0.0
	w += (T - Tc) / INERCIA * h
	if w < 0.0: w = 0.0
	rpm = w * 9.549
	# --- ruedas: reparto de peso, agarre y frenos
	var P := MASA * G; var lr := BATALLA * 0.56; var lf := BATALLA - lr; var alto_cg := 0.54
	var tr := clampf(MASA * ax * alto_cg / BATALLA, -0.42 * P, 0.42 * P)          # al frenar el peso se va delante
	var Nf := P * lr / BATALLA - tr; var Nt := P * lf / BATALLA + tr
	# motor: si pide más de lo que agarran las ruedas, patinan
	var Nm := (Nt if TRACCION == 1 else Nf) * mu
	if absf(F) > Nm: chirrido = maxf(chirrido, clampf((absf(F) - Nm) / Nm * 2.0, 0.0, 0.8)); F = signf(F) * Nm * 0.92
	var mot := F
	# pedal: primeros milímetros suaves, progresivo después; el servo reparte 68/32
	var ped := presion * 0.50 + presion * presion * 0.50
	var Bf := ped * P * 1.02 * 0.68; var Bt := ped * P * 1.02 * 0.32
	var top_f := Nf * mu; var top_t := Nt * mu
	if Bf > top_f * 0.97 or Bt > top_t * 0.97:
		if absf(v) > 1.6: abs_on = true; chirrido = maxf(chirrido, 0.22)
		_t_abs += h; var pulso := 0.93 + 0.05 * sin(_t_abs * TAU * 12.0)
		Bf = minf(Bf, top_f * pulso); Bt = minf(Bt, top_t * pulso)
	var Bm := mano * mano * 5600.0; var bloq := mano > 0.55 and absf(v) > 2.0       # el freno de mano sólo actúa detrás
	if Bm > top_t * 0.8 and absf(v) > 2.0: Bm = top_t * 0.8; chirrido = maxf(chirrido, 0.7)
	var roz := 125.0 + 2.2 * absf(v) + maxf(Bf + Bt, Bf + Bm)
	F -= P * pend + 0.42 * v * absf(v)
	# --- dirección
	var del := direccion * GIRO_MAX; var rapido := absf(v)
	var r_cin := v * tan(del) / BATALLA
	if rapido < 2.2:
		giro = r_cin; vl = r_cin * lr
	else:
		var Iz := MASA * lf * lr * 1.05; var sg := signf(v); var vx := maxf(rapido, 2.2)
		var af := atan2(vl + lf * giro, vx) - del * sg; var at := atan2(vl - lr * giro, vx)
		var Ff := sqrt(maxf(0.0, top_f * top_f - pow(minf(Bf + (absf(mot) if TRACCION == 0 else 0.0), top_f), 2.0) * 0.85))
		var Ft := sqrt(maxf(0.0, top_t * top_t - pow(minf(Bt + Bm + (absf(mot) if TRACCION == 1 else 0.0), top_t), 2.0) * 0.85))
		if bloq: Ft *= 0.45
		var Yf := -Ff * _pega(af * 11.0); var Yt := -Ft * _pega(at * 13.0)
		vl += ((Yf * cos(del) + Yt) / MASA - v * giro) * h
		giro += (lf * Yf * cos(del) - lr * Yt) / Iz * h
		# las ruedas delanteras muy giradas y resbalando también frenan
		roz += absf(Yf * sin(del)) * 0.6
		chirrido = maxf(chirrido, clampf((maxf(absf(af), absf(at)) - 0.115) * 7.0, 0.0, 1.0))
		# a baja velocidad manda la geometría: transición suave
		var k := smoothstep(5.0, 2.2, rapido) * (0.0 if bloq else 1.0)
		giro = lerpf(giro, r_cin, k * 0.10); vl = lerpf(vl, r_cin * lr, k * 0.10)
	v += F / MASA * h
	var dv := roz / MASA * h
	if absf(v) <= dv: v = 0.0
	else: v -= signf(v) * dv
	# parado y con las fuerzas por debajo del rozamiento, se queda quieto
	if v == 0.0 and absf(F) < roz: v = 0.0

## curva de agarre lateral: sube lineal, llega al máximo y cae un poco al resbalar
static func _pega(x: float) -> float: return sin(1.45 * atan(x))

func _mover(dt: float) -> void:
	if absf(v) > 1e-5 or absf(vl) > 1e-3:
		var lr := BATALLA * 0.56
		var nyaw := yaw + giro * dt; var ym := (yaw + nyaw) * 0.5
		var fw := Vector2(-sin(ym), -cos(ym)); var iz := Vector2(-cos(ym), sin(ym))
		# el centro de gravedad avanza con las dos velocidades
		var cg := eje_trasero() + adelante() * lr + (fw * v + iz * vl) * dt
		var np := cg + Vector2(-sin(nyaw), -cos(nyaw)) * (EJE_T - lr)
		var toca := _resolver(np, nyaw, fw, iz)
		if not toca:
			var sube := escalon(np, nyaw)
			if sube and absf(v) < 0.75 and not (absf(v) > 0.05 and gas > 0.12 and agarre > 0.2):
				var f := absf(v); v = -v * 0.15 if f > 0.4 else 0.0; giro = 0.0; vl = 0.0; roce_bordillo.emit(f)
			else:
				if sube: roce_bordillo.emit(absf(v)); v *= 0.86; _va += clampf(absf(v) * 0.09, 0.05, 0.5); _vc += signf(v) * clampf(absf(v) * 0.05, 0.02, 0.25)
				pos = np; yaw = wrapf(nyaw, -PI, PI)
	_apoyar(dt)

## Choca contra las cajas: empuja hacia fuera y sólo quita la velocidad que va contra el obstáculo.
func _resolver(np: Vector2, ny: float, fw: Vector2, iz: Vector2) -> bool:
	var hay := false; var p := np
	for vez in 3:
		var k := caja_coche(p, ny); var peor: Array = []; var quien := {}
		for c: Dictionary in cercanas + moviles:
			if otra_altura(c): continue
			var m := choque(k[0], k[1], k[2], c.c, c.h, c.a)
			if not m.is_empty() and (peor.is_empty() or m[1] > peor[1]): peor = m; quien = c
		if peor.is_empty(): break
		hay = true; var n: Vector2 = peor[0]; p += n * (float(peor[1]) + 0.004)
		var ve := fw * v + iz * vl; var vo: Vector2 = quien.get("v", Vector2.ZERO); var vn := (ve - vo).dot(n)
		if vn < 0.0:
			ult_choque = quien; golpe.emit(-vn); toca_a.emit(quien)
			ve -= n * vn * (1.12 if vn < -0.5 else 1.0)
			ve *= 0.94                                     # roce contra la chapa
			var brazo: Vector2 = (quien.c - k[0]); var lado := brazo.x * n.y - brazo.y * n.x
			giro = giro * 0.4 - clampf(lado * vn * 0.10, -0.6, 0.6)
			v = ve.dot(fw); vl = ve.dot(iz) if absf(v) > 2.2 else 0.0
			if absf(v) < 0.12: v = 0.0
			if agarre > 0.5 and modo == Modo.MANUAL and -vn > 0.5: rpm *= 0.6
	if hay:
		var k2 := caja_coche(p, ny); var libre := true
		for c: Dictionary in cercanas + moviles:
			if not otra_altura(c) and obb(k2[0], k2[1], k2[2], c.c, c.h, c.a): libre = false; break
		if libre: pos = p; yaw = wrapf(ny, -PI, PI)
		else: v = 0.0; vl = 0.0; giro = 0.0
	return hay

func _apoyar(dt: float) -> void:
	var a := [0.0, 0.0, 0.0, 0.0]
	for i in 4: a[i] = suelo(mundo(RUEDAS[i]))
	var del: float = (a[0] + a[1]) * 0.5; var tra: float = (a[2] + a[3]) * 0.5
	var izq: float = (a[0] + a[2]) * 0.5; var der: float = (a[1] + a[3]) * 0.5
	var k := 1.0 - exp(-dt * 16.0)
	_pend = lerpf(_pend, atan2(del - tra, BATALLA), k); _incl = lerpf(_incl, atan2(der - izq, VIA * 2.0), k)
	var m := tra + (del - tra) * EJE_T / BATALLA
	# muelles y amortiguadores: el morro se hunde al frenar, se levanta al acelerar y la carrocería se inclina en las curvas
	var n := 3; var h := dt / n
	for i in n:
		_vc += ((clampf(ax * 0.0032 * BLANDO, -0.034, 0.030) - _cab) * 118.0 - _vc * 9.5) * h; _cab += _vc * h
		_vb += ((clampf(-ay * 0.0050 * BLANDO, -0.045, 0.045) - _bal) * 105.0 - _vb * 9.0) * h; _bal += _vb * h
		_va += ((0.0 - _sus) * 150.0 - _va * 12.0) * h; _sus += _va * h
	_cab = clampf(_cab, -0.06, 0.06); _bal = clampf(_bal, -0.07, 0.07); _sus = clampf(_sus, -0.06, 0.07)
	cabeceo = _pend + _cab; balanceo = _incl + _bal
	var suave := lerpf(_piso, m, k) if absf(_piso - m) < 1.0 else m
	_piso = suave; alto = suave + _sus
	for i in 4:
		var w: Vector2 = RUEDAS[i]
		hundido[i] = clampf(a[i] - (alto + w.y * tan(cabeceo) + w.x * tan(balanceo)), -0.10, 0.10)

var _piso := 0.0

func colocar(p: Vector2, y: float, h: float) -> void:
	pos = p; yaw = y; alto = h; _piso = h; v = 0.0; vl = 0.0; giro = 0.0; ax = 0.0; ay = 0.0; cabeceo = 0.0; balanceo = 0.0; _pend = 0.0; _incl = 0.0; _cab = 0.0; _bal = 0.0; _sus = 0.0; _vc = 0.0; _vb = 0.0; _va = 0.0; presion = 0.0
	actualizar_cercanas()
	for i in 40: _apoyar(0.05)
