class_name Ciudad
extends Node3D
## La ciudad: calles, edificios, árboles, semáforos y coches aparcados. El tráfico va en trafico.gd.
var mundo: Node3D
var base := "ciudad"             # "ciudad" o "campo" (carretera con cuestas)
var campo := false
var grande := false            # mapa por trozos: el tráfico y la gente se reciclan cerca del jugador
var d: Dictionary = {}
var trafico: Trafico; var gente: Gente
var plazas: Array = []
var cajas_fijas: Array = []
var coches_n: Array = []
var alturas: PackedByteArray
var luces: Dictionary = {}        # "x,y" -> [[rojo, ámbar, verde] fase 0, [..] fase 1]
var t_sem := 0.0

func montar() -> void:
	campo = base == "campo"
	d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/%s.json" % base))
	alturas = FileAccess.get_file_as_bytes("res://assets/%s_alturas.bin" % base)
	var kit := ShaderMaterial.new(); kit.shader = Equipo.sh("ciudad")
	for k in ["c", "n", "a"]: kit.set_shader_parameter("pila_" + k, load("res://tex/pila_%s.png" % {"c": "diff", "n": "nor", "a": "arm"}[k]))
	if not campo: kit.set_shader_parameter("luz", load("res://assets/ciudad_luz.png"))
	kit.set_shader_parameter("luz_caja", Vector4(d.luz[0], d.luz[1], d.luz[2], d.luz[3]))
	var pin := kit.duplicate(); pin.render_priority = 1
	var rot := StandardMaterial3D.new(); rot.albedo_texture = load("res://tex/rotulos.png" if not campo else "res://tex/rotulos_campo.png"); rot.roughness = 0.45; rot.emission_enabled = true; rot.emission_texture = rot.albedo_texture; rot.emission_energy_multiplier = 0.12; rot.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var sen := rot.duplicate(); sen.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED; sen.emission_energy_multiplier = 0.05
	var vid := ShaderMaterial.new(); vid.shader = Equipo.sh("vidrio_ciudad")
	var rej := ShaderMaterial.new(); rej.shader = Equipo.sh("reja")
	var M := {"kit": kit, "pintura": pin, "rotulo": rot, "senal": sen, "vidrio": vid, "reja": rej}
	var g: Node3D = (load("res://assets/%s.glb" % base) as PackedScene).instantiate()
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).get_slice("_", 0); mi.get_parent().remove_child(mi); mi.owner = null; add_child(mi); mi.layers = 1
		if n == "sombra": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; continue
		mi.set_surface_override_material(0, M[n]); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n == "reja": mi.visibility_range_end = Equipo.lejos(75.0)
		if n == "senal": mi.visibility_range_end = Equipo.lejos(130.0)
	g.free()
	for o: Array in d.obs: cajas_fijas.append({"c": Vector2(o[0], -o[1]), "h": Vector2(o[2], o[3]), "a": -o[4], "n": 0})
	for t: Array in d.arbol: mundo.arbol(self, Vector3(t[0], t[2] - 0.05, -t[1]), fposmod(t[0] * 1.7 + t[1], TAU), t[3])
	var foc := []
	for t: Array in d.farola: var es := 1.15 if t.size() < 5 else 1.35; mundo.farola(self, Vector3(t[0], t[2], -t[1]), t[3], es); foc.append(Vector3(t[0], t[2] + 3.48 * es, -t[1]))
	if campo: _bosque()
	mundo.tiempo.farolas(base, self, foc, load("res://assets/farolas_%s.png" % base), Vector4(d.luz[0], d.luz[1], d.luz[2], d.luz[3])); mat_rot = rot; mat_sen = sen
	for b: Dictionary in d.bays:
		plazas.append({"p": Vector2(b.x, -b.y), "a": -float(b.h), "w": float(b.w), "l": float(b.l), "t": b.t, "h": float(b.z), "zona": "ciudad", "nivel": 0, "libre": true, "yaw": float(b.h) - PI / 2})
	_semaforos()
	trafico = Trafico.new(); trafico.ciudad = self; if campo: trafico.N = 6 if Equipo.movil else 12
	add_child(trafico); trafico.preparar(); trafico.poner_luces(mundo.tiempo.luces_trafico); de_noche(mundo.tiempo.noche)
	gente = Gente.new(); gente.ciudad = self; add_child(gente); gente.preparar(); trafico.enlazar_pasos(gente.X)

var mat_rot: StandardMaterial3D; var mat_sen: StandardMaterial3D
func de_noche(n: float) -> void:
	mat_rot.emission_energy_multiplier = lerpf(0.12, 0.95, n); mat_sen.emission_energy_multiplier = lerpf(0.05, 0.10, n)

# ------------------------------------------------------------------ semáforos
func _semaforos() -> void:
	for s: Array in d.semaforos:
		var k := "%d,%d" % [s[4], s[5]]; var fase := int(s[3])
		if not luces.has(k): luces[k] = [_tres(), _tres()]
		poste(s, luces[k][fase], 0.14)

