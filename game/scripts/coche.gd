class_name Coche
extends Node3D
## Coche conducible: carga cualquiera de los modelos y les da vida a sus piezas, luces, sonidos, espejos y pantalla.

const AUTOS := ["kamiq", "swift", "cla", "mustang", "kona", "camion"]
var OJO := Vector3(-0.337, 1.27, 0.12)
var auto := ""; var ficha: Dictionary = {}; var modelo: Node3D; var extra: Array = []
const TOPES := [540.0, 430.0, 320.0]      # grados a cada lado: precisa, normal, rápida
var ARO := 0.176                        # radio del aro del volante

var tope := deg_to_rad(430.0)
var tacto := 1                            # 0 precisa, 1 normal, 2 rápida
var vuelve := true                        # el volante vuelve solo al centro

var f := Fisica.new()
var m: Dictionary = {}                   # nombre -> nodo
var base: Dictionary = {}                # nombre -> transform inicial
var g_volante := 0.0                     # ángulo del volante (rad, + = izquierda)
var sujeto := false                      # lo sujeta un dedo en la pantalla del teléfono
var inclinar := false                    # se gira inclinando el teléfono
var volante_externo := false             # lo mueve un volante USB
var grados_usb := 270.0
var agarres: Dictionary = {}             # id -> Array de manos
var llave := 0.0                         # 0 apagado, 1 contacto, 2 arranque
var luces := 0                           # 0 no, 1 posición, 2 cruce
var largas := false
var interm := 0                          # -1 izq, 1 der
var emerg := false
var limpia := 0
var t_limpia := 0.0
var ventana := [0.0, 0.0]; var vent_dir := [0, 0]
var clima := [0.3, 0.0, 0.5]
var claxon := false
var pal := Vector2.ZERO                  # posición del pomo: x lateral, y adelante (m)
var _t_int := 0.0; var _int_on := false; var _giro_int := false
var _rueda := 0.0
var snd: Dictionary = {}
var mat_pintura: ShaderMaterial; var mat_trasera: ShaderMaterial; var mat_faro: StandardMaterial3D; var mat_piloto: StandardMaterial3D; var mat_amb: Array = []
var focos: Array = []; var luz_marcha_atras: OmniLight3D; var foco_freno: OmniLight3D
var espejos: Espejos
var cuadro: Control; var pantalla: Control
var vp_cuadro: SubViewport; var vp_pantalla: SubViewport
var sensores := {"tras": [9.0, 9.0, 9.0], "del": [9.0, 9.0, 9.0]}
var _t_bip := 0.0; var _t_sens := 0.0
var aviso := ""; var t_aviso := 0.0
var aparcado := false
var de_noche := false
var sombra: MeshInstance3D
var golpes := 0
var capa := -1
var _vel_vol := 0.0
var plafon: OmniLight3D
var ayuda_sensores := true
var ver_camara := true
var al_tocar: Callable = func(_c): pass
var haptica: Callable = func(_mano, _fuerza, _dur): pass
var _trinq := 0; var _rasca := 0.0; var _pal_antes := 0
var mat_piel: Array = []; var mat_luna: Array = []; var _t_seco := 9.0

func _ready() -> void:
	espejos = Espejos.new(); espejos.coche = self
	_pantallas(); _luces()
	montar("kamiq"); add_child(espejos)
	_sonidos(); _motor_propio()
	f.calado.connect(func(): suena("calado"); avisar("¡Se ha calado! Gira la llave otra vez"); _vibra_todas(0.8, 0.3))
	f.arrancado.connect(func(): avisar("Motor en marcha"))
	f.golpe.connect(_al_golpear); f.toca_a.connect(func(q): al_tocar.call(q))
	f.roce_bordillo.connect(func(v): suena("bordillo", clampf(-14.0 + v * 12.0, -14.0, 0.0)); _vibra_todas(0.5, 0.12))

