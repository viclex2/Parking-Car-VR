shader_type spatial;
render_mode blend_mix, depth_draw_never;
#include "res://shaders/granada.gdshaderinc"
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float d = length(VERTEX); vec3 l = mapa_luz(wp, vec3(0.0), 0.0, d); float g = texture(pila_c, vec3(wp.xz * 0.21, 0.0)).g; float f = texture(pila_c, vec3(wp.xz * 0.9, 6.0)).g;
	vec3 c = vec3(0.60, 0.60, 0.575) * mix(0.8, 1.15, g); float sol = l.g; ALBEDO = c; ROUGHNESS = mix(0.62, 0.3, mojado); SPECULAR = 0.4; AO = l.b * sol; AO_LIGHT_AFFECT = 1.0 - sol; float dia = 1.0 - noche * 0.985;
	ALPHA = clamp(0.62 + (f - 0.45) * 2.2, 0.35, 0.95);
	EMISSION = c * vec3(0.105, 0.098, 0.088) * l.b * dia * (1.0 - nublado * 0.5) + c * vec3(0.26, 0.28, 0.32) * l.b * (1.0 - sol) * dia;
	if (noche > 0.01) EMISSION += c * vec3(1.0, 0.76, 0.47) * l.r * (0.30 + l.r) * 1.9 * noche;
}
