shader_type canvas_item;
// Ray-marched volumetric clouds, drawn into a small texture that covers only the band of sky the camera can see.
// Output is data, not colour: R sun light, G sky light, B silver lining (all premultiplied), A coverage. The sky shader colours it.
render_mode unshaded, blend_disabled;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(-0.2, 0.1, -1.0);
uniform float coverage = 0.5;
uniform float density = 9.0;
uniform vec3 light_dir = vec3(-0.5, 0.8, 0.3); // art light: from the sun side but raised and pulled forward, so the bank shows relief
uniform float base_h = 1.0;
uniform float top_h = 2.6;
uniform float scale = 0.17;
uniform float drift = 0.0;
uniform float sun_gap = 0.55;    // art control: opens the bank around the sun
uniform float near_cut = 6.0;   // km: clouds start here, so the player sees a bank of cumulus from the side and never their flat bases
uniform int steps = 40;
uniform int light_steps = 4;
uniform vec2 az_range = vec2(-1.2, 1.2);
uniform vec2 el_range = vec2(-0.03, 0.48);
const float R = 260.0;

float dist_to(float h, float dy) { return R * (-dy + sqrt(dy * dy + 2.0 * h / R)); }

float dens(vec3 p, float h, bool fine) {
	float k = clamp((h - base_h) / (top_h - base_h), 0.0, 1.0);
	vec3 q = p * scale + vec3(drift, 0.0, 0.0);
	float weather = texture(noise, vec3(q.xz * 0.31, 0.37)).r;
	float cov = clamp(coverage + (weather - 0.5) * 1.7, 0.0, 1.0) * smoothstep(near_cut, near_cut + 3.0, length(p.xz));
	vec2 sd = normalize(sun_dir.xz); cov -= sun_gap * smoothstep(0.965, 0.999, dot(normalize(p.xz), sd));
	float shape = smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.35 + cov * 0.4, 1.0, k));
	float d = texture(noise, q).r * shape - (1.0 - cov) * 0.62;
	if (d > 0.0) d -= (1.0 - texture(noise, q * vec3(3.1, 2.6, 3.1)).g) * 0.20 * (0.5 + k);
	if (fine && d > 0.0) d -= (1.0 - texture(noise, q * 6.1 + 0.4).g) * 0.06;
	return clamp(d * density, 0.0, 1.0);
}

void fragment() {
	vec2 suv = SCREEN_UV;   // position in the whole strip, not in the slice being refreshed
	float az = mix(az_range.x, az_range.y, suv.x), el = mix(el_range.y, el_range.x, suv.y);
	vec3 rd = vec3(sin(az) * cos(el), sin(el), -cos(az) * cos(el));
	float t0 = max(dist_to(base_h, rd.y), near_cut), t1 = clamp(dist_to(top_h, rd.y), t0, max(24.0, t0 + 6.0));
	float fine_dt = 0.11, big_dt = (t1 - t0) / float(steps) * 1.9;
	float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float t = t0 + big_dt * j * 0.6, T = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(rd, normalize(sun_dir));
	float hg = mix(0.72, 1.0, pow(clamp(mu * 0.5 + 0.5, 0.0, 1.0), 6.0));
	float fade = exp(-max(t0 - near_cut, 0.0) * 0.022);
	bool inside = false; int empty = 0;
	for (int i = 0; i < steps; i++) {      // long strides through clear air, short ones inside a cloud
		if (t > t1) break;
		vec3 p = rd * t; float h = p.y + dot(p.xz, p.xz) / (2.0 * R);
		float d = dens(p, h, inside);
		if (!inside) {
			if (d > 0.0) { inside = true; empty = 0; t = max(t - big_dt * 0.9, t0); continue; }
			t += big_dt; continue;
		}
		if (d > 0.004) {
			empty = 0;
			float od = 0.0; float ls = 0.16;
			for (int l = 1; l <= light_steps; l++) {
				vec3 lp = p + normalize(light_dir) * ls * float(l);
				od += dens(lp, lp.y + dot(lp.xz, lp.xz) / (2.0 * R), false) * ls;
			}
			float sun = exp(-od * 3.0);
			float amb = mix(0.35, 1.0, clamp((h - base_h) / (top_h - base_h), 0.0, 1.0));
			float a = 1.0 - exp(-d * fine_dt * 12.0);
			acc += T * a * vec3(sun * hg, amb, exp(-od * 6.0) * pow(max(mu, 0.0), 24.0));
			T *= 1.0 - a;
			if (T < 0.02) break;
		} else if (++empty > 6) { inside = false; }
		t += fine_dt;
	}
	float A = (1.0 - T) * fade;
	COLOR = vec4(clamp(acc * fade + (j - 0.5) / 255.0, 0.0, 1.0), A);
}