static func ver_ficha(n: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://assets/auto_%s.json" % n))
static func _v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

## cambia de coche: modelo, medidas, motor, luces, espejos y pantallas
func montar(n: String) -> void:
	if n == auto or not n in AUTOS: return
	auto = n; ficha = ver_ficha(n)
	for h: Array in agarres.values(): h.clear()
	if modelo: remove_child(modelo); modelo.queue_free()
	for x: Node in extra: x.queue_free()
	extra.clear(); mat_amb.clear(); mat_luna.clear(); m = {}; base = {}
	modelo = (load("res://assets/auto_%s.glb" % n) as PackedScene).instantiate(); add_child(modelo)
	for q in modelo.find_children("*", "MeshInstance3D", true, false):
		m[String(q.name)] = q; base[String(q.name)] = q.transform
	if sombra: sombra.scale = Vector3(float(ficha.ancho) / 0.9, 1, (float(ficha.largo_del) + float(ficha.largo_tras)) / 4.41)
	OJO = _v3(ficha.ojo); ARO = ficha.aro; f.ficha(ficha)
	_motor_propio(); reparar()
	_materiales(); _colocar_luces(); _poner_pantallas(); _emblemas(); _plumas()
	espejos.enganchar(); pantalla.asiento = Vector3.ZERO
	capa = -1; f.marcha = 0; pal = Vector2.ZERO; g_volante = 0.0; ventana = [0.0, 0.0]; vent_dir = [0, 0]
	# sombra: una silueta sencilla en vez de los 170.000 triángulos del coche
	for q: MeshInstance3D in m.values(): q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in ["Chapa", "RuedaDI", "RuedaDD", "RuedaTI", "RuedaTD"]: m[q].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func agarre_de(id: String) -> Vector3:
	var a: Dictionary = ficha.agarres
	return _v3(a[id]) if a.has(id) else {"PalancaIzq": Vector3(-0.143, 0.026, 0.030), "PalancaDer": Vector3(0.143, 0.026, 0.030), "FrenoMano": Vector3(0, 0.085, -0.22)}.get(id, Vector3.ZERO)

func avisar(t: String, dur := 4.0) -> void:
	aviso = t; t_aviso = dur

func _vibra_todas(a: float, d: float) -> void:
	haptica.call(0, a, d); haptica.call(1, a, d)

func _al_golpear(v: float) -> void:
	if v > 0.15:
		golpes += 1; _abollar(v)
		suena("golpe", clampf(-16.0 + v * 9.0, -16.0, 3.0)); avisar("Has tocado algo")
	_vibra_todas(clampf(v, 0.2, 1.0), 0.18)

# ------------------------------------------------------------------ montaje
func _std(col: Color, r := 0.5, me := 0.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new(); s.albedo_color = col; s.roughness = r; s.metallic = me; return s

func _interior(tex: Texture2D, col: Color, rug: float, tela := 0.0, gan := 1.0) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = Equipo.sh("interior")
	s.set_shader_parameter("con_tex", 1.0 if tex else 0.0); s.set_shader_parameter("tex", tex); s.set_shader_parameter("color", col); s.set_shader_parameter("rug", rug)
	s.set_shader_parameter("es_tela", tela); s.set_shader_parameter("ganancia", gan); s.set_shader_parameter("grano_n", load("res://tex/grano_n.png")); s.set_shader_parameter("tela_n", load("res://tex/tela_n.png"))
	return s

func _vidrio(col: Color) -> StandardMaterial3D:
	var s := _std(col, 0.02); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.metallic_specular = 0.5; s.cull_mode = BaseMaterial3D.CULL_BACK; return s

func _materiales() -> void:
	mat_pintura = ShaderMaterial.new(); mat_pintura.shader = Equipo.sh("pintura"); _pasar_danos()
	mat_trasera = ShaderMaterial.new(); mat_trasera.shader = Equipo.sh("pilotos")
	mat_piloto = _std(Color(0.55, 0.02, 0.015), 0.18); mat_piloto.emission_enabled = true; mat_piloto.emission = Color(1, 0.03, 0.02); mat_piloto.emission_energy_multiplier = 0.0
	mat_faro = _std(Color(0.75, 0.76, 0.78), 0.12, 0.9); mat_faro.emission_enabled = true; mat_faro.emission = Color(1, 0.97, 0.9); mat_faro.emission_energy_multiplier = 0.0
	var hechos := {}
	for n: String in m:
		var mi: MeshInstance3D = m[n]
		for i in mi.mesh.get_surface_count():
			var o: Material = mi.mesh.surface_get_material(i)
			var nm := (o.resource_name if o else "").trim_prefix("2019_Hyundai_Encino_Kona_EV_")
			if not hechos.has(nm):
				var tx: Texture2D = (o as BaseMaterial3D).albedo_texture if o is BaseMaterial3D else null
				var r: Material
				match nm:
					"VelvetRedMetallic": r = mat_pintura
					"Misc1": mat_trasera.set_shader_parameter("tex", tx); r = mat_trasera
					"HeadLights1", "Chrome2", "lambert2": r = mat_faro
					"HeadLights2": r = _std(Color(0.02, 0.02, 0.022), 0.25)
					"Windows": r = _luna()
					"HeadLights_Glass", "HeadLightsGlass": r = _vidrio(Color(0.35, 0.37, 0.4, 0.14))
					"Tailights_Glass": r = _vidrio(Color(0.12, 0.004, 0.003, 0.32))
					"Interior", "Doors": r = _interior(tx, Color.WHITE, 0.60, 0.0, 1.25 if auto != "kona" else 0.62); (r as ShaderMaterial).set_shader_parameter("umbral", 0.16 if auto != "kona" else 9.0)
					"Seats": r = _interior(tx, Color.WHITE, 0.9, 1.0, 1.35 if auto != "kona" else 0.55)
					"plastico": r = _interior(null, Color(0.17, 0.17, 0.175), 0.5)
					"plasticogris": r = _interior(null, Color(0.30, 0.30, 0.31), 0.42)
					"cuero": r = _interior(null, Color(0.155, 0.155, 0.16), 0.55)
					"goma": r = _std(Color(0.10, 0.10, 0.10), 0.9)
					"negrobrillo", "BlackTrims2", "BlackRoof", "Rims2": r = _std(Color(0.045, 0.045, 0.05), 0.10 if nm != "Rims2" else 0.28)
					"BlackTrims", "WindowsTrims": r = _std(Color(0.13, 0.13, 0.135), 0.62)
					"Chrome", "cromo", "Rims1": r = _std(Color(0.80, 0.81, 0.82), 0.16 if nm != "Rims1" else 0.24, 1.0)
					"Tires": r = _std(Color.WHITE, 0.88); (r as StandardMaterial3D).albedo_texture = tx
					"Brakes": r = _std(Color(1.6, 1.6, 1.6), 0.35, 0.7); (r as StandardMaterial3D).albedo_texture = tx
					"c_pintura": r = mat_pintura
					"c_piloto": r = mat_piloto
					"c_faro": r = mat_faro
					"c_cristal": r = _luna()
					"c_vfaro": r = _vidrio(Color(0.35, 0.37, 0.4, 0.14))
					"c_vpiloto": r = _vidrio(Color(0.22, 0.004, 0.003, 0.42))
					"c_brillo": r = _std(Color(0.045, 0.045, 0.05), 0.10)
					"c_negro": r = _std(Color(0.13, 0.13, 0.135), 0.62)
					"c_cromo": r = _std(Color(0.80, 0.81, 0.82), 0.16, 1.0)
					"c_llanta": r = _std(Color(0.78, 0.79, 0.80), 0.24, 1.0)
					"c_llanta2": r = _std(Color(0.16, 0.16, 0.17), 0.30, 0.6)
					"c_goma": r = _std(Color(0.115, 0.115, 0.118), 0.88)
					"c_disco": r = _std(Color(0.62, 0.62, 0.63), 0.35, 0.8)
					"c_pinza": r = _std(Color(0.62, 0.03, 0.02), 0.3)
					"c_ambar": r = _std(Color(0.95, 0.5, 0.08), 0.2)
					"c_placa": r = _std(Color(0.9, 0.9, 0.88), 0.45)
					"i_oscuro": r = _interior(null, Color(0.205, 0.205, 0.212), 0.58)
					"i_medio": r = _interior(null, Color(0.33, 0.33, 0.345), 0.85, 0.7)
					"i_asiento": r = _interior(null, Color(0.225, 0.225, 0.24), 0.9, 1.0)
					"i_techo": r = _interior(null, Color(0.70, 0.69, 0.665), 0.95, 1.0)
					"i_alfombra": r = _interior(null, Color(0.15, 0.15, 0.155), 1.0, 1.0)
					"i_cuero": r = _interior(null, Color(0.18, 0.18, 0.185), 0.5)
					"i_cromo": r = _std(Color(0.72, 0.73, 0.75), 0.28, 0.9)
					"i_brillo": r = _std(Color(0.05, 0.05, 0.055), 0.12)
					"icono": r = _std(Color(0.88, 0.88, 0.88), 0.5); (r as StandardMaterial3D).emission_enabled = true; (r as StandardMaterial3D).emission = Color(0.8, 0.85, 0.9); (r as StandardMaterial3D).emission_energy_multiplier = 0.18
					"rojo", "RedLogo": r = _std(Color(0.8, 0.05, 0.04), 0.4); (r as StandardMaterial3D).emission_enabled = true; (r as StandardMaterial3D).emission = Color(0.7, 0.02, 0.01); (r as StandardMaterial3D).emission_energy_multiplier = 0.25
					_: r = o
				if r is StandardMaterial3D and r != o and not nm in ["Tires", "Brakes"]: (r as StandardMaterial3D).ao_enabled = false; (r as StandardMaterial3D).vertex_color_use_as_albedo = nm != "Windows"
				if r is StandardMaterial3D and r != o and (r as StandardMaterial3D).transparency == 0: (r as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
				hechos[nm] = r
			mi.set_surface_override_material(i, hechos[nm])

func _luna() -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = Equipo.sh("luna"); mat_luna.append(s); return s

## Limpiaparabrisas: los de serie o, si el modelo no trae, dos brazos hechos aquí. El cristal sabe por dónde barren.
func _plumas() -> void:
	var i := 0
	for d: Dictionary in ficha.get("plumas", []):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var l: float = d.l
		for q in [[Vector3(l * 0.33, 0.012, 0), Vector3(l * 0.70, 0.010, 0.014)], [Vector3(l * 0.62, 0.002, 0.004), Vector3(l * 0.76, 0.012, 0.008)], [Vector3(0, 0.008, 0), Vector3(0.036, 0.022, 0.036)]]:
			var b := BoxMesh.new(); b.size = q[1]; st.append_from(b, 0, Transform3D(Basis(), q[0]))
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _std(Color(0.035, 0.035, 0.038), 0.55); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x := _v3(d.x).normalized(); var n := _v3(d.n).normalized(); mi.transform = Transform3D(Basis(x, n, x.cross(n)).orthonormalized(), _v3(d.p)); mi.name = ["PlumaIzq", "PlumaDer"][i]
		add_child(mi); extra.append(mi); m[String(mi.name)] = mi; base[String(mi.name)] = mi.transform; i += 1
	var P := []; var X := []; var Z := []; var L := PackedFloat32Array()
	for k in ["PlumaIzq", "PlumaDer"]:
		if not m.has(k): P.append(Vector3.ZERO); X.append(Vector3.RIGHT); Z.append(Vector3.UP); L.append(0.0); continue
		var ab: AABB = m[k].mesh.get_aabb(); var pu := Vector3(ab.position.x if absf(ab.position.x) > ab.end.x else ab.end.x, 0, 0); var b: Transform3D = base[k]
		var x := (b.basis * pu).normalized(); var n := (b.basis * Vector3.UP).normalized(); P.append(b.origin); X.append(x); Z.append(x.cross(n)); L.append(pu.length() * 1.01)
	for s in mat_luna: s.set_shader_parameter("pluma_p", P); s.set_shader_parameter("pluma_x", X); s.set_shader_parameter("pluma_z", Z); s.set_shader_parameter("pluma_l", L)

func poner_gotas(g: float) -> void:
	for s: ShaderMaterial in mat_luna:
		s.set_shader_parameter("gotas", g)
		if g > 0.0: s.set_shader_parameter("fase", t_limpia); s.set_shader_parameter("periodo", 1.5 if limpia < 2 else 0.95); s.set_shader_parameter("resto", _t_seco); s.set_shader_parameter("barriendo", 1.0 if _t_seco < 3.0 else 0.0)

func pintar(c: Color) -> void:
	mat_pintura.set_shader_parameter("color", c.linear_to_srgb())

func _luces() -> void:
	for s in [-1, 1]:
		var l := SpotLight3D.new(); l.position = Vector3(0.68 * s, 0.86, -2.12); l.rotation = Vector3(-0.075, 0, 0)
		l.spot_range = 28.0; l.spot_angle = 38.0; l.spot_attenuation = 0.9; l.light_energy = 0.0; l.light_color = Color(1, 0.95, 0.86); l.shadow_enabled = false; l.visible = false
		l.light_cull_mask = 7; add_child(l); focos.append(l)
	luz_marcha_atras = OmniLight3D.new(); luz_marcha_atras.position = Vector3(0, 0.75, 2.5); luz_marcha_atras.omni_range = 5.0; luz_marcha_atras.light_energy = 0.7; luz_marcha_atras.visible = false; luz_marcha_atras.light_cull_mask = 7; add_child(luz_marcha_atras)
	foco_freno = OmniLight3D.new(); foco_freno.position = Vector3(0, 0.9, 2.45); foco_freno.omni_range = 4.0; foco_freno.light_energy = 0.8; foco_freno.light_color = Color(1, 0.05, 0.02); foco_freno.visible = false; foco_freno.light_cull_mask = 7; add_child(foco_freno)
	plafon = OmniLight3D.new(); plafon.position = Vector3(0, 1.42, 0.05); plafon.omni_range = 1.9; plafon.light_energy = 0.0; plafon.light_color = Color(1, 0.93, 0.82); plafon.light_specular = 0.15; plafon.visible = false; plafon.light_cull_mask = 48; add_child(plafon)

func _colocar_luces() -> void:
	for i in 2: focos[i].position = _v3(ficha.faros[i]) + Vector3(0, 0, -0.12)
	luz_marcha_atras.position = Vector3(0, 0.75, f.LARGO_TRAS + 0.3); foco_freno.position = Vector3(0, 0.9, f.LARGO_TRAS + 0.25)
	plafon.position = Vector3(0, OJO.y + 0.15, OJO.z - 0.07)
	for i in [0, 2, 1, 3]:     # izq. delante, izq. detrás, der. delante, der. detrás
		var q := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.035; sm.height = 0.07; sm.radial_segments = 12; sm.rings = 6; q.mesh = sm
		var mt := _std(Color(0.8, 0.35, 0.02), 0.3); mt.emission_enabled = true; mt.emission = Color(1, 0.45, 0.02); mt.emission_energy_multiplier = 0.0
		q.material_override = mt; q.position = _v3(ficha.inter[i]); q.visible = false; add_child(q); mat_amb.append([mt, q]); extra.append(q)

## Emblema propio (un aro con una flecha) en el morro, el portón, el volante y los bujes: los coches son inventados.
func _emblema(padre: Node3D, xf: Transform3D, r: float, flecha := true) -> void:
	var n := Node3D.new(); padre.add_child(n); n.transform = xf; extra.append(n)
	var cr := _std(Color(0.80, 0.81, 0.83), 0.18, 1.0); var ng := _std(Color(0.02, 0.022, 0.026), 0.12)
	var pon := func(me: Mesh, t: Transform3D, mt: Material): var q := MeshInstance3D.new(); q.mesh = me; q.transform = t; q.material_override = mt; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = 25.0; n.add_child(q)
	for d in [[r, 0.006, cr], [r * 0.84, 0.0075, ng]]:
		var c := CylinderMesh.new(); c.top_radius = d[0]; c.bottom_radius = d[0]; c.height = d[1]; c.radial_segments = 28; c.rings = 1; pon.call(c, Transform3D(Basis(), Vector3(0, d[1] * 0.5, 0)), d[2])
	if flecha:
		var b := BoxMesh.new(); b.size = Vector3(r * 0.22, 0.010, r * 1.05)
		for l in [-1.0, 1.0]: pon.call(b, Transform3D(Basis(Vector3.UP, l * 0.52), Vector3(l * r * 0.27, 0.005, r * 0.04)), cr)

func _emblemas() -> void:
	var e: Dictionary = ficha.get("emblema", {})
	if e.is_empty(): return
	# el eje Y del emblema mira hacia fuera y su -Z hacia arriba
	if not e.morro.is_empty(): _emblema(self, Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), _v3(e.morro)), 0.052)
	if not e.cola.is_empty(): _emblema(self, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), _v3(e.cola)), 0.045)
	if e.volante > 0.0: _emblema(m["Volante"], Transform3D(Basis(), Vector3(0, float(e.get("volante_y", 0.03)), 0)), e.volante)
	if e.buje == 0.0: return
	for q in ["RuedaDI", "RuedaDD", "RuedaTI", "RuedaTD"]:
		var s := -1.0 if q.ends_with("I") else 1.0; var x: float = absf(e.buje) - absf(m[q].position.x)
		_emblema(m[q], Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), Vector3(s * (x - 0.004), 0, 0)), 0.032, false)

