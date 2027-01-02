shader_type spatial;
// Impact card: star core, two octagonal signal rings and speed lines. One quad, one draw per hit.
render_mode unshaded, blend_add, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 body_a = vec3(0.0, -99.0, 0.0);   // feet of both fighters: the card is erased over their bodies
uniform vec3 body_b = vec3(0.0, -99.0, 0.0);
instance uniform vec4 col : source_color = vec4(0.3, 0.9, 1.0, 1.0);
instance uniform vec4 shape = vec4(1.0, 9.0, 0.0, 1.0); // progress 0..1, spikes, seed, brightness
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float oct(vec2 p) { p = abs(p); return max(max(p.x, p.y), (p.x + p.y) * 0.7071); }
bool in_body(vec3 w, vec3 f) { vec3 d = w - f; return d.y > 0.04 && d.y < 2.1 && length(d.xz) < 0.95; }
void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float body = (in_body(w, body_a) || in_body(w, body_b)) ? 0.10 : 1.0;
	vec2 p = UV * 2.0 - 1.0; float t = shape.x, r = length(p), a = atan(p.y, p.x) + shape.z;
	float e = 1.0 - pow(1.0 - t, 3.0);
	float sp = pow(abs(cos(a * shape.y * 0.5)), 3.0) * (0.75 + 0.25 * sin(a * 3.0 + shape.z * 5.0));
	float star = smoothstep(0.03, -0.03, r - mix(0.62, 0.15, t) * (0.16 + 0.84 * sp)) * (1.0 - t);
	float o = oct(p);
	float ring = smoothstep(0.05 * (1.0 - t) + 0.012, 0.0, abs(o - e * 0.92)) * (1.0 - t);
	float ring2 = smoothstep(0.03 * (1.0 - t) + 0.008, 0.0, abs(o - e * 0.62)) * (1.0 - t) * step(0.0, sin(a * 8.0));
	float ln = step(0.86, fract(sin(floor(a * 7.0) * 12.99 + shape.z) * 437.5)) * smoothstep(0.35, 0.6, r) * smoothstep(1.0, 0.75, r) * smoothstep(e * 1.1, e * 0.7, r) * (1.0 - t);
	if (shape.y < 1.0) { star = 0.0; ln = 0.0; }   // no spikes: only the rings
	float fade = smoothstep(1.0, 0.92, r);
	ALBEDO = (mix(col.rgb, vec3(1.0), smoothstep(0.30, 0.0, r)) * star * 1.5 + col.rgb * (ring * 2.2 + ring2 * 1.6) + vec3(1.0, 0.95, 0.85) * ln * 0.9) * fade * shape.w * body;
}
