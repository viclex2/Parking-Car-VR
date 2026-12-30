extends Node3D
## Aparcar VR — mapa, coches aparcados, jugador y ajustes.

const MODELOS := {"compacto": [3.72, 1.52], "cupe": [4.24, 1.61], "hatch": [4.00, 1.62], "monovolumen": [4.75, 1.74], "todoterreno": [4.15, 1.87], "pickup": [5.05, 1.73], "sedan": [4.36, 1.65], "suv": [4.75, 1.83], "familiar": [4.38, 1.66], "autobus": [9.60, 2.14], "ambulancia": [5.90, 2.05], "reparto": [5.20, 1.85], "scooter": [1.80, 0.66], "taxi": [4.60, 1.65]}
const MODELOS_ALTO := {"compacto": 1.50, "cupe": 1.28, "hatch": 1.37, "monovolumen": 1.82, "todoterreno": 1.65, "pickup": 1.66, "sedan": 1.34, "suv": 1.78, "familiar": 1.38, "autobus": 2.43, "ambulancia": 2.20, "reparto": 1.93, "taxi": 1.36, "scooter": 1.10}
const COLORES := [[Color(0.78, 0.78, 0.77), 0.0, 6], [Color(0.42, 0.43, 0.45), 0.6, 5], [Color(0.022, 0.023, 0.026), 0.35, 4], [Color(0.16, 0.17, 0.185), 0.6, 4], [Color(0.40, 0.012, 0.012), 0.25, 3], [Color(0.015, 0.06, 0.22), 0.5, 3], [Color(0.03, 0.16, 0.36), 0.5, 1], [Color(0.30, 0.25, 0.18), 0.5, 1], [Color(0.02, 0.10, 0.06), 0.4, 1], [Color(0.55, 0.13, 0.015), 0.4, 1]]
const LUGARES := ["Súper", "Calle", "Garaje", "Avenida", "Mercado", "Parque", "Descanso", "Mirador", "Belicena", "Centro", "Albaicín", "Alhambra", "Estación", "Zaidín", "La Chana", "Cármenes", "Norte"]
const CALLES := [[Vector2(-1.85 + 60.0, 45.0), 0.0], [Vector2(0.0, 101.0), 0.0], [Vector2(-120.0, 1.85), -PI / 2], [Vector2(-60.0, 118.0), 0.0], [Vector2(251.0, 292.0), 0.0]]
const SALIDAS := [[Vector2(-24, 21.6), -PI / 2, 0.0], [Vector2(-52, 33.6), -PI / 2, 0.0], [Vector2(-38.9, -33.5), 0.0, -3.28]]
const CARPETA := "user://ajustes.cfg"

var coche: Coche
var xr: OpenXRInterface
var vr := false
var origen: XROrigin3D; var cabeza: XRCamera3D
var manos: Array = []
var cam: Camera3D
var plazas: Array = []
var ocupacion := 0.82
var calidad := 1
var color := Color(0.02, 0.11, 0.32)
var usb: Node
var g_ext: Node3D; var g_gar: Node3D
var coches_n: Array = []
var mallas: Dictionary = {}
var mapa: Dictionary = {}
var cajas_fijas: Array = []
var sol: DirectionalLight3D; var sol2: DirectionalLight3D; var entorno: Environment
var sombra_mm: Array = []
var cielo_ext: Sky; var cielo_gar: Sky; var en_gar := false
var mir := Vector2(-0.12, 0.0); var _menu_t := 0.0; var _centrado := false; var _t := 0.0
var amb: Array = []
var ultima := 0
var t_apar := 0.0; var apar_antes := false
var pruebas := false
var _vt := 0.0; var _con_ajustes := false
var _asiento_sucio := false
var _capa_manos := 0
var mat_opaco: Dictionary = {}; var mat_vidrio: StandardMaterial3D; var mancha: PlaneMesh
var ciudad: Ciudad; var en_ciudad := false          # `ciudad` es el mapa con tráfico que esté puesto: ciudad o carretera
var mapas: Dictionary = {}; var campo_puesto := false
var tiempo: Tiempo; var escuela: Escuela; var red: Red; var palanca_ard: PalancaArduino

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED                 # nada se mueve hasta que esté todo puesto
	randomize()
	mapa = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapa.json"))
	if Equipo.movil: calidad = 1
	_iniciar_xr(); Equipo.vr = vr
	carga = Carga.new(); add_child(carga); carga.montar(vr, "APARCAR VR", vr); await carga.paso(0.04, "Preparando")
	var cf := ConfigFile.new(); cf.load(CARPETA); var donde := int(cf.get_value("a", "mapa", 0)); var L := ["res://assets/cielo.hdr", "res://assets/cielo_luz.hdr", "res://assets/pano_garaje.hdr", "res://assets/mapa.glb", "res://assets/luz_ext_resto.hdr", "res://assets/luz_ext_suelo.hdr", "res://assets/luz_sub_resto.hdr", "res://assets/luz_sub_suelo.hdr", "res://assets/arbol2.glb", "res://assets/farola2.glb", "res://assets/auto_%s.glb" % cf.get_value("a", "auto", "kamiq")]
	if donde >= 8: L += _de_granada()
	var guarda: Array = await carga.precargar(L, 0.62, "Cargando el mapa")
	await carga.paso(0.66, "Poniendo el sol")
	_cielo(); tiempo = Tiempo.new(); tiempo.mundo = self; add_child(tiempo); tiempo.montar(); _mapa(); _atrezo()
	await carga.paso(0.74, "Sacando tu coche")
	coche = Coche.new(); coche.name = "Coche"; add_child(coche)
	coche.pantalla.mundo = self; coche.al_tocar = _al_tocar
	usb = load("res://scripts/volante_usb.gd").new(); usb.coche = coche; usb.mundo = self
	carga.soltar_rig(); _jugador()
	cargar()
	add_child(usb); coche.pantalla.usb = usb
	tiempo.usar_mapa("parking"); escuela = Escuela.new(); escuela.mundo = self; escuela.coche = coche; escuela.notas = _notas; add_child(escuela)
	red = Red.new(); red.mundo = self; red.coche = coche; add_child(red)
	palanca_ard = PalancaArduino.new(); palanca_ard.coche = coche; add_child(palanca_ard)
	await carga.paso(0.82, "Cargando Granada" if ultima >= 8 else "Aparcando los demás coches")
	_plazas(); en_ciudad = false; barajar(); ir_a(ultima)
	poner_calidad(calidad); coche.pintar(color); tiempo.poner(tiempo.hora, tiempo.clima)
	await carga.paso(0.93, "Últimos detalles"); guarda.clear()
	if ciudad == null and OS.get_cmdline_user_args().is_empty(): for r in ["assets/ciudad.glb", "tex/pila_diff.png", "tex/pila_nor.png", "tex/pila_arm.png", "tex/rotulos.png"]: ResourceLoader.load_threaded_request("res://" + r); _previas.append("res://" + r)
	for n in ["ciudad", "garaje"]:
		var w: AudioStreamWAV = Motores.bucle(n)
		var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = -60; add_child(p); p.play(); amb.append(p)
	if not vr and (Equipo.movil or DisplayServer.is_touchscreen_available()): _poner_tactil()
	process_mode = Node.PROCESS_MODE_INHERIT; await _cerca_lista(); await carga.fin(); carga = null
	coche.avisar(["Arranca (botón naranja), pisa EMBR., mete 1ª, quita la P y suelta el embrague despacio", "Arranca (botón naranja), mete 1ª con la palanca y quita la P", "Arranca (botón naranja), pulsa D y quita la P"][coche.f.modo] if tactil else "Gira la llave para arrancar. ¡A aparcar!", 18.0 if tactil else 9.0)
	if OS.get_cmdline_user_args().size() > 0 and ResourceLoader.exists("res://scripts/pruebas.gd"):
		pruebas = true; var q: Node = load("res://scripts/pruebas.gd").new(); q.mundo = self; add_child(q)

