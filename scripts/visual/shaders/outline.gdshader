shader_type spatial;
// Silhouette outline without stencil. The shell is pushed back in depth, so the body hides every inner line.
// Stencil materials always draw in the transparent pass (docs), where they would lose motion vectors.
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(0.03, 0.02, 0.06, 1.0);
uniform float energy = 1.0;  // above 1 so white survives the tone mapper and stays white
uniform float px = 3.0;      // pixels at 1080p
uniform float push = 0.7;    // metres
// index 6: chained materials share instance slots, without it this value lands in fighter.gdshader "flash"
instance uniform float floor_y : instance_index(6) = 0.0;   // feet height: near the floor the push shrinks, or the floor would hide the line
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	n.y *= sign(PROJECTION_MATRIX[1][1]);   // the RenderingDevice renderers flip Y in the projection, Compatibility does not
	c.xy += n.xy / max(length(n.xy), 0.35) * px * (2.0 / 1080.0) * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * c.w;
	float h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - floor_y;
	vec4 f = PROJECTION_MATRIX * (v + vec4(0.0, 0.0, -clamp(h * 0.9, 0.05, push), 0.0));
	c.z = f.z / f.w * c.w;
	POSITION = c;
}
void fragment() { ALBEDO = color.rgb * energy; }
