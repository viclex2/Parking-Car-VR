shader_type spatial;
// Ventanas y escaparates: marco, persiana, cortina e interior con fondo falso (se ve profundidad sin geometría).
#include "res://shaders/noche.gdshaderinc"
varying flat vec2 k; varying vec3 wp; varying vec3 wn; varying vec3 vt; varying vec2 tam;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; k = UV2; vec3 T = normalize(vec3(NORMAL.z, 0.0, -NORMAL.x));
	vec3 v = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; vt = vec3(dot(v, T), -v.y, -dot(v, NORMAL));
}
float h(float x){ return fract(sin(x * 127.1) * 43758.5453); }
void fragment(){
	vec2 p = UV; vec3 dir = vt / max(vt.z, 0.05); vec3 c; float r = 0.06; float brillo = 0.0;
	if (k.x < 0.5) {                                        // ventana de casa: 1,24 o 1,5 m de ancho
		float w = 1.24 + (p.x > 1.24 ? 0.26 : 0.0); float alto = 2.28;
		vec2 q = p + dir.xy * 0.5;                          // fondo a medio metro
		c = mix(vec3(0.030,0.032,0.036), vec3(0.10,0.095,0.085), h(k.y * 7.0 + floor(q.x * 0.9)) * 0.5);
		float cortina = step(0.45, h(k.y * 3.7)); float ab = 0.16 + 0.24 * h(k.y * 9.1);
		if (cortina > 0.5 && (p.x + dir.x * 0.06 < ab || p.x + dir.x * 0.06 > w - ab)) { float o = 0.75 + 0.25 * sin((p.x + dir.x * 0.06) * 75.0); c = mix(vec3(0.55,0.53,0.48), vec3(0.42,0.36,0.30), h(k.y * 5.3)) * o * 0.55; r = 0.25; }
		float pers = h(k.y * 13.7); float baj = pers < 0.35 ? 0.0 : (pers < 0.9 ? 0.25 + 0.9 * h(k.y * 2.2) : 3.0);
		if (p.y < baj) { float l = fract(p.y * 14.0); c = mix(vec3(0.60,0.58,0.53), vec3(0.34,0.25,0.17), step(0.75, h(k.y * 17.0))) * (0.62 + 0.38 * smoothstep(0.0, 0.25, l)); r = 0.6; }
		float bx = min(p.x, w - p.x); float m = min(min(bx, p.y), abs(p.x - w * 0.5) + 0.012);
		if (m < 0.055) { c = mix(vec3(0.62), vec3(0.16,0.09,0.05), step(0.7, h(k.y * 21.0))); r = 0.45; }
	} else {                                               // escaparate: tienda iluminada con estanterías al fondo
		float f = 2.6; vec2 q = p + dir.xy * f; float fil = 1.0;
		float y = q.y; vec3 pared = mix(vec3(0.62,0.55,0.44), vec3(0.45,0.50,0.52), h(k.y * 4.0));
		if (y < -0.35) { float z = (-0.35 - p.y) / min(dir.y, -0.001); c = vec3(0.70,0.68,0.62) * (0.9 + 0.8 * step(0.75, fract((p.x + dir.x * z) * 0.45)) * step(0.4, fract(z * 0.6))); }
		else if (y > 2.35) { float z = (2.35 - p.y) / max(dir.y, 0.001); vec2 g = floor(vec2(p.x + dir.x * z, z) * 2.0); c = vec3(0.30,0.27,0.23) * (0.8 + 0.2 * mod(g.x + g.y, 2.0)); }
		else { float e = fract(y * 1.7); vec2 g = floor(vec2(q.x * 5.0, y * 1.7)); float a = h(g.x * 1.31 + g.y * 7.7 + k.y * 50.0);
			vec3 cosa = mix(vec3(0.75,0.25,0.15), vec3(0.20,0.42,0.60), h(a * 9.0)); cosa = mix(cosa, vec3(0.85,0.75,0.45), h(a * 5.0) * 0.6);
			c = e > 0.88 ? pared * 0.5 : ((e > 0.35 + 0.4 * a && fract(q.x * 5.0) > 0.12) ? cosa * 0.7 : pared * 0.55); }
		c *= 0.85; brillo = 1.0;
		float m = min(abs(fract(p.x / 1.35 + 0.5) - 0.5) * 1.35, abs(p.y - 0.30));
		if (m < 0.028) { c = vec3(0.09); r = 0.4; brillo = 0.0; }
	}
	float luzi = 0.0;
	if (k.x < 0.5 && noche > 0.1) { float e = h(k.y * 31.7); if (e < 0.40) { luzi = 1.0; c = (c * 1.6 + vec3(0.10)) * mix(vec3(1.0,0.66,0.34), vec3(1.0,0.85,0.62), h(k.y * 8.3)); } }
	ALBEDO = c * (brillo > 0.5 || luzi > 0.5 ? 0.35 : 1.0); ROUGHNESS = r; SPECULAR = 0.62; METALLIC = 0.0;
	EMISSION = brillo * c * vec3(1.0,0.93,0.80) * mix(0.55, 1.15, noche) + luzi * c * noche * 1.3 + c * luz_farolas(wp, wn) * (1.0 - brillo) * (1.0 - luzi);
	AO = 0.8;
}
