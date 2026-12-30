shader_type spatial;
// Suelo, tejados y puentes de Granada.
#include "res://shaders/granada.gdshaderinc"
varying flat vec2 cap; varying vec3 wp; varying vec3 wn; varying float dia_;
void vertex(){ dia_ = COLOR.a; cap = floor(CUSTOM0.rg * 255.0 + 0.5); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment(){
	vec3 n = normalize(wn); vec3 t = vec3(1,0,0); vec3 b = vec3(0,0,-1); vec2 uv = wp.xz; int c_ = int(cap.x); bool tejado = cap.y > 0.5 && cap.y < 1.5; float ex = step(1.5, cap.y);
	if (abs(n.y) < 0.5) { t = normalize(vec3(n.z, 0.0, -n.x)); b = vec3(0,1,0); uv = vec2(dot(wp, t), -wp.y); }
	else if (c_ == 5) { vec2 g = n.xz; g = length(g) > 0.02 ? normalize(g) : vec2(0,1); t = vec3(g.y, 0, -g.x); b = vec3(-g.x, 0, -g.y); uv = vec2(dot(wp, t), -dot(wp, b)); }
	vec3 c = COLOR.rgb * (c_ == 4 ? 0.82 : (c_ == 3 ? 1.08 : 1.3)); float r = 0.8; float d = length(VERTEX); vec3 l = tejado ? vec3(0.0, 1.0, 1.0) : mapa_luz(wp, n * ex, 1.3 * ex, d); 
	float tapado = step(dia_, 0.495);                     // calle hundida: luz de día que llega
	if (dia_ < 0.99) { l.b = min(l.b, dia_ * dia_ + 0.06); l.g = tapado > 0.5 ? 0.0 : mix(l.g, 0.45, smoothstep(DSOL_A, DSOL_B, d)); l.r *= 1.0 - tapado; }
	float ao = l.b;
	if (c_ == 11) { c = vec3(0.9); } else if (c_ < 10) {
		uv *= ESC[c_]; vec3 q = vec3(uv, float(c_)); vec3 tx = texture(pila_c, q).rgb;
		float g = texture(pila_c, vec3(uv * 0.137, float(c_))).g / max(0.02, textureLod(pila_c, vec3(uv * 0.137, float(c_)), 8.0).g);
		c *= tx * 2.0 * mix(1.0, g, 0.38);
#ifndef MOVIL
		vec3 arm = texture(pila_a, q).rgb; r = clamp(arm.g, 0.2, 1.0); ao *= mix(1.0, arm.r, 0.8);
#endif
		if (d < MAXN) { vec3 nm = texture(pila_n, q).xyz * 2.0 - 1.0; nm.xy *= smoothstep(MAXN, MAXN * 0.45, d); vec3 w = normalize(t * nm.x + b * nm.y + n * max(nm.z, 0.2)); NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz); }
	} else {                                              // agua
		r = 0.08; vec2 o = vec2(sin(wp.x * 2.1 + TIME * 1.3) + sin(wp.z * 3.3 - TIME), cos(wp.z * 2.6 + TIME * 1.1) + sin(wp.x * 4.1 + TIME * 0.7)) * 0.018; NORMAL = normalize((VIEW_MATRIX * vec4(o.x, 1.0, o.y, 0.0)).xyz);
	}
	if (mojado > 0.01 && n.y > 0.8 && c_ < 10 && tapado < 0.5) {
		float ch = charcos(wp.xz) * (tejado ? 0.0 : 1.0); c *= mix(1.0, 0.55, mojado); r = mix(r, mix(0.46, min(0.40, 0.06 + d * 0.012), ch), mojado);
		if (ch > 0.1 && d < 45.0) NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, ch * mojado));
#ifndef MOVIL
		if (lluvia > 0.1 && d < 9.0) { vec2 o = ondas(wp.xz, TIME) * 0.25 * lluvia * smoothstep(9.0, 3.0, d); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(o.x, 0.0, o.y, 0.0)).xyz); }
#endif
	}
	float sol = l.g; ALBEDO = c; ROUGHNESS = r; SPECULAR = 0.35 + 0.15 * mojado; AO = ao * sol; AO_LIGHT_AFFECT = 1.0 - sol; float dia = 1.0 - noche * 0.985;
	EMISSION = c * vec3(0.105, 0.098, 0.088) * ao * dia * (1.0 - nublado * 0.5) * (1.6 - 0.6 * n.y) + c * vec3(0.26, 0.28, 0.32) * ao * (1.0 - sol) * dia;
	EMISSION += c * vec3(1.0, 0.92, 0.78) * 0.42 * tapado * (1.0 - dia_);      // luces del techo
	if (c_ == 11) EMISSION = vec3(1.0, 0.93, 0.78) * 2.6;
	if (noche > 0.01) EMISSION += c * vec3(1.0, 0.76, 0.47) * l.r * (0.30 + l.r) * 1.9 * noche;
}
