shader_type spatial;
// Fachadas de Granada: la pared lleva yeso, ladrillo o piedra, y los huecos salen de un catálogo de módulos de 3x3 m.
#include "res://shaders/granada.gdshaderinc"
uniform sampler2DArray fach_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // a = 1 donde es pared
uniform sampler2DArray fach_n : filter_linear_mipmap_anisotropic, repeat_enable;                    // rg normal, b sombra, a brillo
varying flat ivec4 q; varying vec3 wp; varying vec3 wn; varying flat float plantas;
const int ARR[192] = int[](3,1,1,3,1,1,3,1, 1,1,2,1,1,1,2,1, 6,6,1,6,6,1,6,1, 3,1,2,3,1,1,3,2, 6,1,1,6,1,2,6,1, 4,4,4,4,4,4,4,4, 4,0,5,4,0,4,5,0, 5,4,5,4,5,0,5,4,
	1,0,1,2,0,1,1,0, 1,3,0,1,3,0,2,3, 0,1,0,2,0,1,0,0, 3,3,1,3,3,2,3,1, 0,13,0,0,13,0,13,0, 14,14,14,14,14,14,14,14, 15,15,15,1,15,15,15,1, 0,0,0,0,0,0,0,0,
	17,22,17,22,17,22,17,22, 17,17,17,17,17,17,17,17, 21,22,17,22,17,22,17,22, 17,17,22,17,17,22,17,17, 1,17,1,2,17,1,2,17, 20,1,22,20,1,22,20,1, 20,20,1,21,20,1,20,2, 2,22,2,22,2,22,2,22);
const int ABA[192] = int[](9,1,2,1,10,1,2,1, 7,7,9,8,7,7,10,8, 7,8,7,9,7,7,8,7, 8,7,9,7,7,10,7,8, 11,12,12,0,12,11,12,0, 12,11,0,12,0,12,11,0, 9,1,10,1,0,9,1,0, 10,9,1,0,10,1,9,0,
	7,7,7,7,8,7,7,7, 15,9,15,15,15,9,15,15, 0,1,0,2,0,1,0,0, 10,0,8,0,10,0,0,8, 11,0,0,0,0,11,0,0, 14,14,14,14,14,14,14,14, 15,15,9,15,15,15,9,15, 0,0,0,0,0,0,0,0,
	16,18,16,18,16,18,16,18, 16,18,16,18,16,18,16,18, 19,18,19,18,19,18,19,18, 23,11,16,16,11,23,16,16, 19,11,16,9,16,11,19,16, 16,9,16,16,16,9,16,16, 9,1,2,16,9,1,2,16, 16,11,2,16,16,11,2,16);
void vertex(){ q = ivec4(floor(CUSTOM0 * 255.0 + 0.5)); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; plantas = COLOR.a * 20.0; }
void fragment(){
	vec3 n = normalize(wn); vec3 t = normalize(vec3(n.z, 0.0, -n.x)); float d = length(VERTEX); vec2 uv = vec2(dot(wp, t), -wp.y); vec3 c = COLOR.rgb;
	float pl = floor(UV.y); int col = int(floor(UV.x)) + q.a; int tp = UV.y < 0.0 ? 0 : (pl < 0.5 ? ABA[q.g * 8 + (col & 7)] : ARR[q.r * 8 + (col & 7)]);
	vec2 bv = vec2(fract(UV.x), 1.0 - fract(UV.y)); vec2 gx = vec2(dFdx(UV.x), -dFdx(UV.y)); vec2 gy = vec2(dFdy(UV.x), -dFdy(UV.y));
	vec4 fc = textureGrad(fach_c, vec3(bv, float(tp)), gx, gy); vec4 fn = textureGrad(fach_n, vec3(bv, float(tp)), gx, gy); float pared = tp == 0 ? 1.0 : fc.a;
	float ca = float(q.b); float es = ESC[q.b]; vec3 tx = texture(pila_c, vec3(uv * es, ca)).rgb; float g = texture(pila_c, vec3(uv * 0.045, 8.0)).g / max(0.02, textureLod(pila_c, vec3(uv * 0.045, 8.0), 8.0).g);
	vec3 base = c * tx * (q.b == 8 ? 2.0 : 2.6) * mix(1.0, g, 0.45); float r = 0.85;
	float h = UV.y * 3.1; vec3 l = mapa_luz(wp, n, max(h, 0.0), d); float ao = l.b;
	// zócalo, imposta y remate
	if (q.b != 7) { base *= mix(vec3(0.62, 0.60, 0.58), vec3(1.0), smoothstep(0.22, 0.24, UV.y)); base = mix(base, vec3(0.58, 0.56, 0.52), step(plantas - 0.10, UV.y) * 0.75); }
	base *= mix(0.80, 1.0, smoothstep(0.0, 0.5, UV.y)) * mix(0.93, 1.0, smoothstep(0.0, 0.25, plantas - UV.y));
	vec3 co = mix(fc.rgb, base, pared); vec3 w = n;
#ifndef MOVIL
	r = mix(1.0 - fn.a * 0.93, clamp(texture(pila_a, vec3(uv * es, ca)).g, 0.3, 1.0), pared);
#else
	r = mix(1.0 - fn.a * 0.85, 0.85, pared);
#endif
	vec2 hn = tp == 0 ? vec2(0.0) : (fn.rg * 2.0 - 1.0); ao *= tp == 0 ? 1.0 : mix(1.0, fn.b, 0.95);
	if (d < MAXN) { vec3 nm = texture(pila_n, vec3(uv * es, ca)).xyz * 2.0 - 1.0; nm.xy *= smoothstep(MAXN, MAXN * 0.45, d) * pared; w = n * max(nm.z, 0.2) + t * nm.x + vec3(0,1,0) * nm.y; }
	w = normalize(w + (t * hn.x + vec3(0,1,0) * hn.y) * 1.2); NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	float sol = l.g; float vid = (1.0 - pared) * step(0.6, fn.a); co = mix(co, vec3(0.040, 0.048, 0.056), vid);
	ALBEDO = co; ROUGHNESS = r; SPECULAR = mix(0.35, 0.75, vid); AO = ao * sol; AO_LIGHT_AFFECT = max(1.0 - sol, 0.35 * (1.0 - fn.b)); float dia = 1.0 - noche * 0.985;
	EMISSION = co * vec3(0.105, 0.098, 0.088) * ao * dia * (1.0 - nublado * 0.5) * 1.6 + co * vec3(0.26, 0.28, 0.32) * ao * (1.0 - sol) * dia;
	if (noche > 0.01) {
		float z = az(vec2(float(col) + floor(wp.x * 0.05), pl + floor(wp.z * 0.05) * 7.0)); float en = (pl < 0.5 ? step(0.45, z) * float(tp == 7) * 1.6 : step(0.70, z)) * step(0.1, float(tp));
		EMISSION += vid * en * mix(vec3(1.0, 0.72, 0.40), vec3(0.95, 0.88, 0.72), fract(z * 37.0)) * 0.55 * noche + co * vec3(1.0, 0.76, 0.47) * l.r * (0.35 + l.r) * 1.9 * noche * smoothstep(11.0, 3.0, h);
	}
}
