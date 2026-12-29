class_name PalancaArduino
extends Node
## Palanca de cambios casera: un Arduino con un joystick, a través del programa «puente_palanca.bat».
## El puente manda por la red interna del PC (puerto 47811) líneas «P x y botón», con x e y de 0 a 1023.
const PUERTO := 47811
var coche: Coche
var udp := PacketPeerUDP.new(); var viva := 0.0; var x := 0.0; var y := 0.0; var pulsado := false
var _armada := true; var _escucha := false

func _ready() -> void:
	if Equipo.movil: return
	_escucha = udp.bind(PUERTO, "127.0.0.1") == OK

func conectada() -> bool: return viva > 0.0

func _physics_process(dt: float) -> void:
	if not _escucha: return
	viva -= dt
	while udp.get_available_packet_count() > 0:
		var s := udp.get_packet().get_string_from_ascii().strip_edges().split(" ", false)
		if s.size() < 3 or s[0] != "P": continue
		if viva <= 0.0: coche.avisar("Palanca Arduino conectada", 5.0)
		viva = 1.5; x = clampf((s[1].to_float() - 512.0) / 512.0, -1.0, 1.0); y = clampf((512.0 - s[2].to_float()) / 512.0, -1.0, 1.0); var b := s.size() > 3 and s[3] == "1"
		if b and not pulsado: _punto()
		pulsado = b
	if viva <= 0.0: return
	if absf(y) < 0.35: _armada = true
	elif absf(y) > 0.72 and _armada: _armada = false; _mete()

func _punto() -> void:
	if coche.f.marcha != 0: coche.meter(0)

## El joystick vuelve solo al centro: un toque hacia la marcha la deja metida; apretarlo es punto muerto.
func _mete() -> void:
	var f := coche.f; var n: int
	if f.modo == Fisica.Modo.AUTOMATICO: n = -1 if y > 0.0 else 1
	else: n = Coche._marcha_en(-0.034 if x < -0.45 else (0.034 if x > 0.45 else 0.0), signf(y))
	if n == f.marcha: return
	if f.modo == Fisica.Modo.MANUAL and f.encendido and f.embrague < 0.6: coche.suena("rascada", -9.0); coche.avisar("Pisa el embrague para meter la marcha", 2.5); return
	if n * f.v < -0.9: coche.suena("rascada", -9.0); coche.avisar("Para el coche antes de cambiar de sentido", 2.5); return
	coche.meter(n)
