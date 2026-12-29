class_name Red
extends Node
## Multijugador en la misma red (wifi o cable) entre PC, Quest 3 y Android. Uno crea la partida; los demás la ven solos y entran.
## El que la crea manda en el mapa, los coches aparcados, el tráfico, los peatones, los semáforos y el tiempo.
const PROTO := 16                      # sólo se juntan los que llevan la misma versión del juego
const P_JUEGO := 47800; const P_BUSCA := 47801; const MAX := 8
var mundo: Node3D; var coche: Coche
var modo := 0                          # 0 fuera, 1 la he creado yo, 2 he entrado en la de otro
var nombre := "Jugador"
var J: Dictionary = {}                 # id -> {n, auto, col, movil, c: CocheRemoto}
var vistas: Dictionary = {}            # ip -> {n, m, c, v, t}
var _busca := PacketPeerUDP.new(); var _resp := PacketPeerUDP.new(); var _buscando := false
var _t_busca := 0.0; var _t_est := 0.0; var _t_traf := 0.0; var _t_gente := 0.0; var _semilla := 0; var _conectando := 0.0; var _tic := 0; var _listo := false
var ligera := false                    # hay algún móvil o unas Quest sueltas: menos tráfico para todos

func _ready() -> void:
	name = "Red"; nombre = _mi_nombre()
	multiplayer.peer_connected.connect(_entra); multiplayer.peer_disconnected.connect(_sale)
	multiplayer.connected_to_server.connect(func(): _conectando = 0.0; modo = 2; _hola.rpc_id(1, _ficha()))
	multiplayer.connection_failed.connect(func(): coche.avisar("No se ha podido entrar en la partida"); salir(false))
	multiplayer.server_disconnected.connect(func(): coche.avisar("Se ha cerrado la partida", 7.0); salir(false))

func _mi_nombre() -> String:
	if Equipo.movil: return "Quest" if mundo.vr else OS.get_model_name().substr(0, 14)
	var u := OS.get_environment("USERNAME"); return (u if u != "" else "PC").substr(0, 14)

func activa() -> bool: return modo > 0 or _conectando > 0.0
func manda() -> bool: return modo != 2
func _ficha() -> Dictionary: return {"n": nombre, "auto": coche.auto, "col": mundo.color, "movil": Equipo.movil, "v": PROTO}

# ------------------------------------------------------------------ crear, buscar, entrar y salir
func crear() -> void:
	salir(false); if mundo.escuela.estado != "": mundo.escuela.parar()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(P_JUEGO, MAX - 1) != OK: coche.avisar("No puedo crear la partida: ¿hay otra abierta en este aparato?", 7.0); return
	multiplayer.multiplayer_peer = p; modo = 1; J = {1: _ficha()}; _listo = true
	_resp = PacketPeerUDP.new(); _resp.set_broadcast_enabled(true); _resp.bind(P_BUSCA); _nuevo_mundo(); coche.avisar("Partida creada: los demás ya la pueden ver", 7.0); coche.suena("bien", -12.0)

## mientras se mira la página, pregunta por la red quién tiene partida abierta
func buscar(dt: float) -> void:
	if modo != 0 or _conectando > 0.0: return
	if not _buscando: _busca = PacketPeerUDP.new(); _busca.set_broadcast_enabled(true); _buscando = _busca.bind(0) == OK; _t_busca = 0.0
	_t_busca -= dt
	if _t_busca <= 0.0:
		_t_busca = 2.0; var m := ("APARCAR? %d" % PROTO).to_utf8_buffer(); _pregunta("255.255.255.255", m); _pregunta("127.0.0.1", m)
		for ip: String in IP.get_local_addresses():
			var q := ip.split(".")
			if q.size() != 4 or q[0] == "127" or q[0] == "169": continue
			var red := "%s.%s.%s." % [q[0], q[1], q[2]]; _pregunta(red + "255", m)
			# algunos routers se comen los avisos generales: se pregunta también uno por uno
			for k in range(1, 255): _pregunta(red + str(k), m)
	while _busca.get_available_packet_count() > 0:
		var b := _busca.get_packet(); var d: Variant = JSON.parse_string(b.get_string_from_utf8()); var ip := _busca.get_packet_ip()
		if d is Dictionary and d.get("j") == "AparcarVR":
			var ya := false
			for o: String in vistas: if vistas[o].id == d.id and o != ip: ya = vistas[o].t > 0.0
			if not ya: vistas[ip] = {"id": d.id, "n": str(d.n), "m": int(d.m), "c": int(d.c), "v": int(d.v), "t": 5.0}
	for ip: String in vistas.keys():
		vistas[ip].t -= dt
		if vistas[ip].t <= 0.0: vistas.erase(ip)

func _pregunta(ip: String, m: PackedByteArray) -> void: _busca.set_dest_address(ip, P_BUSCA); _busca.put_packet(m)

