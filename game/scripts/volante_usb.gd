extends Node
## Volante y pedales USB. El HORI Racing Wheel Apex (y los volantes que se presentan como
## mando XInput) se reconocen solos; cualquier otro se aprende una vez con «Configurar a mano».
var coche: Coche
var mundo: Node3D
var cfg: Dictionary = {}          # {usar, todos: {id: ejes}}
var act: Dictionary = {}          # ejes del volante que se está usando
var disp := -1
var paso := -1
var reposo: Dictionary = {}
var vis: Dictionary = {}          # Vector2i(aparato, eje) -> [primero, mín, máx]
var falsos: Dictionary = {}       # sólo para pruebas: aparato -> {nombre, guid, vid, pid, ejes, bot}
var _max := 0.0; var _eje := -1; var _val := 0.0; var _dev := -1; var _bot := -1
var _pref := -1
var _conocidos: Array = []; var _t_reg := 0.0; var _reg := ""; var _t_busca := 0.0
const PASOS := ["centro", "izq", "der", "gas", "freno"]
const VID_HORI := 0x0f0d
const REGISTRO := "user://volante.txt"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not cfg.has("todos"): cfg = {"usar": true, "todos": {}}
	Input.joy_connection_changed.connect(func(d: int, _c: bool): _olvida(d); _buscar())
	_buscar()

# ------------------------------------------------------------------ lectura
func aparatos() -> Array: return falsos.keys() if not falsos.is_empty() else Array(Input.get_connected_joypads())
func eje(d: int, e: int) -> float: return falsos[d].ejes.get(e, 0.0) if falsos.has(d) else Input.get_joy_axis(d, e)
func boton(d: int, b: int) -> bool: return falsos[d].bot.has(b) if falsos.has(d) else Input.is_joy_button_pressed(d, b)
func info(d: int) -> Dictionary:
	if falsos.has(d): return falsos[d]
	var i := Input.get_joy_info(d); var n := Input.get_joy_name(d); var r := str(i.get("raw_name", ""))
	return {"nombre": r if r.length() > 0 and not n.to_lower().contains("wheel") else n, "guid": Input.get_joy_guid(d), "vid": int(str(i.get("vendor_id", "0"))), "pid": int(str(i.get("product_id", "0")))}
func _id(d: int) -> String: var i := info(d); return "%s|%s" % [i.guid, i.nombre]
func es_volante(d: int) -> bool:
	var i := info(d); var n: String = (i.nombre as String).to_lower()
	for p in ["wheel", "volante", "racing", "driving force", "apex", "rwa"]:
		if n.contains(p): return true
	if i.vid == VID_HORI:
		for p in ["pad", "fight", "stick", "commander", "arcade"]:
			if n.contains(p): return false
		return true
	return false
## el reparto de ejes de un mando (dirección = joystick izquierdo, pedales = gatillos) vale para él
func _como_mando(d: int) -> bool: var i := info(d); return i.vid == VID_HORI or (i.nombre as String).begins_with("XInput")

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion: ver(e.device, e.axis, e.axis_value)
func ver(d: int, e: int, v: float) -> void:
	var k := Vector2i(d, e)
	if vis.has(k): vis[k][1] = minf(vis[k][1], v); vis[k][2] = maxf(vis[k][2], v)
	else: vis[k] = [v, v, v]
func _olvida(d: int) -> void:
	for k: Vector2i in vis.keys(): if k.x == d: vis.erase(k)

# ------------------------------------------------------------------ detección
func configurado() -> bool: return act.has("freno")
func _de_serie() -> Dictionary:
	return {"auto": true, "izq": {"e": 0, "r": 0.0, "x": -1.0, "b": -1}, "der": {"e": 0, "r": 0.0, "x": 1.0, "b": -1},
		"gas": {"e": 5, "r": 0.0, "x": 1.0, "b": -1}, "freno": {"e": 4, "r": 0.0, "x": 1.0, "b": -1}}
