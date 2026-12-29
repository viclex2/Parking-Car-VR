shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
void fragment(){
	vec3 c = texture(tex, UV).rgb;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c, c * vec3(1.05, 0.88, 0.82), f * 0.5);
	NORMAL_MAP = texture(nor, UV).rgb; NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = 0.52; SPECULAR = 0.32; METALLIC = 0.0;
	BACKLIGHT = vec3(0.16, 0.045, 0.03);
}