func entrar(ip: String) -> void:
	if mundo.escuela.estado != "": mundo.escuela.parar()
	if vistas.has(ip) and vistas[ip].v != PROTO: coche.avisar("Esa partida es de otra versión del juego: poned la misma", 7.0); return
	salir(false); var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, P_JUEGO) != OK: coche.avisar("No se ha podido entrar"); return
	multiplayer.multiplayer_peer = p; _conectando = 8.0; _listo = false; coche.avisar("Entrando…", 8.0)

func salir(avisa := true) -> void:
	for id: int in J: if J[id].get("c"): J[id].c.queue_free()
	J = {}; var antes := modo; modo = 0; _conectando = 0.0; _resp.close(); _busca.close(); _buscando = false; vistas = {}; ligera = false
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer: multiplayer.multiplayer_peer.close(); multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for q: Ciudad in mundo.mapas.values(): q.trafico.dirigido = false; q.gente.dirigida = false; q.trafico.activos(99); q.gente.activos(99)
	if antes > 0 and avisa: coche.avisar("Has salido de la partida")
	if antes == 2 and mundo.en_ciudad: mundo.ciudad.trafico.repartir()

func _entra(_id: int) -> void: pass
func _sale(id: int) -> void:
	if J.has(id):
		coche.avisar("%s se ha ido" % J[id].n)
		if J[id].get("c"): J[id].c.queue_free()
		J.erase(id); _cuenta()

# ------------------------------------------------------------------ mensajes
@rpc("any_peer", "call_remote", "reliable")
func _hola(f: Dictionary) -> void:
	if modo != 1: return
	var id := multiplayer.get_remote_sender_id()
	if int(f.get("v", 0)) != PROTO: _fuera.rpc_id(id, "Las versiones del juego no coinciden"); return
	_apunta(id, f); var L := {}
	for k: int in J: var d: Dictionary = J[k].duplicate(); d.erase("c"); L[k] = d
	_lista.rpc(L); _cuenta(); _mundo_a(id); coche.avisar("%s ha entrado" % J[id].n, 5.0); coche.suena("bien", -14.0)

func _apunta(id: int, f: Dictionary) -> void:
	if J.has(id) and J[id].get("c"): J[id].c.vestir(f.auto, f.col); f["c"] = J[id].c
	f["n"] = str(f.n).substr(0, 14); J[id] = f
	if id != multiplayer.get_unique_id() and not f.get("c"):
		var c := CocheRemoto.new(); c.mundo = mundo; mundo.add_child(c); c.vestir(f.auto, f.col); c.rotulo(f.n); f["c"] = c

@rpc("authority", "call_remote", "reliable")
func _lista(L: Dictionary) -> void:
	for id: int in J.keys(): if not L.has(id) and J[id].get("c"): J[id].c.queue_free(); J.erase(id)
	for id: int in L: _apunta(id, L[id])
	_cuenta()

@rpc("authority", "call_remote", "reliable")
func _fuera(m: String) -> void: coche.avisar(m, 8.0); salir(false)

## al cambiar de coche o de color
func cambio() -> void:
	if modo == 0: return
	J[multiplayer.get_unique_id()] = _ficha(); _yo.rpc(_ficha())
@rpc("any_peer", "call_remote", "reliable")
func _yo(f: Dictionary) -> void: var id := multiplayer.get_remote_sender_id(); if J.has(id): _apunta(id, f)

func _cuenta() -> void:
	ligera = false
	for id: int in J: if J[id].movil: ligera = true
	for q: Ciudad in mundo.mapas.values(): _ajusta(q)

func _ajusta(q: Ciudad) -> void:
	q.trafico.activos((6 if q.campo else 12) if ligera else 99); q.gente.activos(11 if ligera else 99); q.trafico.dirigido = modo == 2; q.gente.dirigida = modo == 2

## el anfitrión cambia de mapa, de huecos o de hora: se lo dice a todos
func _nuevo_mundo() -> void:
	_semilla = randi() % 1000000; sembrar(); mundo.barajar()
	for id in multiplayer.get_peers(): _mundo_a(id)
	_cuenta()
func sembrar() -> void: if modo > 0: seed(_semilla + mundo.ultima * 7)
func _mundo_a(id: int) -> void: _mundo.rpc_id(id, mundo.ultima, _semilla, mundo.ocupacion, mundo.tiempo.hora, mundo.tiempo.clima, mundo.ciudad.t_sem if mundo.ciudad else 0.0)
@rpc("authority", "call_remote", "reliable")
func _mundo(m: int, s: int, oc: float, h: int, cl: int, ts: float) -> void:
	_semilla = s; mundo.ocupacion = oc; _listo = false; mundo.tiempo.poner(h, cl); await mundo.pedir_ir(m, true); sembrar(); mundo.barajar()
	if mundo.ciudad: mundo.ciudad.t_sem = ts
	_listo = true; _cuenta(); _colocarme(); coche.avisar("Estás en la partida de %s" % J.get(1, {"n": "?"}).n, 6.0)
