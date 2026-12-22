shader_type canvas_item;
// Thin, soft clouds that pass in front of the ship, so the camera feels like it's in the sky too. Down in the
// storm, banks of dark cloud sweep past much closer.
#include "noise.gdshaderinc"

uniform vec2 drift = vec2(0.0);
uniform float lift = 0.0;
uniform float storm = 0.0;
// How much of it to show. It goes away when you need to see the weather.
uniform float cover = 1.0;
uniform float flash = 0.0;
// The colour this stretch of sky takes, how strongly, and how bright it is.
uniform vec3 tint = vec3(1.0);
uniform float tint_deep = 0.0;
uniform float tint_glow = 1.0;

vec3 cast_on(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11)) * tint_glow;
	return mix(c, tint * l / max(dot(tint, vec3(0.3, 0.59, 0.11)), 0.1), min(1.0, tint_deep * 1.7));
}

varying vec2 pos;

void vertex() {
	pos = VERTEX - vec2(1800.0);
}

void fragment() {
	vec2 q = (pos + vec2(drift.x * 2.6, drift.y - lift * 2.0)) * vec2(0.0016, 0.0052);
	float wisp = smoothstep(0.60, 0.86, cloudy(q, vec2(4096.0)));
	vec3 col = mix(vec3(0.93, 0.80, 0.80), vec3(0.28, 0.30, 0.46), storm);
	float a = wisp * mix(0.10 + 0.16 * cover, 0.20, storm);
	// The close banks move faster than anything else on screen, which is what makes them feel close. They're
	// thinner over the middle of the screen, where the ship is.
	vec2 n = (pos + vec2(drift.x * 5.5, drift.y * 2.0 - lift * 5.0)) * vec2(0.00042, 0.0009);
	float bank = cloudy(n, vec2(4096.0));
	float fray = cloudy(n * 4.0 + 7.0, vec2(4096.0));
	float open = mix(0.35, 1.0, smoothstep(260.0, 950.0, length(pos * vec2(0.8, 1.25))));
	float near = smoothstep(0.45, 0.68, bank + (fray - 0.5) * 0.22) * smoothstep(0.0, 0.5, storm) * open * 0.8;
	vec3 near_col = mix(vec3(0.10, 0.09, 0.20), vec3(0.30, 0.28, 0.48), smoothstep(0.45, 0.8, fray));
	near_col += vec3(0.6, 0.6, 0.8) * flash * 0.5;
	col = cast_on(col);
	near_col = cast_on(near_col);
	float all = a + near * (1.0 - a);
	COLOR = vec4(mix(col, near_col, near / max(a + near, 0.001)), all);
}
