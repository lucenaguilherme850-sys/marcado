// Parede do prédio: duas texturas fotográficas (parte de cima e barra de baixo até 1,1 m),
// filete escuro separando, sujeira perto do chão e do teto. Coordenadas do mundo, então
// todas as paredes casam entre si. Barato: duas leituras de textura (cor + relevo).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D upper_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D upper_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D lower_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lower_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float upper_scale = 0.5; // repetições por metro
uniform float lower_scale = 0.6;
uniform vec3 upper_tint : source_color = vec3(1.0);
uniform vec3 lower_tint : source_color = vec3(1.0);
uniform float split = 1.1;
uniform float normal_strength = 0.7;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable; // manchas grandes (concreto em escala grande)

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv;
	if (abs(wnrm.y) > 0.6) {
		uv = wpos.xz;
	} else if (abs(wnrm.x) > abs(wnrm.z)) {
		uv = vec2(wpos.z * sign(wnrm.x), -wpos.y);
	} else {
		uv = vec2(-wpos.x * sign(wnrm.z), -wpos.y);
	}
	float low = step(wpos.y, split);
	vec3 up_c = texture(upper_tex, uv * upper_scale).rgb * upper_tint;
	vec3 lo_c = texture(lower_tex, uv * lower_scale).rgb * lower_tint;
	vec3 c = mix(up_c, lo_c, low);
	// filete de tinta escura entre as duas partes
	c *= 1.0 - (1.0 - smoothstep(0.012, 0.022, abs(wpos.y - split))) * 0.55;
	// sujeira de anos: mais escuro perto do chão e um pouco perto do teto
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.45, wpos.y));
	c *= mix(0.8, 1.0, smoothstep(3.0, 2.5, wpos.y));
	// manchas grandes de umidade e mão suja, que quebram a repetição da textura
	float dirt = dot(texture(dirt_tex, uv * 0.11 + vec2(0.37, 0.71)).rgb, vec3(0.333));
	c *= mix(0.62, 1.08, smoothstep(0.25, 0.75, dirt));
	ALBEDO = c;
	vec3 n_up = texture(upper_nrm, uv * upper_scale).rgb;
	vec3 n_lo = texture(lower_nrm, uv * lower_scale).rgb;
	NORMAL_MAP = mix(n_up, n_lo, low);
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = 0.88;
}