var carga: Carga
func _de_granada() -> Array: return ["res://assets/granada_luz.png", "res://tex/gr_pila_diff.png", "res://tex/gr_pila_nor.png", "res://tex/gr_pila_arm.png", "res://tex/gr_fach_c.png", "res://tex/gr_fach_n.png", "res://assets/granada/horizonte.res", "res://assets/cielo_campo.hdr", "res://assets/cielo_campo_luz.hdr"]
## en Granada espera a que estén puestas las calles de alrededor
func _cerca_lista() -> void:
	var t := Time.get_ticks_msec()
	while en_ciudad and ciudad.grande and Time.get_ticks_msec() - t < 6000 and (not ciudad.pidiendo.is_empty() or not ciudad._cola.is_empty()): await get_tree().process_frame

# ------------------------------------------------------------------ VR
func _iniciar_xr() -> void:
	xr = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr and Equipo.movil and not xr.is_initialized():
		# gafas sueltas: la nitidez hay que decidirla antes de arrancar la sesión
		var c := ConfigFile.new(); c.load(CARPETA); xr.render_target_size_multiplier = [0.80, 1.0, 1.15][clampi(c.get_value("a", "calidad", 1), 0, 2)]
	if xr and (xr.is_initialized() or xr.initialize()):
		vr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		if Equipo.movil:
			# visión periférica con menos detalle: es lo que más descarga la gráfica de la Quest
			xr.foveation_level = 3; xr.foveation_dynamic = true; get_viewport().vrs_mode = Viewport.VRS_XR
		xr.session_begun.connect(func():
			if Equipo.movil:
				if xr.get_available_display_refresh_rates().has(72.0): xr.set_display_refresh_rate(72.0)
				xr.set_cpu_level(OpenXRInterface.PERF_SETTINGS_LEVEL_SUSTAINED_HIGH); xr.set_gpu_level(OpenXRInterface.PERF_SETTINGS_LEVEL_SUSTAINED_HIGH)
			var hz := 72.0 if Equipo.movil else xr.get_display_refresh_rate()
			Engine.physics_ticks_per_second = int(round(hz)) if hz > 0 else 90)
		xr.pose_recentered.connect(centrar_vista)

func _jugador() -> void:
	origen = XROrigin3D.new(); coche.add_child(origen)
	cabeza = XRCamera3D.new(); cabeza.near = 0.04; cabeza.far = 420.0; cabeza.cull_mask = 0xFFFFF & ~(1 << 13); origen.add_child(cabeza)
	origen.transform.origin = coche.OJO
	if vr:
		cabeza.current = true
		for i in 2:
			var c := XRController3D.new(); c.tracker = "left_hand" if i == 0 else "right_hand"; c.pose = "default"; origen.add_child(c)
			var h := Mano.new(); h.lado = i; h.ctl = c; h.coche = coche; add_child(h); h.montar(); manos.append(h)
		coche.haptica = func(i: int, a: float, d: float): manos[i].vibra(a, d)
		coche.espejos.ojo = cabeza
	else:
		origen.queue_free(); origen = null
		cam = Camera3D.new(); cam.near = 0.04; cam.far = 420.0; cam.cull_mask = 0xFFFFF & ~(1 << 13); cam.fov = 72; coche.add_child(cam); cam.position = coche.OJO; cam.current = true
		coche.espejos.ojo = cam

var t_centrar := 0.0

func mover_asiento(d: Vector3) -> void:
	## desplaza el asiento sin tocar la orientación ni recentrar la cabeza
	var antes: Vector3 = coche.pantalla.asiento
	coche.pantalla.asiento = (antes + d).clamp(Vector3(-0.08, -0.25, -0.30), Vector3(0.08, 0.25, 0.30))
	var dif: Vector3 = coche.pantalla.asiento - antes
	if vr: origen.position += dif
	else: cam.position += dif

func centrar_vista() -> void:
	var ojo: Vector3 = coche.OJO + coche.pantalla.asiento
	if not vr: cam.position = ojo; return
	var t := cabeza.transform
	var fz := t.basis.z; var ang := atan2(fz.x, fz.z)
	var b := Basis(Vector3.UP, -ang)
	origen.transform = Transform3D(b, ojo - b * t.origin)

# ------------------------------------------------------------------ mundo
func _cielo() -> void:
	entorno = Environment.new(); var s := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/cielo_luz.hdr"); s.sky_material = pm; s.radiance_size = Sky.RADIANCE_SIZE_256; s.process_mode = Sky.PROCESS_MODE_QUALITY
	cielo_ext = s; cielo_gar = Sky.new(); var pg := PanoramaSkyMaterial.new(); pg.panorama = load("res://assets/pano_garaje.hdr"); cielo_gar.sky_material = pg; cielo_gar.radiance_size = Sky.RADIANCE_SIZE_128; cielo_gar.process_mode = Sky.PROCESS_MODE_QUALITY
	var bola := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 100.0; sm.height = 200.0; bola.mesh = sm; var mc := ShaderMaterial.new(); mc.shader = Equipo.sh("cielo"); mc.set_shader_parameter("pano", load("res://assets/cielo.hdr")); mc.set_shader_parameter("giro", deg_to_rad(100.0)); bola.material_override = mc
	cielo_mat = mc; bola.custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000)); bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(bola)
	entorno.sky = s; entorno.background_mode = Environment.BG_COLOR; entorno.background_color = Color(0.3, 0.45, 0.6); entorno.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; entorno.ambient_light_sky_contribution = 1.0; entorno.ambient_light_energy = 0.85
	entorno.tonemap_mode = Environment.TONE_MAPPER_AGX if "TONE_MAPPER_AGX" in Environment else Environment.TONE_MAPPER_FILMIC
	entorno.tonemap_exposure = 1.0
	var we := WorldEnvironment.new(); we.environment = entorno; add_child(we)
	sol = DirectionalLight3D.new(); sol.light_color = Color(1.0, 0.94, 0.84); sol.light_energy = 1.75 * PI / PI
	sol.shadow_enabled = true; sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sol.directional_shadow_max_distance = 48.0; sol.directional_shadow_split_1 = 0.16; sol.shadow_bias = 0.04; sol.shadow_normal_bias = 1.2; sol.shadow_blur = 1.1
	sol.light_cull_mask = 17; sol.shadow_caster_mask = 17
	add_child(sol)
	# los espejos y la cámara trasera usan otro sol sin sombras: se ahorran repetirlas
	sol.layers = 1 << 12; sol2 = DirectionalLight3D.new(); sol2.light_color = sol.light_color; sol2.light_energy = sol.light_energy * 0.8; sol2.light_cull_mask = 17; sol2.layers = 1 << 13; add_child(sol2)
	var giro := deg_to_rad(100.0); entorno.sky_rotation = Vector3(0, giro, 0)
	orientar_sol((Basis(Vector3.UP, giro) * Vector3(-0.355, 0.798, 0.487)).normalized())

