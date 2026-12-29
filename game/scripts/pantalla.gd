extends Control
## Pantalla táctil del coche. Se toca con el dedo índice.
var coche: Coche
var mundo: Node3D
var usb: Node
var fnt: Font = ThemeDB.fallback_font
var imagen_tras: Texture2D
var asiento := Vector3.ZERO
var pag := 0
var siempre_menu := false      # abierta en grande en el teléfono: enseña el menú también marcha atrás
var botones: Array = []        # [Rect2, Callable]
var dedo := Vector2(-1, -1)
const PAG := ["Mapa", "Coche", "Conducción", "Autoescuela", "Tiempo", "En red", "Asiento", "Volante", "Ajustes"]
var fotos: Dictionary = {}
const FONDO := Color(0.018, 0.022, 0.03); const TARJ := Color(0.065, 0.078, 0.10); const AZUL := Color(0.10, 0.42, 0.95); const GRIS := Color(0.62, 0.67, 0.74)

func _t(p: Vector2, s: String, z := 28, c := Color.WHITE, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(fnt, p, s, al, w, z, c)
func _b(r: Rect2, s: String, cb: Callable, activo := false, z := 28) -> void:
	var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(14); sb.bg_color = AZUL if activo else (Color(0.13, 0.155, 0.20) if not r.has_point(dedo) else Color(0.2, 0.26, 0.36))
	draw_style_box(sb, r); _t(Vector2(r.position.x, r.get_center().y + z * 0.36), s, z, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	botones.append([r, cb])

func _bm(r: Rect2, s: String, cb: Callable, z := 28) -> void:
	## botón que actúa mientras se mantiene pulsado; cb recibe los segundos transcurridos
	_b(r, s, Callable(), manteniendo and r.has_point(dedo), z); botones[-1].append(cb)

var manteniendo := false
func mantener(uv: Vector2, dt: float) -> void:
	for b in botones:
		if b.size() > 2 and (b[0] as Rect2).has_point(uv * size): manteniendo = true; b[2].call(dt); return

func soltar_dedo() -> void:
	if manteniendo: manteniendo = false; mundo.guardar()

func tocar(uv: Vector2) -> bool:
	var p := uv * size
	for b in botones:
		if (b[0] as Rect2).has_point(p):
			if (b[1] as Callable).is_valid(): b[1].call()
			coche.suena("boton", -8.0); return true
	return false

func _draw() -> void:
	botones.clear()
	draw_rect(Rect2(Vector2.ZERO, size), FONDO)
	if not siempre_menu and coche.f.marcha == -1 and coche.llave >= 1.0 and (coche.ver_camara or coche.ayuda_sensores): _marcha_atras(); _aviso(); return
	for i in PAG.size(): _b(Rect2(16, 12 + i * 75, 214, 68), PAG[i], func(): pag = i, pag == i, 26)
	match pag:
		0: _mapa()
		1: _coche()
		2: _conduccion()
		3: _autoescuela()
		4: _tiempo()
		5: _red()
		6: _asiento()
		7: _volante()
		8: _ajustes()
	if dedo.x >= 0: draw_circle(dedo, 9, Color(1, 1, 1, 0.35))
	_aviso()

func _aviso() -> void:
	if coche.t_aviso <= 0.0: return
	var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(16); sb.bg_color = Color(0.02, 0.45, 0.22, 0.95) if coche.aparcado else Color(0.75, 0.36, 0.02, 0.96)
	var z := 31
	while z > 17 and fnt.get_string_size(coche.aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x > 860.0: z -= 1
	draw_style_box(sb, Rect2(250, 612, 894, 64)); _t(Vector2(250, 644 + z * 0.36), coche.aviso, z, Color.WHITE, 894, HORIZONTAL_ALIGNMENT_CENTER)

func _mapa() -> void:
	if mundo == null: return
	var R := Rect2(250, 16, 600, 658); draw_rect(R, TARJ)
	var gar := coche.f.en_garaje(); var c := coche.f.pos; var urb: bool = mundo.en_ciudad; var o := R.get_center()
	# en ciudad el mapa se aleja al ir deprisa
	_zoom = lerpf(_zoom, (5.6 - clampf(absf(coche.f.v) * 0.17, 0.0, 2.0 if not mundo.ciudad.campo else 4.2)) if urb else 8.6, 0.12); var k := _zoom
	if urb:
		draw_rect(R, Color(0.055, 0.075, 0.070))
		var lim := Rect2(c - Vector2(300, 329) / k, Vector2(600, 658) / k)
		var vias: Array = mundo.ciudad.trafico.C
		if mundo.ciudad.grande:
			var N := {}; vias = []
			for i: int in mundo.ciudad.vias_cerca(c, 470.0 / k):
				N[i] = true
				for j: int in mundo.ciudad.trafico.C[i].sig: N[j] = true
			for i: int in N: vias.append(mundo.ciudad.trafico.C[i])
		for x: Dictionary in vias:
			if not lim.intersects(x.caja): continue
			for i in range(1, x.p.size()): _tramo(R, o + (x.p[i - 1] - c) * k, o + (x.p[i] - c) * k, Color(0.24, 0.27, 0.32), 3.9 * k)
		for s: Array in mundo.ciudad.d.semaforos:
			var q: Vector2 = o + (Vector2(s[0], -s[1]) - c) * k
			if R.grow(-14).has_point(q): draw_circle(q, 9, [Color(1, 0.15, 0.1), Color(1, 0.7, 0.1), Color(0.1, 0.9, 0.4)][mundo.ciudad.estado("%d,%d" % [s[4], s[5]], int(s[3]))])
	for b: Dictionary in (mundo.ciudad.plazas if urb else mundo.plazas):
		if (b.nivel == 1) != gar: continue
		var d: Vector2 = (b.p - c) * k
		if absf(d.x) > 285 or absf(d.y) > 312: continue
		if urb and not b.libre: continue
		draw_set_transform(o + d, b.a, Vector2.ONE)
		var r := Rect2(-b.l * 0.5 * k, -b.w * 0.5 * k, b.l * k, b.w * k)
		if b.libre: draw_rect(r.grow(-2 if not urb else -1), Color(0.05, 0.75, 0.32)); if not urb: _t(Vector2(-8, 9), "P", 24)
		else: draw_rect(r.grow(-3), Color(0.30, 0.34, 0.40))
	if urb:
		for b: Dictionary in mundo.ciudad.trafico.cajas:
			var d: Vector2 = (b.c - c) * k
			if absf(d.x) > 285 or absf(d.y) > 312: continue
			draw_set_transform(o + d, b.a, Vector2.ONE); draw_rect(Rect2(-b.h * k, b.h * 2.0 * k), Color(0.80, 0.84, 0.90))
	if mundo.red.modo > 0:
		for id: int in mundo.red.J:
			var cr: CocheRemoto = mundo.red.J[id].get("c")
			if cr == null or not cr.hay or cr.f.alto < -1.6 != gar: continue
			var d: Vector2 = (cr.f.pos - c) * k; var u := cr.f.adelante(); var q := o + d
			if not R.grow(-14).has_point(q): q = Vector2(clampf(q.x, R.position.x + 16, R.end.x - 16), clampf(q.y, R.position.y + 60, R.end.y - 16))
			draw_set_transform(q, atan2(u.y, u.x), Vector2.ONE); draw_colored_polygon(PackedVector2Array([Vector2(17, 0), Vector2(-13, 10), Vector2(-13, -10)]), (mundo.red.J[id].col as Color).linear_to_srgb().lightened(0.25)); draw_set_transform(Vector2.ZERO); _t(q + Vector2(-60, -16), mundo.red.J[id].n, 19, Color.WHITE, 120, HORIZONTAL_ALIGNMENT_CENTER)
	var fy := coche.f.adelante()
	draw_set_transform(o, atan2(fy.y, fy.x), Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(19, 0), Vector2(-14, 11), Vector2(-14, -11)]), Color(1, 0.45, 0.08)); draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(R.position, Vector2(R.size.x, 46)), Color(0.02, 0.03, 0.04, 0.8)); _t(R.position + Vector2(14, 33), (("Granada" if mundo.ciudad.grande else ("Carretera" if mundo.ciudad.campo else "Ciudad")) if urb else ("Garaje" if gar else "Exterior")) + ("  ·  huecos libres en verde" if not (urb and mundo.ciudad.grande) else "  ·  © OpenStreetMap, IGN"), 25)
	for q in [["Aparcamientos", 34, [0, 1, 2], 3, 88], ["Ciudad con tráfico", 112, [3, 4, 5], 3, 88], ["Carretera con cuestas", 190, [6, 7], 2, 134], ["Granada", 268, [8, 9, 10, 11, 12, 13, 14, 15, 16], 2, 134]]:
		_t(Vector2(872, q[1]), q[0], 22, GRIS)
		for i in q[2].size(): _b(Rect2(868 + (i % q[3]) * (q[4] + 6), q[1] + 8 + (i / q[3]) * (46 if q[2].size() < 9 else 38), q[4], 42 if q[2].size() < 9 else 34), mundo.LUGARES[q[2][i]], mundo.pedir_ir.bind(q[2][i]), mundo.ultima == q[2][i], 20)
	_t(Vector2(872, 486), "Huecos", 22, GRIS)
	for i in 3: _b(Rect2(868 + i * 94, 494, 88, 44), ["Fácil", "Medio", "Lleno"][i], mundo.poner_huecos.bind([0.6, 0.82, 0.94][i]), is_equal_approx(mundo.ocupacion, [0.6, 0.82, 0.94][i]), 20)
	_b(Rect2(868, 548, 134, 50), "Cambiar", mundo.cambiar_plazas, false, 23); _b(Rect2(1008, 548, 134, 50), "Recolocar", mundo.recolocar, false, 23)

