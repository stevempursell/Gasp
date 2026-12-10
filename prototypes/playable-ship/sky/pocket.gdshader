shader_type canvas_item;
// An oxygen pocket: a pale, clean clearing in the storm, like a break in the cloud lit from inside. Its billowed
// edge turns slowly the other way from a rough patch, and thin bright wisps curl through it.
#include "noise.gdshaderinc"

uniform float t = 0.0;

// Red: which pocket it is, so no two look the same. Green: how rich it is.
varying vec4 info;

void vertex() {
	info = COLOR;
}

void fragment() {
	// UV 1.0 is the edge of the pocket.
	vec2 p = UV;
	float rad = length(p);
	float seed = info.r * 40.0;
	float spin = -t * 0.12 - (1.0 - rad) * 0.9;
	float c = cos(spin);
	float s = sin(spin);
	vec2 q = mat2(vec2(c, -s), vec2(s, c)) * p;
	float big = cloudy(q * 1.5 + seed, vec2(4096.0));
	float small = cloudy(p * 4.0 + seed * 1.7 + vec2(-t * 0.05, t * 0.03), vec2(4096.0));
	float shape = rad + (big - 0.5) * 0.5 + (small - 0.5) * 0.16;
	float body = smoothstep(1.0, 0.62, shape);
	// The middle is clear and bright, the rim is a soft band of pale cloud catching the light.
	float rim = smoothstep(0.55, 0.9, shape) * smoothstep(1.04, 0.9, shape);
	float core = smoothstep(0.8, 0.0, rad);
	vec3 col = mix(vec3(0.42, 0.72, 0.86), vec3(0.80, 0.96, 1.0), core);
	col = mix(col, vec3(0.93, 1.0, 1.0), rim * 0.7);
	// Wisps: thin bright threads drifting upward.
	float wisp = smoothstep(0.86, 1.0, 1.0 - abs(cloudy(vec2(p.x * 3.4 + seed, p.y * 1.5 + t * 0.10) + seed * 2.3, vec2(4096.0)) - 0.5) * 8.0);
	col += vec3(0.5, 0.6, 0.6) * wisp * body * 0.2;
	float breath = 0.9 + 0.1 * sin(t * 1.1 + seed);
	float alpha = (body * (0.44 + 0.2 * info.g) + rim * 0.5 + wisp * body * 0.1) * breath;
	// A faint halo so it can be picked out from a long way off.
	alpha = max(alpha, smoothstep(1.5, 0.9, rad + (big - 0.5) * 0.3) * 0.16);
	COLOR = vec4(col, clamp(alpha, 0.0, 0.85));
}
