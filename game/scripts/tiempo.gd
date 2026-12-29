class_name Tiempo
extends Node3D
## Hora y tiempo: día, anochecer o noche; despejado, nublado o lluvia. Reparte los valores a todos los sombreadores.
const HORAS := ["Día", "Anochecer", "Noche"]; const CIELOS := ["Despejado", "Nublado", "Lluvia"]
var mundo: Node3D
var hora := 0; var clima := 0
var noche := 0.0; var nublado := 0.0; var mojado := 0.0; var lluvia := 0.0
var luces_trafico := false
var _gris: Sky; var _oscuro: Sky; var _cortinas: Array = []; var _halos: Dictionary = {}; var _mat_halo: ShaderMaterial; var _luz: OmniLight3D; var _lamparas: Dictionary = {}
var _snd: AudioStreamPlayer; var _snd_techo: AudioStreamPlayer; var _gotas := 0.0; var _mapa := ""

func montar() -> void:
	_gris = _degradado([[0.0, Color(0.20, 0.21, 0.21)], [0.47, Color(0.30, 0.31, 0.32)], [0.53, Color(0.66, 0.69, 0.73)], [1.0, Color(0.50, 0.55, 0.62)]])
	_oscuro = _degradado([[0.0, Color(0.10, 0.09, 0.08)], [0.47, Color(0.22, 0.18, 0.15)], [0.55, Color(0.42, 0.36, 0.36)], [1.0, Color(0.22, 0.32, 0.62)]])
	for i in 3:
		var m := CylinderMesh.new(); var r: float = [2.7, 5.5, 11.0][i]; m.top_radius = r; m.bottom_radius = r; m.height = 7.0; m.cap_top = false; m.cap_bottom = false; m.radial_segments = 24; m.rings = 1
		var s := ShaderMaterial.new(); s.shader = Equipo.sh("lluvia"); s.set_shader_parameter("lejos", float(i)); s.set_shader_parameter("fuerza", [0.9, 1.0, 0.8][i]); s.render_priority = 3 - i
		var q := MeshInstance3D.new(); q.mesh = m; q.material_override = s; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visible = false; q.custom_aabb = AABB(Vector3(-12, -5, -12), Vector3(24, 10, 24)); add_child(q)
		if i != 1 or not Equipo.movil: _cortinas.append(q)
	_mat_halo = ShaderMaterial.new(); _mat_halo.shader = Equipo.sh("halo")
	# una sola luz de verdad que salta a la farola más cercana: ilumina el coche por dentro al pasar
	_luz = OmniLight3D.new(); _luz.omni_range = 11.0; _luz.omni_attenuation = 1.1; _luz.light_color = Color(1.0, 0.76, 0.47); _luz.light_cull_mask = 16; _luz.shadow_enabled = false; _luz.visible = false; add_child(_luz)
	for d in [["lluvia", "_snd"], ["lluvia_techo", "_snd_techo"]]:
		var w: AudioStreamWAV = (load("res://sonidos/%s.wav" % d[0]) as AudioStreamWAV).duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = w.data.size() / 2
		var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = -80.0; add_child(p); set(d[1], p)

func _degradado(L: Array) -> Sky:
	var im := Image.create(8, 128, false, Image.FORMAT_RGBF)
	for y in 128:
		var t := 1.0 - float(y) / 127.0; var c: Color = L[0][1]
		for i in range(1, L.size()): if t >= L[i - 1][0]: c = (L[i - 1][1] as Color).lerp(L[i][1], clampf((t - L[i - 1][0]) / (L[i][0] - L[i - 1][0]), 0, 1))
		for x in 8: im.set_pixel(x, y, c)
	var s := Sky.new(); var p := PanoramaSkyMaterial.new(); p.panorama = ImageTexture.create_from_image(im); s.sky_material = p; s.radiance_size = Sky.RADIANCE_SIZE_64; s.process_mode = Sky.PROCESS_MODE_QUALITY; return s

## farolas de un mapa: `puntos` = Vector3 de cada foco; `tex` = su mapa de luz en el suelo
func farolas(nombre: String, padre: Node3D, puntos: Array, tex: Texture2D, caja: Vector4) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = puntos.size()
	for i in puntos.size(): mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 2.6), puntos[i]))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = _mat_halo; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = noche > 0.1; padre.add_child(n)
	_halos[nombre] = n; _lamparas[nombre] = {"p": puntos, "tex": tex, "caja": caja}

func usar_mapa(nombre: String) -> void:
	_mapa = nombre
	if _lamparas.has(nombre): RenderingServer.global_shader_parameter_set("farolas", _lamparas[nombre].tex); RenderingServer.global_shader_parameter_set("caja_farolas", _lamparas[nombre].caja)