var cielo_mat: ShaderMaterial; var cielo_ciudad: Sky; var cielo_campo: Sky
## cada mapa exterior tiene su cielo: calles alrededor en la ciudad, nubes y horizonte limpio en la carretera
func _escenario(campo: bool) -> void:
	(cabeza if vr else cam).far = (1500.0 if not (ciudad and ciudad.grande) else ciudad.R_VER * 1.35) if campo else 420.0
	if campo == campo_puesto: return
	campo_puesto = campo
	if cielo_campo == null:
		cielo_ciudad = cielo_ext; cielo_campo = Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/cielo_campo_luz.hdr"); cielo_campo.sky_material = pm; cielo_campo.radiance_size = Sky.RADIANCE_SIZE_256; cielo_campo.process_mode = Sky.PROCESS_MODE_QUALITY
	cielo_ext = cielo_campo if campo else cielo_ciudad
	cielo_mat.set_shader_parameter("pano", load("res://assets/cielo_campo.hdr" if campo else "res://assets/cielo.hdr")); cielo_mat.set_shader_parameter("mitad", 1.0 if campo else 0.0)
	orientar_sol(Vector3(0.612, 0.742, 0.275) if campo else (Basis(Vector3.UP, deg_to_rad(100.0)) * Vector3(-0.355, 0.798, 0.487)).normalized())
	tiempo.aplicar()

func orientar_sol(dir: Vector3) -> void:
	sol.look_at_from_position(dir * 50.0, Vector3.ZERO, Vector3.UP); sol2.look_at_from_position(dir * 50.0, Vector3.ZERO, Vector3.UP)

func _tex(n: String) -> Texture2D: return load("res://tex/%s.jpg" % n)

func _mat(nom: String) -> Material:
	var z := nom.get_slice(".", 0); var k := nom.get_slice(".", 1)
	var sub := "sub" in z
	var luz := "ext_suelo" if z in ["suelo_ext", "pint_ext"] else ("sub_suelo" if z in ["suelo_sub", "pint_sub"] and k != "numero" else ("sub_resto" if sub else "ext_resto"))
	if z.begins_with("luz"):
		var e := StandardMaterial3D.new(); e.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		e.albedo_color = {"tubo": Color(1, 0.97, 0.9), "verde": Color(0.5, 1, 0.65), "calido": Color(1, 0.9, 0.7), "senal": Color(0.92, 0.92, 0.92), "blanco": Color(0.95, 0.95, 0.95)}.get(k, Color.WHITE); 
		if k == "tubo": e.albedo_color = Color(5, 4.8, 4.4)
		return e
	if z == "suelo_ext2":
		var e := StandardMaterial3D.new(); e.roughness = 0.95; e.metallic_specular = 0.2; e.uv1_triplanar = true; e.uv1_world_triplanar = true
		var q: Array = {"asfalto": ["clean_asphalt_diff", Color(1.25, 1.22, 1.2), 0.33], "acera": ["concrete_pavers_02_diff", Color(1.35, 1.45, 1.6), 0.55], "cesped": ["cesped_diff", Color(1.75, 1.7, 1.6), 0.30]}[k]
		e.albedo_texture = _tex(q[0]); e.albedo_color = q[1]; e.uv1_scale = Vector3.ONE * q[2]; e.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return e
	if z == "ext" and k == "cristal":
		var e := ShaderMaterial.new(); e.shader = Equipo.sh("cristal_viejo"); return e
	# textura, escala, tinte, rugosidad, metal, banda
	var T := {
		"asfalto": ["clean_asphalt", 0.33, Color(1.25, 1.22, 1.2), 0.9, 0, 0], "rampa": ["concrete_floor_worn_001", 0.4, Color(0.75, 0.75, 0.75), 0.8, 0, 0], "acera": ["concrete_pavers_02", 0.55, Color(1.35, 1.45, 1.6), 1.0, 0, 0],
		"blanco": ["", 1, Color(0.72, 0.72, 0.70), 0.6, 0, 0], "amarillo": ["", 1, Color(0.70, 0.47, 0.03), 0.6, 0, 0], "bordillo": ["concrete_floor_worn_001", 0.8, Color(1.25, 1.25, 1.22), 0.9, 0, 0],
		"murete": ["concrete_wall_008", 0.4, Color(1.2, 1.2, 1.25), 1, 0, 0], "murorampa": ["concrete_wall_008", 0.3, Color(1.1, 1.1, 1.15), 1, 0, 0], "metal": ["", 1, Color(0.32, 0.33, 0.35), 0.4, 0.8, 0], "gris": ["", 1, Color(0.17, 0.18, 0.19), 0.5, 0.2, 0],
		"superblanco": ["white_plaster_02", 0.25, Color(1.45, 1.45, 1.45), 1, 0, 0], "superverde": ["", 1, Color(0.02, 0.24, 0.09), 0.45, 0, 0], "tejado": ["concrete_floor_worn_001", 0.3, Color(1, 1, 1), 1, 0, 0], "cristal": ["", 1, Color(0.03, 0.038, 0.042), 0.05, 0.6, 0],
		"fach_blanca": ["white_plaster_02", 0.3, Color(1.45, 1.42, 1.36), 1, 0, 0], "fach_blanca2": ["white_plaster_02", 0.3, Color(1.35, 1.2, 0.98), 1, 0, 0], "fach_amarilla": ["yellow_plaster", 0.3, Color(1.5, 1.45, 1.6), 1, 0, 0], "fach_ladrillo": ["red_brick_03", 0.55, Color(1.3, 1.15, 1.05), 1, 0, 0],
		"zocalo": ["concrete_wall_008", 0.35, Color(0.95, 0.95, 1.0), 1, 0, 0], "cornisa": ["white_plaster_02", 0.5, Color(1.35, 1.35, 1.3), 1, 0, 0], "marco": ["", 1, Color(0.55, 0.55, 0.54), 0.5, 0, 0], "persiana": ["", 1, Color(0.62, 0.60, 0.55), 0.7, 0, 0], "negro": ["", 1, Color(0.02, 0.02, 0.022), 0.5, 0.3, 0], "madera": ["", 1, Color(0.12, 0.055, 0.025), 0.55, 0, 0], "toldorojo": ["", 1, Color(0.36, 0.03, 0.025), 0.9, 0, 0], "azul": ["", 1, Color(0.01, 0.10, 0.42), 0.4, 0, 0],
		"piso": ["concrete_floor_worn_001", 0.22, Color(1.05, 1.07, 1.1), 0.45, 0, 0], "techo": ["concrete_wall_008", 0.25, Color(1.25, 1.25, 1.3), 1, 0, 0], "muro": ["white_plaster_02", 0.3, Color(1.35, 1.35, 1.35), 1, 0, 1], "columna": ["white_plaster_02", 0.4, Color(1.35, 1.35, 1.35), 1, 0, 2],
		"tuborojo": ["", 1, Color(0.45, 0.025, 0.02), 0.4, 0, 0], "tubogris": ["", 1, Color(0.42, 0.44, 0.46), 0.35, 0.7, 0], "verde": ["", 1, Color(0.01, 0.25, 0.08), 0.5, 0, 0], "puerta": ["", 1, Color(0.32, 0.035, 0.03), 0.5, 0, 0], "numero": ["", 1, Color(0.03, 0.10, 0.2), 0.6, 0, 0]}
	var d: Array = T.get(k, ["", 1, Color(0.5, 0.5, 0.5), 0.8, 0, 0])
	var m := ShaderMaterial.new(); m.shader = Equipo.sh("mundo_garaje" if sub else ("mundo_doble" if k in ["toldorojo", "superverde", "azul", "persiana", "metal"] else "mundo"))
	m.set_shader_parameter("con_textura", 1.0 if d[0] != "" else 0.0)
	if d[0] != "":
		m.set_shader_parameter("tex_c", _tex(d[0] + "_diff")); m.set_shader_parameter("tex_n", _tex(d[0] + "_nor")); m.set_shader_parameter("tex_a", _tex(d[0] + "_arm"))
		m.set_shader_parameter("mult_rug", d[3])
	m.set_shader_parameter("escala", d[1]); m.set_shader_parameter("tinte", Vector3(d[2].r, d[2].g, d[2].b)); m.set_shader_parameter("rugosidad", d[3]); m.set_shader_parameter("metal", d[4]); m.set_shader_parameter("banda", d[5])
	if sub: m.set_shader_parameter("fuerza_luz", 2.1)
	if k == "piso": m.set_shader_parameter("brillo_suelo", 1.0)
	m.set_shader_parameter("luz", load("res://assets/luz_%s.hdr" % luz))
	return m