func _pantallas() -> void:
	vp_cuadro = SubViewport.new(); vp_cuadro.size = Vector2i(768, 311); vp_cuadro.disable_3d = true; vp_cuadro.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(vp_cuadro)
	cuadro = load("res://scripts/cuadro.gd").new(); cuadro.coche = self; cuadro.size = Vector2(768, 311); vp_cuadro.add_child(cuadro)
	vp_pantalla = SubViewport.new(); vp_pantalla.size = Vector2i(1160, 690); vp_pantalla.disable_3d = true; vp_pantalla.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(vp_pantalla)
	pantalla = load("res://scripts/pantalla.gd").new(); pantalla.coche = self; pantalla.size = Vector2(1160, 690); vp_pantalla.add_child(pantalla)

func _poner_pantallas() -> void:
	for d in [["CuadroPant", "Cuadro", vp_cuadro], ["Pantalla", "Pantalla", vp_pantalla]]:
		var mi: MeshInstance3D = m[d[0]]
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i).resource_name == d[1]:
				var s := ShaderMaterial.new(); s.shader = Equipo.sh("pantalla"); s.set_shader_parameter("imagen", d[2].get_texture()); mi.set_surface_override_material(i, s)

func _sonidos() -> void:
	var bucles := ["rodar", "ventilador", "claxon", "elevalunas", "arranque", "chirrido"]
	for n in ["arranque", "calado", "tic", "tac", "boton", "trinquete", "marcha", "rascada", "golpe", "bordillo", "pitido", "pitido_del", "bien", "rodar", "ventilador", "claxon", "elevalunas", "limpia", "chirrido"]:
		if n == "arranque": n = "arranque_gas"
		var w: AudioStreamWAV = Motores.bucle(n) if n in bucles or n == "arranque_gas" else load("res://sonidos/%s.wav" % n)
		if n == "arranque_gas": n = "arranque"
		var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = -80.0 if n in bucles else 0.0; add_child(p); snd[n] = p
		if n in ["rodar", "ventilador"]: p.play()

