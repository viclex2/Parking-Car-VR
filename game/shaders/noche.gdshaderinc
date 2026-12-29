// Noche, lluvia y farolas: lo comparten todos los sombreadores del mundo. Los valores los pone tiempo.gd.
global uniform float noche;          // 0 día, 1 noche cerrada
global uniform float nublado;        // 1 = cielo cubierto, sin sol
global uniform float mojado;         // 0 seco, 1 empapado
global uniform float lluvia;         // 1 = está lloviendo
global uniform sampler2D farolas : filter_linear, repeat_disable;   // luz de farolas y escaparates sobre el suelo
global uniform float base_suelo;     // altura del suelo por donde se va (mapas con cuestas)
global uniform vec4 caja_farolas;    // origen x,z y tamaño
vec3 luz_farolas(vec3 w, vec3 n){
	vec2 uv = (w.xz + n.xz * 1.3 - caja_farolas.xy) / caja_farolas.zw;
	float l = textureLod(farolas, uv, 0.0).r; l *= l * 1.6;
	float pared = 1.0 - clamp(n.y, 0.0, 1.0);
	l *= mix(1.0, 0.75 * smoothstep(8.5, 3.6, w.y - base_suelo), pared);
	return vec3(1.0, 0.76, 0.47) * l * noche * 0.95;
}
float az(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float charcos(vec2 p){                // manchas de agua: 0..1
	vec2 i = floor(p * 0.22); vec2 f = fract(p * 0.22); f = f * f * (3.0 - 2.0 * f);
	return smoothstep(0.42, 0.72, mix(mix(az(i), az(i + vec2(1,0)), f.x), mix(az(i + vec2(0,1)), az(i + vec2(1,1)), f.x), f.y));
}
vec2 ondas(vec2 p, float t){          // anillos de las gotas al caer
	vec2 r = vec2(0.0);
	for (int k = 0; k < 2; k++) { vec2 q = p * (3.1 + float(k) * 1.3) + float(k) * 17.0; vec2 i = floor(q); vec2 f = fract(q) - 0.5; float h = az(i); float s = fract(t * (0.9 + h * 0.5) + h * 7.0); vec2 c = f - (vec2(az(i + 3.1), az(i + 9.7)) - 0.5) * 0.5; float d = length(c);
		r += c / max(d, 0.02) * sin((d - s * 0.45) * 70.0) * smoothstep(0.05, 0.0, abs(d - s * 0.45)) * (1.0 - s); }
	return r;
}