func _mapa() -> void:
	g_ext = Node3D.new(); g_gar = Node3D.new(); add_child(g_ext); add_child(g_gar)
	var g: Node3D = (load("res://assets/mapa.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var nom := mi.mesh.surface_get_material(0).resource_name
		mi.get_parent().remove_child(mi); mi.owner = null
		var sub := "sub" in nom.get_slice(".", 0)
		(g_gar if sub else g_ext).add_child(mi)
		mi.set_surface_override_material(0, _mat(nom)); mi.layers = 2 if sub else 1
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if nom.begins_with("pint") or nom.begins_with("luz") or nom.begins_with("suelo") or sub: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.free()
	for o: Array in mapa.obs: cajas_fijas.append({"c": Vector2(o[0], -o[1]), "h": Vector2(o[2], o[3]), "a": -o[4], "n": int(o[5])})

func _inst(ruta: String, pos: Vector3, rot := 0.0, esc := 1.0) -> Node3D:
	var n: Node3D = (load(ruta) as PackedScene).instantiate(); n.transform = Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * esc), pos); g_ext.add_child(n); return n

var _arb: Dictionary = {}; var _far: Mesh
func arbol(padre: Node3D, p: Vector3, giro: float, esc: float) -> void:
	if _arb.is_empty():
		var mh := ShaderMaterial.new(); mh.shader = Equipo.sh("hoja"); mh.set_shader_parameter("tex", load("res://assets/hoja.png"))
		var g: Node = (load("res://assets/arbol2.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count(): if mi.mesh.surface_get_material(i).resource_name == "hoja": mi.mesh.surface_set_material(i, mh)
			_arb[String(mi.name)] = mi.mesh
		g.free()
	var n := Node3D.new(); n.transform = Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * esc), p); padre.add_child(n)
	for q in ([["l1", 0.0, 17.0], ["l2", 17.0, 0.0]] if Equipo.movil else [["l0", 0.0, 13.0], ["l1", 13.0, 36.0], ["l2", 36.0, 0.0]]):
		for k in ["hojas_", "tronco_"]:
			var x := MeshInstance3D.new(); x.mesh = _arb[k + q[0]]; x.visibility_range_begin = q[1]; x.visibility_range_end = q[2] if q[2] > 0.0 else (Equipo.lejos(260.0) if k == "hojas_" else Equipo.lejos(85.0)); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(x)
	for k in (["hojas_l2"] if Equipo.movil else ["hojas_l1", "tronco_l2"]):       # la sombra, con la versión ligera
		var x := MeshInstance3D.new(); x.mesh = _arb[k]; x.visibility_range_end = Equipo.lejos(48.0); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; n.add_child(x)

func farola(padre: Node3D, p: Vector3, giro := 0.0, esc := 1.15) -> void:
	if _far == null:
		var g: Node = (load("res://assets/farola2.glb") as PackedScene).instantiate(); _far = (g.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; g.free()
	var x := MeshInstance3D.new(); x.mesh = _far; x.transform = Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * esc), p); x.visibility_range_end = Equipo.lejos(130.0); padre.add_child(x)

func _atrezo() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for t in mapa.spots.arbol: arbol(g_ext, Vector3(t[0], t[2] - 0.05, -t[1]), rng.randf() * TAU, rng.randf_range(1.0, 1.3))
	var foc := []
	for t in mapa.spots.farola: farola(g_ext, Vector3(t[0], t[2], -t[1])); foc.append(Vector3(t[0], t[2] + 4.0, -t[1]))
	tiempo.farolas("parking", g_ext, foc, load("res://assets/farolas_parking.png"), Vector4(-80, -80, 160, 160))
	for t in mapa.spots.barrera: _inst("res://assets/concrete_road_barrier.glb", Vector3(t[0], 0, -t[1]), PI / 2)

# ------------------------------------------------------------------ plazas y coches aparcados
func _plazas() -> void:
	for b: Dictionary in mapa.bays:
		plazas.append({"p": Vector2(b.x, -b.y), "a": -float(b.h), "w": float(b.w), "l": float(b.l), "t": b.t, "zona": b.zona, "nivel": 1 if b.zona == "garaje" else 0, "libre": true, "yaw": float(b.h) - PI / 2})
	var vi := StandardMaterial3D.new(); mat_vidrio = vi; vi.albedo_color = Color(0.012, 0.014, 0.016); vi.roughness = 0.04; vi.metallic = 0.25; vi.metallic_specular = 0.7
	for k: String in MODELOS:
		var op := ShaderMaterial.new(); op.shader = Equipo.sh("flota"); op.set_shader_parameter("atlas", load("res://assets/flota/%s.png" % k)); mat_opaco[k] = op
		var n: Node = (load("res://assets/p_%s.glb" % k) as PackedScene).instantiate(); mallas[k] = {}
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var me: ArrayMesh = mi.mesh
			for i in me.get_surface_count(): me.surface_set_material(i, vi if me.surface_get_material(i).resource_name.begins_with("vidrio") else op)
			mallas[k][String(mi.name).get_slice("_", 1)] = me
		n.free()
	# sombra de contacto
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var u := absf(x - 31.5) / 31.5; var v := absf(y - 31.5) / 31.5
			var d := Vector2(maxf(0, u - 0.62), maxf(0, v - 0.80) * 1.9).length() / 0.38
			im.set_pixel(x, y, Color(0, 0, 0, 0.78 * pow(clampf(1.0 - d, 0, 1), 1.6)))
	im.generate_mipmaps()
	var ms := StandardMaterial3D.new(); ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; ms.albedo_texture = ImageTexture.create_from_image(im); ms.render_priority = -1
	mancha = PlaneMesh.new(); mancha.size = Vector2(1, 1); mancha.material = ms
	for i in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := PlaneMesh.new(); q.size = Vector2(1, 1); q.material = ms; mm.mesh = q
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi.layers = 2 if i == 1 else 1; (g_gar if i == 1 else g_ext).add_child(mmi); sombra_mm.append(mmi)
	var s := MeshInstance3D.new(); var q2 := PlaneMesh.new(); q2.size = Vector2(2.6, 5.35); q2.material = ms; s.mesh = q2; s.position = Vector3(0, 0.016, 0.0); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; coche.add_child(s); coche.sombra = s; s.scale = Vector3(coche.f.ANCHO / 0.9, 1, (coche.f.LARGO_DEL + coche.f.LARGO_TRAS) / 4.41)

