shader_type sky;
uniform vec3 top : source_color;
uniform vec3 haze : source_color;
uniform vec3 foothill : source_color;
uniform float grey;
uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;
void sky(){
	vec3 ray=EYEDIR;
	float y=max(0.,ray.y);
	vec2 p=ray.xz/(y+.32)*.14;
	p.x+=TIME*.0014;
	float cloud=texture(vapour,p).r*.7+texture(vapour,p*2.7).r*.3;
	vec3 air=mix(haze,top,smoothstep(-.02,.58,y));
	air=mix(air,haze*(1.2-grey*.38),smoothstep(.42,.65,cloud)*.81);
	float mountain = .068+.038*sin(ray.z*7.)+.043*sin(ray.x*9.+.2);
	mountain += .13*(texture(vapour,ray.xz*.81).r-.5)+.037*(texture(vapour,ray.xz*3.1).r-.5);
	air=mix(mix(foothill,haze,.73),air,smoothstep(mountain-.001,mountain+.001,y));
	float ridge=.044+.026*sin(13.*ray.x+ray.z*3.7)+.036*(texture(vapour,ray.xz*2.).r-.5);
	air=mix(mix(foothill,haze,.53),air,smoothstep(ridge-.001,ridge+.001,y));
	COLOR=air;
}
