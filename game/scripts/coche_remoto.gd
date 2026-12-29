class_name CocheRemoto
extends Node3D
## El coche de otro jugador: versión ligera del modelo, con su color, ruedas, luces, claxon, motor y nombre encima.
var mundo: Node3D
var f := Fisica.new(); var hay := false; var auto := ""
var _p := Vector3.ZERO; var _y := 0.0; var _cab := 0.0; var _bal := 0.0; var _v := 0.0; var _dir := 0.0; var _rpm := 0.0; var _l := 0; var _edad := 0.0; var _giro := 0.0; var _yv := 0.0
var _carr: Array = []; var _rue: Array = []; var _int: Array = [[], []]; var _haz: MeshInstance3D; var _txt: Label3D; var _mot: AudioStreamPlayer3D; var _pito: AudioStreamPlayer3D
static var _mat: ShaderMaterial; static var _vid: StandardMaterial3D

func rotulo(n: String) -> void:
	if _txt == null: _txt = Label3D.new(); _txt.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _txt.pixel_size = 0.0045; _txt.font_size = 64; _txt.outline_size = 16; _txt.modulate = Color(1, 1, 1, 0.92); _txt.visibility_range_end = 90.0; _txt.position.y = 2.15; add_child(_txt)
	_txt.text = n

func vestir(n: String, col: Color) -> void:
	var cc := col.linear_to_srgb(); cc.a = 0.5
	if n != auto:
		auto = n if n in Coche.AUTOS else "kamiq"
		for q: Node in get_children(): if q != _txt: remove_child(q); q.queue_free()
		_carr = []; _rue = []; _int = [[], []]; var fi := Coche.ver_ficha(auto); f.ficha(fi)
		if _mat == null:
			_mat = ShaderMaterial.new(); _mat.shader = Equipo.sh("flota"); _mat.set_shader_parameter("atlas", load("res://assets/flota/remoto.png"))
			_vid = StandardMaterial3D.new(); _vid.albedo_color = Color(0.02, 0.025, 0.03, 0.5); _vid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _vid.roughness = 0.04; _vid.metallic_specular = 0.7
		var M := {}; var g: Node = (load("res://assets/r_%s.glb" % auto) as PackedScene).instantiate()
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count(): mi.mesh.surface_set_material(i, _vid if mi.mesh.surface_get_material(i).resource_name.begins_with("vidrio") else _mat)
			M[String(mi.name)] = mi.mesh
		g.free()
		var lej := Equipo.lejos(24.0)
		for q in [["cuerpo", 0.0, lej], ["cuerpo2", lej, 0.0]]: _carr.append(_pieza(M[q[0]], Vector3.ZERO, q[1], q[2], q[0] == "cuerpo2"))
		_carr[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for w: Vector2 in f.RUEDAS: _rue.append(_pieza(M["rueda"], Vector3(w.x, f.RUEDA, -w.y), 0.0, 90.0, false))
		var ojo: Array = fi.ojo; var q := MeshInstance3D.new(); var ps := Gente.sentado("male_adult_05" if auto in ["cla", "mustang"] else "female_adult_05", "conductor"); q.mesh = ps; q.position = Vector3(ojo[0], ojo[1], ojo[2]) - Gente.cabeza(ps) + Vector3(0, 0.02, 0.05); q.visibility_range_end = lej; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q)
		var amb := StandardMaterial3D.new(); amb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; amb.albedo_color = Color(1.25, 0.40, 0.01); var es := SphereMesh.new(); es.radius = 0.045; es.height = 0.09; es.radial_segments = 10; es.rings = 5; es.material = amb
		for i in 4: var x := _pieza(es, Vector3(fi.inter[i][0], fi.inter[i][1], fi.inter[i][2]), 0.0, 90.0, false); x.visible = false; _int[0 if fi.inter[i][0] < 0.0 else 1].append(x)
		_haz = MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(6.0, 12.0); var mh := ShaderMaterial.new(); mh.shader = Equipo.sh("halo"); mh.set_shader_parameter("suelo", 1.0); mh.set_shader_parameter("color", Vector3(0.34, 0.31, 0.25)); pl.material = mh; _haz.mesh = pl; _haz.position = Vector3(0, 0.03, -f.LARGO_DEL - 5.6); _haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _haz.visible = false; add_child(_haz)
		var som := MeshInstance3D.new(); som.mesh = mundo.mancha; som.scale = Vector3(2.6, 1, 5.3); som.position.y = 0.012; som.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(som)
		_mot = _sonido("motor_%s_bajo" % auto, 3.5, 60.0); _pito = _sonido("claxon", 9.0, 90.0); _mot.volume_db = -80.0; _mot.play()
	for x: MeshInstance3D in _carr: x.set_instance_shader_parameter("pintura", cc)
	visible = hay