func suena(n: String, db := 0.0, tono := 1.0) -> void:
	var p: AudioStreamPlayer = snd[n]; p.volume_db = db; p.pitch_scale = tono; p.play()

## cada coche lleva su propio motor: varias grabaciones reales a distintas revoluciones que se van cambiando
var _capas := {"c": [], "s": []}; var _carga := 0.0; var _paso_bajo: AudioEffectLowPassFilter
func _motor_propio() -> void:
	if AudioServer.get_bus_index("Motor") < 0:
		AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, "Motor"); AudioServer.set_bus_send(i, "Master"); AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	_paso_bajo = AudioServer.get_bus_effect(AudioServer.get_bus_index("Motor"), 0)
	for q: String in _capas:
		for p: AudioStreamPlayer in _capas[q]: p.queue_free()
		_capas[q] = []
		for l in Motores.TABLA[auto][q]:
			var p := AudioStreamPlayer.new(); p.stream = Motores.bucle(l[1]); p.bus = "Motor"; p.volume_db = -80.0; add_child(p); _capas[q].append(p)
	if snd.has("arranque"): (snd["arranque"] as AudioStreamPlayer).stream = Motores.bucle(Motores.ARRANQUE.get(auto, "arranque_gas"))

func _suena_motor(dt: float, r: float, viva: bool, carga: float) -> void:
	_carga = lerpf(_carga, carga, 1.0 - exp(-dt * 12.0)); var T: Dictionary = Motores.TABLA[auto]; var g := {"c": Motores.pesos(T.c, r), "s": Motores.pesos(T.s, r)}
	var ks := 0.0                          # cuánto se oye la grabación "reteniendo"
	if not T.s.is_empty(): ks = (1.0 - smoothstep(0.08, 0.40, _carga)) * smoothstep(0.62, 0.85, r / float(T.s[0][0]))
	var vol: float = lerpf(-13.0, -3.5, _carga) + clampf((r - 900.0) / 4500.0, 0.0, 1.0) * 4.0 + ventana[0] * 2.0
	for q: String in _capas:
		var kq: float = sin(ks * PI / 2.0) if q == "s" else cos(ks * PI / 2.0)
		for i in _capas[q].size():
			var p: AudioStreamPlayer = _capas[q][i]; var v: float = g[q][i] * kq if viva else 0.0
			if v < 0.004:
				if p.playing: p.stop()
				continue
			p.volume_db = vol + linear_to_db(v); p.pitch_scale = clampf(r / float(T[q][i][0]), 0.15, 3.0)
			if not p.playing: p.play(randf() * p.stream.get_length() * 0.9)
	# dentro del coche los agudos llegan apagados: se abren al acelerar y con la ventanilla bajada
	_paso_bajo.cutoff_hz = lerpf(1300.0, 4200.0, _carga) * (1.0 + 0.9 * maxf(ventana[0], ventana[1])) + r * 0.15