func _buscar() -> void:
	var antes := disp; var L := aparatos(); disp = -1; act = {}; _conocidos = L.duplicate()
	for d: int in L:                                   # uno que ya conoce
		if disp < 0 and cfg.todos.has(_id(d)): disp = d; act = cfg.todos[_id(d)]
	if _pref in L and cfg.todos.has(_id(_pref)): disp = _pref; act = cfg.todos[_id(_pref)]     # el que ha señalado
	if disp < 0:
		for d: int in L:                               # uno nuevo que se reconoce solo
			if disp < 0 and es_volante(d) and _como_mando(d): disp = d; act = _de_serie()
	if paso >= 0: return
	var on: bool = disp >= 0 and configurado() and cfg.get("usar", true)
	if coche.volante_externo and not on: coche.f.gas = 0.0; coche.f.freno = 0.0; coche.g_volante = clampf(coche.g_volante, -coche.tope, coche.tope)
	coche.volante_externo = on
	if disp >= 0 and antes < 0 and on: coche.avisar("Volante detectado: " + nombre(disp), 7.0)
	elif disp < 0 and antes >= 0: coche.avisar("Se ha desconectado el volante USB", 6.0)
	_apunta(true)

func nombre(d: int) -> String:
	var i := info(d); var n: String = i.nombre
	return n if i.vid != VID_HORI or n.to_lower().contains("hori") else "HORI (" + n + ")"
func usar(d: int) -> void:
	if not d in aparatos(): return
	var k := _id(d)
	if not cfg.todos.has(k): cfg.todos[k] = _de_serie()
	for otro: String in cfg.todos.keys(): if otro != k: cfg.todos.erase(otro)
	_pref = d; cfg.usar = true; _buscar(); mundo.guardar()
func alternar() -> void:
	if disp < 0: coche.volante_externo = false; coche.avisar("Ese volante no está conectado"); return
	cfg.usar = not coche.volante_externo; _buscar(); mundo.guardar()

func estado() -> String:
	if not disp in aparatos(): disp = -1
	if disp >= 0 and configurado(): return ("En uso: " if coche.volante_externo else "Sin usar: ") + nombre(disp)
	if aparatos().is_empty(): return "Windows no le enseña ningún volante al juego."
	return "Elige cuál es tu volante:"
## lo que se está moviendo ahora mismo en un aparato
func movimiento(d: int) -> String:
	var s := PackedStringArray()
	for e in 10:
		var v := eje(d, e); var r := _descanso(d, e)
		if absf(v - r) > 0.06: s.append("eje %d: %d%%" % [e, roundi(v * 100.0)])
	for b in 24: if boton(d, b): s.append("botón %d" % b)
	return "sin movimiento" if s.is_empty() else "   ".join(s)
func codigo(d: int) -> String: var i := info(d); return "%04X:%04X" % [i.vid, i.pid]
## dónde descansa un eje: los pedales pueden ir de 0 a 1 o de -1 a 1
func _descanso(d: int, e: int) -> float:
	var k := Vector2i(d, e)
	return -1.0 if e != 0 and vis.has(k) and vis[k][0] < -0.9 else 0.0

# ------------------------------------------------------------------ configurar a mano
func texto_paso() -> String:
	return ["Suelta los pedales y centra el volante", "Gira el volante a la IZQUIERDA hasta el tope", "Gira el volante a la DERECHA hasta el tope", "Pisa el ACELERADOR a fondo", "Pisa el FRENO a fondo"][paso]
func texto_detalle() -> String:
	return "Sin tocar nada más, pulsa Siguiente." if paso == 0 else "Hazlo una vez y pulsa Siguiente. La barra debe llenarse."
func nivel() -> float: return clampf(_max, 0.0, 1.0)
var _nuevo: Dictionary = {}
func empezar() -> void:
	if aparatos().is_empty(): coche.avisar("Conecta el volante por USB primero"); return
	paso = 0; _max = 0.0; _nuevo = {}; coche.volante_externo = false; coche.f.gas = 0.0; coche.f.freno = 0.0
func cancelar() -> void: paso = -1; _buscar()
func _reini() -> void: _max = 0.0; _eje = -1; _bot = -1

func siguiente() -> void:
	if paso == 0:
		reposo.clear()
		for d: int in aparatos():
			for e in 10: if vis.has(Vector2i(d, e)): reposo[Vector2i(d, e)] = eje(d, e)
		_reini(); paso = 1; return
	if _max < 0.12: coche.avisar("No he notado movimiento, prueba otra vez"); return
	_nuevo[PASOS[paso]] = {"e": _eje, "r": 0.0 if _bot >= 0 else _rep(_dev, _eje), "x": _val, "b": _bot}
	paso += 1; _reini()
	if paso >= PASOS.size():
		paso = -1; cfg.todos = {_id(_dev): _nuevo}; _pref = _dev; cfg.usar = true; _buscar(); coche.avisar("Volante configurado"); mundo.guardar()