## todos los que conducen: yo y, si hay partida en red, los demás
func fisicas() -> Array:
	var L := [coche.f]
	if red and red.modo > 0: for id: int in red.J: var c: CocheRemoto = red.J[id].get("c"); if c and c.hay: L.append(c.f)
	return L

## botones que cambian el mundo: en red sólo los usa quien ha creado la partida
func puedo_mandar() -> bool:
	if red.manda(): return true
	coche.avisar("Eso lo cambia quien ha creado la partida", 4.0); return false

func plaza_libre(cerca := Vector2.INF) -> void:
	var pz: Array = ciudad.plazas if en_ciudad else plazas; var mejor := {}; var md := 1e9; var o: Vector2 = cerca if cerca != Vector2.INF else coche.f.pos
	for b: Dictionary in pz:
		if not b.libre or (not en_ciudad and b.nivel != (1 if ultima == 2 else 0)): continue
		var oc := false
		for f: Fisica in fisicas(): if f != coche.f and f.pos.distance_to(b.p) < 3.6: oc = true
		if oc: continue
		var d: float = b.p.distance_to(o) + (randf() * 14.0 if cerca == Vector2.INF else 0.0)
		if d < md: md = d; mejor = b
	if not mejor.is_empty(): coche.f.colocar(mejor.p, mejor.yaw, -3.28 if mejor.nivel == 1 else mejor.get("h", 0.0)); coche.f.mano = 1.0; coche.meter(0); apar_antes = true; coche.reset_physics_interpolation()

func poner_huecos(v: float) -> void:
	if puedo_mandar(): ocupacion = v; guardar(); cambiar_plazas()
func poner_tiempo(h: int, c: int) -> void:
	if puedo_mandar(): tiempo.poner(h, c); red.tiempo_cambia(); guardar()

func cambiar_plazas() -> void:
	if not puedo_mandar(): return
	if red.modo == 1: red.mapa_cambia()
	else: barajar()

func barajar() -> void:
	if red: red.sembrar()
	if en_ciudad: ciudad.barajar(); return
	for n in coches_n: n.queue_free()
	coches_n.clear()
	var r := colocar_aparcados(plazas, null, coches_n, ocupacion)
	for i in 2:
		var mm: MultiMesh = sombra_mm[i].multimesh; mm.instance_count = 0; mm.instance_count = r.tf[i].size()
		for j in r.tf[i].size(): mm.set_instance_transform(j, r.tf[i][j])
	coche.f.cajas = cajas_fijas + r.cajas; _galibo()
	coche.f.bordillos.clear()
	for c in mapa.curbs: coche.f.bordillos.append(Rect2(c[0], -c[3], c[2] - c[0], c[3] - c[1]))
	coche.f.actualizar_cercanas()

## Llena las plazas y devuelve las cajas de choque y las manchas de sombra. `padre` null = mapa de aparcamientos.
func colocar_aparcados(pz: Array, padre: Node3D, lista: Array, ocup: float) -> Dictionary:
	var cajas := []; var tf := [[], []]; var peso := []
	for c in COLORES: for i in c[2]: peso.append(c)
	var libres := {}
	for z in ["super", "calle", "garaje", "ciudad"]:
		var idx: Array = []
		for i in pz.size(): if pz[i].zona == z: idx.append(i)
		idx.shuffle(); var oc := ocup if z != "ciudad" else ((0.46 if Equipo.movil else 0.58) if red == null or red.modo == 0 else 0.48); var nl := maxi(2, int(round(idx.size() * (1.0 - oc))))
		for i in idx.size(): libres[idx[i]] = i < nl
	var pc := coche.f.pos; var previo := ""
	for i in pz.size():
		var b: Dictionary = pz[i]; b.libre = libres[i]
		if b.nivel == coche.f.nivel() and b.p.distance_to(pc) < 4.5 and (red == null or red.modo == 0): b.libre = true
		if b.libre: continue
		var k: String = _modelo()
		if k == previo: k = _modelo()
		if b.t == "linea" and MODELOS[k][0] > 4.6: k = "hatch"
		previo = k
		var d: Array = MODELOS[k]; var y: float = b.yaw + randf_range(-0.022, 0.022)
		if b.t == "bateria" and randf() < 0.42: y += PI
		var f := Vector2(-sin(b.yaw), -cos(b.yaw)); var r := Vector2(cos(b.yaw), -sin(b.yaw)); var hol: float = (b.l - d[0]) * 0.5
		var p: Vector2 = b.p + f * clampf(hol * randf_range(-0.2, 0.7), -0.25, 0.35) + r * randf_range(-0.10, 0.10)
		var mi := Node3D.new(); var h: float = -3.28 if b.nivel == 1 else b.get("h", 0.0)
		mi.transform = Transform3D(Basis(Vector3.UP, y), Vector3(p.x, h, p.y))
		var c: Array = peso.pick_random(); var cc: Color = (c[0] as Color).linear_to_srgb(); cc.a = c[1]
		_vestir(mi, k, cc, 4 if b.nivel == 1 else 1, b.nivel != 1)
		(padre if padre else (g_gar if b.nivel == 1 else g_ext)).add_child(mi); lista.append(mi)
		cajas.append({"c": p, "h": Vector2(d[0] * 0.5, d[1] * 0.5), "a": atan2(-cos(y), -sin(y)), "n": b.nivel})
		if padre:
			var s := MeshInstance3D.new(); s.mesh = mancha; s.scale = Vector3(d[1] * 1.45, 1, d[0] * 1.22); s.position.y = 0.011; s.visibility_range_end = Equipo.lejos(60.0); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.add_child(s)
		else: tf[b.nivel].append(Transform3D(Basis(Vector3.UP, y).scaled_local(Vector3(d[1] * 1.45, 1, d[0] * 1.22)), Vector3(p.x, h + 0.011, p.y)))
	return {"cajas": cajas, "tf": tf}

func _modelo() -> String:
	## los deportivos salen menos
	var k: String = ["compacto", "compacto", "hatch", "hatch", "hatch", "sedan", "sedan", "familiar", "familiar", "suv", "suv", "todoterreno", "monovolumen", "cupe", "pickup", "reparto", "taxi"].pick_random()
	return k

## cuelga las cuatro mallas de detalle y la silueta que da sombra
static var LEJOS: Array = [[0.0, 5.0], [5.0, 16.0], [16.0, 34.0], [34.0, 110.0]] if Equipo.movil else [[0.0, 6.0], [6.0, 19.0], [19.0, 48.0], [48.0, 0.0]]
func _vestir(n: Node3D, k: String, cc: Color, capa: int, sombra: bool) -> void:
	for q in 4:
		var x := MeshInstance3D.new(); x.mesh = mallas[k]["l%d" % q]; x.layers = capa; x.set_instance_shader_parameter("pintura", cc)
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x.visibility_range_begin = LEJOS[q][0]; x.visibility_range_end = LEJOS[q][1]; n.add_child(x)
	if sombra:
		var x := MeshInstance3D.new(); x.mesh = mallas[k]["somb"]; x.layers = capa; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; x.visibility_range_end = Equipo.lejos(50.0); n.add_child(x)

