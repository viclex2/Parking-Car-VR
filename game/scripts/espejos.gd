class_name Espejos
extends Node3D
## Tres espejos y la cámara trasera, cada uno con su propia vista. Se turnan para no cargar la gráfica.

var coche: Coche
var ojo: Node3D                 # cámara del jugador
var vistas: Array = []          # {n, vp, cam, w, h, k}
var camara_tras: Camera3D
var vp_tras: SubViewport
var pausa := false
var calidad := 1 if Equipo.movil else 2                # 0 apagados, 1 baja, 2 media, 3 alta
var turno := 0; var _paso := 0

func _ready() -> void:
	for d in [["EspejoIntCristal", 0.238, 0.0645, 1.0], ["EspejoIzq", 0.1844, 0.154, 1.6], ["EspejoDer", 0.1844, 0.154, 1.8]]:
		var vp := SubViewport.new(); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.msaa_3d = Viewport.MSAA_DISABLED if Equipo.movil else Viewport.MSAA_2X; vp.positional_shadow_atlas_size = 0
		add_child(vp)
		var c := Camera3D.new(); c.keep_aspect = Camera3D.KEEP_HEIGHT; vp.add_child(c)
		c.cull_mask = 0xFFFFF & ~(1 << 9) & ~(1 << 12); vp.mesh_lod_threshold = 3.0
		var mt := ShaderMaterial.new(); mt.shader = Equipo.sh("espejo"); mt.set_shader_parameter("imagen", vp.get_texture())
		vistas.append({"n": d[0], "vp": vp, "cam": c, "w": d[1], "h": d[2], "k": d[3], "mt": mt})
	vp_tras = SubViewport.new(); vp_tras.size = Vector2i(516, 414) if Equipo.movil else Vector2i(688, 552); vp_tras.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp_tras.msaa_3d = Viewport.MSAA_DISABLED if Equipo.movil else Viewport.MSAA_2X; add_child(vp_tras)
	camara_tras = Camera3D.new(); camara_tras.fov = 82.0; camara_tras.near = 0.03; camara_tras.far = 90.0; camara_tras.cull_mask = 0xFFFFF & ~(1 << 12); vp_tras.mesh_lod_threshold = 3.0; vp_tras.add_child(camara_tras)
	# los cristales pegados a la carcasa: el espejo en sí se ve en capa 1 y 2
	enganchar()
	coche.pantalla.imagen_tras = vp_tras.get_texture()

func enganchar() -> void:
	for v: Dictionary in vistas:
		var mi: MeshInstance3D = coche.m[v.n]; mi.material_override = v.mt if calidad > 0 else _cromo()
		if v.n != "EspejoIntCristal": var t: Array = coche.ficha.espejos[v.n]; v.w = t[0]; v.h = t[1]
	poner_calidad(calidad)

var _cr: StandardMaterial3D
func _cromo() -> Material:
	## espejo apagado: refleja sólo el cielo
	if _cr == null: _cr = StandardMaterial3D.new(); _cr.metallic = 1.0; _cr.roughness = 0.12; _cr.albedo_color = Color(0.55, 0.58, 0.60)
	return _cr

func poner_calidad(q: int) -> void:
	calidad = q
	for v: Dictionary in vistas: if coche.m.has(v.n): coche.m[v.n].material_override = v.mt if q > 0 else _cromo()
	var a: int = ([64, 288, 400, 560] if Equipo.movil else [64, 384, 640, 960])[q]
	for v: Dictionary in vistas:
		v.vp.size = Vector2i(a if v.n != "EspejoIntCristal" else int(a * 1.35), int(a * v.h / v.w * (1.0 if v.n != "EspejoIntCristal" else 1.35)))
		if q == 0: v.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _process(_dt: float) -> void:
	if ojo == null: return
	var mv := Equipo.movil
	turno += 1
	if calidad > 0 and not pausa and (calidad == 3 or turno % (2 if not mv or calidad == 2 else 3) == 0):
		var mir := -ojo.global_basis.z
		var cand: Array = []
		for v: Dictionary in vistas:
			var nodo: Node3D = coche.m[v.n]
			var d := (nodo.global_position - ojo.global_position)
			if mir.angle_to(d) < deg_to_rad(68.0): cand.append(v)
		if not cand.is_empty():
			_paso += 1; _ver(cand[_paso % cand.size()])
	if coche.f.marcha == -1 and coche.llave >= 1.0 and coche.ver_camara and turno % 3 == 1:
		camara_tras.global_transform = coche.global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-32.0)), Coche._v3(coche.ficha.camara))
		vp_tras.render_target_update_mode = SubViewport.UPDATE_ONCE

func _ver(v: Dictionary) -> void:
	var nodo: Node3D = coche.m[v.n]; var c: Camera3D = v.cam
	var b := nodo.global_basis.orthonormalized()
	var n := b.y; var arriba := -b.z; var centro := nodo.global_position
	if v.n != "EspejoIntCristal":
		# el cristal del retrovisor va orientado dentro de la carcasa: se calcula para ver la carretera
		var bc := coche.global_basis; var lado := -1.0 if v.n == "EspejoIzq" else 1.0
		var atras := (bc * Vector3(lado * 0.10, -0.10, 1.0)).normalized()
		var al_ojo = (coche.global_transform * (coche.OJO + coche.pantalla.asiento) - centro).normalized()
		var n0 = (atras + al_ojo).normalized()
		var giro = (coche.m[v.n].basis * coche.base[v.n].basis.inverse()).orthonormalized()
		n = (bc * giro * bc.inverse() * n0).normalized(); arriba = (arriba - n * arriba.dot(n)).normalized()
	var d := (ojo.global_position - centro).dot(n)
	if d < 0.03: return
	var e := ojo.global_position - n * 2.0 * d
	var x := arriba.cross(-n).normalized() * -1.0
	# cámara mirando hacia n: eje z de la cámara = -n
	var zc := -n; var yc := arriba; var xc := yc.cross(zc).normalized()
	c.global_transform = Transform3D(Basis(xc, yc, zc), e)
	var r := centro - e
	var k: float = v.k
	# el plano cercano va un poco por delante del cristal para no ver la propia carcasa
	var nn := d + (0.012 if v.n == "EspejoIntCristal" else 0.055); var q := nn / d
	c.set_frustum(v.h * k * q, Vector2(r.dot(xc), r.dot(yc)) * q, nn, 65.0 if Equipo.movil else 130.0)
	v.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
