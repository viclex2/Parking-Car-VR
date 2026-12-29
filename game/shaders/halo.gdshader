shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Resplandor de farolas (cartel que mira a la cámara) y mancha de los faros en el suelo.
#include "res://shaders/noche.gdshaderinc"
uniform vec3 color = vec3(1.0, 0.78, 0.48); uniform float suelo = 0.0;
void vertex(){
	if (suelo < 0.5) { vec3 o = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0,0.0,0.0,1.0)).xyz; float e = length(MODEL_MATRIX[0].xyz); vec3 v = o + vec3(VERTEX.xy * e * mix(1.0, 1.5, lluvia), 0.0); v *= 1.0 - 0.35 / max(length(v), 1.0); POSITION = PROJECTION_MATRIX * vec4(v, 1.0); }
}
void fragment(){
	if (suelo < 0.5) { float d = length(UV - 0.5) * 2.0; float g = exp(-d * d * 9.0) * 0.55 + exp(-d * d * 90.0) * 3.0; ALBEDO = color * g * noche * smoothstep(1.0, 0.7, d); }
	else { vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y); float an = 0.30 + p.y * 0.65; float g = exp(-pow(p.x / an, 2.0) * 2.2) * smoothstep(0.0, 0.10, p.y) * pow(1.0 - p.y, 1.6); ALBEDO = color * g * max(noche, nublado * 0.10); }
}