# ------------------------------------------------------------------ golpes en la chapa
var danos: Array = []                    # Vector4: sitio en el coche y fuerza (0..1)
func _abollar(fuerza: float) -> void:
	var k := f.caja_coche(f.pos, f.yaw); var q: Dictionary = f.ult_choque; var mejor := -1e9; var p := Vector2.ZERO
	if q.is_empty(): return
	var u := Vector2.from_angle(q.a); var w := Vector2(-u.y, u.x); var L := f.LARGO_DEL; var T := f.LARGO_TRAS; var A := f.ANCHO
	for i in 28:                         # punto del contorno que más se mete en el obstáculo
		var t := i / 28.0 * 4.0; var s := fmod(t, 1.0); var c: Vector2
		match int(t):
			0: c = Vector2(lerpf(-A, A, s), L)
			1: c = Vector2(A, lerpf(L, -T, s))
			2: c = Vector2(lerpf(A, -A, s), -T)
			_: c = Vector2(-A, lerpf(-T, L, s))
		var d: Vector2 = f.mundo(c) - q.c; var pr := minf(q.h.x - absf(d.dot(u)), q.h.y - absf(d.dot(w)))
		if pr > mejor: mejor = pr; p = c
	var v := clampf((fuerza - 0.35) * 0.22, 0.0, 1.0)
	if v <= 0.0: return
	var n := Vector4(p.x, randf_range(0.42, 0.72), -p.y, v)
	for i in danos.size():
		var o: Vector4 = danos[i]
		if Vector2(o.x - n.x, o.z - n.z).length() < 0.55: danos[i] = Vector4(o.x, o.y, o.z, minf(1.0, o.w + v * 0.6)); _pasar_danos(); return
	danos.append(n); if danos.size() > 8: danos.pop_front()
	_pasar_danos()

func _pasar_danos() -> void:
	if mat_pintura == null: return
	var L := danos.duplicate(); while L.size() < 8: L.append(Vector4.ZERO)
	mat_pintura.set_shader_parameter("danos", L); mat_pintura.set_shader_parameter("n_danos", danos.size())

func reparar() -> void: danos.clear(); _pasar_danos()

func _bucle(n: String, on: bool, db := 0.0) -> void:
	var p: AudioStreamPlayer = snd[n]
	if on and not p.playing: p.volume_db = db; p.play()
	elif not on and p.playing: p.stop()

func poner_capa(c: int) -> void:
	if c == capa: return
	capa = c
	for n in find_children("*", "VisualInstance3D", true, false):
		if n is Light3D: continue
		n.layers = (1 << 9) if String(n.name) in ['EspejoIntCristal', 'EspejoIzq', 'EspejoDer'] else c

# ------------------------------------------------------------------ interacción
## Zonas agarrables, en coordenadas locales del coche: devuelve [id, distancia]
func _pt(n: String, l := Vector3.ZERO) -> Vector3:
	return m[n].transform * l if m.has(n) else Vector3.INF

func eje_volante() -> Vector3:
	return (base["Volante"].basis * Vector3.UP).normalized()

func centro_volante() -> Vector3:
	return base["Volante"].origin

func punto_aro(p: Vector3) -> Vector3:
	var e := eje_volante(); var d := p - centro_volante(); d -= e * d.dot(e)
	if d.length() < 0.001: d = Vector3.UP
	return centro_volante() + d.normalized() * ARO + e * 0.004

func asideros() -> Dictionary:
	var a := _asideros()
	for k in a.keys(): if not m.has(k): a.erase(k)
	return a

func _asideros() -> Dictionary:
	var pomo = m["Palanca"].transform * Vector3(0, 0.150, 0)
	return {
		"Palanca": [pomo, 0.085], "FrenoMano": [m["FrenoMano"].transform * agarre_de("FrenoMano"), 0.085], "Llave": [_pt("Llave", Vector3(0, 0.045, 0)), 0.065],
		"PalancaIzq": [_pt("PalancaIzq", agarre_de("PalancaIzq")), 0.06], "PalancaDer": [_pt("PalancaDer", agarre_de("PalancaDer")), 0.06],
		"MandoLuces": [_pt("MandoLuces", Vector3(0, 0.015, 0)), 0.055], "Clima1": [_pt("Clima1", Vector3(0, 0.012, 0)), 0.04], "Clima2": [_pt("Clima2", Vector3(0, 0.012, 0)), 0.04], "Clima3": [_pt("Clima3", Vector3(0, 0.012, 0)), 0.04],
		"EspejoInt": [_pt("EspejoInt"), 0.13], "EspejoIzq": [_pt("EspejoIzq"), 0.13], "EspejoDer": [_pt("EspejoDer"), 0.13],
		"ParasolIzq": [_pt("ParasolIzq", Vector3(0, 0, 0.13)), 0.10], "ParasolDer": [_pt("ParasolDer", Vector3(0, 0, 0.13)), 0.10],
	}

func buscar(p: Vector3) -> String:
	var mejor := ""; var md := 1.0
	var a := asideros()
	for k: String in a:
		if agarres.has(k) and not agarres[k].is_empty(): continue
		var d: float = p.distance_to(a[k][0]) / a[k][1]
		if d < md: md = d; mejor = k
	if not volante_externo:
		var d := p.distance_to(punto_aro(p)) / 0.085
		if d < md and d < 1.0: mejor = "Volante"
	return mejor

func coger(id: String, mano: Dictionary) -> void:
	if not agarres.has(id): agarres[id] = []
	agarres[id].append(mano)
	mano.t0 = mano.xf; mano.val0 = _valor(id); mano.ang = _ang(mano.xf.origin); mano.obj0 = m[id].transform
	if id == "Palanca" and f.modo != Fisica.Modo.AUTOMATICO: pass
	suena("boton", -26.0)

func soltar(id: String, mano: Dictionary) -> void:
	agarres[id].erase(mano)
	if id == "Llave" and llave > 1.5: llave = 1.0; suena("boton", -10.0)

func cogido(id: String) -> bool:
	return agarres.has(id) and not agarres[id].is_empty()

func _ang(p: Vector3) -> float:
	var l = base["Volante"].affine_inverse() * p
	return atan2(-l.z, l.x)

func _giro(mano: Dictionary, eje: Vector3) -> float:
	## giro de la muñeca alrededor de un eje desde que se agarró
	var r: Basis = mano.xf.basis.orthonormalized() * mano.t0.basis.orthonormalized().inverse()
	var q := r.get_rotation_quaternion(); var v := Vector3(q.x, q.y, q.z)
	return wrapf(2.0 * atan2(v.dot(eje), q.w), -PI, PI)

func _valor(id: String) -> float:
	match id:
		"Llave": return llave
		"FrenoMano": return f.mano
		"MandoLuces": return float(luces)
		"Clima1": return clima[0]
		"Clima2": return clima[1]
		"Clima3": return clima[2]
	return 0.0

func _eje(n: String) -> Vector3:
	return (base[n].basis * Vector3.UP).normalized()

