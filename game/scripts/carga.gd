class_name Carga
extends CanvasLayer
## Pantalla de carga: sale al abrir el juego y al viajar a otro mapa. En la pantalla ocupa todo; con gafas es un cartel delante de los ojos.
const CONSEJOS := ["Aparcar en línea: ponte a la altura del coche de delante y gira a tope cuando veas su esquina en la ventanilla de atrás.", "Aparcar en batería marcha atrás es más fácil: ves mejor al salir.", "Suelta el embrague despacio hasta notar que el coche quiere andar, y entonces da gas.", "Mira por los tres espejos antes de mover el volante.", "En una cuesta, freno de mano puesto, embrague en su punto, gas y suelta la palanca.", "Dentro de la rotonda tienes preferencia; para entrar, cede el paso.", "«Recolocar» te devuelve al punto de salida si te quedas atascado.", "Puedes ordenar los controles del móvil a tu gusto desde los ajustes.", "Si conectas un volante, lo que le falte lo puedes seguir haciendo con las manos."]
var vr := false; var camara: Callable                       # con gafas: devuelve la cámara que se esté usando
var _val := 0.0; var _meta := 0.0; var _titulo := ""; var _texto := "Cargando"; var _tip := ""; var _d: Control; var _img: TextureRect; var _raiz: Control
var _tabla: Node3D; var _rig: XROrigin3D; var _giro := INF; var _alfa := 1.0; var _mq: StandardMaterial3D; var _mb: StandardMaterial3D; var _t := 0.0

func montar(con_gafas: bool, titulo := "APARCAR VR", con_rig := false) -> void:
	vr = con_gafas; _titulo = titulo; layer = 100; process_mode = Node.PROCESS_MODE_ALWAYS; _tip = CONSEJOS.pick_random()
	_raiz = Control.new(); _raiz.set_anchors_preset(Control.PRESET_FULL_RECT); _raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_img = TextureRect.new(); _img.set_anchors_preset(Control.PRESET_FULL_RECT); _img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/carga.jpg"): _img.texture = load("res://assets/carga.jpg")
	_raiz.add_child(_img); _d = Control.new(); _d.set_anchors_preset(Control.PRESET_FULL_RECT); _d.mouse_filter = Control.MOUSE_FILTER_IGNORE; _d.draw.connect(_pinta); _raiz.add_child(_d)
	if not vr: add_child(_raiz); return
	var v := SubViewport.new(); v.size = Vector2i(1280, 720); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; v.disable_3d = true; add_child(v); v.add_child(_raiz)
	_tabla = Node3D.new(); add_child(_tabla)
	var b := MeshInstance3D.new(); var e := SphereMesh.new(); e.radius = 6.0; e.height = 12.0; b.mesh = e; _mb = StandardMaterial3D.new(); _mb.albedo_color = Color(0.012, 0.016, 0.024); _mb.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := MeshInstance3D.new(); var c := QuadMesh.new(); c.size = Vector2(2.5, 1.406); q.mesh = c; q.position.z = -2.3; _mq = StandardMaterial3D.new(); _mq.albedo_texture = v.get_texture()
	for m: StandardMaterial3D in [_mb, _mq]: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.no_depth_test = true; m.disable_fog = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.render_priority = 125 if m == _mb else 126
	b.material_override = _mb; q.material_override = _mq; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.cast_shadow = b.cast_shadow; b.sorting_offset = 50.0; q.sorting_offset = 60.0; _tabla.add_child(b); _tabla.add_child(q)
	if con_rig: _rig = XROrigin3D.new(); var ca := XRCamera3D.new(); ca.near = 0.04; ca.far = 60.0; _rig.add_child(ca); add_child(_rig); _rig.current = true; ca.current = true

func soltar_rig() -> void:
	if _rig: _rig.queue_free(); _rig = null; _giro = INF

