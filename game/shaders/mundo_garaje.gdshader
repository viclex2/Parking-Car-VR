shader_type spatial;
render_mode ambient_light_disabled;
#define EXT 1
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D luz : filter_linear, repeat_disable;
uniform vec3 tinte : source_color = vec3(1.0);
uniform float escala = 0.5;
uniform float con_textura = 1.0;
uniform float rugosidad = 0.8;
uniform float mult_rug = 1.0;
uniform float metal = 0.0;
uniform float fuerza_luz = 1.0;
uniform int banda = 0;
uniform float brillo_suelo = 0.0;
varying vec3 wp; varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz); }
void fragment(){
	vec3 n=normalize(wn); vec3 a=abs(n); vec2 uv; vec3 t; vec3 b;
	if(a.y>a.x&&a.y>a.z){uv=wp.xz; t=vec3(1,0,0); b=vec3(0,0,-1);} else if(a.x>a.z){uv=vec2(wp.z*sign(n.x)*-1.0,-wp.y); t=vec3(0,0,-sign(n.x)); b=vec3(0,1,0);} else {uv=vec2(wp.x*sign(n.z),-wp.y); t=vec3(sign(n.z),0,0); b=vec3(0,1,0);}
	uv*=escala;
	vec3 c=tinte; float r=rugosidad; float ao=1.0;
	if(con_textura>0.5){
		c*=texture(tex_c,uv).rgb;
		float gr=texture(tex_c,uv*0.137).g/max(0.02,textureLod(tex_c,uv*0.137,8.0).g); c*=mix(1.0,gr,0.35);
#ifdef MOVIL
		r=clamp(0.85*mult_rug,0.05,1.0);
		if(length(VERTEX)<9.0)
#else
		vec3 arm=texture(tex_a,uv).rgb; ao=arm.r; r=clamp(arm.g*mult_rug,0.05,1.0);
#endif
		{
		vec3 nm=texture(tex_n,uv).xyz*2.0-1.0; nm.z=sqrt(max(0.0,1.0-dot(nm.xy,nm.xy)));
		vec3 w=normalize(t*nm.x+b*nm.y+n*nm.z); NORMAL=normalize((VIEW_MATRIX*vec4(w,0.0)).xyz);
		}
	}
	if(banda==1){ float h=wp.y+3.28; if(h<1.05){c=mix(c,vec3(0.06,0.16,0.27)*(0.7+0.6*c.g),0.92);r=0.45;} else if(h<1.17){c=mix(c,vec3(0.85,0.85,0.82),0.9);} }
	if(banda==2){ float h=wp.y+3.28; if(h<1.0){ float s=step(0.5,fract((h+ (wp.x+wp.z))*2.2)); c=mix(vec3(0.75,0.52,0.03),vec3(0.03),s)*(0.6+0.7*c.g);r=0.5;} else if(h>1.5&&h<2.0){c=vec3(0.78,0.78,0.75);} }
	vec3 refl=vec3(0.0);
	if(brillo_suelo>0.0 && n.y>0.7){
		vec3 V=normalize(wp-CAMERA_POSITION_WORLD); vec3 nn=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz); nn=normalize(mix(n,nn,0.25)); vec3 R=reflect(V,nn);
		if(R.y>0.01){
			float s=(-1.02-wp.y)/R.y; vec2 q=wp.xz+R.xz*s; float sg=0.10+r*0.34*s;
			for(int i=0;i<3;i++){ float zz=float[3](-38.0,-46.0,-54.0)[i]; float dx=q.x-(-36.0+8.0*round((q.x+36.0)/8.0)); float ex=max(abs(dx)-0.6,0.0); float e=(ex*ex)/(sg*sg)+pow(q.y-zz,2.0)/(sg*sg*0.8);
				refl+=vec3(1.0,0.95,0.86)*exp(-e)*min(6.0,0.55/(sg*sg)); }
			refl*=smoothstep(60.0,20.0,s);
		}
		float fr=0.035+0.55*pow(1.0-clamp(dot(-V,n),0.0,1.0),5.0); refl=(refl+vec3(0.10,0.098,0.09))*fr*brillo_suelo;
	}
	ALBEDO=c; ROUGHNESS=r; METALLIC=metal; SPECULAR=0.4;
	EMISSION=c*texture(luz,UV2).rgb*fuerza_luz*ao+refl;
}
