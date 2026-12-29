shader_type spatial;
// Coches aparcados y del tráfico: un atlas por coche (carrocería, rueda y faros). El alfa marca la chapa que se pinta.
#include "res://shaders/noche.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 pintura : source_color = vec4(0.5,0.5,0.5,0.3);
instance uniform float freno = 0.0;      // 1 = pisando el freno
instance uniform float faros = 0.0;      // 1 = luces de cruce puestas
varying float hy; varying float at; varying vec3 k; varying vec3 wp; varying vec3 wn;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; hy = VERTEX.y; at = VERTEX.z; k = COLOR.rgb; }
void fragment(){
	vec4 t = texture(atlas, UV); float p = t.a * (1.0 - step(0.5, k.r)) * (1.0 - step(0.5, k.b));
	vec3 c = mix(t.rgb, pintura.rgb * t.rgb * 2.0, p);
	float gris = max(t.r, max(t.g, t.b));
	ALBEDO = c * mix(1.0, 0.8, mojado); METALLIC = mix(0.0, pintura.a * 0.8, p); METALLIC = max(METALLIC, step(0.5, k.b) * smoothstep(0.25, 0.5, gris) * 0.6);
	ROUGHNESS = mix(mix(0.62, 0.30, smoothstep(0.3, 0.6, gris)), 0.24, p) * mix(1.0, 0.7, mojado); SPECULAR = 0.5;
	AO = clamp(hy * 1.8 + 0.25, 0.25, 1.0); AO_LIGHT_AFFECT = 0.3;
	float o = step(0.5, k.r); float rojo = o * step(0.0, at) * smoothstep(0.06, 0.25, t.r - max(t.g, t.b)); float blanco = o * step(at, 0.0) * smoothstep(0.10, 0.40, min(t.g, t.b));
	EMISSION = vec3(1.0, 0.008, 0.005) * rojo * (freno * 1.3 + faros * 0.22) * (0.4 + gris * 2.0) + vec3(1.0, 0.93, 0.78) * blanco * faros * 3.5 * t.g;
	if (noche > 0.01) EMISSION += ALBEDO * luz_farolas(wp, normalize(wn)) * AO * (0.35 + 0.65 * clamp(normalize(wn).y, 0.0, 1.0));
}
