class_name Motores
## Bucles de motores reales (grabaciones con licencia libre, ver LEEME). [revoluciones de la grabación, archivo]
## "c": empujando (o único juego de bucles); "s": sin gas, reteniendo.
const TABLA := {
	"kamiq": {"c": [[778, "motor_kamiq_c0"], [2100, "motor_kamiq_c1"], [3063, "motor_kamiq_c2"], [4190, "motor_kamiq_c3"], [5474, "motor_kamiq_c4"]], "s": []},
	"swift": {"c": [[677, "motor_swift_c0"], [1479, "motor_swift_c1"], [2526, "motor_swift_c2"], [3232, "motor_swift_c3"], [4434, "motor_swift_c4"]], "s": []},
	"cla": {"c": [[1039, "motor_cla_c0"], [1381, "motor_cla_c1"], [1886, "motor_cla_c2"], [2558, "motor_cla_c4"], [3443, "motor_cla_c3"], [4749, "motor_cla_c5"], [6210, "motor_cla_c6"]], "s": [[2434, "motor_cla_s0"], [3649, "motor_cla_s1"], [5992, "motor_cla_s2"]]},
	"mustang": {"c": [[710, "motor_mustang_c0"], [1202, "motor_mustang_c1"], [1659, "motor_mustang_c2"], [2303, "motor_mustang_c3"], [2941, "motor_mustang_c4"], [3668, "motor_mustang_c5"], [4752, "motor_mustang_c6"], [6049, "motor_mustang_c7"]], "s": [[2058, "motor_mustang_s0"], [2772, "motor_mustang_s1"]]},
	"kona": {"c": [[1086, "motor_kona_c0"], [2230, "motor_kona_c1"], [2787, "motor_kona_c2"], [4083, "motor_kona_c3"]], "s": []},
	"camion": {"c": [[831, "motor_camion_c0"], [1183, "motor_camion_c1"], [1485, "motor_camion_c2"], [2363, "motor_camion_c3"], [3402, "motor_camion_c4"]], "s": []},
}
const ARRANQUE := {"mustang": "arranque_v8", "camion": "arranque_diesel"}

static func bucle(n: String) -> AudioStreamWAV:
	var w: AudioStreamWAV = (load("res://sonidos/%s.wav" % n) as AudioStreamWAV).duplicate()
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = int(round(w.get_length() * w.mix_rate)); return w

## el bucle más parecido a unas revoluciones, para los coches de fuera (un solo sonido): [revoluciones, archivo]
static func cerca(auto: String, r: float) -> Array:
	var m: Array = []; var L: Array = TABLA[auto]["c"]
	for q in L:
		if m.is_empty() or absf(log(float(q[0]) / r)) < absf(log(float(m[0]) / r)): m = q
	return m

## volumen de cada bucle para unas revoluciones: solo suenan los dos vecinos, con un cambio suave entre ellos
static func pesos(L: Array, r: float) -> PackedFloat32Array:
	var g := PackedFloat32Array(); g.resize(L.size())
	if L.is_empty(): return g
	if r <= float(L[0][0]): g[0] = 1.0; return g
	for i in L.size() - 1:
		var a := float(L[i][0]); var b := float(L[i + 1][0])
		if r < b: var u := smoothstep(0.3, 0.75, log(r / a) / log(b / a)); g[i] = cos(u * PI / 2.0); g[i + 1] = sin(u * PI / 2.0); return g
	g[L.size() - 1] = 1.0; return g
