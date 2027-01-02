shader_type spatial;
// Sea, river and pools: a flat plane with moving facets, the sky on it, and sparks on the path of the sun.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 near : source_color = vec4(0.0, 0.35, 0.45, 1.0);
uniform vec4 far : source_color = vec4(0.3, 0.7, 0.9, 1.0);
uniform vec4 glitter : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec3 sun = vec3(0.0, 0.2, -1.0);
uniform float waves = 1.0;
varying vec3 world;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz;
	float distance_ = -VERTEX.z;
	vec4 a = texture(maps, vec3(p * 0.09 + vec2(TIME * 0.012, TIME * 0.02), 7.0));
	vec4 b = texture(maps, vec3(p * 0.035 - vec2(TIME * 0.010, 0.0), 7.0));
	vec2 slope = ((a.rg + b.rg) - 1.0) * 0.55 * waves * smoothstep(140.0, 10.0, distance_);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	float k = smoothstep(6.0, 80.0, distance_);
	vec3 c = mix(near.rgb, far.rgb, k);
	c *= 0.82 + 0.36 * smoothstep(0.35, 0.65, (a.a + b.a) * 0.5);          // broad patches of current
	float crest = smoothstep(0.735, 0.76, a.a) * smoothstep(0.42, 0.6, b.a) * waves;
	ALBEDO = mix(c, vec3(1.0), crest * 0.55 * (1.0 - k));
	ROUGHNESS = 0.42; SPECULAR = 0.22;   // the low sun would burn a white hole in it
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	float path = pow(max(dot(normalize(eye.xz), normalize(sun.xz)), 0.0), 90.0);
	vec2 cell = p * vec2(1.3, 0.55) / max(distance_ * 0.045, 0.6); vec2 id = floor(cell);
	float twinkle = step(0.80, hash(id + floor(TIME * 2.5 + hash(id) * 7.0))) * smoothstep(0.5, 0.15, length(fract(cell) - 0.5));
	EMISSION = glitter.rgb * twinkle * (path * 2.6 + 0.03);
}