func _mover_manos(dt: float) -> void:
	_mover_volante(dt)
	if cogido("Palanca"): _mover_palanca(agarres["Palanca"][0], dt)
	else:
		if f.marcha == 0: pal = pal.move_toward(Vector2.ZERO, dt * 0.35)
	if cogido("FrenoMano"):
		var h: Dictionary = agarres["FrenoMano"][0]
		var sube: float = (h.xf.origin.y - h.t0.origin.y) / 0.085
		f.mano = clampf(h.val0 + sube, 0.0, 1.0)
		var t := int(f.mano * 8.0)
		if t != _trinq:
			if t > _trinq: suena("trinquete", -8.0, 1.0 + t * 0.03); haptica.call(h.lado, 0.35, 0.03)
			elif t == 0: suena("boton", -8.0, 0.7)
		_trinq = t
	if cogido("Llave"):
		var h: Dictionary = agarres["Llave"][0]
		var a := -_giro(h, _eje("Llave")) / deg_to_rad(32.0) + float(h.val0)
		var n := 0.0 if a < 0.6 else (1.0 if a < 1.6 else 2.0)
		if n != llave: llave = n; suena("boton", -8.0); haptica.call(h.lado, 0.4, 0.04)
	for d in [["MandoLuces", 0], ["Clima1", 1], ["Clima2", 2], ["Clima3", 3]]:
		if not cogido(d[0]): continue
		var h: Dictionary = agarres[d[0]][0]; var a := -_giro(h, _eje(d[0]))
		if d[1] == 0:
			var n := clampi(roundi(h.val0 + a / deg_to_rad(30.0)), 0, 2)
			if n != luces: luces = n; suena("boton", -10.0); haptica.call(h.lado, 0.3, 0.03)
		else:
			var i: int = d[1] - 1; var antes: float = clima[i]; clima[i] = clampf(h.val0 + a / deg_to_rad(200.0), 0.0, 1.0)
			if int(antes * 10) != int(clima[i] * 10): haptica.call(h.lado, 0.2, 0.02)
	if cogido("PalancaIzq"):
		var h: Dictionary = agarres["PalancaIzq"][0]; var d: Vector3 = h.xf.origin - h.t0.origin
		if absf(d.y) > 0.028:
			var q := 1 if d.y > 0 else -1
			if h.get("uso", 0) != q:
				interm = 0 if interm == -q else q
				h.uso = q; suena("boton", -8.0); haptica.call(h.lado, 0.4, 0.04); _giro_int = false
		elif absf(d.y) < 0.012: h.uso = 0
		if absf(d.z) > 0.035 and not h.get("tira", false): h.tira = true; largas = not largas; suena("boton", -8.0)
		elif absf(d.z) < 0.015: h.tira = false
	if cogido("PalancaDer"):
		var h: Dictionary = agarres["PalancaDer"][0]; var d: Vector3 = h.xf.origin - h.t0.origin
		if absf(d.y) > 0.028:
			var q := 1 if d.y > 0 else -1
			if h.get("uso", 0) != q: limpia = clampi(limpia + q, 0, 2); h.uso = q; suena("boton", -8.0); haptica.call(h.lado, 0.4, 0.04)
		elif absf(d.y) < 0.012: h.uso = 0
	for n in ["EspejoInt", "EspejoIzq", "EspejoDer"]:
		if cogido(n):
			var h: Dictionary = agarres[n][0]
			var r: Basis = h.xf.basis.orthonormalized() * h.t0.basis.orthonormalized().inverse()
			r = Basis(Quaternion.IDENTITY.slerp(r.get_rotation_quaternion(), 0.6))
			var b: Basis = r * h.obj0.basis
			var dn := (b * Vector3.UP).angle_to(base[n].basis * Vector3.UP)
			if dn < deg_to_rad(32.0): m[n].basis = b
	m["EspejoIntCristal"].transform = m["EspejoInt"].transform
	for n in ["ParasolIzq", "ParasolDer"]:
		if cogido(n):
			var h: Dictionary = agarres[n][0]; var l: Vector3 = h.xf.origin - base[n].origin
			var a := clampf(atan2(-l.y, l.z), -0.12, 1.9); m[n].basis = Basis(Vector3.RIGHT, a)

func _mover_volante(dt: float) -> void:
	## El volante copia el giro real de las manos, siempre 1:1.
	## Con dos manos manda la que más se mueve, así que apoyar la otra no lo frena.
	if volante_externo or sujeto: _vel_vol = 0.0; return
	if cogido("Volante"):
		var num := 0.0; var den := 0.0
		var k := 1.0 - exp(-dt / 0.028)               # filtra el temblor de los mandos
		for h: Dictionary in agarres["Volante"]:
			var l: Vector3 = base["Volante"].affine_inverse() * (h.xf.origin as Vector3)
			var p := Vector2(l.x, -l.z)
			if not h.has("pf"): h.pf = p; h.ang = p.angle()
			h.pf = (h.pf as Vector2).lerp(p, k)
			var a: float = (h.pf as Vector2).angle()
			var d := wrapf(a - h.ang, -PI, PI); h.ang = a
			# cerca del centro un milímetro son muchos grados: se le quita peso
			d *= clampf((h.pf as Vector2).length() / 0.11, 0.0, 1.0)
			d = clampf(d, -0.35, 0.35)
			num += d * absf(d); den += absf(d)
		var giro := num / den if den > 1e-6 else 0.0
		var antes := g_volante
		g_volante = clampf(g_volante + giro, -tope, tope)
		_vel_vol = 0.0
		if absf(g_volante) >= tope and absf(antes) < tope: _vibra_todas(0.6, 0.08)
		if antes != 0.0 and signf(antes) != signf(g_volante) and absf(giro) < 0.2:
			for h: Dictionary in agarres["Volante"]: haptica.call(h.lado, 0.22, 0.02)   # punto recto
	elif vuelve:
		# al soltarlo vuelve al centro poco a poco y sólo si el coche se mueve
		var obj := clampf(absf(f.v) * 0.75, 0.0, 2.8) * clampf(absf(g_volante) * 1.5, 0.0, 1.0)
		_vel_vol = move_toward(_vel_vol, obj, dt * 5.0)
		g_volante = move_toward(g_volante, 0.0, _vel_vol * dt)

func poner_tacto(t: int) -> void:
	tacto = t; var r := g_volante / tope; tope = deg_to_rad(TOPES[t]); g_volante = r * tope

