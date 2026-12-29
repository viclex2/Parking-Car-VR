shader_type spatial;
instance uniform vec4 pintura : source_color = vec4(0.5,0.5,0.5,0.3);
instance uniform float freno = 0.0;         // 0 apagado, 1 luces de freno (sólo tráfico)
varying float hy; varying float at;
void vertex(){
	hy = VERTEX.y; at = VERTEX.z;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// forro interior: mismo sitio en pantalla pero 20 cm más lejos, así sólo asoma por los huecos
	if (UV.y > 2.5) v *= 1.0 + 0.20 / max(length(v), 0.3);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}
void fragment(){
	vec3 c = COLOR.rgb;
	float p = step(UV.x, -0.3);
	ALBEDO = mix(c, pintura.rgb, p);
	ROUGHNESS = mix(clamp(UV.x,0.06,1.0), 0.30, p);
	METALLIC = mix(clamp(1.0-UV.y,0.0,1.0), pintura.a, p);
	AO = smoothstep(-0.05, 0.55, hy) * 0.85 + 0.15;
	AO_LIGHT_AFFECT = 0.3;
	float rojo = (1.0 - p) * step(1.2, at) * step(0.45, hy) * smoothstep(0.05, 0.25, c.r - max(c.g, c.b));
	EMISSION = vec3(1.0, 0.008, 0.005) * rojo * freno * 0.95;
}
