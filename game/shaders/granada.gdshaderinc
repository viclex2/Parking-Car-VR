// Lo común de los sombreadores de Granada: textura por capas y mapa de luz de toda la ciudad.
#include "res://shaders/noche.gdshaderinc"
uniform sampler2DArray pila_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pila_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pila_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D luz : filter_linear, repeat_disable;       // r farolas, g altura de la sombra / 40 m, b cielo que se ve
uniform vec4 luz_caja;
#ifdef MOVIL
#define MAXN 9.0
#define DSOL_A 11.0
#define DSOL_B 17.0
#else
#define MAXN 40.0
#define DSOL_A 24.0
#define DSOL_B 34.0
#endif
const float ESC[10] = float[](0.42, 0.42, 0.36, 0.30, 0.22, 0.42, 0.30, 0.42, 0.32, 1.0);
// sol: 1 si le da; ao: cielo que ve. h = altura sobre el suelo, d = distancia a la cámara
vec3 mapa_luz(vec3 wp, vec3 n, float h, float d){
	vec3 l = texture(luz, (wp.xz + n.xz * 1.7 - luz_caja.xy) / luz_caja.zw).rgb;
	float s = smoothstep(-0.9, 0.9, h + 0.45 - l.g * 40.0); s = mix(1.0, s, smoothstep(DSOL_A, DSOL_B, d)); s = mix(s, 1.0, max(nublado, noche));
	return vec3(l.r, s, mix(0.42, 1.0, clamp(l.b + h * 0.045, 0.0, 1.0)));
}
