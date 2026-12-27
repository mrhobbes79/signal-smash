shader_type spatial;
// Lit faceted chunk for dust, smoke and debris. Opaque: no overdraw, no sorting, matches the low-poly world.
render_mode diffuse_lambert_wrap, specular_disabled;
uniform float glow = 0.0;
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n; ALBEDO = COLOR.rgb; ROUGHNESS = 1.0; EMISSION = COLOR.rgb * glow;
}
