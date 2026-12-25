shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;
uniform float wet = 0.0;
uniform bool road = false;
varying vec2 place;
void vertex(){
	place = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment(){
	float broad = texture(mottling,place*.021).r;
	float moss = texture(mottling,place*.16).r;
	float grit = texture(mottling,place*1.74).r;
	float fleck = texture(mottling,place*4.0).r;
	float tone = broad*.54+moss*.30+grit*.16;
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	float damp = wet * smoothstep(.37,.64,moss*.5+grit*.18+broad*.32);
	vec3 grass = mix(vec3(.078,.176,.046),vec3(.31,.391,.073),smoothstep(.18,.8,tone));
	if(road){
		float track=abs(UV.x-.5)*2.0;
		float rut = 1.0-smoothstep(.09,.19,abs(track-.42+.055*(broad-.5)));
		paint *= (.91-rut*.19+tone*.18);
		paint = mix(paint,grass,smoothstep(.66,1.02,track+(moss-.49)*.49));
	} else if(paint.g>paint.r*1.2){
		paint=grass;
	}
	ALBEDO=paint*(.63+.32*tone+.26*grit+.16*fleck)*(1.0-.28*damp);
	ROUGHNESS=.96-.6*damp;
	SPECULAR=.22;
}
