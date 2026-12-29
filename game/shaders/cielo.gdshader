shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform sampler2D pano : filter_linear, repeat_enable;
uniform float giro = 0.0;
varying vec3 d;
void vertex(){ d = VERTEX; POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0); POSITION.z = 0.00001 * POSITION.w; }
void fragment(){
	vec3 n = normalize(d); float a = atan(n.x, -n.z) / TAU + giro / TAU;
	ALBEDO = textureLod(pano, vec2(a, acos(clamp(n.y,-1.0,1.0)) / PI), 0.0).rgb;
}
