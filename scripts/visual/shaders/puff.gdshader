shader_type spatial;
// Sea of clouds: faceted, cool, without the shadows of the trees, and it melts into the haze at its lower edge.
render_mode specular_disabled, shadows_disabled;
uniform vec4 shade : source_color = vec4(0.55, 0.75, 0.85, 1.0);
uniform vec4 base : source_color = vec4(0.75, 0.88, 0.92, 1.0);
uniform float melt_top = -4.6;
uniform float melt_bottom = -6.4;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float top = smoothstep(-0.1, 0.9, dot(NORMAL, up));
	vec3 c = mix(shade.rgb, COLOR.rgb, top);
	ALBEDO = mix(base.rgb, c, smoothstep(melt_bottom, melt_top, world.y));
	ROUGHNESS = 1.0;
}
void light() {   // only the strength of the sun: its warm color would turn them into dunes
	float l = dot(NORMAL, LIGHT) * 0.35 + 0.65;
	DIFFUSE_LIGHT += vec3(dot(LIGHT_COLOR, vec3(0.333))) * ATTENUATION * l / PI;
}