func _mover_palanca(h: Dictionary, dt: float) -> void:
	var rel: Vector3 = h.xf.origin - h.t0.origin
	if not h.has("pal0"): h.pal0 = pal
	var q: Vector2 = h.pal0 + Vector2(rel.x, -rel.z)
	var antes := f.marcha
	if f.modo == Fisica.Modo.AUTOMATICO:
		pal.x = 0.0; pal.y = clampf(q.y, -0.045, 0.045)
		var n := 1 if pal.y < -0.02 else (-1 if pal.y > 0.02 else 0)
		if n != f.marcha:
			if n != 0 and absf(f.v) > 1.0 and signf(f.v) != float(n): pal.y = 0.0
			else: f.marcha = n; suena("marcha", -10.0); haptica.call(h.lado, 0.5, 0.05)
		return
	q.x = clampf(q.x, -0.036, 0.036); q.y = clampf(q.y, -0.045, 0.045)
	if absf(pal.y) < 0.012:
		pal.x = move_toward(pal.x, q.x, dt * 0.9)
		if absf(q.y) > 0.012 and absf(q.y) > 0.4 * absf(q.x - pal.x):
			pal.y = move_toward(pal.y, q.y, dt * 0.9)
	else:
		var carril := roundf(clampf(pal.x / 0.034, -1.0, 1.0)) * 0.034
		pal.x = move_toward(pal.x, carril, dt * 0.6)
		var obj := q.y
		var dst := _marcha_en(carril, signf(pal.y))
		if f.marcha == 0 and absf(q.y) > 0.020:
			var ok := true
			if dst == -1 and f.v > 0.9: ok = false
			if dst > 0 and f.v < -0.9: ok = false
			if f.modo == Fisica.Modo.MANUAL and f.encendido and f.embrague < 0.6: ok = false
			if not ok:
				obj = signf(q.y) * 0.019
				_rasca -= dt
				if _rasca <= 0.0: suena("rascada", -9.0); haptica.call(h.lado, 0.9, 0.25); _rasca = 0.55; avisar("Pisa el embrague para meter la marcha" if f.modo == Fisica.Modo.MANUAL and f.embrague < 0.6 else "Para el coche antes de cambiar de sentido", 2.5)
		pal.y = move_toward(pal.y, obj, dt * 0.9)
		if absf(pal.y) > 0.032: f.marcha = dst
		elif absf(pal.y) < 0.026: f.marcha = 0
	if absf(pal.y) <= 0.012: f.marcha = 0
	if f.marcha != antes:
		if f.marcha != 0: suena("marcha", -8.0); haptica.call(h.lado, 0.7, 0.06)
		else: suena("marcha", -18.0, 1.2); haptica.call(h.lado, 0.25, 0.03)

static func _marcha_en(x: float, s: float) -> int:
	if x < -0.017: return 1 if s > 0 else 2
	if x > 0.017: return 5 if s > 0 else -1
	return 3 if s > 0 else 4

func meter(n: int) -> void:
	## para teclado y para la pantalla
	f.marcha = n
	if f.modo == Fisica.Modo.AUTOMATICO: pal = Vector2(0, -0.04 * n)
	else: pal = {0: Vector2.ZERO, 1: Vector2(-0.034, 0.042), 2: Vector2(-0.034, -0.042), 3: Vector2(0, 0.042), 4: Vector2(0, -0.042), 5: Vector2(0.034, 0.042), -1: Vector2(0.034, -0.042)}[n]
	suena("marcha", -10.0)

## Botones que se pulsan con el dedo. p en local del coche. Devuelve id o "".
func boton_en(p: Vector3) -> String:
	for n in ["Emergencia", "BotonVentIzq", "BotonVentDer"]:
		var d: Vector3 = p - m[n].transform.origin
		if d.length() < 0.024: return n
	var e := eje_volante(); var c := p - centro_volante(); var al := c.dot(e); var rad := (c - e * al).length()
	if rad < 0.07 and al < 0.085 and al > -0.03: return "Claxon"
	return ""

func pulsar(id: String) -> void:
	match id:
		"Emergencia": emerg = not emerg; suena("boton", -6.0)
		"BotonVentIzq", "BotonVentDer":
			var i := 0 if id == "BotonVentIzq" else 1
			if llave < 1.0: avisar("Da el contacto para mover las ventanillas"); return
			vent_dir[i] = 0 if vent_dir[i] != 0 else (1 if ventana[i] < 0.5 else -1); suena("boton", -10.0)
		"Claxon": claxon = true

## toque en la pantalla: devuelve true si el dedo está tocándola
func tocar_pantalla(p: Vector3) -> Dictionary:
	var l: Vector3 = m["Pantalla"].transform.affine_inverse() * p
	var u := Vector2(l.x / float(ficha.pantalla[0]) + 0.5, l.z / float(ficha.pantalla[1]) + 0.5)
	return {"d": l.y, "uv": u, "dentro": u.x > 0.0 and u.x < 1.0 and u.y > 0.0 and u.y < 1.0}

# ------------------------------------------------------------------ cada fotograma
func _physics_process(dt: float) -> void:
	_mover_manos(dt)
	f.contacto = llave >= 1.0
	f.arrancando = llave >= 1.9
	f.cambiando = f.modo == Fisica.Modo.SIN_EMBRAGUE and cogido("Palanca") and f.marcha == 0
	if not volante_externo: f.direccion = g_volante / tope
	f.paso(dt)
	var fw := f.adelante()
	position = Vector3(f.pos.x, f.alto, f.pos.y)
	basis = Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.cabeceo) * Basis(Vector3.BACK, -f.balanceo * -1.0)
	_rueda = wrapf(_rueda - f.v / f.RUEDA * dt, -PI, PI)
	_sensores(dt)

func _sensores(dt: float) -> void:
	if not ayuda_sensores: _t_bip = 0.0; return
	_t_sens -= dt
	if _t_sens <= 0.0:
		_t_sens = 0.06
		var fw := f.adelante()
		for i in 3:
			var x: float = [-0.6, 0.0, 0.6][i]; var r := f.derecha() * (x * 0.35)
			var b := f.distancia(f.mundo(Vector2(x, -f.LARGO_TRAS)), (-fw + r).normalized(), 9.0)
			var c := f.distancia(f.mundo(Vector2(x, f.LARGO_DEL)), (fw + r).normalized(), 9.0)
			sensores.tras[i] = b; sensores.del[i] = c
	var dt_ := 9.0; var son := ""
	if f.marcha == -1 and llave >= 1.0: dt_ = minf(sensores.tras[0], minf(sensores.tras[1], sensores.tras[2])); son = "pitido"
	elif llave >= 1.0 and absf(f.v) < 3.0 and f.marcha > 0:
		dt_ = minf(sensores.del[0], minf(sensores.del[1], sensores.del[2])); son = "pitido_del"
		if dt_ > 0.8: dt_ = 9.0
	if ayuda_sensores and dt_ < 1.6 and not (f.v == 0.0 and f.mano > 0.5):
		_t_bip -= dt
		if _t_bip <= 0.0: suena(son, -14.0); _t_bip = 0.095 if dt_ < 0.28 else 0.10 + (dt_ - 0.28) * 0.45
	else: _t_bip = 0.0

