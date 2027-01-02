shader_type spatial;
// Public of a MultiMesh, all in one draw: they breathe, and when they cheer they jump and raise their arms, each at its own time.
// UV2.x is the part of the body: 0 clothes, 1 arm, 2 hand, 3 head, 4 hat. Matte and without shadows on them: they stay behind the fight.
render_mode diffuse_lambert, specular_disabled, shadows_disabled;
uniform float cheer = 0.0;    // 0 to 1: how many join
uniform float motion = 1.0;   // less with reduced motion
uniform vec4 rim : source_color = vec4(0.4, 0.5, 0.8, 1.0);   // light from above on heads and shoulders
varying float up;
varying vec3 tone;
const vec3 SHOULDER = vec3(0.25, 1.28, 0.0);
const vec3 SKINS[4] = { vec3(0.42, 0.25, 0.17), vec3(0.31, 0.17, 0.11), vec3(0.20, 0.11, 0.07), vec3(0.12, 0.07, 0.05) };
vec2 turn(vec2 p, float a) { return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)); }
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float who = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float other = fract(who * 57.31);
	float joy = smoothstep(who * 0.6, who * 0.6 + 0.35, cheer);
	float beat = TIME * mix(4.0, 6.0, who) + who * 40.0;
	int part = int(UV2.x + 0.5);
	up = NORMAL.y;
	tone = COLOR.rgb;
	if (part == 2 || part == 3) tone = mix(SKINS[int(other * 3.99)], COLOR.rgb, 0.08);
	if (part == 4) {   // One in four wears a hat
		tone = COLOR.rgb * mix(0.55, 1.25, fract(other * 13.7));
		if (fract(other * 7.3) > 0.25) VERTEX = vec3(0.0, 1.5, 0.0);
	}
	if (part == 1 || part == 2) {
		float side = sign(VERTEX.x);
		vec3 pivot = vec3(side * SHOULDER.x, SHOULDER.yz);
		vec3 p = VERTEX - pivot;
		if (who > 0.93 && side > 0.0) {   // A few always greet with one arm
			p.xy = turn(p.xy, 2.4 + 0.18 * sin(beat * 0.6) * motion);
		} else {   // Forwards and up, never through a cross
			p.zy = turn(p.zy, joy * (2.75 + 0.25 * sin(beat) * motion));
			p.xy = turn(p.xy, side * (joy > 0.5 ? -1.0 : 1.0) * (0.12 + joy * 0.2));
		}
		VERTEX = pivot + p;
	}
	VERTEX.x += sin(TIME * 1.1 + who * 20.0) * 0.035 * VERTEX.y * motion;
	VERTEX.y += abs(sin(beat)) * 0.24 * joy * motion;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = tone;
	EMISSION = rim.rgb * smoothstep(0.35, 1.0, up) * 0.35;
	ROUGHNESS = 1.0;
}
