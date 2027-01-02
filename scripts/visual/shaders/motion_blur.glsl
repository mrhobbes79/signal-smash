#[compute]
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 1) uniform sampler2D src;
layout(set = 0, binding = 2) uniform sampler2D velocity;
layout(push_constant, std430) uniform P { ivec4 rect; vec2 vel; vec2 size; vec4 body; } p;   // body: pass, centre x, centre y, radius (pixels)

// 1 when the pixel belongs to this fighter (inside its circle) and moves with it: compares the engine's motion vector with the fighter's own screen velocity
float moving(vec2 uv) {
	if (distance(uv * p.size, p.body.yz) > p.body.w) return 0.0;   // the other fighter is never touched
	// the engine stores previous minus current, hence the sign
	vec2 v = -textureLod(velocity, uv, 0.0).xy * p.size; float l = length(p.vel);
	return smoothstep(0.25, 0.6, dot(v, p.vel) / max(l * l, 1.0));
}
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(q, p.rect.zw))) return;
	q += p.rect.xy; vec2 uv = (vec2(q) + 0.5) / p.size; vec4 here = textureLod(src, uv, 0.0);
	if (p.body.x > 0.5) { imageStore(dst, q, here); return; }
	const int N = 22; vec3 acc = vec3(0.0); float w = 0.0;
	float j = fract(52.9829189 * fract(dot(vec2(q), vec2(0.06711056, 0.00583715))));
	for (int i = 0; i < N; i++) {
		float t = (float(i) + j) / float(N); vec2 s = uv + p.vel * t / p.size;   // look ahead: the fighter passed here t ago
		float m = moving(s) * (1.0 - t * 0.75); acc += textureLod(src, s, 0.0).rgb * m; w += m;
	}
	float self = moving(uv); float cover = clamp(w / float(N) * 2.1, 0.0, 0.88) * (1.0 - self);
	imageStore(dst, q, vec4(mix(here.rgb, acc / max(w, 0.001), cover), here.a));
}
