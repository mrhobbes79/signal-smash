shader_type spatial;
// Fighters: same packed maps, plus soft two-band light, sky rim, a light floor and hit flash. Always the clearest thing on screen.
render_mode specular_schlick_ggx, fog_disabled;   // haze belongs to the set: it must never wash out a fighter
uniform sampler2DArray maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rim_color : source_color = vec4(1.0, 0.7, 0.45, 1.0);
uniform float rim_energy = 0.75;
uniform float light_floor = 0.10;
uniform float gloss = 1.0;
uniform float detail = 1.0;   // the menu art is large: it uses less, or the weave turns into dots
instance uniform float flash = 0.0;
varying vec3 op;

void vertex() { op = VERTEX; }

void fragment() {
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 n = normalize(cross(dx, dy));
	vec3 on = cross(dFdx(op), dFdy(op));
	if (dot(n, VIEW) < 0.0) { n = -n; on = -on; }
	vec3 a = abs(on);
	vec2 uv = ((a.y >= a.x && a.y >= a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy)) * 1.6;
	vec4 m = texture(maps, vec3(uv, UV2.x));
	vec2 u1 = dFdx(uv), u2 = dFdy(uv);
	vec3 p2 = cross(dy, n), p1 = cross(n, dx);
	vec3 T = p2 * u1.x + p1 * u2.x, B = p2 * u1.y + p1 * u2.y;
	float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	vec2 b = (m.rg * 2.0 - 1.0) * 0.7 * detail;
	vec3 nn = normalize(T * k * b.x + B * k * b.y + n);
	NORMAL = nn;
	float edge = 1.0 - COLOR.a;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 c = COLOR.rgb;   // already linear there
#else
	vec3 c = pow(COLOR.rgb, vec3(2.2));
#endif
	c *= mix(1.0, m.a * 2.0, 0.55 * detail);
	c = mix(c, c * 1.35 + 0.05, edge);
	ALBEDO = c;
	ROUGHNESS = m.b;
	SPECULAR = 0.5;
	METALLIC = UV2.y;
	// rim looks at the smooth normal so it follows the silhouette, not each facet
	float f = pow(1.0 - clamp(dot(mix(n, normalize(NORMAL), 0.5), VIEW), 0.0, 1.0), 3.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	f *= 0.45 + 0.55 * clamp(dot(n, up) + 0.6, 0.0, 1.0);
	EMISSION = c * light_floor + rim_color.rgb * f * rim_energy;
	float fl = flash * flash;
	EMISSION = mix(EMISSION, mix(vec3(1.05), c * 1.8 + 0.3, 0.5), fl);
	ALBEDO *= 1.0 - fl;
}

void light() {
	float nl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float band = mix(smoothstep(0.42, 0.52, nl) * 0.72 + smoothstep(0.78, 0.86, nl) * 0.28, nl * nl, 0.35);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * band / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float g = pow(clamp(dot(NORMAL, h), 0.0, 1.0), mix(90.0, 6.0, ROUGHNESS)) * (1.0 - ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * g * SPECULAR_AMOUNT * 0.9 * gloss;
}