func _rep(d: int, e: int) -> float:
	# un eje que no se había movido no da su valor real hasta el primer aviso
	var k := Vector2i(d, e)
	if reposo.has(k): return reposo[k]
	if not vis.has(k) or (vis[k][0] > 0.05 and vis[k][1] >= 0.0): return 0.0     # gatillo de 0 a 1 pisado de golpe
	if paso <= 2 and absf(vis[k][0]) > 0.3: return 0.0     # la dirección descansa en el centro
	return vis[k][0]

func _aprende() -> void:
	for d: int in aparatos():
		if paso > 1 and d != _dev: continue
		for e in 10:
			var v := eje(d, e); var dl := v - _rep(d, e)
			if paso == 2 and (e != _nuevo.izq.e or dl * (_nuevo.izq.x - _nuevo.izq.r) > 0.0): continue
			if paso >= 3 and e == _nuevo.izq.e and _nuevo.izq.b < 0: continue
			if paso == 4 and e == _nuevo.gas.e and _nuevo.gas.b < 0 and dl * (_nuevo.gas.x - _nuevo.gas.r) > 0.0: continue
			if absf(dl) > _max: _max = absf(dl); _eje = e; _val = v; _dev = d; _bot = -1
		if paso >= 3 and _max < 0.12:
			for b in 24:
				if boton(d, b) and not (paso == 4 and _nuevo.gas.b == b): _max = 1.0; _bot = b; _eje = 0; _val = 1.0; _dev = d

# ------------------------------------------------------------------ uso
func _lee(k: String) -> float:
	var c: Dictionary = act[k]
	if c.b >= 0: return 1.0 if boton(disp, c.b) else 0.0
	var r: float = _descanso(disp, c.e) if act.has("auto") else c.r
	var d: float = c.x - r
	return clampf((eje(disp, c.e) - r) / d, 0.0, 1.0) if absf(d) > 0.01 else 0.0

func _process(dt: float) -> void:
	_t_busca += dt
	if _t_busca > 1.0:
		_t_busca = 0.0
		if aparatos() != _conocidos: _buscar()
	if paso > 0: _aprende()
	if coche.volante_externo and disp >= 0 and configurado():
		var s := _lee("izq") - _lee("der")
		var a := clampf((absf(s) - 0.012) / 0.978, 0.0, 1.0)
		# suave cerca del centro y completo al llegar al tope
		var c: float = [0.60, 0.38, 0.10][coche.tacto]
		a = a * (1.0 - c) + a * a * a * c
		coche.f.direccion = lerpf(coche.f.direccion, signf(s) * a, 1.0 - exp(-dt / 0.035))
		coche.g_volante = coche.f.direccion * coche.tope
		coche.f.gas = _ped(_lee("gas")); coche.f.freno = _ped(_lee("freno"))
	_t_reg += dt
	if _t_reg > 3.0: _t_reg = 0.0; _apunta(false)

func _ped(x: float) -> float: return clampf((x - 0.03) / 0.94, 0.0, 1.0)

## deja escrito qué aparatos ha visto y qué ejes se han movido, para poder arreglarlo si falla
func _apunta(_ya: bool) -> void:
	if mundo.pruebas: return
	var s := "Aparatos: %d\n" % aparatos().size()
	for d: int in aparatos():
		var i := info(d); s += "[%d] %s  %s  guid %s  volante=%s  en_uso=%s\n" % [d, i.nombre, codigo(d), i.guid, es_volante(d), d == disp and coche.volante_externo]
		if not falsos.has(d): s += "    nombre %s  info %s\n" % [Input.get_joy_name(d), Input.get_joy_info(d)]
		for e in 10: if vis.has(Vector2i(d, e)): var q: Array = vis[Vector2i(d, e)]; s += "    eje %d: primero %.2f  mín %.2f  máx %.2f\n" % [e, q[0], q[1], q[2]]
	if s == _reg: return
	_reg = s; var f := FileAccess.open(REGISTRO, FileAccess.WRITE)
	if f: f.store_string("Aparcar VR %s  %s\n%s" % [ProjectSettings.get_setting("application/config/version"), Time.get_datetime_string_from_system(), s])
