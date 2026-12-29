shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
#include "res://shaders/noche.gdshaderinc"
uniform sampler2D pano : filter_linear, repeat_enable;
uniform float giro = 0.0; uniform float mitad = 0.0;      // mitad = 1: la foto sólo trae el cielo, sin suelo
varying vec3 d;
void vertex(){ d = VERTEX; POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0); POSITION.z = 0.0000002 * POSITION.w; }
void fragment(){
	vec3 n = normalize(d); float a = atan(n.x, -n.z) / TAU + giro / TAU;
	vec3 c = textureLod(pano, vec2(a, min(acos(clamp(n.y,-1.0,1.0)) / PI * (1.0 + mitad), mix(1.0, 0.985, mitad))), 0.0).rgb;
	float cielo = smoothstep(0.95, 1.25, c.b / max(c.r, 0.001)) * smoothstep(-0.02, 0.03, n.y); cielo = max(cielo, smoothstep(0.35, 0.5, n.y));
	c = mix(c, vec3(0.50, 0.60, 0.74), mitad * smoothstep(0.075, 0.0, n.y));      // calima sobre el horizonte
	if (nublado > 0.0) {
		vec2 q = n.xz / (n.y + 0.22) * 1.3; float f = charcos(q * 5.0 + TIME * 0.02) * 0.5 + charcos(q * 11.0 + 5.0 + TIME * 0.03) * 0.3;
		vec3 gris = mix(vec3(0.60,0.63,0.66), vec3(0.36,0.39,0.43), smoothstep(0.0, 0.7, n.y)) * (0.88 + 0.24 * f);
		c = mix(c, mix(c * vec3(0.62,0.66,0.72), gris, cielo), nublado);
	}
	if (noche > 0.0) {
		vec3 v = mix(vec3(0.075,0.055,0.045), vec3(0.006,0.010,0.024), smoothstep(-0.05, 0.42, n.y)) * mix(1.0, 1.7, nublado);
		if (nublado < 0.5) { vec2 s = vec2(a * 420.0, n.y * 150.0); vec2 i = floor(s); float e = az(i); v += vec3(0.75,0.82,1.0) * step(0.985, e) * smoothstep(0.35, 0.0, length(fract(s) - 0.5)) * smoothstep(0.08, 0.3, n.y) * (e - 0.985) * 55.0; }
		vec3 crep = mix(vec3(0.46,0.25,0.17), vec3(0.055,0.085,0.19), smoothstep(-0.02, 0.45, n.y));      // anochecer
		v = mix(crep, v, smoothstep(0.62, 1.0, noche));
		c = mix(c, mix(c * vec3(0.020,0.024,0.036) * mix(4.0, 1.0, smoothstep(0.62, 1.0, noche)), v, cielo), smoothstep(0.0, 0.6, noche));
	}
	ALBEDO = c;
}