var _negro: StandardMaterial3D; var _gris: StandardMaterial3D
func poste(s: Array, L: Array, y: float) -> Node3D:
	if _negro == null: _negro = StandardMaterial3D.new(); _negro.albedo_color = Color(0.03, 0.035, 0.03); _negro.roughness = 0.5; _gris = StandardMaterial3D.new(); _gris.albedo_color = Color(0.36, 0.38, 0.36); _gris.roughness = 0.45; _gris.metallic = 0.4
	var negro := _negro; var gris := _gris
	if true:
		var n := Node3D.new(); n.position = Vector3(s[0], y, -s[1]); n.rotation.y = s[2] - PI / 2 + PI; add_child(n)     # mira hacia el coche que llega
		var add := func(me: Mesh, p: Vector3, m: Material) -> MeshInstance3D: var q := MeshInstance3D.new(); q.mesh = me; q.position = p; q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(q); return q
		var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.065; c.height = 3.4; c.radial_segments = 10; c.rings = 1; add.call(c, Vector3(0, 1.7, 0), gris)
		for alto in [[2.95, 1.0], [1.55, 0.42]]:            # cabeza grande y repetidor a la altura del coche
			var e: float = alto[1]; var b := BoxMesh.new(); b.size = Vector3(0.30, 0.86, 0.20) * e; add.call(b, Vector3(0, alto[0], 0.10 * e + 0.05), negro)
			for i in 3:
				var l := CylinderMesh.new(); l.top_radius = 0.10 * e; l.bottom_radius = 0.10 * e; l.height = 0.012; l.radial_segments = 18; l.rings = 1
				var q: MeshInstance3D = add.call(l, Vector3(0, alto[0] + (0.27 - i * 0.27) * e, 0.205 * e + 0.05), L[i]); q.rotation.x = PI / 2
				var v := BoxMesh.new(); v.size = Vector3(0.24, 0.012, 0.16) * e; add.call(v, Vector3(0, alto[0] + (0.385 - i * 0.27) * e, 0.27 * e + 0.05), negro)
		return n
	return null

func _tres() -> Array:
	var r := []
	for c in [Color(1, 0.05, 0.03), Color(1, 0.55, 0.03), Color(0.05, 1, 0.42)]:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b) * 0.10; m.roughness = 0.3; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.0; r.append(m)
	return r

const VERDE := 13.0; const AMBAR := 3.0; const ROJO := 1.6
## 0 rojo, 1 ámbar, 2 verde
func estado(k: String, fase: int) -> int:
	var c := (VERDE + AMBAR + ROJO); var t := fposmod(t_sem + float(k.hash() % 100) * 0.13, c * 2.0)
	if int(t / c) != fase: return 0
	t = fposmod(t, c); return 2 if t < VERDE else (1 if t < VERDE + AMBAR else 0)

## segundos que faltan para que esa fase se ponga verde
func falta_verde(k: String, fase: int) -> float:
	var c := (VERDE + AMBAR + ROJO); var t := fposmod(t_sem + float(k.hash() % 100) * 0.13, c * 2.0); return fposmod(fase * c - t, c * 2.0)

func _process(dt: float) -> void:
	if not visible: return
	t_sem += dt
	for k: String in luces:
		for f in 2:
			var e := estado(k, f)
			for i in 3: (luces[k][f][i] as StandardMaterial3D).emission_energy_multiplier = 4.5 if i == e else 0.0      # 0 rojo, 1 ámbar, 2 verde

# ------------------------------------------------------------------ coches aparcados
func barajar() -> void:
	for n in coches_n: n.queue_free()
	coches_n.clear()
	var r: Dictionary = mundo.colocar_aparcados(plazas, self, coches_n, 0.80)
	mundo.coche.f.cajas = cajas_fijas + r.cajas; mundo.coche.f.actualizar_cercanas()
	trafico.repartir()

## árboles lejanos: sólo la copa y el tronco sencillos, todos juntos por zonas
func _bosque() -> void:
	mundo.arbol(self, Vector3(d.arbol[0][0], d.arbol[0][2] - 0.05, -d.arbol[0][1]), 0.0, 1.2)
	var Z := {}; var i := 0
	for t: Array in d.lejos:
		i += 1
		if Equipo.movil and i % 3 != 0: continue
		var k := Vector2i(int(floor(t[0] / 280.0)), int(floor(t[1] / 280.0)))
		if not Z.has(k): Z[k] = []
		Z[k].append(Transform3D(Basis(Vector3.UP, fposmod(t[0] * 1.7, TAU)).scaled(Vector3.ONE * float(t[3])), Vector3(t[0], t[2] - 0.1, -t[1])))
	for k in Z:
		for n in ["hojas_l2", "tronco_l2"]:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mundo._arb[n]; mm.instance_count = Z[k].size()
			for j in Z[k].size(): mm.set_instance_transform(j, Z[k][j])
			var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = 700.0 if n == "hojas_l2" else 260.0; add_child(q)

func alto(p: Vector2) -> float:
	if not campo: return 0.0
	var f: Fisica = mundo.coche.f
	return f.relieve(p) if f.monte else 0.0

func activar(si: bool) -> void:
	visible = si; process_mode = Node.PROCESS_MODE_INHERIT if si else Node.PROCESS_MODE_DISABLED
	var f: Fisica = mundo.coche.f; f.ciudad = si; f.moviles = trafico.cajas if si else []
	f.monte = si and campo
	if si:
		f.alturas = alturas; f.alt_o = Vector2(d.alt[0], d.alt[1]); f.alt_e = d.alt[2]; f.alt_w = int(d.alt[3]); f.alt_h = int(d.alt[4])
		if campo: f.alt_z0 = d.alt[5]; f.alt_z1 = d.alt[6]
	for q in trafico.sonidos: if si and not q.playing: q.play()
