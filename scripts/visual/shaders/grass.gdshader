shader_type spatial;
// Tufts of a MultiMesh: the root stays, the tips lean in waves that cross the field. Lit from above, or it looks like paper.
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
uniform float wind = 0.22;
varying float tip;
void vertex() {
	tip = UV.y;
	vec3 at = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.7 + at.x * 0.35 + at.z * 0.22) + 0.4 * sin(TIME * 3.9 + at.x * 1.3);
	VERTEX.x += gust * wind * tip * tip;
	NORMAL = normalize(vec3(0.0, 1.0, 0.25));
}
void fragment() { NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.25, 0.0)).xyz); ALBEDO = COLOR.rgb * mix(0.45, 1.15, tip); ROUGHNESS = 1.0; }
