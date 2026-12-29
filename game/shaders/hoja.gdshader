shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/noche.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying float tono; varying vec3 wp;
void vertex(){
	// brisa
	vec3 o = MODEL_MATRIX[3].xyz; float f = TIME * 1.3 + o.x * 0.7 + o.z * 0.5; float alt = max(VERTEX.y - 1.2, 0.0);
	VERTEX.x += (sin(f) * 0.012 + sin(f * 2.7 + VERTEX.y * 2.0 + VERTEX.z * 3.0) * 0.010) * alt; VERTEX.z += cos(f * 1.9 + VERTEX.x * 3.0) * 0.010 * alt;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; tono = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment(){
	vec4 t = texture(tex, UV);
	if (t.a < 0.40) discard;
	ALBEDO = t.rgb * mix(vec3(0.60,0.52,0.42), vec3(0.72,0.50,0.30), tono); ROUGHNESS = 0.8;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0,1.0,0.0,0.0)).xyz * 0.7);
	BACKLIGHT = vec3(0.09, 0.12, 0.02);
	if (noche > 0.01) EMISSION = ALBEDO * luz_farolas(wp, vec3(0.0, 0.3, 0.0)) * 0.38;
}
