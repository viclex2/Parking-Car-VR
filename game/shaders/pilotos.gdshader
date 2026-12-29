shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float encendido = 0.0;
void fragment(){
	vec3 c = texture(tex, UV).rgb; ALBEDO = c; ROUGHNESS = 0.22; METALLIC = 0.1;
	float rojo = smoothstep(0.08, 0.35, c.r - max(c.g, c.b));
	EMISSION = vec3(1.0, 0.03, 0.02) * rojo * encendido;
}
