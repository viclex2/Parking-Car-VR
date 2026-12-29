shader_type spatial;
// Cristales del mapa de aparcamientos: detrás se ve un interior falso con profundidad.
#include "res://shaders/noche.gdshaderinc"
varying vec3 wp; varying vec3 wn;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
float h(float x){ return fract(sin(x * 127.1) * 43758.5453); }
void fragment(){
	vec3 n = normalize(wn); if (!FRONT_FACING) n = -n; vec3 t = normalize(vec3(n.z, 0.0, -n.x)); vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	vec2 p = vec2(dot(wp, t), wp.y); float z = max(-dot(v, n), 0.05); vec2 dir = vec2(dot(v, t), v.y) / z; vec3 c; float luzi = 0.0; float r = 0.06;
	if (wp.y < 3.6) {                                   // planta baja: tienda iluminada
		float f = 4.0; vec2 q = p + dir * f; float techo = 3.3;
		if (q.y < 0.15) { float d = (0.15 - p.y) / min(dir.y, -0.001); c = vec3(0.60,0.58,0.53) * (0.8 + 0.35 * step(0.7, fract((p.x + dir.x * d) * 0.4))); }
		else if (q.y > techo) { float d = (techo - p.y) / max(dir.y, 0.001); vec2 g = fract(vec2((p.x + dir.x * d) * 0.42, d * 0.8)); c = mix(vec3(0.42,0.41,0.39), vec3(1.9,1.8,1.6), step(0.25, g.x) * step(g.x, 0.75) * step(0.35, g.y) * step(g.y, 0.55)); }
		else { float e = fract(q.y * 1.8); vec2 g = floor(vec2(q.x * 5.0, q.y * 1.8)); float a = h(g.x * 1.31 + g.y * 7.7);
			vec3 cosa = mix(vec3(0.70,0.22,0.12), vec3(0.18,0.42,0.55), h(a * 9.0)); cosa = mix(cosa, vec3(0.80,0.70,0.35), h(a * 5.0) * 0.6);
			c = e > 0.90 ? vec3(0.30) : ((e > 0.30 + 0.35 * a && fract(q.x * 5.0) > 0.1 && q.y < 2.3) ? cosa * 0.75 : vec3(0.55,0.53,0.48) * 0.75); }
		luzi = mix(0.50, 1.1, noche);
	} else {                                            // pisos: penumbra y cortina
		vec2 q = p + dir * 0.12; float id = floor(q.x * 0.35) + floor(wp.y / 3.0) * 13.0; float co = step(0.45, h(id));
		if (noche > 0.1 && h(id * 5.7) < 0.38) luzi = noche * 0.9;
		c = luzi > 0.0 ? vec3(0.75,0.52,0.30) : vec3(0.035,0.037,0.042); if (co > 0.5 && fract(q.x * 0.35 * 2.0) < 0.35 + 0.4 * h(id * 3.0)) { c = vec3(0.40,0.38,0.34) * (0.75 + 0.25 * sin(q.x * 70.0)); r = 0.3; }
	}
	ALBEDO = c * (luzi > 0.0 ? 0.25 : 1.0); ROUGHNESS = r; SPECULAR = 0.62; EMISSION = c * luzi * vec3(1.0,0.94,0.82); AO = 0.75;
}
