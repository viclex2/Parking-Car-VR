shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Los montes de verdad están a decenas de km: se acercan a la cámara sin cambiar cómo se ven, detrás de la ciudad.
#include "res://shaders/noche.gdshaderinc"
uniform float cerca = 1300.0; uniform float lejos = 1700.0;
varying vec3 col; varying float dist; varying vec3 wn; varying float real_;
void vertex(){
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 v = w - CAMERA_POSITION_WORLD; float d = length(v); real_ = d; dist = d;
	if (d > cerca) VERTEX = CAMERA_POSITION_WORLD + v / d * (cerca + (lejos - cerca) * log(d / cerca) / log(75000.0 / cerca));
	col = COLOR.rgb; wn = NORMAL;
}
void fragment(){
	if (dist < cerca) discard;
	vec3 s = vec3(0.612, 0.742, 0.275); float l = max(dot(normalize(wn), s), 0.0); float dia = 1.0 - noche * 0.97; vec3 c = col * (vec3(0.40, 0.46, 0.56) + vec3(1.35, 1.24, 1.05) * l * (1.0 - nublado * 0.8));
	float h = 1.0 - exp(-real_ * (0.000013 + nublado * 0.00007 + lluvia * 0.0006)); vec3 bruma = mix(vec3(0.44, 0.57, 0.76), vec3(0.55, 0.58, 0.62), nublado); float ni = smoothstep(0.55, 0.8, col.r); ALBEDO = mix(c * (1.0 + 0.35 * ni), bruma, h * (1.0 - 0.55 * ni)) * dia;
}
