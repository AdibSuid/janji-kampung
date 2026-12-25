shader_type spatial;
render_mode cull_disabled;
uniform float breeze = 1.0;
void vertex(){
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float wave = sin(p.x*1.73+p.z*.8+TIME*2.3)+.4*sin(p.z*3.2+TIME*3.1);
	VERTEX.xz += vec2(.075,.033)*wave*VERTEX.y*VERTEX.y*breeze;
	NORMAL = vec3(0.,1.,0.);
}
void fragment(){
	NORMAL = normalize((VIEW_MATRIX * vec4(0.,1.,0.,0.)).xyz);
	ALBEDO = pow(COLOR.rgb,vec3(1.75));
	ROUGHNESS = .99;
}