func poner(h: int, c: int) -> void:
	hora = h; clima = c; noche = [0.0, 0.62, 1.0][h]; nublado = 1.0 if c > 0 else 0.0; lluvia = 1.0 if c == 2 else 0.0; mojado = lluvia; luces_trafico = h > 0 or c == 2
	for d in [["noche", noche], ["nublado", nublado], ["mojado", mojado], ["lluvia", lluvia]]: RenderingServer.global_shader_parameter_set(d[0], d[1])
	aplicar()
	for x: Node3D in _halos.values(): x.visible = noche > 0.1
	for q: Ciudad in mundo.mapas.values(): q.trafico.poner_luces(luces_trafico); q.de_noche(noche)
	# al hacerse de noche se encienden las luces solas; se pueden quitar
	if luces_trafico and mundo.coche.luces < 2: mundo.coche.luces = 2
	elif not luces_trafico and mundo.coche.luces == 2: mundo.coche.luces = 0

## cielo, sol, ambiente y niebla según la hora, el tiempo y si se está en el garaje
func aplicar() -> void:
	var e: Environment = mundo.entorno; var gar: bool = mundo.en_gar; var sol: DirectionalLight3D = mundo.sol; var sol2: DirectionalLight3D = mundo.sol2
	var con_sol := hora == 0 and clima == 0
	sol.visible = con_sol or hora == 2 and clima == 0; sol2.visible = sol.visible
	sol.shadow_enabled = con_sol; sol.light_energy = 1.75 if con_sol else 0.035; sol2.light_energy = sol.light_energy * 0.8
	var col := Color(1.0, 0.94, 0.84) if con_sol else Color(0.62, 0.74, 1.0); sol.light_color = col; sol2.light_color = col
	if gar: e.sky = mundo.cielo_gar; e.background_energy_multiplier = 1.0
	elif hora == 0: e.sky = mundo.cielo_ext if clima == 0 else _gris; e.background_energy_multiplier = [1.0, 1.05, 0.85][clima]
	else: e.sky = _oscuro; e.background_energy_multiplier = [0.60, 0.20][hora - 1] * (1.0 if clima == 0 else 1.25)
	var campo: bool = mundo.campo_puesto
	e.fog_enabled = (clima == 2 or campo) and not gar; e.fog_density = 0.0048 if clima == 2 else 0.0007; e.fog_light_energy = 1.0; e.fog_sky_affect = 0.0; e.fog_aerial_perspective = 0.0
	if clima < 2: e.fog_light_color = [Color(0.40, 0.50, 0.66), Color(0.20, 0.15, 0.17), Color(0.012, 0.013, 0.022)][hora] if clima == 0 else [Color(0.46, 0.49, 0.53), Color(0.12, 0.12, 0.15), Color(0.016, 0.016, 0.020)][hora]
	else: e.fog_light_color = [Color(0.42, 0.45, 0.48), Color(0.10, 0.105, 0.14), Color(0.016, 0.016, 0.020)][hora]

func _process(dt: float) -> void:
	var c: Coche = mundo.coche; var gar: bool = mundo.en_gar
	var cam: Camera3D = mundo.cabeza if mundo.vr else mundo.cam; var llueve := lluvia > 0.5 and not gar
	for q: MeshInstance3D in _cortinas:
		q.visible = llueve
		if llueve: q.global_position = cam.global_position; (q.material_override as ShaderMaterial).set_shader_parameter("vel", Vector3(-sin(c.f.yaw), 0, -cos(c.f.yaw)) * c.f.v)
	c.f.mu = 0.72 if lluvia > 0.5 and not c.f.en_garaje() else 1.02
	_gotas = move_toward(_gotas, 1.0 if llueve else 0.0, dt * (0.25 if llueve else 0.12)); c.poner_gotas(_gotas)
	var fuera: float = 0.35 + 0.65 * maxf(c.ventana[0], c.ventana[1]) if mundo.vista == 0 else 1.0
	for d in [[_snd, fuera * 0.55], [_snd_techo, 0.55 if mundo.vista == 0 else 0.0]]:
		var p: AudioStreamPlayer = d[0]; var v: float = d[1] if llueve else 0.0; var a := db_to_linear(p.volume_db); a = lerpf(a, v, minf(1.0, dt * 3.0)); p.volume_db = linear_to_db(maxf(a, 0.0001))
		if v > 0.0 and not p.playing: p.play(randf() * 3.0)
		elif v == 0.0 and a < 0.002 and p.playing: p.stop()
	_luz.visible = noche > 0.3 and not gar and _lamparas.has(_mapa)
	if _luz.visible:
		var md := 1e9; var mejor := Vector3.ZERO; var yo := c.position
		for p: Vector3 in _lamparas[_mapa].p:
			var d := p.distance_squared_to(yo)
			if d < md: md = d; mejor = p
		# suaviza el salto de una farola a otra
		var k := clampf(1.0 - sqrt(md) / 11.0, 0.0, 1.0); _luz.position = mejor; _luz.light_energy = noche * 1.5 * smoothstep(0.0, 0.25, k)