func _process(dt: float) -> void:
	t_aviso -= dt
	# piezas
	var vis := g_volante if not volante_externo else f.direccion * deg_to_rad(grados_usb * 0.5)
	m["Volante"].transform = base["Volante"] * Transform3D(Basis(Vector3.UP, vis), Vector3.ZERO)
	m["Palanca"].transform = Transform3D(Basis(Vector3.BACK, -pal.x / 0.155) * Basis(Vector3.RIGHT, -pal.y / 0.155), base["Palanca"].origin)
	m["FrenoMano"].transform = Transform3D(Basis(Vector3.RIGHT, f.mano * deg_to_rad(21.0)), base["FrenoMano"].origin)
	m["Llave"].transform = base["Llave"] * Transform3D(Basis(Vector3.UP, -llave * deg_to_rad(32.0)), Vector3.ZERO)
	m["MandoLuces"].transform = base["MandoLuces"] * Transform3D(Basis(Vector3.UP, -luces * deg_to_rad(30.0)), Vector3.ZERO)
	for i in 3: if m.has("Clima%d" % (i + 1)): m["Clima%d" % (i + 1)].transform = base["Clima%d" % (i + 1)] * Transform3D(Basis(Vector3.UP, -(clima[i] - 0.5) * deg_to_rad(200.0)), Vector3.ZERO)
	m["PalancaIzq"].transform = Transform3D(Basis(Vector3.BACK, -interm * 0.12), base["PalancaIzq"].origin)
	m["PalancaDer"].transform = Transform3D(Basis(Vector3.BACK, limpia * 0.09), base["PalancaDer"].origin)
	for d in [["PedalGas", f.gas, 0.20], ["PedalFreno", f.freno, 0.20], ["PedalEmbrague", f.embrague, 0.30]]:
		m[d[0]].transform = Transform3D(Basis(Vector3.RIGHT, -d[1] * d[2]), base[d[0]].origin)
	for i in 2:
		var n: String = ["VentIzq", "VentDer"][i]
		if vent_dir[i] != 0:
			ventana[i] = clampf(ventana[i] + vent_dir[i] * dt * 0.33, 0.0, 1.0)
			if ventana[i] == 0.0 or ventana[i] == 1.0: vent_dir[i] = 0
		m[n].transform = base[n].translated(Vector3((-1.0 if i == 0 else 1.0) * float(ficha.get("vent_x", 0.155)) * ventana[i], -0.44 * ventana[i], 0)); m[n].visible = ventana[i] < 0.97
	_bucle("elevalunas", vent_dir[0] != 0 or vent_dir[1] != 0, -20.0)
	var gd := f.direccion * f.GIRO_MAX
	for d in [["RuedaDI", gd, 0], ["RuedaDD", gd, 1], ["RuedaTI", 0.0, 2], ["RuedaTD", 0.0, 3]]:
		m[d[0]].transform = Transform3D(Basis(Vector3.UP, d[1]) * Basis(Vector3.RIGHT, _rueda), base[d[0]].origin + Vector3(0, f.hundido[d[2]], 0))
	# intermitentes
	var act := (interm != 0 or emerg) and (llave >= 1.0 or emerg)
	if act:
		_t_int -= dt
		if _t_int <= 0.0: _t_int = 0.36; _int_on = not _int_on; suena("tic" if _int_on else "tac", -15.0)
	else: _int_on = false; _t_int = 0.0
	for i in 4:
		var lado := -1 if i < 2 else 1
		var enc := _int_on and (emerg or interm == lado); mat_amb[i][1].visible = enc; mat_amb[i][0].emission_energy_multiplier = 6.0 if enc else 0.0
	if interm != 0:
		var g := -f.direccion * interm
		if g > 0.3: _giro_int = true
		elif _giro_int and g < 0.06: interm = 0; _giro_int = false; suena("boton", -12.0)
	# luces
	var on := luces == 2
	for l: SpotLight3D in focos: l.visible = on; l.light_energy = (11.0 if largas else 5.5) if de_noche else (9.0 if largas else 5.0); l.spot_range = (70.0 if largas else 42.0) if de_noche else 28.0; l.rotation.x = 0.0 if largas else -0.065
	mat_faro.emission_energy_multiplier = 3.0 if on else (0.6 if luces == 1 else 0.0)
	var fr := f.freno > 0.05 and llave >= 1.0
	mat_piloto.emission_energy_multiplier = 4.0 if fr else (0.8 if luces > 0 else 0.0); mat_trasera.set_shader_parameter("encendido", 5.0 if fr else (1.0 if luces > 0 else 0.0)); foco_freno.visible = fr
	luz_marcha_atras.visible = f.marcha == -1 and llave >= 1.0
	# limpiaparabrisas
	if limpia > 0 and llave >= 1.0 or t_limpia > 0.0:
		var per: float = 1.5 if limpia < 2 else 0.95
		if t_limpia <= 0.0: suena("limpia", -16.0)
		t_limpia += dt / per
		if t_limpia >= 1.0: t_limpia = 0.0
		_t_seco = 0.0
	else: _t_seco += dt
	var a := (0.5 - 0.5 * cos(t_limpia * TAU))
	for n in ["PlumaIzq", "PlumaDer"]: if m.has(n): m[n].transform = base[n] * Transform3D(Basis(Vector3.UP, -a * deg_to_rad(78.0)), Vector3(0, a * 0.006, 0))
	_audio(dt)
	# pantallas a ritmo moderado
	var k := Engine.get_process_frames() % (6 if Equipo.movil else 3)
	if k == 0: cuadro.queue_redraw(); vp_cuadro.render_target_update_mode = SubViewport.UPDATE_ONCE
	if k == 1 or pantalla.siempre_menu and k % 2 == 1: pantalla.queue_redraw(); vp_pantalla.render_target_update_mode = SubViewport.UPDATE_ONCE

func _audio(dt: float) -> void:
	var r := f.rpm
	var viva := f.encendido or r > 350.0
	var carga := clampf(f.gas * 0.7 + f.agarre * f.gas * 0.4, 0.0, 1.0)
	_suena_motor(dt, r, viva, carga)
	snd["rodar"].volume_db = linear_to_db(clampf(absf(f.v) / 9.0, 0.0001, 1.0)) - 10.0; snd["rodar"].pitch_scale = 0.7 + clampf(absf(f.v) / 14.0, 0.0, 0.8)
	snd["ventilador"].volume_db = linear_to_db(maxf(0.0001, clima[1])) - 16.0 if llave >= 1.0 else -80.0
	_bucle("arranque", f.arrancando and f.contacto and not f.encendido, -7.0)
	_bucle("chirrido", f.chirrido > 0.08, -60.0)
	if snd["chirrido"].playing: snd["chirrido"].volume_db = lerpf(snd["chirrido"].volume_db, linear_to_db(clampf(f.chirrido, 0.001, 1.0)) - 9.0, 0.35); snd["chirrido"].pitch_scale = 0.85 + clampf(absf(f.v) / 30.0, 0.0, 0.4)
	if f.abs_on and absf(f.v) > 1.0: _vibra_todas(0.25, 0.02)
	_bucle("claxon", claxon, -6.0)
	claxon = false