## qué mapa es cada lugar: 0 aparcamientos, 1 ciudad, 2 carretera, 3 Granada
func grupo(i: int) -> int: return 0 if i < 3 else (1 if i < 6 else (2 if i < 8 else 3))

func ir_a(i: int) -> void:
	## 0-2 aparcamientos (súper, calle, garaje), 3-5 ciudad (avenida, aparcamiento, junto al parque)
	if i == 2 and coche.auto == "camion": coche.avisar("El camión no cabe en el garaje", 6.0); i = 0
	var c := i >= 3
	var antes := ciudad if en_ciudad else null; var nom: String = ["ciudad", "ciudad", "campo", "granada"][grupo(i)]
	if c:
		if not mapas.has(nom): var q: Ciudad = Ciudad.new() if nom != "granada" else Granada.new(); q.mundo = self; q.base = nom; mapas[nom] = q; add_child(q); q.montar(); en_ciudad = true
		if antes and antes != mapas[nom]: antes.activar(false)
		ciudad = mapas[nom]
	var cambia: bool = c != en_ciudad or (c and (ciudad.coches_n.is_empty() or antes != ciudad))
	en_ciudad = c; ultima = i
	coche.f.marcha = 0; coche.pal = Vector2.ZERO; coche.f.mano = 1.0; coche.g_volante = 0.0
	if ciudad: ciudad.activar(c)
	tiempo.usar_mapa(nom if c else "parking"); _escenario(c and i >= 6)
	coche.f.ciudad = c; coche.f.moviles = ciudad.trafico.cajas if c else []
	if c and i >= 8:
		var s: Array = Granada.SITIOS[i - 8]; var o := Vector2(s[1], -s[2]); coche.f.pos = o; ciudad._revisa(o, true); var mejor: Dictionary = {}; var md := 1e9; var L: Array = []
		for z: Dictionary in ciudad.celdas.values(): L.append_array(z.d.pz)
		for b: Dictionary in L:
			var q: float = b.p.distance_to(o) + (0.0 if b.t == "linea" else 25.0)
			if q < md: md = q; mejor = b
		coche.f.colocar(mejor.p, mejor.yaw, mejor.h); cambia = true
	elif c:
		# sale aparcado en una plaza de verdad, sin estorbar al tráfico
		var mejor: Dictionary = {}; var md := 1e9
		for b: Dictionary in ciudad.plazas:
			var q: float = b.p.distance_to(CALLES[i - 3][0])
			if ((b.t == "linea") == (i != 4) or i >= 6) and q < md: md = q; mejor = b
		coche.f.colocar(mejor.p, mejor.yaw, mejor.h)
	else: var s: Array = SALIDAS[i]; coche.f.colocar(s[0], s[1], s[2])
	if cambia: barajar()
	elif c: ciudad.trafico.repartir()
	coche.avisar((["Aparcamiento del súper: batería y espiga", "Calle: aparcar en línea", "Garaje subterráneo", "Ciudad: conduce a tu aire", "Ciudad: aparcamiento del mercado", "Ciudad: junto al parque", "Carretera: área de descanso. Sal y mete hasta quinta", "Carretera: mirador, con una cuesta del 10 % para practicar"][i]) if i < 8 else "Granada: " + LUGARES[i], 5.0)
	t_apar = 0.0; apar_antes = true; coche.reset_physics_interpolation()

## barra de altura en la boca del garaje: el camión no pasa
func _galibo() -> void:
	coche.f.cajas = coche.f.cajas.filter(func(q): return not q.has("galibo"))
	if coche.auto == "camion" and not en_ciudad: coche.f.cajas.append({"c": Vector2(-40.5, -6.0), "h": Vector2(3.4, 0.2), "a": 0.0, "n": 2, "galibo": true})
	coche.f.actualizar_cercanas()

func recolocar() -> void:
	if escuela.estado == "haciendo": escuela.reiniciar()
	elif red.modo > 0: plaza_libre()
	elif grupo(ultima) == 3: pedir_ir(8)
	else: ir_a(ultima); guardar()              # en Granada se reaparece siempre en Belicena

## cambia de mapa enseñando antes el aviso (la ciudad tarda un momento la primera vez)
func pedir_ir(i: int, orden := false) -> void:
	if not orden and not puedo_mandar(): return
	if escuela and not orden and escuela.estado != "": escuela.parar()
	if carga: return
	var guarda := []; var ver: bool = i >= 3 and (i >= 8 or not mapas.has("campo" if i >= 6 else "ciudad"))
	if ver:
		carga = Carga.new(); add_child(carga); carga.montar(vr, (LUGARES[i] as String).to_upper()); await carga.paso(0.08, "Viajando a Granada" if i >= 8 else ("Cargando la carretera" if i >= 6 else "Cargando la ciudad"))
		if i >= 8 and not mapas.has("granada"): guarda = await carga.precargar(_de_granada(), 0.6, "Cargando Granada")
		elif i < 8: guarda = await carga.precargar(["res://assets/%s.glb" % ("campo" if i >= 6 else "ciudad")], 0.6, "Cargando")
		await carga.paso(0.75, "Poniendo calles y casas")
	ir_a(i); guardar()
	if ver: await _cerca_lista(); await carga.fin(); carga = null; guarda.clear()
	if red.modo == 1: red.mapa_cambia()

var asientos: Dictionary = {}; var _previas: Array = []; var _guardadas: Array = []
func cambiar_auto(n: String) -> void:
	if n == coche.auto: return
	if absf(coche.f.v) > 0.5: coche.avisar("Para el coche para cambiarte a otro"); return
	if n == "camion" and coche.f.alto < -0.4 and not en_ciudad: coche.avisar("El camión no cabe en el garaje", 5.0); return
	asientos[coche.auto] = coche.pantalla.asiento
	var antes: Vector3 = coche.OJO + coche.pantalla.asiento; var marcha_mano := coche.f.mano
	coche.montar(n); coche.pintar(color); coche.pantalla.asiento = asientos.get(n, Vector3.ZERO)
	var ahora: Vector3 = coche.OJO + coche.pantalla.asiento
	if vr: origen.position += ahora - antes
	else: cam.position = ahora; poner_vista(vista)
	_galibo(); coche.f.mano = maxf(marcha_mano, 1.0); coche.f.colocar(coche.f.pos, coche.f.yaw, coche.f.alto)
	if coche.f.choca(coche.f.pos, coche.f.yaw): recolocar()
	coche.avisar(coche.ficha.nombre, 4.0); guardar(); red.cambio()

func peaton_casi() -> void:
	coche.avisar("¡Cuidado con el peatón!", 4.0); coche.suena("golpe", -22.0, 1.6)

func _al_tocar(c: Dictionary) -> void:
	if c.has("bot") and red.manda(): ciudad.trafico.golpeado(c.bot)

func poner_calidad(q: int) -> void:
	calidad = q; var v := get_viewport()
	if Equipo.movil:
		if not vr:
			# en el teléfono se dibuja a menos líneas que las del panel y se amplía
			var alto := float(v.get_visible_rect().size.y); v.scaling_3d_scale = clampf([540.0, 760.0, 1080.0][q] / maxf(alto, 1.0), 0.35, 1.0); Engine.max_fps = 60
		v.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]; v.mesh_lod_threshold = [5.0, 3.0, 2.0][q]
		RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048][q], true)
		RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sol.directional_shadow_max_distance = [14.0, 20.0, 34.0][q]; guardar(); return
	v.scaling_3d_scale = [0.7, 0.85, 1.0][q] if vr else 1.0; v.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	RenderingServer.directional_shadow_atlas_set_size([1536, 2048, 4096][q], true); v.mesh_lod_threshold = [3.0, 1.6, 1.0][q]
	sol.directional_shadow_max_distance = [26.0, 38.0, 55.0][q]
	guardar()

