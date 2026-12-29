shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Cortina de lluvia: cilindros alrededor de la cámara. La raya se inclina con la velocidad.
#include "res://shaders/noche.gdshaderinc"
uniform float fuerza = 1.0; uniform float lejos = 1.0; uniform vec3 vel = vec3(0.0);
varying vec3 d;
void vertex(){ d = VERTEX; }
void fragment(){
	vec3 t = normalize(vec3(-d.z, 0.0, d.x)); vec3 fu = normalize(vec3(d.x, 0.0, d.z));
	float inc = clamp(dot(vel, t) / 8.5, -2.2, 2.2);                  // inclinación aparente al avanzar
	float x = atan(d.z, d.x) / TAU; float y = d.y; float n = 90.0 + 46.0 * lejos; float circ = TAU * length(d.xz);
	float u = x * n + inc * y * n / circ; float c = floor(u); float h = az(vec2(c, lejos)); c = mod(c, n); h = az(vec2(c, lejos));
	float largo = 1.15 + 0.6 * h; float v = y / largo + TIME * (8.5 / largo) * (0.9 + 0.2 * h) + h * 31.0; float s = fract(v);
	float f = abs(fract(u) - 0.5 - (h - 0.5) * 0.5); float raya = smoothstep(0.055, 0.0, f) * smoothstep(0.0, 0.10, s) * smoothstep(0.42 + 0.02 * length(vel), 0.12, s) * step(az(vec2(c, floor(v))), 0.72);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 col = mix(vec3(0.78,0.82,0.86), vec3(0.10,0.11,0.14), noche) + luz_farolas(w, vec3(0,1,0)) * 0.9;
	ALBEDO = col; ALPHA = raya * 0.30 * fuerza * smoothstep(3.2, 1.6, abs(y));
}
