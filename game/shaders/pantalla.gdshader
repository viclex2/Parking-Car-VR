shader_type spatial;
render_mode unshaded;
uniform sampler2D imagen : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brillo = 1.0;
void fragment(){ ALBEDO = texture(imagen, UV).rgb * brillo; }
