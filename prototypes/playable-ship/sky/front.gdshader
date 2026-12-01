shader_type canvas_item;
// Thin, soft clouds that pass in front of the ship, so the camera feels like it's in the sky too.
#include "noise.gdshaderinc"

uniform vec2 drift = vec2(0.0);
uniform float lift = 0.0;
uniform float storm = 0.0;
// How much of it to show. It goes away when you need to see the weather.
uniform float cover = 1.0;

varying vec2 pos;

void vertex() {
	pos = VERTEX - vec2(1800.0);
}

void fragment() {
	vec2 q = (pos + vec2(drift.x * 2.6, drift.y - lift * 2.0)) * vec2(0.0016, 0.0052);
	float wisp = smoothstep(0.60, 0.86, cloudy(q, vec2(4096.0)));
	vec3 col = mix(vec3(0.93, 0.80, 0.80), vec3(0.28, 0.30, 0.46), storm);
	COLOR = vec4(col, wisp * mix(0.10 + 0.16 * cover, 0.20, storm));
}
