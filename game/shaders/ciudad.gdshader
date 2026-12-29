shader_type spatial;
#ifdef MOVIL
#define MAXN 9.0
#define DSOL_A 11.0
#define DSOL_B 17.0
#else
#define MAXN 40.0
#define DSOL_A 24.0
#define DSOL_B 34.0
#endif
// Toda la ciudad con un solo material: la textura va por capa (UV.x), el tinte y la sombra ambiental en el color del vértice.
uniform sampler2DArray pila_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pila_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pila_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D luz : filter_linear, repeat_disable, hint_default_white;
uniform vec4 luz_caja;            // origen x,z y tamaño
varying flat vec2 cap; varying vec3 wp; varying vec3 wn; varying flat float suelo;
void vertex(){ cap = UV; suelo = UV2.x; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment(){
	vec3 n = normalize(wn); vec3 a = abs(n); vec2 uv; vec3 t; vec3 b;
	if (a.y > a.x && a.y > a.z) { uv = wp.xz; t = vec3(1,0,0); b = vec3(0,0,-1); }
	else { vec3 h = normalize(vec3(-n.z, 0.0, n.x)) * -1.0; uv = vec2(dot(wp, h), -wp.y); t = h; b = vec3(0,1,0); }
	uv *= cap.y * (abs(cap.x - 6.0) < 0.5 ? 1.9 : (abs(cap.x - 1.0) < 0.5 ? 1.5 : 1.0));
	vec3 c = COLOR.rgb * 2.0; float r = 0.55; float ao = COLOR.a; float sol = 1.0;
	float d = length(VERTEX);
	if (cap.x < 7.5) {
		vec3 q = vec3(uv, cap.x); vec3 tx = texture(pila_c, q).rgb;
		// rompe la repetición con la misma textura a otra escala
		float g = texture(pila_c, vec3(uv * 0.137, cap.x)).g / max(0.02, textureLod(pila_c, vec3(uv * 0.137, cap.x), 8.0).g);
		c *= tx * mix(1.0, g, 0.38);
#ifdef MOVIL
		r = 0.78;
#else
		vec3 arm = texture(pila_a, q).rgb; r = clamp(arm.g, 0.08, 1.0); ao *= mix(1.0, arm.r, 0.8);
#endif
		if (d < MAXN) { vec3 nm = texture(pila_n, q).xyz * 2.0 - 1.0; nm.xy *= smoothstep(MAXN, MAXN * 0.45, d); vec3 w = normalize(t * nm.x + b * nm.y + n * max(nm.z, 0.2)); NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz); }
	}
	if (suelo > 0.5 && wp.y < 0.6) {
		vec2 l = texture(luz, (wp.xz - luz_caja.xy) / luz_caja.zw).rg; ao *= mix(0.55, 1.0, l.r);
		sol = mix(1.0, l.g, smoothstep(DSOL_A, DSOL_B, d));
	}
	ALBEDO = c; ROUGHNESS = r; SPECULAR = 0.35; AO = ao * sol; AO_LIGHT_AFFECT = 1.0 - sol;
	// luz que rebota del suelo y las fachadas
	EMISSION = c * vec3(0.105, 0.098, 0.088) * ao * (0.6 + 0.4 * (1.0 - n.y)) + c * vec3(0.26, 0.28, 0.32) * ao * (1.0 - sol);
}
