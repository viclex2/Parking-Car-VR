shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
void fragment(){
	float w = fwidth(UV.x); float b = 0.13; float d = abs(fract(UV.x / b) - 0.5) * b; float ln = 1.0 - smoothstep(0.009, 0.009 + max(w, 0.002), d);
	ln = mix(ln, 0.16, smoothstep(0.02, 0.07, w));
	float s = min(UV.y, 1.0 - UV.y); if (s < 0.045) ln = 1.0;
	ALBEDO = COLOR.rgb * 2.0; ROUGHNESS = 0.5; ALPHA = ln; ALPHA_SCISSOR_THRESHOLD = 0.35; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * 512.0;
}