var _zoom := 8.6
func _tramo(R: Rect2, a: Vector2, b: Vector2, c: Color, w: float) -> void:
	## línea recortada al recuadro del mapa
	var Q := R.grow(-w * 0.5); var t0 := 0.0; var t1 := 1.0; var d := b - a
	for e in [[-d.x, a.x - Q.position.x], [d.x, Q.end.x - a.x], [-d.y, a.y - Q.position.y], [d.y, Q.end.y - a.y]]:
		if absf(e[0]) < 1e-6:
			if e[1] < 0.0: return
			continue
		var t: float = e[1] / e[0]
		if e[0] < 0.0: t0 = maxf(t0, t)
		else: t1 = minf(t1, t)
	if t0 >= t1: return
	draw_line(a + d * t0, a + d * t1, c, w); draw_circle(a + d * t1, w * 0.5, c)

const TIPOS := {"kamiq": "SUV urbano, fácil", "swift": "Pequeño y ágil", "cla": "Berlina, cómoda", "mustang": "Deportivo, muy potente", "kona": "SUV, suspensión alta", "camion": "Camión de reparto, 6 m"}
const PINT := [Color(0.02, 0.11, 0.32), Color(0.38, 0.015, 0.015), Color(0.72, 0.72, 0.72), Color(0.05, 0.055, 0.06), Color(0.02, 0.17, 0.11), Color(0.55, 0.16, 0.01), Color(0.60, 0.42, 0.02), Color(0.22, 0.23, 0.25)]
func _coche() -> void:
	for i in Coche.AUTOS.size():
		var n: String = Coche.AUTOS[i]; var r := Rect2(250 + (i % 3) * 300, 12 + (i / 3) * 236, 290, 228)
		var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(16); sb.bg_color = TARJ if not r.has_point(dedo) else Color(0.10, 0.13, 0.17)
		if n == coche.auto: sb.bg_color = Color(0.06, 0.14, 0.27); sb.set_border_width_all(4); sb.border_color = AZUL
		draw_style_box(sb, r); botones.append([r, mundo.cambiar_auto.bind(n)])
		if not fotos.has(n): fotos[n] = [load("res://tex/auto_%s.png" % n), Coche.ver_ficha(n)]
		draw_texture_rect(fotos[n][0], Rect2(r.position + Vector2(20, 8), Vector2(250, 141)), false)
		_t(r.position + Vector2(0, 178), fotos[n][1].nombre, 27, Color.WHITE, 290, HORIZONTAL_ALIGNMENT_CENTER)
		_t(r.position + Vector2(0, 210), TIPOS[n], 21, GRIS, 290, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 8:
		var r := Rect2(256 + i * 72, 490, 64, 74); var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(14); sb.bg_color = (PINT[i] as Color).linear_to_srgb()
		if (PINT[i] as Color).is_equal_approx(mundo.color): sb.set_border_width_all(4); sb.border_color = Color.WHITE
		draw_style_box(sb, r); botones.append([r, func(): coche.pintar(PINT[i]); mundo.color = PINT[i]; mundo.guardar(); mundo.red.cambio()])
	_t(Vector2(256, 598), "Toca un coche para cambiarte a él donde estás.", 23, GRIS)
	if not coche.danos.is_empty(): _b(Rect2(850, 490, 290, 74), "Reparar golpes", func(): coche.reparar(); coche.avisar("Como nuevo"), false, 26)

func _conduccion() -> void:
	var f := coche.f
	_t(Vector2(262, 60), "Cambio de marchas", 34)
	for i in 3: _b(Rect2(256 + i * 296, 80, 286, 74), ["Con embrague", "Sin embrague", "Automático"][i], func(): f.modo = i; coche.meter(0); mundo.guardar(), f.modo == i, 26)
	_t(Vector2(262, 208), "Dirección", 34)
	for i in 3: _b(Rect2(256 + i * 222, 228, 212, 74), ["Precisa", "Normal", "Rápida"][i], func(): coche.poner_tacto(i); mundo.guardar(), coche.tacto == i, 26)
	_b(Rect2(922, 228, 214, 74), "Vuelve sola", func(): coche.vuelve = not coche.vuelve; mundo.guardar(), coche.vuelve, 25)
	var y := 362.0
	var L: Array
	if coche.volante_externo: L = ["Dirección, freno y acelerador: tu volante", "Embrague: cualquier gatillo", "Marchas, llave, freno de mano y lo demás: con las manos"]
	else: L = ["Gatillo derecho: acelerar     Gatillo izquierdo: frenar", "Joystick izquierdo hacia abajo: embrague", "Botón lateral (grip): agarrar el volante, la palanca, la llave…"]
	if mundo.tactil:
		_b(Rect2(256, 556, 430, 50), "Colocar los controles a tu gusto", mundo.tactil.colocar, false, 23)
		_b(Rect2(702, 556, 430, 50), "Girar inclinando el móvil: " + ("sí" if coche.inclinar else "no"), func(): coche.inclinar = not coche.inclinar; mundo.guardar(), coche.inclinar, 23)
		L = ["Pedales: cuanto más arriba pongas el dedo, más fuerte pisas", "Volante: gíralo con el dedo. Arrastra por el centro para mirar", "Botón de arriba a la derecha: ver desde dentro, detrás o arriba", "Embrague: arriba = pisado; baja despacio, agarra en lo verde", "Palanca: arrastra o toca la marcha. Automático: D, N y R"]
		for s: String in L: _t(Vector2(262, y), s, 27, GRIS); y += 42
		return
	L.append("Palanca: R delante, N centro, D atrás" if f.modo == Fisica.Modo.AUTOMATICO else "Palanca en H:  1-3-5 delante,  2-4-R detrás")
	L.append("Girar la llave: un punto = contacto, dos = arranque")
	for s: String in L: _t(Vector2(262, y), s, 27, GRIS); y += 42

func _tiempo() -> void:
	_t(Vector2(262, 60), "Hora", 34)
	for i in 3: _b(Rect2(256 + i * 294, 84, 284, 100), Tiempo.HORAS[i], func(): mundo.poner_tiempo(i, mundo.tiempo.clima), mundo.tiempo.hora == i, 30)
	_t(Vector2(262, 250), "Cielo", 34)
	for i in 3: _b(Rect2(256 + i * 294, 274, 284, 100), Tiempo.CIELOS[i], func(): mundo.poner_tiempo(mundo.tiempo.hora, i), mundo.tiempo.clima == i, 30)
	_t(Vector2(262, 440), "Lloviendo el coche agarra menos: frena antes.", 27, GRIS)
	_t(Vector2(262, 482), "Limpiaparabrisas: palanca derecha del volante, arriba o abajo.", 27, GRIS)
	_b(Rect2(256, 510, 430, 80), "Limpiaparabrisas: " + ["no", "normal", "rápido"][coche.limpia], func(): coche.limpia = (coche.limpia + 1) % 3, coche.limpia > 0, 26)
	_b(Rect2(702, 510, 430, 80), "Luces: " + ["apagadas", "posición", "cruce"][coche.luces], func(): coche.luces = (coche.luces + 1) % 3, coche.luces > 0, 26)

func _autoescuela() -> void:
	var e: Escuela = mundo.escuela
	if e.estado == "haciendo":
		var L: Dictionary = Escuela.LEC[e.act]; _t(Vector2(262, 64), L.t, 40); _t(Vector2(262, 108), L.s, 27, GRIS)
		_t(Vector2(262, 200), "Tiempo  %d s" % int(e.t), 34); var y := 256.0
		for k: String in e.fallos:
			if k[0] != "_": _t(Vector2(262, y), "%s   −%.1f" % [k, e.fallos[k][1]], 27, Color(1, 0.6, 0.3)); y += 40
		if y < 260.0: _t(Vector2(262, y), "Sin fallos por ahora", 27, Color(0.4, 0.95, 0.55))
		_b(Rect2(256, 500, 430, 92), "Empezar de nuevo", e.reiniciar); _b(Rect2(702, 500, 430, 92), "Dejarlo", e.parar); return
	if e.estado == "nota":
		var L: Dictionary = Escuela.LEC[e.act]; _t(Vector2(262, 60), L.t, 36); var ok := e.nota >= 5.0
		_t(Vector2(256, 230), "%.1f" % e.nota if e.nota < 10.0 else "10", 150, Color(0.35, 0.95, 0.5) if ok else Color(1, 0.4, 0.25), 300, HORIZONTAL_ALIGNMENT_CENTER); _t(Vector2(256, 280), "Aprobado" if ok else "Suspenso", 30, GRIS, 300, HORIZONTAL_ALIGNMENT_CENTER)
		var y := 120.0
		if e.motivos.is_empty(): _t(Vector2(600, 180), "Impecable, ni un fallo", 32, Color(0.4, 0.95, 0.55))
		for m in e.motivos.slice(0, 7): _t(Vector2(590, y), m[0], 26, Color.WHITE, 430); _t(Vector2(1030, y), "−%.1f" % m[1], 26, Color(1, 0.6, 0.3), 100, HORIZONTAL_ALIGNMENT_RIGHT); y += 42
		_t(Vector2(262, 400), "Tiempo: %d s     Tu mejor nota: %.1f" % [int(e.t), e.notas.get(L.id, e.nota)], 27, GRIS)
		_b(Rect2(256, 440, 430, 74), "Ver repetición", func(): e.estado = "repeticion"; e.t_rep = 0.0); _b(Rect2(702, 440, 430, 74), "Otra vez", e.reiniciar)
		_b(Rect2(256, 524, 430, 74), "Lista de ejercicios", e.parar); _b(Rect2(702, 524, 430, 74), "Siguiente", func(): e.empezar((e.act + 1) % Escuela.LEC.size()), true); return
	if e.estado == "repeticion": _repeticion(e); return
	for i in Escuela.LEC.size():
		var L: Dictionary = Escuela.LEC[i]; var r := Rect2(250 + (i % 2) * 448, 12 + (i / 2) * 117, 440, 109); var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(16); sb.bg_color = TARJ if not r.has_point(dedo) else Color(0.12, 0.17, 0.24); draw_style_box(sb, r); botones.append([r, e.empezar.bind(i)])
		_t(r.position + Vector2(18, 46), "%d. %s" % [i + 1, L.t], 28); _t(r.position + Vector2(18, 84), L.s, 21, GRIS, 340)
		if e.notas.has(L.id): var n: float = e.notas[L.id]; _t(r.position + Vector2(340, 66), "%.1f" % n if n < 10.0 else "10", 38, Color(0.35, 0.95, 0.5) if n >= 5.0 else Color(1, 0.5, 0.3), 86, HORIZONTAL_ALIGNMENT_RIGHT)

## la maniobra vista desde arriba, a doble velocidad
func _repeticion(e: Escuela) -> void:
	var f := coche.f; var R := Rect2(250, 12, 894, 580); draw_rect(R, Color(0.055, 0.06, 0.07)); var caja := Rect2(e.graba[0][0], Vector2.ZERO)
	for g in e.graba: caja = caja.expand(g[0])
	caja = caja.expand(e.meta_p).grow(5.0); var k := minf(minf(R.size.x / caja.size.x, R.size.y / caja.size.y), 34.0); var o := R.get_center() - caja.get_center() * k
	if k < 7.0: k = 7.0; o = R.get_center() - (e.pose(e.t_rep)[0] as Vector2) * k          # recorridos largos: la vista sigue al coche
	var dentro := func(p: Vector2) -> bool: return R.grow(-10).has_point(p)
	for c: Dictionary in f.cajas:
		if (f.nivel() == 1) != (c.n == 1) and not f.ciudad: continue
		var q: Vector2 = o + c.c * k
		if c.h.x < 6.0 and dentro.call(q): draw_set_transform(q, c.a, Vector2.ONE); draw_rect(Rect2(-c.h * k, c.h * 2.0 * k), Color(0.32, 0.35, 0.40))
	draw_set_transform(o + e.meta_p * k, -e.meta_y, Vector2.ONE); draw_rect(Rect2(-e.meta_w * 0.5 * k, -e.meta_l * 0.5 * k, e.meta_w * k, e.meta_l * k), Color(0.1, 0.9, 0.4), false, 3.0); draw_set_transform(Vector2.ZERO)
	var n := int(e.t_rep * 10.0)
	for j in range(1, mini(n, e.graba.size())):
		var a: Vector2 = o + e.graba[j - 1][0] * k; var b: Vector2 = o + e.graba[j][0] * k
		if dentro.call(a) and dentro.call(b): draw_line(a, b, Color(0.2, 0.6, 1.0) if e.graba[j][2] >= 0.0 else Color(1, 0.5, 0.1), 3.0)
	var p := e.pose(e.t_rep); draw_set_transform(o + p[0] * k, -p[1], Vector2.ONE); var w := f.ANCHO * 2.0 * k; var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(int(k * 0.35)); sb.bg_color = Color(1, 0.45, 0.08); draw_style_box(sb, Rect2(-w * 0.5, -f.LARGO_DEL * k, w, (f.LARGO_DEL + f.LARGO_TRAS) * k)); draw_rect(Rect2(-w * 0.38, -f.LARGO_DEL * k * 0.45, w * 0.76, k * 0.7), Color(0.05, 0.07, 0.1)); draw_set_transform(Vector2.ZERO)
	_t(R.position + Vector2(16, 40), "Repetición  ×2     azul: adelante   naranja: marcha atrás", 24, GRIS); _b(Rect2(944, 516, 190, 66), "Volver", func(): e.estado = "nota", false, 26)

func _red() -> void:
	var r: Red = mundo.red
	if r.modo == 0 and r._conectando <= 0.0:
		_t(Vector2(262, 60), "Jugar en la misma red", 34); _t(Vector2(262, 100), "PC, Quest y móvil juntos, en la misma wifi y con la misma versión.", 24, GRIS)
		_b(Rect2(256, 122, 876, 84), "Crear partida", r.crear, true, 32); _t(Vector2(262, 262), "Partidas abiertas", 30); var y := 284.0
		for ip: String in r.vistas.keys().slice(0, 3):
			var v: Dictionary = r.vistas[ip]; var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(16); sb.bg_color = TARJ; draw_style_box(sb, Rect2(256, y, 876, 92))
			_t(Vector2(280, y + 40), "Partida de " + v.n, 30); _t(Vector2(280, y + 74), "%s  ·  %d jugador%s" % [mundo.LUGARES[clampi(v.m, 0, 7)], v.c, "" if v.c == 1 else "es"] if v.v == Red.PROTO else "Tiene otra versión del juego", 23, GRIS); _b(Rect2(924, y + 12, 192, 68), "Entrar", r.entrar.bind(ip), v.v == Red.PROTO, 28); y += 102.0
		if r.vistas.is_empty(): _t(Vector2(262, 316), "Buscando…  Uno crea la partida y a los demás les sale aquí.", 25, GRIS); _t(Vector2(262, 354), "Si no sale: misma wifi en todos y, en el PC, dale permiso al cortafuegos.", 25, GRIS)
		return
	if r.modo == 0: _t(Vector2(262, 80), "Entrando…", 40); _b(Rect2(256, 480, 430, 84), "Cancelar", r.salir); return
	_t(Vector2(262, 60), "Tu partida" if r.modo == 1 else "Partida de " + r.J.get(1, {"n": "…"}).n, 34); _t(Vector2(262, 98), "Tú eliges mapa, huecos y tiempo: cambia para todos." if r.modo == 1 else "El mapa y el tiempo los elige quien la ha creado.", 24, GRIS); var y := 118.0
	for id: int in r.J:
		var d: Dictionary = r.J[id]; draw_rect(Rect2(262, y + 6, 34, 34), (d.col as Color).linear_to_srgb()); var yo: bool = id == multiplayer.get_unique_id(); _t(Vector2(312, y + 34), d.n + ("  (tú)" if yo else ""), 27); _t(Vector2(640, y + 34), Coche.ver_ficha(d.auto).nombre if d.auto in Coche.AUTOS else "", 23, GRIS)
		if not yo: _b(Rect2(944, y, 188, 46), "Ir con él", r.ir_con.bind(id), false, 22)
		y += 52.0
	_b(Rect2(256, 540, 430, 62), "Salir de la partida", r.salir)


func _asiento() -> void:
	_t(Vector2(262, 56), "Asiento", 34); _t(Vector2(420, 54), "mantén pulsado para moverlo", 25, GRIS)
	var A := [["Adelante", Vector3(0, 0, -1)], ["Subir", Vector3(0, 1, 0)], ["Izquierda", Vector3(-1, 0, 0)], ["Atrás", Vector3(0, 0, 1)], ["Bajar", Vector3(0, -1, 0)], ["Derecha", Vector3(1, 0, 0)]]
	for i in 6: _bm(Rect2(256 + (i % 3) * 296, 78 + (i / 3) * 122, 284, 110), A[i][0], func(dt: float): mundo.mover_asiento(A[i][1] * dt * 0.10), 30)
	var p := asiento * 100.0
	_t(Vector2(262, 362), "Altura %+d cm    Delante %+d cm    Lado %+d cm" % [roundi(p.y), roundi(-p.z), roundi(p.x)], 27, GRIS)
	_b(Rect2(256, 386, 580, 92), "Centrar la vista" if mundo.t_centrar <= 0.0 else "Siéntate recto y mira al frente… %d" % ceili(mundo.t_centrar), func(): mundo.t_centrar = 3.0, mundo.t_centrar > 0.0, 28)
	_b(Rect2(848, 386, 284, 92), "Volver a cero", func(): mundo.mover_asiento(-asiento); mundo.guardar(), false, 28)
	_t(Vector2(262, 524), "Con el mando derecho, en esta página:", 25, GRIS)
	_t(Vector2(262, 560), "joystick = adelante, atrás y lados     B = subir     A = bajar", 25, GRIS)

func _volante() -> void:
	_t(Vector2(262, 60), "Volante USB", 34)
	if usb == null: return
	if usb.paso >= 0:
		_t(Vector2(262, 150), usb.texto_paso(), 34); _t(Vector2(262, 200), usb.texto_detalle(), 26, GRIS)
		var v: float = usb.nivel(); draw_rect(Rect2(262, 230, 860, 26), Color(0.13, 0.155, 0.2)); draw_rect(Rect2(262, 230, 860 * v, 26), AZUL)
		_b(Rect2(256, 300, 500, 110), "Siguiente", usb.siguiente); _b(Rect2(776, 300, 356, 110), "Cancelar", usb.cancelar)
		return
	_t(Vector2(262, 106), usb.estado(), 27, GRIS, 870)
	if mundo.palanca_ard and mundo.palanca_ard.conectada(): _t(Vector2(262, 588), "Palanca Arduino conectada: toque hacia la marcha, y apretarla = punto muerto", 24, Color(0.4, 0.95, 0.55))
	var L: Array = usb.aparatos()
	if L.is_empty():
		_t(Vector2(262, 180), "1.  Pon el interruptor de consola del volante en «PC».", 29)
		_t(Vector2(262, 232), "     Si no tiene «PC», prueba las otras posiciones.", 25, GRIS)
		_t(Vector2(262, 292), "2.  Desenchufa el USB, espera 3 segundos y enchúfalo.", 29)
		_t(Vector2(262, 352), "3.  Gira el volante hasta el tope a un lado y al otro.", 29)
		_t(Vector2(262, 430), "Se detecta solo, sin cerrar el juego.", 27, AZUL.lightened(0.35)); return
	var y := 124.0
	if usb.disp < 0 or not usb.configurado():
		for d: int in L.slice(0, 3):
			_b(Rect2(916, y, 216, 78), "Es este", usb.usar.bind(d), usb.es_volante(d), 26)
			_t(Vector2(262, y + 33), usb.nombre(d) + "   " + usb.codigo(d), 25, Color.WHITE, 640); _t(Vector2(262, y + 66), usb.movimiento(d), 22, GRIS, 640); y += 92
		_t(Vector2(262, 430), "Mueve el volante: el que cambie es el tuyo.", 25, GRIS)
		_b(Rect2(256, 450, 876, 76), "Configurar a mano", usb.empezar); return
	_t(Vector2(262, 146), "Se mueve:  " + usb.movimiento(usb.disp), 24, GRIS, 870)
	_b(Rect2(256, 172, 430, 86), "Usar volante USB" if not coche.volante_externo else "Dejar de usarlo", usb.alternar, coche.volante_externo)
	_b(Rect2(702, 172, 430, 86), "Configurar a mano", usb.empezar)
	_t(Vector2(262, 314), "Grados de giro de tu volante (de tope a tope)", 27, GRIS)
	for i in 5:
		var g: float = [180.0, 240.0, 270.0, 540.0, 900.0][i]; _b(Rect2(256 + i * 177, 332, 166, 78), "%d°" % int(g), func(): coche.grados_usb = g; mundo.guardar(), coche.grados_usb == g)
	if coche.volante_externo:
		draw_rect(Rect2(262, 480, 560, 18), TARJ); draw_circle(Vector2(542 - coche.f.direccion * 280, 489), 13, AZUL); _t(Vector2(262, 538), "Dirección", 24, GRIS)
		for i in 2: draw_rect(Rect2(850 + i * 150, 470, 130, 38), TARJ); draw_rect(Rect2(850 + i * 150, 470, 130 * [coche.f.freno, coche.f.gas][i], 38), [Color(0.8, 0.15, 0.1), Color(0.1, 0.7, 0.3)][i]); _t(Vector2(850 + i * 150, 538), ["Freno", "Gas"][i], 24, GRIS)

func _ajustes() -> void:
	_t(Vector2(262, 60), "Gráficos", 34)
	for i in 3: _b(Rect2(256 + i * 294, 84, 284, 84), ["Fluido", "Equilibrado", "Bonito"][i], func(): mundo.poner_calidad(i), mundo.calidad == i)
	_t(Vector2(262, 226), "Espejos", 34)
	for i in 4: _b(Rect2(256 + i * 220, 250, 210, 84), ["No", "Baja", "Media", "Alta"][i], func(): coche.espejos.poner_calidad(i); mundo.guardar(), coche.espejos.calidad == i)
	_t(Vector2(262, 392), "Ayudas al ir marcha atrás", 34)
	_b(Rect2(256, 416, 430, 84), "Cámara: " + ("sí" if coche.ver_camara else "no"), func(): coche.ver_camara = not coche.ver_camara; mundo.guardar(), coche.ver_camara, 28)
	_b(Rect2(702, 416, 430, 84), "Sensores: " + ("sí" if coche.ayuda_sensores else "no"), func(): coche.ayuda_sensores = not coche.ayuda_sensores; mundo.guardar(), coche.ayuda_sensores, 28)
	_t(Vector2(262, 545), "%d fps" % Engine.get_frames_per_second(), 26, GRIS)
	if Equipo.movil and mundo.vr: _t(Vector2(262, 585), "La nitidez cambia al volver a abrir el juego", 24, GRIS)
	_b(Rect2(906, 514, 226, 70), "Salir del juego", func(): get_tree().quit(), false, 24)

func _marcha_atras() -> void:
	if coche.ver_camara: _camara()
	if coche.ayuda_sensores: _esquema()
	elif coche.ver_camara:
		draw_rect(Rect2(860, 0, 300, size.y), FONDO); _t(Vector2(860, 330), "Marcha atrás", 30, Color.WHITE, 300, HORIZONTAL_ALIGNMENT_CENTER); _t(Vector2(860, 372), "sensores apagados", 23, GRIS, 300, HORIZONTAL_ALIGNMENT_CENTER)

func _camara() -> void:
	if imagen_tras: draw_set_transform(Vector2(860, 0), 0.0, Vector2(-1, 1)); draw_texture_rect(imagen_tras, Rect2(0, 0, 860, 690), false); draw_set_transform(Vector2.ZERO)
	# guías: puntos del suelo detrás del coche proyectados en la cámara
	var cam: Camera3D = coche.espejos.camara_tras; var atr := coche.f.LARGO_TRAS - coche.f.EJE_T
	for lado in [-1.0, 1.0]:
		var prev := Vector2.INF
		for i in 26:
			var s := 0.25 + i * 0.14; var d := coche.f.direccion * coche.f.GIRO_MAX
			var k := tan(d) / coche.f.BATALLA; var th := -s * k      # marcha atrás
			var q := _arco(s + atr, k, lado * coche.f.ANCHO)
			var p := _proy(cam, q)
			if p.x > -1e4 and prev.x < 1e5: draw_line(prev, p, Color(0.95, 0.2, 0.1) if s < 0.75 else (Color(1, 0.8, 0.1) if s < 1.8 else Color(0.2, 0.9, 0.4)), 5.0, true)
			prev = p if p.x > -1e4 else Vector2.INF
	for D in [[0.6, Color(0.95, 0.2, 0.1)], [1.7, Color(1, 0.8, 0.1)], [3.2, Color(0.2, 0.9, 0.4)]]:
		var k := tan(coche.f.direccion * coche.f.GIRO_MAX) / coche.f.BATALLA
		var a := _proy(cam, _arco(D[0] + atr, k, -coche.f.ANCHO)); var b := _proy(cam, _arco(D[0] + atr, k, coche.f.ANCHO))
		if a.x > -1e4 and b.x > -1e4: draw_line(a, b, D[1], 4.0, true)

func _esquema() -> void:
	draw_rect(Rect2(860, 0, 300, size.y), FONDO)
	# esquema con sensores (en el centro si la cámara está quitada)
	var x0 := 860.0 if coche.ver_camara else 430.0
	var c := Vector2(x0 + 150, 330); var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(26); sb.bg_color = Color(0.45, 0.5, 0.58); draw_style_box(sb, Rect2(c - Vector2(46, 104), Vector2(92, 208)))
	sb = StyleBoxFlat.new(); sb.set_corner_radius_all(10); sb.bg_color = Color(0.08, 0.1, 0.13); draw_style_box(sb, Rect2(c - Vector2(36, 56), Vector2(72, 34))); draw_style_box(sb, Rect2(c + Vector2(-34, 52), Vector2(68, 24)))
	for j in 2:
		var S: Array = coche.sensores.tras if j == 0 else coche.sensores.del
		for i in 3:
			var dd: float = S[i]; var niv := 4 - clampi(int(dd / 0.4), 0, 4)
			for n in 4:
				var a0 := PI * 0.5 + (1 - i) * 0.62; if j == 1: a0 = -PI * 0.5 - (1 - i) * 0.62
				var on := n < niv; var cc := Color(0.13, 0.15, 0.19)
				if on: cc = [Color(0.2, 0.85, 0.4), Color(0.95, 0.8, 0.1), Color(1, 0.5, 0.05), Color(0.95, 0.12, 0.08)][niv - 1]
				draw_arc(c + Vector2(0, 62 if j == 0 else -62), 128.0 - n * 21.0, a0 - 0.27, a0 + 0.27, 10, cc, 14.0, true)
	var mn := minf(coche.sensores.tras[0], minf(coche.sensores.tras[1], coche.sensores.tras[2]))
	_t(Vector2(x0, 60), "%.1f m" % mn if mn < 5.0 else "Libre", 44, Color.WHITE, 300, HORIZONTAL_ALIGNMENT_CENTER)

func _arco(s: float, k: float, x: float) -> Vector3:
	## punto del suelo a una distancia s por detrás del eje trasero siguiendo el giro (local del coche)
	var ez := coche.f.EJE_T
	if absf(k) < 1e-4: return Vector3(x, 0.0, ez + s)
	var R := 1.0 / k           # centro de giro a la izquierda (x negativa) si k>0
	var a := s * k
	var cx := -R
	return Vector3(cx + (x - cx) * cos(a), 0.0, ez + (x - cx) * sin(a) * 1.0)

func _proy(cam: Camera3D, l: Vector3) -> Vector2:
	var p := cam.transform.affine_inverse() * (coche.global_transform * l) if cam.top_level or true else l
	if p.z > -0.05: return Vector2(-1e5, 0)
	var h := size.y; var fy := h * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	return Vector2(430.0 - p.x / -p.z * fy, h * 0.5 - p.y / -p.z * fy)
