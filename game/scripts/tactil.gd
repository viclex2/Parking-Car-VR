class_name Tactil
extends Control
## Controles en pantalla para jugar sin gafas: volante, pedales, marchas, botones y vistas.
var mundo: Node3D
var coche: Coche
var u := 1.0                       # tamaño de una "unidad" (1/720 del alto)
var R := Rect2()                   # zona útil, sin la cámara frontal ni las esquinas
var dedos: Dictionary = {}         # dedo -> {q, p, ini, mov, t}
var zonas: Array = []              # [Rect2, id, tamaño]
var orden: Dictionary = {}         # lo que ha cambiado el jugador: id -> [x, y (0..1 de la zona útil), tamaño, visible]
var editar := false; var _sel := ""; var _antes: Dictionary = {}; var _barra := Vector2.ZERO
const FIJO := ["volante", "veloc", "camara"]             # se colocan, pero no son botones
const NOMBRES := {"gas": "Acelerador", "freno": "Freno", "embrague": "Embrague", "menu": "Menú", "llave": "Llave", "mano": "Freno de mano", "luces": "Luces", "claxon": "Claxon", "vista": "Vista", "centrar": "Centrar la vista", "modo": "Tipo de cambio", "palanca": "Palanca", "izq": "Intermitente izq.", "emerg": "Emergencia", "der": "Intermitente der.", "m0": "D", "m1": "N", "m2": "R", "volante": "Volante", "veloc": "Velocidad", "camara": "Cámara trasera"}
var menu := false
var gas := 0.0; var freno := 0.0; var _mordia := false
var c_vol := Vector2.ZERO; var r_vol := 100.0
var r_menu := Rect2()
var fnt: Font = ThemeDB.fallback_font
const GAN := 2.2                   # un gesto de media vuelta larga basta para llegar al tope
const FONDO := Color(0.04, 0.05, 0.07, 0.50); const BORDE := Color(1, 1, 1, 0.55); const AZUL := Color(0.10, 0.42, 0.95, 0.80)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_medir); _medir()

func _medir() -> void:
	var t := get_viewport().get_visible_rect().size; size = t
	R = Rect2(Vector2.ZERO, t); u = minf(t.y / 720.0, t.x / 1180.0)
	var w := Vector2(DisplayServer.window_get_size()); var s := Rect2(DisplayServer.get_display_safe_area())
	if OS.has_feature("mobile") and w.x > 0.0 and s.size.x > w.x * 0.6 and s.size.y > w.y * 0.6: R = R.intersection(Rect2(s.position * t / w, s.size * t / w))
	R = R.grow(-14.0 * u); r_vol = 142.0 * u; c_vol = Vector2(R.position.x + r_vol + 8 * u, R.end.y - r_vol - 6 * u)
	var h := minf(t.y * 0.94, (t.x * 0.94) * 690.0 / 1160.0); r_menu = Rect2((t - Vector2(h * 1160.0 / 690.0, h)) * 0.5, Vector2(h * 1160.0 / 690.0, h))
	zonas = []
	var e := R.end; var z := func(x: float, y: float, a: float, b: float, id: String): zonas.append([Rect2(x, y, a * u, b * u), id, 1.0])
	z.call(e.x - 122 * u, e.y - 250 * u, 122, 250, "gas"); z.call(e.x - 268 * u, e.y - 178 * u, 134, 178, "freno")
	z.call(R.position.x + 2 * r_vol + 40 * u, e.y - 236 * u, 122, 236, "embrague")
	var y := R.position.y
	for i in 5: z.call(R.position.x + i * 88 * u, y, 80, 74, ["menu", "llave", "mano", "luces", "claxon"][i])
	for i in 2: z.call(e.x - (80 + i * 88) * u, y, 80, 74, ["vista", "centrar"][i])
	z.call(e.x - 296 * u, y, 112, 74, "modo"); z.call(e.x - 222 * u, y + 90 * u, 222, 200, "palanca")
	z.call(R.position.x, c_vol.y - r_vol - 84 * u, 92, 66, "izq"); z.call(R.position.x + 102 * u, c_vol.y - r_vol - 84 * u, 92, 66, "emerg"); z.call(R.position.x + 204 * u, c_vol.y - r_vol - 84 * u, 92, 66, "der")
	for i in 3: z.call(e.x - 80 * u, y + (96 + i * 82) * u, 80, 74, ["m0", "m1", "m2"][i])
	z.call(c_vol.x - r_vol, c_vol.y - r_vol, 284, 284, "volante"); z.call(R.position.x + 452 * u, y, 250, 74, "veloc"); z.call(t.x * 0.5 - 145 * u, y + 84 * u, 350, 208, "camara")
	for q: Array in zonas: if orden.has(q[1]): _aplica(q)
	var v := _rect("volante"); c_vol = v.get_center(); r_vol = v.size.x * 0.5