## espera a saber dónde están los demás y coge una plaza que no use nadie
func _colocarme() -> void:
	await get_tree().create_timer(0.5 + randf() * 0.6).timeout
	if modo > 0: mundo.plaza_libre()

@rpc("authority", "call_remote", "reliable")
func _cielo(h: int, cl: int) -> void: mundo.tiempo.poner(h, cl)
func tiempo_cambia() -> void: if modo == 1: _cielo.rpc(mundo.tiempo.hora, mundo.tiempo.clima)
func mapa_cambia() -> void: if modo == 1: _nuevo_mundo()

# ------------------------------------------------------------------ cada fotograma
func _process(dt: float) -> void:
	if modo == 0 and coche.pantalla.PAG[coche.pantalla.pag] == "En red": buscar(dt)

func _physics_process(dt: float) -> void:
	_tic += 1
	if _conectando > 0.0:
		_conectando -= dt
		if _conectando <= 0.0 and modo == 0: coche.avisar("Nadie contesta en esa partida", 6.0); salir(false)
	if modo == 0: return
	if modo == 1:
		while _resp.is_bound() and _resp.get_available_packet_count() > 0:
			var m := _resp.get_packet().get_string_from_utf8()
			if m.begins_with("APARCAR?"): _resp.set_dest_address(_resp.get_packet_ip(), _resp.get_packet_port()); _resp.put_packet(JSON.stringify({"j": "AparcarVR", "v": PROTO, "id": _semilla * 10 + OS.get_process_id(), "n": nombre, "m": mundo.ultima, "c": J.size()}).to_utf8_buffer())
	var f := coche.f; var cajas := []
	for id: int in J:
		var c: CocheRemoto = J[id].get("c")
		if c == null: continue
		c.mover(dt); c.f.n_piso = 0
		if not c.hay or absf(c.f.alto - f.alto) > 1.6: continue
		# si ya estáis uno encima del otro (al aparecer), se atraviesan hasta separarse
		var k := f.caja_coche(f.pos, f.yaw); var q := c.f.caja_coche(c.f.pos, c.f.yaw)
		if Fisica.obb(k[0], k[1] - Vector2(0.35, 0.35), k[2], q[0], q[1] - Vector2(0.35, 0.35), q[2]): continue
		cajas.append({"c": q[0], "h": q[1], "a": q[2], "n": f.nivel(), "v": c.f.adelante() * c.f.v, "red": id})
	f.moviles = (mundo.ciudad.trafico.cajas if mundo.en_ciudad else []) + cajas
	if not _listo or multiplayer.get_peers().is_empty(): return
	_t_est -= dt; _t_traf -= dt; _t_gente -= dt
	if _t_est <= 0.0: _t_est = 0.05; _estado.rpc(_mi_estado())
	if modo == 1 and mundo.en_ciudad:
		if _t_traf <= 0.0: _t_traf = 0.1; _trafico.rpc(mundo.ultima, mundo.ciudad.t_sem, mundo.ciudad.trafico.empaquetar())
		if _t_gente <= 0.0 and not mundo.ciudad.campo: _t_gente = 0.2; _gente.rpc(mundo.ciudad.gente.empaquetar())

func _mi_estado() -> PackedByteArray:
	var f := coche.f; var b := PackedByteArray(); b.resize(32); b.encode_float(0, f.pos.x); b.encode_float(4, f.alto); b.encode_float(8, f.pos.y); b.encode_half(12, f.yaw); b.encode_half(14, f.cabeceo); b.encode_half(16, f.balanceo); b.encode_half(18, f.v); b.encode_half(20, f.direccion * f.GIRO_MAX); b.encode_half(22, f.rpm)
	var on := coche._int_on; var l := coche.luces | (4 if f.freno > 0.05 and coche.llave >= 1.0 else 0) | (8 if on and (coche.emerg or coche.interm == -1) else 0) | (16 if on and (coche.emerg or coche.interm == 1) else 0) | (32 if coche.snd["claxon"].playing else 0) | (64 if f.marcha == -1 else 0) | (128 if f.encendido else 0)
	b.encode_u8(24, l); b.encode_u8(25, mundo.ultima); return b

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _estado(b: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if J.has(id) and J[id].get("c") and b.size() >= 26: J[id].c.recibe(b)
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _trafico(m: int, ts: float, b: PackedByteArray) -> void:
	if not _listo or m != mundo.ultima or not mundo.en_ciudad: return
	if absf(mundo.ciudad.t_sem - ts) > 0.3: mundo.ciudad.t_sem = ts
	mundo.ciudad.trafico.recibir(b)
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _gente(b: PackedByteArray) -> void: if _listo and mundo.en_ciudad: mundo.ciudad.gente.recibir(b)

## llevar mi coche a una plaza libre cerca de otro jugador
func ir_con(id: int) -> void: if J.has(id) and J[id].get("c"): mundo.plaza_libre(J[id].c.f.pos)
