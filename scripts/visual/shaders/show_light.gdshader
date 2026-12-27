shader_type spatial;
// Beam of a show light, a cone that fades towards the floor and at its sides, or its spot on the floor.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float power = 1.0;
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float spot = 0.0;   // 1: the disc on the floor
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float cone = pow(abs(dot(normalize(NORMAL), VIEW)), 2.0) * mix(0.10, 1.0, pow(clamp(at.y + 0.5, 0.0, 1.0), 1.6));
	float disc = smoothstep(0.5, 0.36, length(at.xz)) * 0.9;
	ALBEDO = color.rgb * color.a * power * mix(cone, disc, spot);
}