## pone un control donde lo dejó el jugador, siempre entero dentro de la pantalla
func _aplica(q: Array) -> void:
	var o: Array = orden[q[1]]; var k: float = clampf(o[2], 0.5, 2.2); var t: Vector2 = (q[0] as Rect2).size / q[2] * k
	k *= minf(1.0, minf(R.size.x / t.x, R.size.y / t.y)); t = (q[0] as Rect2).size / q[2] * k
	var c := R.position + Vector2(o[0], o[1]) * R.size; q[2] = k; q[0] = Rect2((c - t * 0.5).clamp(R.position, R.end - t), t)

func _visible(id: String) -> bool: return not orden.has(id) or orden[id][3]

func _vale(id: String) -> bool:
	return _visible(id) and _del_modo(id)

func _del_modo(id: String) -> bool:
	match id:
		"embrague": return coche.f.modo == Fisica.Modo.MANUAL
		"palanca": return coche.f.modo != Fisica.Modo.AUTOMATICO
		"m0", "m1", "m2": return coche.f.modo == Fisica.Modo.AUTOMATICO
	return true

func _zona(p: Vector2) -> String:
	for z: Array in zonas: if (z[0] as Rect2).grow(5 * u).has_point(p) and not z[1] in FIJO and _vale(z[1]): return z[1]
	return "volante" if p.distance_to(c_vol) < r_vol * 1.25 and _visible("volante") else ""

func _ang(p: Vector2) -> float: return (p - c_vol).angle()

