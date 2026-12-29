shader_type spatial;
render_mode cull_disabled;
// Peatones: cada vértice lee su posición de una textura (24 fotogramas andando y 24 quieto). Sin esqueletos: cuesta muy poco.
#include "res://shaders/noche.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D pos : filter_nearest, repeat_disable; uniform sampler2D nor : filter_nearest, repeat_disable;
uniform float animado = 1.0;
instance uniform float fase = 0.0; instance uniform float andar = 1.0; instance uniform float t_quieto = 0.0;
varying vec3 wp; varying vec3 wn;
void lee(int i, float f, int base, out vec3 p, out vec3 n){
	f = fract(f) * 24.0; int a = int(f); int b = (a + 1) % 24; float k = fract(f);
	p = mix(texelFetch(pos, ivec2(i, base + a), 0).xyz, texelFetch(pos, ivec2(i, base + b), 0).xyz, k);
	n = mix(texelFetch(nor, ivec2(i, base + a), 0).xyz, texelFetch(nor, ivec2(i, base + b), 0).xyz, k) * 2.0 - 1.0;
}
void vertex(){
	if (animado > 0.5) {
		int i = int(UV2.x + 0.5); vec3 p; vec3 n; vec3 q; vec3 m;
		if (andar > 0.99) lee(i, fase, 0, p, n);
		else if (andar < 0.01) lee(i, t_quieto, 24, p, n);
		else { lee(i, fase, 0, p, n); lee(i, t_quieto, 24, q, m); p = mix(q, p, andar); n = mix(m, n, andar); }
		VERTEX = p; NORMAL = normalize(n);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment(){
	vec4 t = texture(atlas, UV); if (t.a < 0.45) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = t.rgb * 1.15; ROUGHNESS = 0.8; SPECULAR = 0.25;
	if (noche > 0.01) EMISSION = ALBEDO * luz_farolas(wp, vec3(0.0, 0.6, 0.0)) * (0.35 + 0.65 * clamp(normalize(wn).y * 0.5 + 0.5, 0.0, 1.0));
}
