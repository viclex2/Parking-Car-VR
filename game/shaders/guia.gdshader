shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// flechas y caja de la autoescuela
void fragment(){ ALBEDO = COLOR.rgb * 1.1; ALPHA = COLOR.a * (0.72 + 0.20 * sin(TIME * 3.0)); }