# ------------------------------------------------------------------ sin gafas: controles táctiles y vistas
var tactil: Tactil; var _controles: Dictionary = {}; var vista := 0; var _yc := 0.0; var _notas: Dictionary = {}
func _poner_tactil() -> void:
	var cl := CanvasLayer.new(); cl.layer = 5; add_child(cl); tactil = Tactil.new(); tactil.mundo = self; tactil.coche = coche; tactil.orden = _controles; cl.add_child(tactil)
	if not _con_ajustes: coche.f.modo = Fisica.Modo.MANUAL; guardar()
	coche.haptica = func(i: int, a: float, d: float): if i == 0 and a > 0.3 and OS.has_feature("mobile"): Input.vibrate_handheld(int(clampf(d * 1000.0, 15.0, 200.0)), clampf(a, 0.1, 1.0))

func mirar(d: Vector2) -> void:
	mir += Vector2(d.y, d.x); mir.x = clampf(mir.x, -1.2, 1.0); mir.y = clampf(mir.y, -2.6, 2.6) if vista == 0 else wrapf(mir.y, -PI, PI)
	if vista == 0: cam.rotation = Vector3(mir.x, mir.y, 0)

## 0 desde el asiento, 1 desde detrás, 2 desde arriba
func poner_vista(n: int) -> void:
	vista = n; mir = Vector2(-0.12, 0.0); coche.espejos.pausa = n != 0; _yc = coche.f.yaw
	cam.top_level = n != 0; cam.fov = 72.0 if n == 0 else 60.0; cam.near = 0.04 if n == 0 else 0.15
	if n == 0: cam.transform = Transform3D(Basis.from_euler(Vector3(mir.x, 0, 0)), coche.OJO + coche.pantalla.asiento)
	else: _camara_fuera(1.0)

func _camara_fuera(dt: float) -> void:
	var p := coche.position; var gar := coche.f.alto < -2.4 and not en_ciudad
	if vista == 1:
		_yc = lerp_angle(_yc, coche.f.yaw, 1.0 - exp(-dt * 5.0))
		var b := Basis(Vector3.UP, _yc + mir.y) * Basis(Vector3.RIGHT, clampf(mir.x - (0.0 if gar else 0.16), -1.1, 0.0))
		var c := p + Vector3(0, 1.05, 0) + b * Vector3(0, 0, 4.6 if gar else 6.4)
		if gar: c.y = minf(c.y, p.y + 1.95)
		c.y = maxf(c.y, p.y + 0.4); cam.global_transform = Transform3D(Basis(), c).looking_at(p + Vector3(0, 1.0, 0))
	else:
		cam.fov = 118.0 if gar else 60.0
		cam.global_transform = Transform3D(Basis(Vector3.UP, coche.f.yaw + mir.y) * Basis(Vector3.RIGHT, -PI * 0.5), p + Vector3(0, 2.1 if gar else 11.0, 0))

# ------------------------------------------------------------------ guardar
func guardar() -> void:
	if pruebas or coche == null or usb == null: return
	asientos[coche.auto] = coche.pantalla.asiento
	var c := ConfigFile.new()
	for d in [["calidad", calidad], ["espejos", coche.espejos.calidad], ["modo", coche.f.modo], ["asiento2", coche.pantalla.asiento], ["sensores", coche.ayuda_sensores], ["camara", coche.ver_camara], ["auto", coche.auto], ["mapa", ultima], ["asientos", asientos], ["color", color], ["ocupacion", ocupacion], ["grados", coche.grados_usb], ["volante", usb.cfg], ["tacto", coche.tacto], ["vuelve", coche.vuelve], ["hora", tiempo.hora], ["clima", tiempo.clima], ["notas", escuela.notas if escuela else _notas], ["inclinar", coche.inclinar], ["controles", _controles if tactil == null else tactil.orden]]: c.set_value("a", d[0], d[1])
	c.save(CARPETA)

func cargar() -> void:
	var c := ConfigFile.new()
	if c.load(CARPETA) != OK: return
	_con_ajustes = true
	calidad = c.get_value("a", "calidad", 1); coche.espejos.poner_calidad(c.get_value("a", "espejos", 2)); coche.f.modo = c.get_value("a", "modo", 1); asientos = c.get_value("a", "asientos", {"kamiq": c.get_value("a", "asiento2", Vector3.ZERO)}); ultima = clampi(c.get_value("a", "mapa", 0), 0, 16)
	coche.ver_camara = c.get_value("a", "camara", true); coche.montar(c.get_value("a", "auto", "kamiq")); coche.pantalla.asiento = asientos.get(coche.auto, Vector3.ZERO)
	if vr: origen.position = coche.OJO + coche.pantalla.asiento
	else: cam.position = coche.OJO + coche.pantalla.asiento
	_notas = c.get_value("a", "notas", {}); coche.inclinar = c.get_value("a", "inclinar", false); _controles = c.get_value("a", "controles", {}); tiempo.hora = clampi(c.get_value("a", "hora", 0), 0, 2); tiempo.clima = clampi(c.get_value("a", "clima", 0), 0, 2)
	coche.ayuda_sensores = c.get_value("a", "sensores", true); color = c.get_value("a", "color", color); ocupacion = c.get_value("a", "ocupacion", 0.82); coche.grados_usb = c.get_value("a", "grados", 270.0); usb.cfg = c.get_value("a", "volante", {}); coche.poner_tacto(c.get_value("a", "tacto", 1)); coche.vuelve = c.get_value("a", "vuelve", true)

# ------------------------------------------------------------------ bucle
func _physics_process(dt: float) -> void:
	if vr: _mandos(dt)
	elif not pruebas and tactil == null: _teclado(dt)
	for h: Mano in manos: h.fisica(dt)

func _curva(x: float) -> float: return x * x * 0.55 + x * 0.45

func _mandos(dt: float) -> void:
	_t += dt
	if not _centrado and _t > 1.2 and cabeza.transform.origin.length() > 0.0001: _centrado = true; centrar_vista()
	var iz: XRController3D = manos[0].ctl; var de: XRController3D = manos[1].ctl
	var gi := iz.get_float("trigger"); var gd := de.get_float("trigger")
	var st := clampf((-iz.get_vector2("primary").y - 0.12) / 0.8, 0.0, 1.0)
	if iz.is_button_pressed("ax_button"): st = 1.0
	if coche.volante_externo: st = maxf(st, maxf(gi, gd))
	else: coche.f.gas = _curva(gd); coche.f.freno = _curva(gi)
	# al soltar, el embrague sube despacio en la zona donde agarra (el joystick vuelve de golpe)
	coche.f.embrague = move_toward(coche.f.embrague, st, dt * Fisica.ritmo_embrague(coche.f.embrague, st))
	if coche.pantalla.PAG[coche.pantalla.pag] == "Asiento":
		var j := de.get_vector2("primary"); var sube := (1.0 if de.is_button_pressed("by_button") else 0.0) - (1.0 if de.is_button_pressed("ax_button") else 0.0)
		var mv := Vector3(j.x if absf(j.x) > 0.25 else 0.0, sube, -j.y if absf(j.y) > 0.25 else 0.0)
		if mv != Vector3.ZERO: mover_asiento(mv * dt * 0.12); _asiento_sucio = true
		elif _asiento_sucio: _asiento_sucio = false; guardar()
	if iz.is_button_pressed("menu_button"):
		_menu_t += dt
		if _menu_t > 0.5: centrar_vista(); _menu_t = -99.0
	else: _menu_t = 0.0

