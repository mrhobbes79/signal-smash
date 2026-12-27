shader_type spatial;
// One material for every static prop. Look = instance data, so equal meshes batch and no material is duplicated.
// Flat facets come from derivatives: meshes keep shared vertices and the low-poly look is guaranteed.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 surf = vec4(0.0, 0.0, 0.4, 0.0); // layer, metallic, tiles per metre, emission
instance uniform float sway = 0.0;                     // metres of wind at the free end (cloth, plants)
instance uniform float faded = 0.0;                    // 1 while it is translucent over a fighter: no shine and hardly any light
#ifdef SEE_THROUGH
instance uniform float opacity = 1.0;
#endif
varying vec3 op;

void vertex() {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY   // that one already gives linear vertex colors
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));   // here and not in each pixel
#endif
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	op = VERTEX * s + fract(NODE_POSITION_WORLD.zxy * 0.37) * 3.0;
	if (sway > 0.0) {
		float w = UV2.y * sway;
		VERTEX.z += sin(TIME * 2.3 + NODE_POSITION_WORLD.x * 1.7 + VERTEX.x * 3.0) * w;
		VERTEX.x += sin(TIME * 1.7 + NODE_POSITION_WORLD.x) * w * 0.35;
	}
}

void fragment() {
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 n = normalize(cross(dx, dy));
	vec3 on = cross(dFdx(op), dFdy(op));
	if (dot(n, VIEW) < 0.0) { n = -n; on = -on; }
	vec3 a = abs(on);
	vec2 uv = (a.y >= a.x && a.y >= a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy);
	uv *= surf.z;
#ifdef PLAIN
	vec4 m = vec4(0.5, 0.5, 0.65, 0.5);
#else
	vec4 m = texture(maps, vec3(uv, surf.x + UV2.x));
#endif
	// tangent frame from derivatives (no tangents stored in the meshes)
	vec2 u1 = dFdx(uv), u2 = dFdy(uv);
	vec3 p2 = cross(dy, n), p1 = cross(n, dx);
	vec3 T = p2 * u1.x + p1 * u2.x, B = p2 * u1.y + p1 * u2.y;
	float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	vec2 b = (m.rg * 2.0 - 1.0) * detail;
	NORMAL = normalize(T * k * b.x + B * k * b.y + n);
	vec3 c = tint.rgb * COLOR.rgb;
	float edge = 1.0 - COLOR.a;
	c *= mix(1.0, m.a * 2.0, detail);
	ALBEDO = mix(c, c * 1.5 + 0.03, edge);   // worn, lighter chamfers: reads as hand-made at any distance
	ROUGHNESS = clamp(m.b - edge * 0.12, 0.05, 1.0);
#ifdef SEE_THROUGH
	ALPHA = opacity;
#endif
	ROUGHNESS = mix(ROUGHNESS, 1.0, faded);
	SPECULAR = 0.5 * (1.0 - faded);
	METALLIC = surf.y * (1.0 - faded);
	EMISSION = tint.rgb * COLOR.rgb * surf.w * (1.0 - 0.8 * faded);
}
