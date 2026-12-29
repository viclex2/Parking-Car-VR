shader_type spatial;
uniform vec3 color : source_color = vec3(0.02,0.11,0.32);
varying vec3 lp;
float h(vec3 p){ return fract(sin(dot(p, vec3(127.1,311.7,74.7))) * 43758.5453); }
void vertex(){ lp = VERTEX; }
void fragment(){
#ifndef MOVIL
	vec3 c = floor(lp * 900.0);
	float cerca = smoothstep(3.0, 0.6, length(VERTEX));
	vec3 f = (vec3(h(c), h(c + 7.0), h(c + 13.0)) - 0.5) * 0.10 * cerca;
	NORMAL = normalize(NORMAL + f);
#endif
	ALBEDO = color; METALLIC = 0.55; ROUGHNESS = 0.34;
#ifdef MOVIL
	ROUGHNESS = 0.20;
#else
	CLEARCOAT = 1.0; CLEARCOAT_ROUGHNESS = 0.03;
#endif
	AO = clamp(COLOR.r * 1.3, 0.0, 1.0); AO_LIGHT_AFFECT = 0.0;
}