func _input(e: InputEvent) -> void:
	if editar: _input_editor(e); return
	if e is InputEventScreenTouch:
		if e.pressed: _baja(e.index, e.position)
		else: _sube(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and dedos.has(e.index):
		var d: Dictionary = dedos[e.index]; d.mov += e.relative.length()
		match d.q:
			"volante":
				var a := _ang(e.position); var g := wrapf(a - d.ang, -PI, PI); d.ang = a
				if e.position.distance_to(c_vol) > r_vol * 0.25 and not coche.inclinar: coche.g_volante = clampf(coche.g_volante - g * GAN * coche.tope / deg_to_rad(430.0), -coche.tope, coche.tope)
			"palanca": _lleva(d, e.position)
			"": if not menu: mundo.mirar(e.relative * 0.0042 / u)
		d.p = e.position; get_viewport().set_input_as_handled()

func _baja(i: int, p: Vector2) -> void:
	if menu:
		var uv := (p - r_menu.position) / r_menu.size
		if not r_menu.grow(6 * u).has_point(p) or Rect2(r_menu.end.x - 58 * u, r_menu.position.y - 4 * u, 66 * u, 60 * u).has_point(p): abrir(false); return
		dedos[i] = {"q": "menu", "p": p, "ini": p, "mov": 0.0, "t": 0.0}; coche.pantalla.dedo = uv * coche.pantalla.size; coche.pantalla.tocar(uv); return
	var q := _zona(p)
	dedos[i] = {"q": q, "p": p, "ini": p, "mov": 0.0, "t": Time.get_ticks_msec(), "ang": _ang(p)}
	match q:
		"menu": abrir(true)
		"llave": mundo._clic("Llave")
		"mano": mundo._clic("FrenoMano")
		"luces": mundo._clic("MandoLuces")
		"emerg": coche.pulsar("Emergencia")
		"izq": coche.interm = 0 if coche.interm == -1 else -1; coche.suena("boton", -12.0)
		"der": coche.interm = 0 if coche.interm == 1 else 1; coche.suena("boton", -12.0)
		"vista": mundo.poner_vista((mundo.vista + 1) % 3)
		"centrar": mundo.mir = Vector2(-0.12, 0.0); mundo.mirar(Vector2.ZERO)
		"m0", "m1", "m2": _marcha(int(q[1]))
		"modo":
			var f := coche.f; f.modo = {Fisica.Modo.MANUAL: Fisica.Modo.SIN_EMBRAGUE, Fisica.Modo.SIN_EMBRAGUE: Fisica.Modo.AUTOMATICO, Fisica.Modo.AUTOMATICO: Fisica.Modo.MANUAL}[f.modo]; coche.meter(0); f.embrague = 0.0; mundo.guardar()
			coche.avisar(["Con embrague: pisa EMBR., mueve la palanca y suéltalo despacio", "Marchas sin embrague: sólo mueve la palanca", "Automático: D, N y R"][f.modo], 5.0)
		"palanca":
			# la palanca de la pantalla mueve la palanca de verdad: mismas reglas que con la mano en VR
			var h := {"lado": 0, "xf": Transform3D.IDENTITY}; coche.coger("Palanca", h); h.pal0 = Vector2.ZERO; h.t0 = Transform3D.IDENTITY; dedos[i].h = h; _lleva(dedos[i], p)

func _lleva(d: Dictionary, p: Vector2) -> void:
	var r := _rect("palanca"); var q := (p - r.get_center()) / Vector2(r.size.x * 0.32, r.size.y * 0.30)
	d.h.xf = Transform3D(Basis(), Vector3(clampf(q.x, -1.1, 1.1) * 0.034, 0.0, clampf(q.y, -1.1, 1.1) * 0.044))

func _rect(id: String) -> Rect2:
	for z: Array in zonas: if z[1] == id: return z[0]
	return Rect2()

func _marcha(i: int) -> void:
	var n: int = [1, 0, -1][i]; var f := coche.f
	if n == f.marcha: return
	if n != 0 and f.v * n < -0.8: coche.avisar("Para del todo antes de cambiar"); return
	coche.meter(n)

func _sube(i: int, p: Vector2) -> void:
	if not dedos.has(i): return
	var d: Dictionary = dedos[i]; dedos.erase(i)
	if d.has("h"): coche.soltar("Palanca", d.h)
	if d.q == "menu": coche.pantalla.dedo = Vector2(-1, -1); coche.pantalla.soltar_dedo()
	elif d.q == "" and not menu and d.mov < 14.0 * u and Time.get_ticks_msec() - d.t < 350: mundo.tocar_en(p)

func abrir(si: bool) -> void:
	menu = si; coche.pantalla.siempre_menu = si; _suelta_todo(); coche.pantalla.dedo = Vector2(-1, -1); coche.suena("boton", -10.0)

# ------------------------------------------------------------------ colocar los controles
func colocar() -> void:
	abrir(false); editar = true; _sel = ""; _antes = orden.duplicate(true); _barra = size * Vector2(0.5, 0.47)

func cerrar_editor(vale: bool) -> void:
	editar = false; _sel = ""; _suelta_todo()
	if not vale: orden = _antes
	_medir(); mundo.guardar()

func _botones() -> Array:                                 # [Rect2, acción, texto]
	var L := []; var p := _barra - Vector2(330, 78) * u
	var f1 := [["menos", "−", 70], ["mas", "+", 70], ["ver", "Mostrar" if _sel != "" and not _visible(_sel) else "Ocultar", 140], ["uno", "Este, de serie", 170], ["modo", ["Con embrague", "Sin embrague", "Automático"][coche.f.modo], 178]]
	var f2 := [["espejo", "Para zurdos", 150], ["serie", "Todo de serie", 170], ["no", "Cancelar", 140], ["si", "Listo", 168]]
	var x := 0.0
	for b in f1: L.append([Rect2(p + Vector2(x, 44) * u, Vector2(b[2], 54) * u), b[0], b[1]]); x += b[2] + 8
	x = 0.0
	for b in f2: L.append([Rect2(p + Vector2(x, 106) * u, Vector2(b[2], 54) * u), b[0], b[1]]); x += b[2] + 8
	return L

func _caja_barra() -> Rect2: return Rect2(_barra - Vector2(344, 82) * u, Vector2(688, 176) * u)

func _dato(id: String) -> Array:
	if not orden.has(id):
		for z: Array in zonas: if z[1] == id: var c := ((z[0] as Rect2).get_center() - R.position) / R.size; orden[id] = [c.x, c.y, z[2], true]
	return orden[id]

func _toca_editor(p: Vector2) -> String:
	var mejor := ""; var area := 1e12
	for z: Array in zonas:                                 # el más pequeño de los que haya debajo del dedo
		var r: Rect2 = z[0]
		if _del_modo(z[1]) and r.grow(6 * u).has_point(p) and r.get_area() < area and (z[1] != "volante" or p.distance_to(c_vol) < r_vol * 1.1): mejor = z[1]; area = r.get_area()
	return mejor

func _escala(id: String, k: float) -> void:
	_dato(id)[2] = clampf(k, 0.5, 2.2); _medir()

func _input_editor(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if not e.pressed: dedos.erase(e.index); return
		var p: Vector2 = e.position
		for b: Array in _botones(): if (b[0] as Rect2).grow(4 * u).has_point(p): _boton_editor(b[1]); return
		if _caja_barra().has_point(p): dedos[e.index] = {"q": "barra", "p": p, "dp": _barra - p}; return
		if dedos.size() == 1 and _sel != "" and dedos.values()[0].q == "mueve":      # segundo dedo: pellizcar para cambiar el tamaño
			dedos[e.index] = {"q": "pellizco", "p": p, "d0": maxf(30.0 * u, p.distance_to(dedos.values()[0].p)), "k0": _dato(_sel)[2]}; return
		_sel = _toca_editor(p); coche.suena("boton", -14.0)
		if _sel != "": dedos[e.index] = {"q": "mueve", "p": p, "dp": _rect(_sel).get_center() - p}
	elif e is InputEventScreenDrag and dedos.has(e.index):
		get_viewport().set_input_as_handled(); var d: Dictionary = dedos[e.index]; d.p = e.position
		var dos: bool = dedos.values().any(func(q: Dictionary): return q.q == "pellizco")
		if d.q == "barra": var m := Vector2(344, 94) * u; _barra = (d.p + d.dp).clamp(Vector2(m.x, 82 * u), Vector2(maxf(m.x, size.x - m.x), size.y - m.y))
		elif dos and _sel != "":
			var P := []; var q: Dictionary = {}
			for v: Dictionary in dedos.values(): P.append(v.p); if v.q == "pellizco": q = v
			if P.size() >= 2: _escala(_sel, q.k0 * (P[0] as Vector2).distance_to(P[1]) / q.d0)
		elif d.q == "mueve" and _sel != "":
			var o := _dato(_sel); var c: Vector2 = d.p + d.dp; var t := _rect(_sel).size * 0.5; var pa := 6.0 * u
			for z: Array in zonas:                          # se alinea solo con los vecinos
				if z[1] == _sel or not _vale(z[1]): continue
				var g := (z[0] as Rect2).get_center()
				if absf(g.x - c.x) < pa: c.x = g.x
				if absf(g.y - c.y) < pa: c.y = g.y
			c = c.clamp(R.position + t, R.end - t); o[0] = (c.x - R.position.x) / R.size.x; o[1] = (c.y - R.position.y) / R.size.y; _medir()

func _boton_editor(a: String) -> void:
	coche.suena("boton", -10.0)
	match a:
		"menos", "mas": if _sel != "": _escala(_sel, _dato(_sel)[2] * (1.1 if a == "mas" else 1.0 / 1.1))
		"ver": if _sel != "" and _sel != "menu": _dato(_sel)[3] = not _dato(_sel)[3]
		"uno": if _sel != "": orden.erase(_sel); _medir()
		"modo": coche.f.modo = (coche.f.modo + 1) % 3; coche.meter(0); coche.f.embrague = 0.0; _sel = "" if _sel != "" and not _del_modo(_sel) else _sel
		"serie": orden.clear(); _medir()
		"espejo":
			for z: Array in zonas: _dato(z[1])
			for id: String in orden: orden[id][0] = 1.0 - orden[id][0]
			var iz: Array = orden["izq"]; orden["izq"] = orden["der"]; orden["der"] = iz      # las flechas siguen apuntando a su lado
			_medir()
		"no": cerrar_editor(false)
		"si": cerrar_editor(true)

func _pisa(id: String) -> bool:                            # ¿está encima de otro control?
	if id == "camara": return false
	var r := _rect(id).grow(-3 * u)
	for z: Array in zonas: if z[1] != id and z[1] != "camara" and _vale(z[1]) and (z[0] as Rect2).intersects(r): return true
	return false

func _dibuja_editor() -> void:
	for z: Array in zonas:
		if not _del_modo(z[1]): continue
		var r: Rect2 = z[0]; var on: bool = z[1] == _sel; var v := _visible(z[1])
		draw_rect(r, Color(1, 0.55, 0.1) if on else (Color(0.95, 0.2, 0.15) if v and _pisa(z[1]) else Color(1, 1, 1, 0.35)), false, (5.0 if on else 2.0) * u)
		if not v: draw_line(r.position, r.end, Color(0.95, 0.2, 0.15), 4 * u, true)
	var b := _caja_barra(); _caja(b, Color(0.03, 0.04, 0.06, 0.94), Color(1, 0.55, 0.1, 0.9))
	_txt(Rect2(b.position, Vector2(b.size.x, 44 * u)), "Toca un control y arrástralo. Dos dedos: tamaño" if _sel == "" else NOMBRES[_sel] + "  ·  %d %%" % int(round(_tam(_sel) * 100.0)) + ("  ·  pisa a otro" if _pisa(_sel) and _visible(_sel) else ""), 23)
	for q: Array in _botones():
		var ap: bool = _sel == "" and q[1] in ["menos", "mas", "ver", "uno"] or _sel == "menu" and q[1] == "ver"
		_caja(q[0], Color(0.08, 0.50, 0.25, 0.95) if q[1] == "si" else Color(0.16, 0.19, 0.24, 0.95), Color(1, 1, 1, 0.15 if ap else 0.45)); _txt(q[0], q[2], 34 if q[1] in ["menos", "mas"] else 21, Color(1, 1, 1, 0.35) if ap else Color.WHITE)

func _tam(id: String) -> float:
	for z: Array in zonas: if z[1] == id: return z[2]
	return 1.0

func _suelta_todo() -> void:
	for d: Dictionary in dedos.values(): if d.has("h"): coche.soltar("Palanca", d.h)
	dedos.clear()

## Girar inclinando el teléfono como si fuera el volante: 50 grados son el tope.
var _sg := -1.0; var _inc := 0.0
func _inclinado(dt: float) -> void:
	var g := Input.get_gravity(); if g.length() < 1.0: g = Input.get_accelerometer()
	if g.length() < 1.0: return
	if absf(g.y) > 3.0: _sg = signf(g.y)                  # según el aparato, la gravedad viene con un signo u otro
	var a := rad_to_deg(asin(clampf(-g.x * _sg / g.length(), -1.0, 1.0))); a = signf(a) * maxf(0.0, absf(a) - 1.5); _inc = lerpf(_inc, a, 1.0 - exp(-dt * 14.0))
	coche.g_volante = move_toward(coche.g_volante, -signf(_inc) * pow(clampf(absf(_inc) / 48.0, 0.0, 1.0), 1.3) * coche.tope, dt * 14.0)

func _physics_process(dt: float) -> void:
	var g := 0.0; var fr := 0.0; var em := -1.0; var vol := false; var pita := false
	for i: int in dedos:
		var d: Dictionary = dedos[i]
		match d.q:
			"gas": g = maxf(g, _pedal("gas", d.p))
			"freno": fr = maxf(fr, _pedal("freno", d.p))
			"embrague": var z := _rect("embrague"); em = clampf(remap(d.p.y, z.end.y - 14 * u, z.position.y + z.size.y * 0.36, 0.0, 1.0), 0.0, 1.0)
			"volante": vol = true
			"claxon": pita = true
			"menu": coche.pantalla.mantener((d.p - r_menu.position) / r_menu.size, dt)
	if pita: coche.claxon = true
	gas = move_toward(gas, g, dt * (3.0 if g > gas else 7.0)); freno = move_toward(freno, fr, dt * (4.5 if fr > freno else 8.0)); coche.sujeto = vol or coche.inclinar
	if coche.inclinar and not menu and not editar: _inclinado(dt)
	if editar: freno = 0.7                                  # mientras coloca los controles, el coche no se va
	coche.f.gas = gas; coche.f.freno = freno
	# con el dedo puesto, el pedal va donde diga el dedo; al levantarlo sube solo, despacio por el punto de fricción
	if em >= 0.0: coche.f.embrague = move_toward(coche.f.embrague, em, dt * 8.0)
	else: coche.f.embrague = move_toward(coche.f.embrague, 0.0, dt * Fisica.ritmo_embrague(coche.f.embrague, 0.0))
	var muerde := coche.f.modo == Fisica.Modo.MANUAL and coche.f.marcha != 0 and coche.f.agarre > 0.04 and coche.f.agarre < 0.96
	if muerde and not _mordia and coche.f.encendido: coche.haptica.call(0, 0.45, 0.025)
	_mordia = muerde

## Cuanto más arriba se pisa, más fuerte.
func _pedal(id: String, p: Vector2) -> float:
	for z: Array in zonas:
		if z[1] == id: return clampf(remap(p.y, z[0].end.y - 14 * u, z[0].position.y + 26 * u, 0.18, 1.0), 0.18, 1.0)
	return 0.0

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and coche:
		if editar: cerrar_editor(true)
		else: abrir(not menu)
	if q == NOTIFICATION_APPLICATION_FOCUS_OUT or q == NOTIFICATION_APPLICATION_PAUSED: _suelta_todo()

func _process(_dt: float) -> void: queue_redraw()

# ------------------------------------------------------------------ dibujo
var _sb: Dictionary = {}
func _caja(r: Rect2, c: Color, b := BORDE, g := 2.0) -> void:
	var k := [c, b, g, int(u * 50)]
	if not _sb.has(k):
		var s := StyleBoxFlat.new(); s.set_corner_radius_all(int(16 * u)); s.bg_color = c; s.border_color = b; s.set_border_width_all(int(maxf(1.0, g * u))); s.anti_aliasing = true; _sb[k] = s
	draw_style_box(_sb[k], r)
func _txt(r: Rect2, s: String, z := 26.0, c := Color.WHITE) -> void:
	var q := int(z * u); draw_string(fnt, Vector2(r.position.x, r.get_center().y + q * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, q, c)
func _flecha(c: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(26 * s, 0) * u, c + Vector2(2 * s, -20) * u, c + Vector2(2 * s, -9) * u, c + Vector2(-22 * s, -9) * u, c + Vector2(-22 * s, 9) * u, c + Vector2(2 * s, 9) * u, c + Vector2(2 * s, 20) * u]), col)

func _draw() -> void:
	if coche == null: return
	var f := coche.f; var tx: Texture2D = coche.vp_pantalla.get_texture()
	if menu:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.72)); draw_texture_rect(tx, r_menu, false); draw_rect(r_menu, Color(1, 1, 1, 0.25), false, 2 * u)
		var c := Vector2(r_menu.end.x - 26 * u, r_menu.position.y + 24 * u); draw_circle(c, 24 * u, Color(0.65, 0.10, 0.08))
		for s in [-1.0, 1.0]: draw_line(c + Vector2(-9, -9 * s) * u, c + Vector2(9, 9 * s) * u, Color.WHITE, 4 * u, true)
		return
	if editar: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var u0 := u; var gv := _tam("volante")
	if _visible("volante") or editar:
		u = u0 * gv; var a := -coche.g_volante; var cv := Color(1, 1, 1, 0.80 if coche.sujeto else 0.55)
		draw_circle(c_vol, r_vol * 1.06, Color(0.03, 0.04, 0.05, 0.42)); draw_arc(c_vol, r_vol * 0.90, 0, TAU, 64, cv, 22 * u, true)
		for k in [0.0, PI, PI * 0.5]: draw_line(c_vol + Vector2.from_angle(a + k) * r_vol * 0.25, c_vol + Vector2.from_angle(a + k) * r_vol * 0.84, cv, 18 * u, true)
		draw_circle(c_vol, r_vol * 0.28, cv); draw_arc(c_vol, r_vol * 0.90, a - PI * 0.5 - 0.10, a - PI * 0.5 + 0.10, 8, Color(1, 0.42, 0.05), 22 * u, true)
		u = u0
	var par := Engine.get_process_frames() / 20 % 2 == 0
	for z: Array in zonas:
		var r: Rect2 = z[0]; var id: String = z[1]; var c := r.get_center()
		if id in FIJO or not (_vale(id) or editar and _del_modo(id)): continue
		u = u0 * z[2]
		match id:
			"gas", "freno", "embrague":
				var v: float = {"gas": gas, "freno": freno, "embrague": f.embrague}[id]; _caja(r, FONDO)
				var h := (r.size.y - 12 * u) * v; draw_rect(Rect2(r.position.x + 6 * u, r.end.y - 6 * u - h, r.size.x - 12 * u, h), {"gas": Color(0.10, 0.65, 0.30, 0.65), "freno": Color(0.80, 0.13, 0.08, 0.70), "embrague": Color(0.2, 0.45, 0.9, 0.65)}[id])
				if id == "embrague":
					# zona donde empieza a tirar el coche
					var y1 := r.end.y - 6 * u - (r.size.y - 12 * u) * 0.66; var y2 := r.end.y - 6 * u - (r.size.y - 12 * u) * 0.28; var tira := _mordia and f.encendido
					draw_rect(Rect2(r.position.x + 6 * u, y1, 10 * u, y2 - y1), Color(0.2, 0.95, 0.45, 0.95 if tira else 0.55)); draw_rect(Rect2(r.end.x - 16 * u, y1, 10 * u, y2 - y1), Color(0.2, 0.95, 0.45, 0.95 if tira else 0.55))
					if tira: _txt(Rect2(r.position.x, y1 - 4 * u, r.size.x, y2 - y1), "AGARRA", 20, Color(0.5, 1.0, 0.65))
				for q in 4: draw_line(Vector2(r.position.x + 24 * u, r.position.y + r.size.y * (0.18 + q * 0.13)), Vector2(r.end.x - 24 * u, r.position.y + r.size.y * (0.18 + q * 0.13)), Color(1, 1, 1, 0.35), 5 * u, true)
				_txt(Rect2(r.position.x, r.end.y - 46 * u, r.size.x, 40 * u), {"gas": "GAS", "freno": "FRENO", "embrague": "EMBR."}[id], 24)
			"menu":
				_caja(r, FONDO)
				for q in [-1, 0, 1]: draw_line(c + Vector2(-19, q * 13) * u, c + Vector2(19, q * 13) * u, Color.WHITE, 5 * u, true)
			"llave":
				var apag := not f.encendido; _caja(r, (Color(0.75, 0.36, 0.02, 0.85) if par else FONDO) if apag else Color(0.08, 0.50, 0.25, 0.75)); draw_arc(c + Vector2(0, 2) * u, 18 * u, -PI * 0.5 + 0.6, PI * 1.5 - 0.6, 24, Color.WHITE, 5 * u, true); draw_line(c + Vector2(0, -22) * u, c + Vector2(0, -3) * u, Color.WHITE, 5 * u, true)
			"mano":
				var on := f.mano > 0.5; _caja(r, Color(0.75, 0.10, 0.07, 0.80) if on else FONDO); draw_arc(c, 24 * u, 0, TAU, 28, Color.WHITE, 4 * u, true); _txt(r, "P", 30)
			"luces":
				_caja(r, AZUL if coche.luces == 2 else (Color(0.08, 0.45, 0.25, 0.7) if coche.luces == 1 else FONDO)); draw_arc(c + Vector2(4, 0) * u, 16 * u, -PI * 0.5, PI * 0.5, 14, Color.WHITE, 5 * u, true); draw_line(c + Vector2(4, -16) * u, c + Vector2(4, 16) * u, Color.WHITE, 5 * u, true)
				for q in [-1, 0, 1]: draw_line(c + Vector2(-24, q * 11 + 4) * u, c + Vector2(-6, q * 11) * u, Color.WHITE, 4 * u, true)
			"claxon":
				_caja(r, AZUL if coche.snd["claxon"].playing else FONDO); draw_colored_polygon(PackedVector2Array([c + Vector2(-20, -7) * u, c + Vector2(-6, -7) * u, c + Vector2(12, -20) * u, c + Vector2(12, 20) * u, c + Vector2(-6, 7) * u, c + Vector2(-20, 7) * u]), Color.WHITE); draw_arc(c + Vector2(10, 0) * u, 14 * u, -0.8, 0.8, 8, Color.WHITE, 4 * u, true)
			"modo": _caja(r, FONDO); _txt(r, ["Embrague", "Sin embr.", "Auto"][f.modo], 20)
			"palanca":
				_caja(r, FONDO); var ex := r.size.x * 0.32; var ey := r.size.y * 0.30; var cg := Color(1, 1, 1, 0.45)
				draw_line(c - Vector2(ex, 0), c + Vector2(ex, 0), cg, 8 * u, true)
				for q in 6:
					var t := c + Vector2((q / 2 - 1) * ex, -ey if q % 2 == 0 else ey); draw_line(Vector2(t.x, c.y), t, cg, 8 * u, true)
					var n: int = [1, 2, 3, 4, 5, -1][q]; var ac := f.marcha == n; draw_circle(t, 21 * u, AZUL if ac else Color(0.05, 0.06, 0.08, 0.85)); _txt(Rect2(t - Vector2(21, 21) * u, Vector2(42, 42) * u), "R" if n == -1 else str(n), 24, Color(1, 0.6, 0.3) if n == -1 and not ac else Color.WHITE)
				var pm := c + Vector2(coche.pal.x / 0.034 * ex, -coche.pal.y / 0.042 * ey); draw_circle(pm, 27 * u, Color(1, 1, 1, 0.30)); draw_arc(pm, 27 * u, 0, TAU, 28, Color(1, 0.42, 0.05), 5 * u, true)
			"vista": _caja(r, FONDO); _txt(r, ["Dentro", "Detrás", "Arriba"][mundo.vista], 21)
			"centrar": _caja(r, FONDO); draw_arc(c, 17 * u, 0, TAU, 24, Color.WHITE, 4 * u, true); draw_circle(c, 5 * u, Color.WHITE)
			"izq": _caja(r, Color(0.10, 0.62, 0.25, 0.85) if coche.interm == -1 and coche._int_on else FONDO); _flecha(c, -1.0, Color.WHITE)
			"der": _caja(r, Color(0.10, 0.62, 0.25, 0.85) if coche.interm == 1 and coche._int_on else FONDO); _flecha(c, 1.0, Color.WHITE)
			"emerg": _caja(r, Color(0.75, 0.10, 0.07, 0.85) if coche.emerg and coche._int_on else FONDO); draw_polyline(PackedVector2Array([c + Vector2(0, -19) * u, c + Vector2(21, 16) * u, c + Vector2(-21, 16) * u, c + Vector2(0, -19) * u]), Color.WHITE, 5 * u, true)
			_:
				var i := int(id[1])
				_caja(r, AZUL if f.marcha == [1, 0, -1][i] else FONDO); _txt(r, ["D", "N", "R"][i], 36)
	# velocidad y marcha
	if _visible("veloc") or editar:
		u = u0 * _tam("veloc"); var v := Rect2(_rect("veloc").position, Vector2(176, 74) * u); _caja(v, FONDO)
		_txt(Rect2(v.position - Vector2(0, 6 * u), Vector2(118 * u, v.size.y)), "%d" % int(round(absf(f.v) * 3.6)), 42); _txt(Rect2(v.position + Vector2(98, 0) * u, Vector2(78 * u, v.size.y)), "km/h", 18, Color(1, 1, 1, 0.7))
		var rb := Rect2(v.position + Vector2(14, 60) * u, Vector2(148, 7) * u); draw_rect(rb, Color(1, 1, 1, 0.18)); draw_rect(Rect2(rb.position, Vector2(rb.size.x * clampf(f.rpm / minf(6500.0, f.CORTE), 0.0, 1.0), rb.size.y)), Color(0.95, 0.2, 0.12) if f.rpm > minf(5600.0, f.CORTE - 400.0) else (Color(1, 0.6, 0.1) if f.encendido and f.rpm < 780.0 else Color(0.25, 0.85, 0.45)))
		if f.modo != Fisica.Modo.AUTOMATICO: var w := Rect2(v.end.x + 8 * u, v.position.y, 66 * u, v.size.y); _caja(w, FONDO); _txt(w, "R" if f.marcha == -1 else ("N" if f.marcha == 0 else str(f.marcha)), 38, Color(1, 0.75, 0.3))
	u = u0
	if editar:
		if _visible("camara"): draw_texture_rect(tx, _rect("camara"), false, Color(1, 1, 1, 0.8))
		_dibuja_editor(); return
	# lo que enseña la pantalla del coche al ir marcha atrás, en grande
	if mundo.vista == 0 and _visible("camara") and f.marcha == -1 and coche.llave >= 1.0 and (coche.ver_camara or coche.ayuda_sensores):
		var q := _rect("camara"); draw_texture_rect(tx, q, false); draw_rect(q, BORDE, false, 2 * u)
	elif coche.t_aviso > 0.0:
		var q := int(24 * u); var an := fnt.get_string_size(coche.aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, q).x + 44 * u; var r := Rect2(size.x * 0.5 - an * 0.5, R.position.y + 90 * u, an, 52 * u)
		_caja(r, Color(0.02, 0.45, 0.22, 0.92) if coche.aparcado else Color(0.75, 0.36, 0.02, 0.92), Color(1, 1, 1, 0.0)); _txt(r, coche.aviso, 24)
