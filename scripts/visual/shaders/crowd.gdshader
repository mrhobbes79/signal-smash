shader_type spatial;
// Public of a MultiMesh, all in one draw: they breathe, and when they cheer they jump and raise their arms, each at its own time.
// UV2.x is 1 in the arms. Matte and without shadows on them: they stay behind the fight.
render_mode diffuse_lambert, specular_disabled, shadows_disabled;
uniform float cheer = 0.0;    // 0 to 1: how many join
uniform float motion = 1.0;   // less with reduced motion
uniform vec4 rim : source_color = vec4(0.4, 0.5, 0.8, 1.0);   // light from above on heads and shoulders
varying float up;
const vec2 SHOULDER = vec2(0.25, 1.28);
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float who = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float joy = max(smoothstep(who * 0.6, who * 0.6 + 0.35, cheer), step(0.93, who) * 0.55);   // a few are always at it
	float beat = TIME * mix(4.0, 6.0, who) + who * 40.0;
	up = NORMAL.y;
	if (UV2.x > 0.5) {
		float side = sign(VERTEX.x);
		float a = side * (0.12 + joy * (2.55 + 0.28 * sin(beat) * motion));
		vec2 pivot = vec2(side * SHOULDER.x, SHOULDER.y);
		VERTEX.xy = pivot + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (VERTEX.xy - pivot);
	}
	VERTEX.x += sin(TIME * 1.1 + who * 20.0) * 0.035 * VERTEX.y * motion;
	VERTEX.y += abs(sin(beat)) * 0.24 * joy * motion;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = COLOR.rgb;
	EMISSION = rim.rgb * smoothstep(0.35, 1.0, up) * 0.5;
	ROUGHNESS = 1.0;
}
