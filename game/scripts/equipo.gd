class_name Equipo
## En qué aparato se está jugando y qué se recorta en consecuencia.
static var movil := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("movil")   # Quest 3 suelta, teléfono o tableta
static var vr := false
static var _sh: Dictionary = {}

## Sombreador, en su versión ligera si el aparato es móvil (ver los #ifdef MOVIL de cada uno).
static func sh(n: String) -> Shader:
	var o: Shader = load("res://shaders/%s.gdshader" % n)
	if not movil: return o
	if not _sh.has(n):
		var s := Shader.new(); s.code = o.code.replace("shader_type spatial;", "shader_type spatial;\n#define MOVIL"); _sh[n] = s
	return _sh[n]

## Distancias de detalle: en móvil se cambia antes a la versión sencilla.
static func lejos(m: float) -> float: return m * (0.62 if movil else 1.0)
static func bots() -> int: return 12 if movil else 24
