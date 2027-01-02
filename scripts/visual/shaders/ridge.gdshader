shader_type spatial;
// Mountains and hills: faceted, two tints by height, rock map, and house lights on the lower slopes.
render_mode diffuse_burley, specular_disabled;
uniform sampler2DArray maps : filter_linear_mipmap, repeat_enable;
uniform vec4 low : source_color = vec4(0.3, 0.2, 0.16, 1.0);
uniform vec4 high : source_color = vec4(0.5, 0.28, 0.2, 1.0);
uniform vec4 lights : source_color = vec4(1.0, 0.75, 0.4, 1.0);
uniform float lights_amount = 0.0;
varying vec3 op;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { op = VERTEX; }
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n;
	float t = texture(maps, vec3(op.xy * 0.05, 7.0)).a;
	ALBEDO = mix(low.rgb, high.rgb, clamp(UV.y + (t - 0.5) * 0.8, 0.0, 1.0)) * (0.6 + t * 0.8);
	ROUGHNESS = 1.0;
	vec2 g = op.xy * vec2(1.5, 2.2); vec2 id = floor(g);
	float s = step(1.0 - lights_amount * smoothstep(0.42, 0.05, UV.y), h2(id)) * smoothstep(0.35, 0.12, length(fract(g) - 0.5));
	EMISSION = lights.rgb * s * 2.4;
}
