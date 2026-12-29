shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// luna del coche: casi invisible de frente y con brillo de cielo de refilón. Mucho más barata que un cristal completo.
varying vec3 wn;
void vertex(){ wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment(){
	vec3 n = normalize(NORMAL); float c = abs(dot(n, VIEW));
	float fr = pow(1.0 - c, 4.0);
	vec3 r = reflect(-VIEW, FRONT_FACING ? n : -n); float arriba = (INV_VIEW_MATRIX * vec4(r, 0.0)).y;
	ALBEDO = mix(vec3(0.05,0.07,0.06), mix(vec3(0.20,0.22,0.21), vec3(0.62,0.74,0.88), smoothstep(-0.05, 0.35, arriba)), clamp(fr*2.2,0.0,1.0));
	ALPHA = clamp(0.055 + fr * 0.42, 0.0, 0.5);
}