func _pieza(m: Mesh, p: Vector3, a: float, b: float, _s: bool) -> MeshInstance3D:
	var x := MeshInstance3D.new(); x.mesh = m; x.position = p; x.visibility_range_begin = a; x.visibility_range_end = b; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.layers = 3; add_child(x); return x
func _sonido(n: String, u: float, d: float) -> AudioStreamPlayer3D:
	var w: AudioStreamWAV = (load("res://sonidos/%s.wav" % n) as AudioStreamWAV).duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = w.data.size() / 2
	var a := AudioStreamPlayer3D.new(); a.stream = w; a.unit_size = u; a.max_distance = d; a.position.y = 0.7; add_child(a); return a

func recibe(b: PackedByteArray) -> void:
	_p = Vector3(b.decode_float(0), b.decode_float(4), b.decode_float(8)); _y = b.decode_half(12); _cab = b.decode_half(14); _bal = b.decode_half(16); var v := b.decode_half(18); _dir = b.decode_half(20); _rpm = b.decode_half(22); _l = b.decode_u8(24); _v = v; _edad = 0.0
	var bien: bool = b.decode_u8(25) == mundo.ultima or (b.decode_u8(25) < 3 and mundo.ultima < 3) or (b.decode_u8(25) in [3, 4, 5] and mundo.ultima in [3, 4, 5]) or (b.decode_u8(25) > 5 and mundo.ultima > 5)
	if bien and not hay: f.pos = Vector2(_p.x, _p.z); f.yaw = _y; f.alto = _p.y
	hay = bien; visible = hay

func mover(dt: float) -> void:
	if not hay: f.pos = Vector2(9999, 9999); return
	_edad += dt
	if _edad > 5.0: hay = false; visible = false; return
	# adivina dónde va ahora y se acerca sin tirones
	var e := minf(_edad + 0.03, 0.35); var gi := _v * tan(_dir) / f.BATALLA; var y := _y + gi * e; var u := Vector2(-sin(_y + gi * e * 0.5), -cos(_y + gi * e * 0.5)); var q := Vector2(_p.x, _p.z) + u * _v * e
	var k := 1.0 - exp(-dt * 14.0)
	if f.pos.distance_to(q) > 6.0: f.pos = q; f.yaw = y; f.alto = _p.y
	f.pos = f.pos.lerp(q, k); f.yaw = lerp_angle(f.yaw, y, k); f.alto = lerpf(f.alto, _p.y, k); f.v = _v; f.cabeceo = lerpf(f.cabeceo, _cab, k); f.balanceo = lerpf(f.balanceo, _bal, k); f.direccion = _dir / f.GIRO_MAX
	position = Vector3(f.pos.x, f.alto, f.pos.y); basis = Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.cabeceo) * Basis(Vector3.BACK, f.balanceo)
	_giro = wrapf(_giro - _v / f.RUEDA * dt, -PI, PI)
	for i in 4: var d := i % 2 == 1; _rue[i].basis = Basis(Vector3.UP, (_dir if i < 2 else 0.0) + (PI if d else 0.0)) * Basis(Vector3.RIGHT, -_giro if d else _giro)
	for x: MeshInstance3D in _carr: x.set_instance_shader_parameter("freno", 1.0 if _l & 4 else 0.0); x.set_instance_shader_parameter("faros", 1.0 if (_l & 3) == 2 else 0.0)
	for x: Node3D in _int[0]: x.visible = _l & 8 != 0
	for x: Node3D in _int[1]: x.visible = _l & 16 != 0
	_haz.visible = (_l & 3) == 2; _mot.volume_db = -11.0 if _l & 128 else -80.0; _mot.pitch_scale = clampf(_rpm / 1000.0, 0.3, 4.0)
	if _l & 32 and not _pito.playing: _pito.play()
	elif not _l & 32 and _pito.playing: _pito.stop()
