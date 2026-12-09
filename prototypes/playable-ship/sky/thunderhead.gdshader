shader_type canvas_item;
// A rough patch: a dark knot of cloud that turns slowly, faster towards its middle, with lightning lighting it
// from inside. Its edge is where it starts to hit you.
#include "noise.gdshaderinc"

uniform float t = 0.0;

// Red: which patch it is, so no two look the same. Blue: how bright the lightning is right now.
varying vec4 info;

void vertex() {
	info = COLOR;
}

float lumps(vec2 p, float spin, float seed) {
	float c = cos(spin);
	float s = sin(spin);
	return cloudy(mat2(vec2(c, -s), vec2(s, c)) * p * 1.7 + seed, vec2(4096.0));
}

void fragment() {
	// UV 1.0 is the edge of the patch.
	vec2 p = UV;
	float rad = length(p);
	float seed = info.r * 40.0;
	float spin = t * 0.22 + (1.0 - rad) * 1.9;
	float big = lumps(p, spin, seed);
	float small = cloudy(p * 4.5 + seed * 1.7 + vec2(t * 0.04, t * 0.05), vec2(4096.0));
	float shape = rad + (big - 0.5) * 0.55 + (small - 0.5) * 0.18;
	float dense = smoothstep(1.02, 0.80, shape);
	// The light comes from up and to the left, so billows facing that way catch it. The cold, pale rim against a
	// near-black middle is what sets a rough patch apart from the rest of the storm.
	float shade = clamp((big - lumps(p + vec2(0.07, 0.09), spin, seed)) * 7.0 + 0.5, 0.0, 1.0);
	vec3 col = mix(vec3(0.03, 0.02, 0.08), vec3(0.13, 0.11, 0.25), smoothstep(0.35, 0.95, shape));
	col = mix(col, vec3(0.66, 0.64, 0.92), shade * smoothstep(0.55, 0.98, shape) * 0.85);
	// Thin veins of charge flicker through it all the time, and the whole thing lights up when a bolt fires.
	float vein = smoothstep(0.90, 1.0, 1.0 - abs(cloudy(p * 2.6 + seed * 3.1 + vec2(0.0, t * 0.12), vec2(4096.0)) - 0.5) * 9.0);
	float pulse = 0.35 + 0.65 * abs(sin(t * 2.7 + seed + rad * 5.0));
	col += vec3(0.62, 0.56, 1.0) * vein * pulse * 0.55 * smoothstep(0.95, 0.3, rad);
	col += vec3(0.75, 0.72, 1.0) * info.b * (0.2 + 0.7 * small) * smoothstep(0.95, 0.0, rad);
	// It darkens the cloud around it too, like the shadow under a thunderhead.
	float gloom = smoothstep(1.38, 0.85, rad + (big - 0.5) * 0.3) * 0.38;
	float alpha = max(dense * 0.98, gloom);
	COLOR = vec4(mix(vec3(0.03, 0.02, 0.08), col, dense), alpha);
}
