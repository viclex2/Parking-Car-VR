shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grano_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tela_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float con_tex = 1.0;
uniform vec3 color : source_color = vec3(0.03);
uniform float rug = 0.62;
uniform float es_tela = 0.0;
uniform float ganancia = 1.0;
uniform float umbral = 0.16;
varying vec3 lp; varying vec3 ln;
varying float oc;
void vertex(){ lp = VERTEX; ln = NORMAL; oc = COLOR.r; }
void fragment(){
	vec3 c = con_tex > 0.5 ? texture(tex, UV).rgb : color;
	float l = dot(c, vec3(0.333));
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 a = abs(ln); vec2 uv; vec3 t; vec3 b;
	if (a.y > a.x && a.y > a.z) { uv = lp.xz; t = vec3(1,0,0); b = vec3(0,0,-1); }
	else if (a.x > a.z) { uv = vec2(lp.z, -lp.y); t = vec3(0,0,1); b = vec3(0,1,0); }
	else { uv = vec2(lp.x, -lp.y); t = vec3(1,0,0); b = vec3(0,1,0); }
	bool techo = con_tex > 0.5 && lp.y > 1.10 && l > 0.10;
	float tela = max(es_tela, techo ? 1.0 : 0.0);
	bool brillante = con_tex > 0.5 && l > umbral && !techo && es_tela < 0.5;
	vec3 n1 = texture(grano_n, uv * 15.0).xyz * 2.0 - 1.0;
#ifdef MOVIL
	vec3 n2 = n1;
#else
	vec3 n2 = texture(tela_n, uv * 26.0).xyz * 2.0 - 1.0;
#endif
	vec2 g = mix(n1.xy * 0.42, n2.xy * 0.75, tela) * (brillante ? 0.0 : 1.0);
	float dist = length(VERTEX); 
#ifdef MOVIL
	g *= 0.7 * smoothstep(1.2, 0.35, dist);
#else
	g *= smoothstep(2.4, 0.5, dist);
#endif

	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(t * g.x + b * g.y, 0.0)).xyz);
	ALBEDO = c * ganancia;
	ROUGHNESS = brillante ? 0.28 : mix(rug, 0.95, tela);
	METALLIC = brillante && sat < 0.12 ? 0.65 : 0.0;
	SPECULAR = mix(0.42, 0.15, tela);
	AO = clamp(oc * 1.25, 0.0, 1.0); AO_LIGHT_AFFECT = 0.25;
}
