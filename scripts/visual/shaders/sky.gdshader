shader_type sky;
// Atmosphere: single scattering with Rayleigh, Mie and ozone, solved ONCE into the radiance cubemap and read back
// (pattern from the Godot sky shader docs). No TIME and no POSITION here on purpose: either one re-renders the cubemap every frame.
uniform vec3 sun_dir = vec3(-0.2, 0.1, -1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.8, 0.55, 1.0);
uniform vec4 zenith : source_color = vec4(0.3, 0.12, 0.5, 1.0);
uniform vec4 mid : source_color = vec4(0.9, 0.25, 0.4, 1.0);
uniform vec4 horizon : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float turbidity = 1.0;     // Mie multiplier: dust, smog, humidity
uniform float scatter = 1.0;       // how much of the physical result is used
uniform float art = 0.6;           // how much of the arena palette is added
uniform float sun_size = 0.03;
uniform float sun_energy = 6.0;
uniform float stars = 0.0;
uniform vec4 cloud_lit : source_color = vec4(1.0, 0.75, 0.5, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.45, 0.2, 0.45, 1.0);
uniform float cloud_energy = 1.0;
uniform float cloud_alpha = 1.0;
uniform float cloud_bands = 0.35;   // 0 = smooth volume, 1 = three hard tones
uniform sampler2D clouds : filter_linear, repeat_disable, hint_default_transparent;
uniform vec2 az_range = vec2(-1.2, 1.2);
uniform vec2 el_range = vec2(-0.03, 0.48);

const float RG = 6360.0;
const float RT = 6460.0;
const vec3 BR = vec3(0.005802, 0.013558, 0.0331);
const float BM = 0.003996;
const vec3 BO = vec3(0.00065, 0.001881, 0.000085);

float exit_dist(vec3 o, vec3 d, float r) { float b = dot(o, d); return -b + sqrt(max(b * b - dot(o, o) + r * r, 0.0)); }
vec3 od_step(vec3 p) { float h = length(p) - RG; return vec3(exp(-h / 8.0), exp(-h / 1.2), max(0.0, 1.0 - abs(h - 25.0) / 15.0)); }
vec3 ext(vec3 o) { return BR * o.x + vec3(BM * 1.11 * turbidity) * o.y + BO * o.z; }

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const int VS = 6;      // no usable RADIANCE in the background pass here: the sky is solved per pixel, with fewer steps
const int LS = 3;
#else
const int VS = 20;
const int LS = 8;
#endif

vec3 atmosphere(vec3 d) {
	d.y = max(d.y, 0.004); d = normalize(d);
	vec3 s = normalize(sun_dir); vec3 o = vec3(0.0, RG + 0.6, 0.0);
	float dt = exit_dist(o, d, RT) / float(VS); vec3 od = vec3(0.0), r = vec3(0.0), m = vec3(0.0);
	for (int i = 0; i < VS; i++) {
		vec3 p = o + d * dt * (float(i) + 0.5); vec3 e = od_step(p) * dt; od += e;
		float ls = exit_dist(p, s, RT) / float(LS); vec3 lo = vec3(0.0);
		for (int j = 0; j < LS; j++) lo += od_step(p + s * ls * (float(j) + 0.5)) * ls;
		vec3 T = exp(-ext(od + lo)); r += T * e.x; m += T * e.y;
	}
	float mu = dot(d, s); float g = 0.76;
	float pr = 0.0597 * (1.0 + mu * mu);
	float pm = 0.1194 * (1.0 - g * g) * (1.0 + mu * mu) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
	return (r * BR * pr + m * BM * turbidity * pm) * 22.0;
}

float hash(vec3 p) { p = fract(p * vec3(443.897, 441.423, 437.195)); p += dot(p, p.yzx + 19.19); return fract((p.x + p.y) * p.z); }

vec3 dome(vec3 d) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 grad = mix(mix(horizon.rgb, mid.rgb, smoothstep(0.0, 0.13, h)), zenith.rgb, smoothstep(0.07, 0.42, h));
	vec3 c = atmosphere(d) * scatter * mix(vec3(1.0), sun_tint.rgb * 1.4, 0.35) + grad * art;
	return mix(c, horizon.rgb * (art * 0.55 + 0.1), smoothstep(0.0, -0.25, d.y));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = dome(EYEDIR);
	} else {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 c = dome(EYEDIR);
#else
		vec3 c = texture(RADIANCE, EYEDIR).rgb;
#endif
		vec3 s = normalize(sun_dir); float mu = dot(EYEDIR, s);
		if (stars > 0.0) {
			vec3 q = floor(EYEDIR * 190.0); float v = hash(q);
			c += vec3(0.75, 0.85, 1.0) * stars * smoothstep(0.9965, 1.0, v) * smoothstep(0.55, 0.1, length(fract(EYEDIR * 190.0) - 0.5)) * smoothstep(0.02, 0.2, EYEDIR.y);
		}
		c += sun_tint.rgb * sun_energy * smoothstep(cos(sun_size), cos(sun_size * 0.88), mu);
		c += sun_tint.rgb * (pow(max(mu, 0.0), 700.0) * 0.8 + pow(max(mu, 0.0), 60.0) * 0.16) * min(sun_energy, 4.0) * 0.4;
		vec2 uv = vec2((atan(EYEDIR.x, -EYEDIR.z) - az_range.x) / (az_range.y - az_range.x), (el_range.y - asin(clamp(EYEDIR.y, -1.0, 1.0))) / (el_range.y - el_range.x));
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			vec2 px = 0.7 / vec2(textureSize(clouds, 0));   // four taps hide the march dither
			vec4 k = (texture(clouds, uv + px) + texture(clouds, uv - px) + texture(clouds, uv + vec2(px.x, -px.y)) + texture(clouds, uv + vec2(-px.x, px.y))) * 0.25 * cloud_alpha;
			float lit = k.r / max(k.a, 0.001);
			float hard = smoothstep(0.12, 0.17, lit) * 0.38 + smoothstep(0.30, 0.36, lit) * 0.34 + smoothstep(0.52, 0.58, lit) * 0.28;
			lit = mix(lit, hard, cloud_bands);
			vec3 cc = (mix(cloud_shade.rgb, cloud_lit.rgb, clamp(lit, 0.0, 1.0)) * (0.55 + 0.45 * k.g / max(k.a, 0.001)) + sun_tint.rgb * k.b * 1.6 / max(k.a, 0.001)) * cloud_energy;
			c = mix(c, cc, k.a);
		}
		COLOR = c;
	}
}
