shader_type spatial;
// Distant city: one MultiMesh, one draw. Windows are computed, not modelled.
render_mode diffuse_lambert, specular_disabled;
uniform vec4 lit_a : source_color = vec4(1.0, 0.72, 0.35, 1.0);
uniform vec4 lit_b : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float lit_amount = 0.4;
uniform float lit_energy = 0.75;
varying vec3 op; varying flat vec4 cu;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); op = VERTEX * s; cu = INSTANCE_CUSTOM; }
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), on = cross(dFdx(op), dFdy(op));
	if (dot(n, VIEW) < 0.0) { n = -n; on = -on; }
	NORMAL = n; vec3 a = abs(on);
	vec3 c = COLOR.rgb; ROUGHNESS = 0.9;
	if (a.y < max(a.x, a.z)) {
		vec2 uv = (a.x > a.z ? op.zy : op.xy) / vec2(mix(0.9, 1.5, cu.y), mix(1.1, 1.6, cu.z));
		vec2 id = floor(uv), f = fract(uv);
		vec2 w = smoothstep(vec2(0.22, 0.22), vec2(0.28, 0.28), f) * smoothstep(vec2(0.78, 0.74), vec2(0.72, 0.68), f);
		float win = w.x * w.y; float r = h2(id + cu.x * 97.0);
		float on_ = step(1.0 - lit_amount, r);
		c = mix(c, c * 0.45, win);
		EMISSION = mix(lit_a.rgb, lit_b.rgb, step(0.82, h2(id + 7.7 + cu.x * 31.0))) * win * on_ * lit_energy * mix(0.5, 1.2, h2(id + 3.1));
	}
	ALBEDO = c;
}
