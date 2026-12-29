shader_type spatial;
#include "res://shaders/noche.gdshaderinc"
uniform vec3 color : source_color = vec3(0.02,0.11,0.32);
uniform vec4 danos[8];                 // golpes: sitio y fuerza
uniform int n_danos = 0;
varying vec3 lp; varying vec3 ln;
float h(vec3 p){ return fract(sin(dot(p, vec3(127.1,311.7,74.7))) * 43758.5453); }
float ru(vec3 p){ vec3 i = floor(p); vec3 f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){
	lp = VERTEX; ln = NORMAL;
	for (int i = 0; i < n_danos; i++) {              // la chapa se hunde hacia dentro
		vec3 d = VERTEX - danos[i].xyz; float r = 0.24 + 0.30 * danos[i].w; float k = 1.0 - dot(d, d) / (r * r);
		if (k > 0.0) VERTEX -= normalize(vec3(danos[i].x, 0.0, danos[i].z * 0.8)) * k * k * (0.018 + 0.050 * danos[i].w) * (0.6 + 0.8 * ru(lp * 9.0));
	}
}
void fragment(){
#ifndef MOVIL
	vec3 c = floor(lp * 900.0);
	float cerca = smoothstep(3.0, 0.6, length(VERTEX));
	vec3 f = (vec3(h(c), h(c + 7.0), h(c + 13.0)) - 0.5) * 0.10 * cerca;
	NORMAL = normalize(NORMAL + f);
#endif
	ALBEDO = color * mix(1.0, 0.9, mojado); METALLIC = 0.55; ROUGHNESS = 0.34;
	float ara = 0.0;
	for (int i = 0; i < n_danos; i++) {
		vec3 d = lp - danos[i].xyz; float r = 0.26 + 0.32 * danos[i].w; float k = smoothstep(r, r * 0.35, length(d * vec3(1.0, 1.25, 1.0)));
		if (k <= 0.0) continue;
		float e = 0.02; vec3 q = lp * 9.0; vec3 g = vec3(ru(q + vec3(e,0,0)) - ru(q - vec3(e,0,0)), ru(q + vec3(0,e,0)) - ru(q - vec3(0,e,0)), ru(q + vec3(0,0,e)) - ru(q - vec3(0,0,e))) / (2.0 * e);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz * k * (0.10 + 0.35 * danos[i].w));      // abolladuras
		float ray = ru(vec3(lp.x * 5.0, lp.y * 95.0 + ru(lp * 7.0) * 3.0, lp.z * 5.0)); ara = max(ara, smoothstep(0.62, 0.78, ray + k * 0.16 * (0.5 + danos[i].w)) * k);
	}
	ALBEDO = mix(ALBEDO, mix(vec3(0.42), color * 0.35 + 0.18, step(0.5, ru(lp * 21.0))), ara * 0.85); METALLIC = mix(METALLIC, 0.2, ara);
#ifdef MOVIL
	ROUGHNESS = 0.20;
#else
	CLEARCOAT = 1.0 - ara; CLEARCOAT_ROUGHNESS = 0.03;
#endif
	ROUGHNESS = mix(ROUGHNESS, 0.65, ara);
	AO = clamp(COLOR.r * 1.3, 0.0, 1.0); AO_LIGHT_AFFECT = 0.0;
	if (noche > 0.01) EMISSION = ALBEDO * luz_farolas((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0, 1.0, 0.0)) * AO * (0.25 + 0.5 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0));
}
