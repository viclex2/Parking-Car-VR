shader_type spatial;
render_mode unshaded;
uniform sampler2D imagen : source_color, filter_linear, repeat_disable;
void fragment(){ ALBEDO = texture(imagen, vec2(1.0-UV.x, UV.y)).rgb * vec3(0.93,0.96,0.97); }
