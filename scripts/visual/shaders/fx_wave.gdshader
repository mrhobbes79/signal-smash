shader_type spatial;
// Wall of an octagonal wave: bright lower edge, a thin veil above it, and the set bends behind. It is erased around both fighters.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 body_a = vec3(0.0, -99.0, 0.0);
uniform vec3 body_b = vec3(0.0, -99.0, 0.0);
uniform float bend = 0.01;   // part of the screen
instance uniform vec4 col : source_color = vec4(0.0, 0.8, 1.0, 1.0);
instance uniform float progress = 0.0;
varying vec3 world;
float clear_of(vec3 body) { return smoothstep(0.75, 1.15, length((world - body).xz)); }
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float y = UV.y;
	float fade = smoothstep(1.0, 0.55, progress) * smoothstep(0.0, 0.08, progress);
	float veil = (1.0 - y) * smoothstep(0.0, 0.1, y);
	vec3 behind = texture(screen, SCREEN_UV + vec2(0.0, bend * sin(y * 9.0) * veil)).rgb;
	float line = smoothstep(0.16, 0.05, y) + smoothstep(0.90, 0.96, y) * 0.35;
	ALBEDO = behind + col.rgb * (line * 1.9 + veil * 0.32) * fade;
	ALPHA = clear_of(body_a) * clear_of(body_b) * step(0.001, fade);
}
