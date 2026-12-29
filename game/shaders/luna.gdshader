shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// luna del coche: casi invisible de frente y con brillo de cielo de refilón. Con lluvia se llena de gotas que barren los limpiaparabrisas.
#include "res://shaders/noche.gdshaderinc"
uniform float gotas = 0.0;                     // cuánta agua hay (0..1); la pone el coche
uniform vec3 pluma_p[2];                       // eje de cada limpiaparabrisas, en coordenadas del coche
uniform vec3 pluma_x[2];                       // hacia dónde apunta en reposo
uniform vec3 pluma_z[2];                       // hacia dónde barre
uniform float pluma_l[2];                      // largo (0 = no hay)
uniform float fase = 0.0; uniform float periodo = 1.0; uniform float barriendo = 0.0; uniform float resto = 0.0; uniform float barrido = 1.36;
varying vec3 wn; varying vec3 lp;
void vertex(){ wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; lp = VERTEX; }
float limpio(){                               // segundos desde la última pasada de goma por este punto
	float t = 9.0;
	for (int i = 0; i < 2; i++) { if (pluma_l[i] < 0.05) continue;
		vec3 v = lp - pluma_p[i]; vec2 q = vec2(dot(v, pluma_x[i]), dot(v, pluma_z[i])); float r = length(q); float a = atan(q.y, q.x) / barrido;
		if (r > pluma_l[i] || r < pluma_l[i] * 0.28 || a < 0.0 || a > 1.0) continue;
		float t1 = acos(1.0 - 2.0 * a) / TAU; t = min(t, min(fract(fase - t1), fract(fase - 1.0 + t1)) * periodo); }
	return t;
}
void fragment(){
	vec3 n = normalize(NORMAL); float c = abs(dot(n, VIEW)); float dia = mix(1.0, 0.035, noche) * mix(1.0, 0.75, nublado);
	float fr = pow(1.0 - c, 4.0);
	vec3 r = reflect(-VIEW, FRONT_FACING ? n : -n); float arriba = (INV_VIEW_MATRIX * vec4(r, 0.0)).y;
	vec3 cielo = mix(vec3(0.62,0.74,0.88), vec3(0.62,0.65,0.68), nublado);
	ALBEDO = mix(vec3(0.05,0.07,0.06), mix(vec3(0.20,0.22,0.21), cielo, smoothstep(-0.05, 0.35, arriba)), clamp(fr*2.2,0.0,1.0)) * dia;
	ALPHA = clamp(0.055 + fr * 0.42, 0.0, 0.5);
	if (gotas > 0.01) {
		float w = 1.0; if (barriendo > 0.5) w = clamp((limpio() + resto) * 0.8, 0.04, 1.0);
		float g = gotas * w; vec2 p = abs(wn.y) > 0.25 ? lp.xz : (abs(wn.x) > 0.6 ? lp.zy : lp.xy); vec2 des = vec2(0.0); float al = 0.0;
#ifdef MOVIL
		const int CAPAS = 2;
#else
		const int CAPAS = 3;
#endif
		for (int k = 0; k < CAPAS; k++) { float es = float[3](62.0, 118.0, 210.0)[k]; vec2 q = p * es + float(k) * 13.7; vec2 i = floor(q); float h = az(i); if (h > g * 0.85) continue;
			vec2 f = fract(q) - 0.5 - (vec2(az(i + 5.3), az(i + 1.9)) - 0.5) * 0.45; float rad = 0.16 + 0.20 * az(i + 7.7); float d = length(f * vec2(1.0, 0.85)) / rad; if (d < 1.0) { des = f / rad; al = max(al, smoothstep(1.0, 0.72, d)); } }
		vec3 ent = mix(vec3(0.13,0.15,0.16), cielo * 1.05, smoothstep(-0.6, 0.8, des.y + des.x * 0.3)) * dia;     // cada gota ve el mundo del revés
		if (noche > 0.01) { vec3 w3 = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; ent += luz_farolas(w3, vec3(0.0, 1.0, 0.0)) * (0.35 + 0.65 * smoothstep(0.2, 0.9, length(des))); }
		ALBEDO = mix(ALBEDO, ent, al); ALPHA = max(ALPHA, al * 0.62);
		ALBEDO = mix(ALBEDO, cielo * 0.55 * dia, 0.25 * g * (1.0 - al)); ALPHA = max(ALPHA, 0.10 * g);
	}
}