func _process(dt: float) -> void:
	_t += dt; _val = move_toward(lerpf(_val, _meta, minf(1.0, dt * 5.0)), _meta, dt * 0.05); _d.queue_redraw()
	if vr:
		var ca := get_viewport().get_camera_3d()
		if ca:
			var y := ca.global_rotation.y
			if _giro == INF: _giro = y
			elif absf(angle_difference(_giro, y)) > 0.6: _giro = lerp_angle(_giro, y, minf(1.0, dt * 3.0))
			_tabla.global_transform = Transform3D(Basis(Vector3.UP, _giro), ca.global_position)

func _pinta() -> void:
	if _d.size.y < 80.0: return
	var s := _d.size; var u := minf(s.x / 1280.0, s.y / 720.0); var f := ThemeDB.fallback_font; var m := 56.0 * u; var w := s.x - m * 2.0
	if _img.texture == null: _d.draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.07, 0.10))
	_d.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.42), Vector2(s.x, s.y * 0.42), s, Vector2(0, s.y)]), PackedColorArray([Color(0.01, 0.015, 0.025, 0.0), Color(0.01, 0.015, 0.025, 0.0), Color(0.01, 0.015, 0.025, 0.93), Color(0.01, 0.015, 0.025, 0.93)]))
	_d.draw_string(f, Vector2(m, s.y - 150.0 * u), _titulo, HORIZONTAL_ALIGNMENT_LEFT, w, int(58 * u), Color.WHITE)
	_d.draw_string(f, Vector2(m, s.y - 104.0 * u), _texto + ".".repeat(1 + int(_t * 2.0) % 3), HORIZONTAL_ALIGNMENT_LEFT, w * 0.7, int(23 * u), Color(0.80, 0.86, 0.94))
	_d.draw_string(f, Vector2(m, s.y - 104.0 * u), "%d %%" % int(_val * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, w, int(23 * u), Color(0.80, 0.86, 0.94))
	var b := Rect2(m, s.y - 88.0 * u, w, 10.0 * u); var e := StyleBoxFlat.new(); e.set_corner_radius_all(int(5 * u)); e.bg_color = Color(1, 1, 1, 0.18); _d.draw_style_box(e, b)
	if _val > 0.01: var g := e.duplicate() as StyleBoxFlat; g.bg_color = Color(1.0, 0.62, 0.12); _d.draw_style_box(g, Rect2(b.position, Vector2(maxf(b.size.y, w * _val), b.size.y)))
	_d.draw_multiline_string(f, Vector2(m, s.y - 48.0 * u), _tip, HORIZONTAL_ALIGNMENT_LEFT, w, int(19 * u), 2, Color(0.72, 0.77, 0.84))

## avanza la barra y deja que se vea antes de seguir
func paso(hasta: float, texto: String) -> void:
	_meta = maxf(_meta, hasta); _texto = texto
	for i in 2: await get_tree().process_frame

## carga archivos en segundo plano moviendo la barra; se devuelven para que no se borren hasta usarlos
func precargar(L: Array, hasta: float, texto: String) -> Array:
	_texto = texto; var P := []; var a := _meta; var r := []
	for q: String in L: if ResourceLoader.exists(q) and ResourceLoader.load_threaded_request(q) == OK: P.append(q)
	while true:
		var n := 0.0; var faltan := false
		for q: String in P:
			var g := []; var e := ResourceLoader.load_threaded_get_status(q, g)
			if e == ResourceLoader.THREAD_LOAD_IN_PROGRESS: faltan = true; n += g[0]
			else: n += 1.0
		_meta = maxf(_meta, lerpf(a, hasta, n / maxf(1.0, P.size())))
		if not faltan: break
		await get_tree().process_frame
	for q: String in P: if ResourceLoader.load_threaded_get_status(q) == ResourceLoader.THREAD_LOAD_LOADED: r.append(ResourceLoader.load_threaded_get(q))
	return r

func fin() -> void:
	_meta = 1.0; _texto = "Listo"
	for i in 6: await get_tree().process_frame                    # aquí se preparan los sombreadores sin que se vea
	var t := 0.0
	while t < 0.35:
		t += get_process_delta_time(); var k := clampf(1.0 - t / 0.35, 0.0, 1.0); _raiz.modulate.a = k
		if vr: _mb.albedo_color.a = k; _mq.albedo_color.a = k
		await get_tree().process_frame
	queue_free()