func _teclado(dt: float) -> void:
	var k := func(a: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) else 0.0
	if not coche.volante_externo:
		coche.f.gas = move_toward(coche.f.gas, k.call(KEY_W) * 0.6, dt * 2.0); coche.f.freno = move_toward(coche.f.freno, k.call(KEY_S) * 0.8, dt * 4.0)
		var g: float = k.call(KEY_A) - k.call(KEY_D)
		_vt = move_toward(_vt, g * 4.2, dt * (9.0 if g != 0.0 else 30.0)); coche.g_volante = clampf(coche.g_volante + _vt * dt, -coche.tope, coche.tope)
	coche.f.embrague = move_toward(coche.f.embrague, k.call(KEY_SHIFT), dt * (6.0 if k.call(KEY_SHIFT) > 0 else 1.2))

func _unhandled_input(e: InputEvent) -> void:
	if vr or pruebas: return
	if tactil and e is InputEventMouse: return            # ya lo atienden los controles táctiles
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		mirar(-e.relative * 0.003)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		tocar_en(e.position)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E: _clic("Llave")
			KEY_SPACE: _clic("FrenoMano")
			KEY_0, KEY_N: coche.meter(0)
			KEY_1: coche.meter(1)
			KEY_2: coche.meter(2)
			KEY_3: coche.meter(3)
			KEY_4: coche.meter(4)
			KEY_5: coche.meter(5)
			KEY_R: coche.meter(-1)
			KEY_L: _clic("MandoLuces")
			KEY_C: poner_vista((vista + 1) % 3)
			KEY_ESCAPE: get_tree().quit()

## toque o clic sobre una pieza del coche
func tocar_en(p: Vector2) -> void:
	if vista != 0: return
	var inv := coche.global_transform.affine_inverse(); var o := inv * cam.project_ray_origin(p); var d := inv.basis * cam.project_ray_normal(p)
	var pt: Transform3D = coche.m["Pantalla"].transform; var n := pt.basis.y.normalized(); var t := (pt.origin - o).dot(n) / d.dot(n)
	var q := coche.tocar_pantalla(o + d * t)
	if q.dentro: coche.pantalla.tocar(q.uv); return
	var mejor := ""; var md := 0.06; var L := coche.asideros(); for b in ["Emergencia", "BotonVentIzq", "BotonVentDer"]: L[b] = [coche.m[b].transform.origin, 0.02]
	for id: String in L:
		var c: Vector3 = L[id][0]; var ds := (c - o - d * (c - o).dot(d)).length()
		if ds < md: md = ds; mejor = id
	_clic(mejor)

func _clic(id: String) -> void:
	match id:
		"Llave":
			if coche.f.encendido: coche.llave = 0.0
			else: coche.llave = 2.0; get_tree().create_timer(1.3).timeout.connect(func(): coche.llave = 1.0)
		"FrenoMano": coche.f.mano = 0.0 if coche.f.mano > 0.4 else 1.0; coche.suena("trinquete", -8.0)
		"MandoLuces": coche.luces = (coche.luces + 1) % 3; coche.suena("boton", -10.0)
		"PalancaIzq": coche.interm = {0: -1, -1: 1, 1: 0}[coche.interm]
		"PalancaDer": coche.limpia = (coche.limpia + 1) % 3
		"Palanca": coche.meter({0: 1, 1: -1, -1: 0}.get(coche.f.marcha, 0))
		"Clima2": coche.clima[1] = 0.0 if coche.clima[1] > 0.5 else coche.clima[1] + 0.34
		"Emergencia", "BotonVentIzq", "BotonVentDer": coche.pulsar(id)

func _process(dt: float) -> void:
	if t_centrar > 0.0:
		var n := ceili(t_centrar); t_centrar -= dt
		if t_centrar <= 0.0: centrar_vista(); coche.suena("bien", -14.0)
		elif ceili(t_centrar) != n: coche.suena("pitido_del", -20.0)
	if not _previas.is_empty() and ResourceLoader.load_threaded_get_status(_previas[0]) == ResourceLoader.THREAD_LOAD_LOADED: _guardadas.append(ResourceLoader.load_threaded_get(_previas.pop_front()))
	var h := coche.f.alto; var gar := h < -2.4 and not en_ciudad
	if gar != en_gar:
		en_gar = gar; tiempo.aplicar()
	var osc := tiempo.hora > 0; coche.de_noche = osc; coche.plafon.visible = gar or osc; coche.plafon.light_energy = 0.8 if gar else 0.13
	var cp := 16 if h > -2.4 or en_ciudad else 32
	coche.poner_capa(cp)
	if cp != _capa_manos:
		_capa_manos = cp
		for n: Mano in manos:
			for v: VisualInstance3D in n.modelo.find_children("*", "VisualInstance3D", true, false): v.layers = cp
	g_ext.visible = not en_ciudad and (h > -2.9 or coche.f.pos.y > -44.0 and coche.f.pos.x < -28.0)
	g_gar.visible = not en_ciudad and (h < -0.6 or (coche.f.pos.x < -26.0 and coche.f.pos.y < 18.0))
	if amb.size() == 2:
		var x := clampf(-h / 3.0, 0.0, 1.0) if not en_ciudad else 0.0; amb[0].volume_db = linear_to_db(maxf(0.001, 1.0 - x * 0.93)) - (24.0 if not campo_puesto else 34.0) + coche.ventana[0] * 9.0; amb[1].volume_db = linear_to_db(maxf(0.001, x)) - 22.0 + coche.ventana[0] * 6.0
	if vista != 0: _camara_fuera(dt)
	_aparcado(dt)

func _aparcado(dt: float) -> void:
	var f := coche.f; var bien := false; var recto := 0.0
	if absf(f.v) < 0.02 and f.mano > 0.5:
		var c := f.pos
		for b: Dictionary in (ciudad.plazas if en_ciudad else plazas):
			if not b.libre or b.nivel != (1 if f.en_garaje() else 0) or b.p.distance_to(c) > 1.6: continue
			var u := Vector2(cos(b.a), sin(b.a)); var w := Vector2(-u.y, u.x); var d: Vector2 = c - b.p
			var da := absf(wrapf(f.yaw - b.yaw, -PI / 2, PI / 2))
			if absf(d.dot(w)) < b.w * 0.5 - 0.78 and absf(d.dot(u)) < maxf(0.45, (b.l - coche.f.LARGO_DEL - coche.f.LARGO_TRAS) * 0.5 + 0.30) and da < 0.14: bien = true; recto = rad_to_deg(da)
	coche.aparcado = bien
	if bien and not apar_antes:
		t_apar += dt
		if t_apar > 0.6: apar_antes = true; coche.suena("bien", -10.0); coche.avisar("¡Bien aparcado!" + ("  Recto como una vela" if recto < 1.5 else ""), 6.0)
	elif not bien: t_apar = 0.0; apar_antes = false
